unit uGradingRunnerThread;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  Classes,
  SysUtils,
  uAppConsts,
  uAppTypes,
  uWinJobObject,
  uPipeDrainerThread,
  uGradingContract;

type
  { Parameter lengkap satu sesi evaluasi otomatis (Auto-Grading 2 Tahap). }
  TGradingRunOptions = record
    CurriculumId: string;
    LessonId: string;
    UserCode: string;
    TestCases: TTestCaseDefArray;
    LessonDefaultTimeoutMs: Integer;
    UnlockSolutionAfterAttempts: Integer;
    PythonExePath: string;
    HarnessScriptPath: string;
    TempWorkspacePrefix: string;
    PreFlightTimeoutMs: Integer;
    MinTimeoutMs: Integer;
    MaxTimeoutMs: Integer;
    JobMemoryLimitMB: QWord;
    MaxActiveProcesses: Cardinal;
    MaxCaptureBytes: SizeInt;
    PipeDrainWaitMs: Cardinal;
    MaxRetainedAttempts: Integer;
    PersistToDatabase: Boolean;
  end;

  { Coordinator thread eksekusi Auto-Grading terisolasi untuk Windows 64-bit:
    - Tahap 0 (Pre-Flight): cek kompilasi statis (SyntaxError fail-fast) & ast_check.
    - Tahap 1..N (Dinamis): 1 proses Python 64-bit terisolasi per kasus uji, terikat
      Windows Job Object, 2 Bounded Pipe Drainer Threads, dan watchdog timeout.
    - Komunikasi hasil terisolasi via berkas JSON + validasi run_token 128-bit.
    - Seluruh pembaruan UI LCL disalurkan melalui antrean aman TThread.Queue. }
  TGradingRunnerThread = class(TThread)
  private
    type
      TUiEventKind = (uekProgress, uekStepResult, uekCompleted);
      TUiEventItem = record
        Kind: TUiEventKind;
        StepIndex: Integer;
        TotalSteps: Integer;
        StatusText: string;
        StepResult: TTestCaseResult;
        Attempt: TSubmissionAttempt;
      end;
      TUiEventArray = array of TUiEventItem;
  private
    FOptions: TGradingRunOptions;
    FOnProgress: TGradingProgressEvent;
    FOnStepResult: TGradingStepResultEvent;
    FOnCompleted: TGradingCompletedEvent;

    FStateLock: TRTLCriticalSection;
    FQueueLock: TRTLCriticalSection;
    FCancelEvent: THandle;
    FActiveProcessHandle: THandle;
    FActiveJob: TWinJobObject;
    FActiveJobAssigned: Boolean;

    FIsRunning: Boolean;
    FCancelled: Boolean;
    FLastError: string;
    FFinalAttempt: TSubmissionAttempt;

    FUiQueue: TUiEventArray;
    FDispatchQueued: Boolean;

    function GetIsRunning: Boolean;
    function IsCancelRequested: Boolean; inline;
    function ResolveEffectiveTimeout(const ATestCase: TTestCaseDef): Integer;
    procedure TerminateActiveJobLocked(AExitCode: Cardinal);

    procedure EnqueueUiEvent(const AEvent: TUiEventItem);
    procedure EmitProgress(AStepIndex, ATotalSteps: Integer; const AStatusText: string);
    procedure EmitStepResult(const AResult: TTestCaseResult);
    procedure EmitCompleted(const AAttempt: TSubmissionAttempt);
    procedure DispatchUiEvents;

    function RunIsolatedHarnessProcess(const ACommandLine, AWorkingDir: string;
      ATimeoutMs: Cardinal): TProcessRunResult;
  protected
    procedure Execute; override;
  public
    constructor Create(const AOptions: TGradingRunOptions;
      AOnProgress: TGradingProgressEvent;
      AOnStepResult: TGradingStepResultEvent;
      AOnCompleted: TGradingCompletedEvent;
      AStartImmediately: Boolean = True);
    destructor Destroy; override;

    { Membatalkan sesi evaluasi segera dan mematikan pohon proses Python aktif. }
    procedure RequestCancel;

    property IsRunning: Boolean read GetIsRunning;
    property Cancelled: Boolean read FCancelled;
    property LastError: string read FLastError;
    property FinalAttempt: TSubmissionAttempt read FFinalAttempt;
  end;

procedure InitDefaultGradingRunOptions(out AOpts: TGradingRunOptions);

implementation

uses
  uLocalization,
  uProgressRepo;

const
  MAX_STDERR_SNIPPET_CHARS = 4096;

function ClampInt(AValue, AMin, AMax: Integer): Integer; inline;
begin
  if AValue < AMin then
    Result := AMin
  else if AValue > AMax then
    Result := AMax
  else
    Result := AValue;
end;

function ClipStderrSnippet(const AStr: string): string;
var
  Trimmed: string;
begin
  Trimmed := Trim(AStr);
  if Length(Trimmed) <= MAX_STDERR_SNIPPET_CHARS then
    Result := Trimmed
  else
    Result := Copy(Trimmed, 1, MAX_STDERR_SNIPPET_CHARS) + LineEnding + '...[truncated]';
end;

procedure InitDefaultGradingRunOptions(out AOpts: TGradingRunOptions);
begin
  AOpts := Default(TGradingRunOptions);
  AOpts.LessonDefaultTimeoutMs := DEFAULT_TEST_TIMEOUT_MS;
  AOpts.UnlockSolutionAfterAttempts := 3;
  AOpts.TempWorkspacePrefix := DEFAULT_TEMP_WS_PREFIX;
  AOpts.PreFlightTimeoutMs := DEFAULT_PREFLIGHT_TIMEOUT_MS;
  AOpts.MinTimeoutMs := MIN_TEST_TIMEOUT_MS;
  AOpts.MaxTimeoutMs := MAX_TEST_TIMEOUT_MS;
  AOpts.JobMemoryLimitMB := DEFAULT_JOB_MEMORY_MB;
  AOpts.MaxActiveProcesses := DEFAULT_MAX_ACTIVE_PROCS;
  AOpts.MaxCaptureBytes := DEFAULT_MAX_CAPTURE_BYTES;
  AOpts.PipeDrainWaitMs := DEFAULT_PIPE_DRAIN_WAIT_MS;
  AOpts.MaxRetainedAttempts := DEFAULT_MAX_RETAINED_ATTEMPT;
  AOpts.PersistToDatabase := True;
end;

{ TGradingRunnerThread }

constructor TGradingRunnerThread.Create(const AOptions: TGradingRunOptions;
  AOnProgress: TGradingProgressEvent;
  AOnStepResult: TGradingStepResultEvent;
  AOnCompleted: TGradingCompletedEvent;
  AStartImmediately: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate := False;

  InitializeCriticalSection(FStateLock);
  InitializeCriticalSection(FQueueLock);

  FOptions := AOptions;
  if FOptions.MinTimeoutMs < MIN_TEST_TIMEOUT_MS then
    FOptions.MinTimeoutMs := MIN_TEST_TIMEOUT_MS;
  if FOptions.MaxTimeoutMs < FOptions.MinTimeoutMs then
    FOptions.MaxTimeoutMs := MAX_TEST_TIMEOUT_MS;
  if FOptions.PreFlightTimeoutMs < FOptions.MinTimeoutMs then
    FOptions.PreFlightTimeoutMs := DEFAULT_PREFLIGHT_TIMEOUT_MS;
  if FOptions.LessonDefaultTimeoutMs <= 0 then
    FOptions.LessonDefaultTimeoutMs := DEFAULT_TEST_TIMEOUT_MS;
  if FOptions.MaxCaptureBytes <= 0 then
    FOptions.MaxCaptureBytes := DEFAULT_MAX_CAPTURE_BYTES;
  if FOptions.PipeDrainWaitMs = 0 then
    FOptions.PipeDrainWaitMs := DEFAULT_PIPE_DRAIN_WAIT_MS;
  if FOptions.MaxRetainedAttempts <= 0 then
    FOptions.MaxRetainedAttempts := DEFAULT_MAX_RETAINED_ATTEMPT;
  if Length(AOptions.TestCases) > 0 then
    FOptions.TestCases := Copy(AOptions.TestCases, 0, Length(AOptions.TestCases));

  FOnProgress := AOnProgress;
  FOnStepResult := AOnStepResult;
  FOnCompleted := AOnCompleted;

  FCancelEvent := CreateEventW(nil, True, False, nil);
  FActiveProcessHandle := 0;
  FActiveJob := nil;
  FActiveJobAssigned := False;

  FIsRunning := False;
  FCancelled := False;
  FLastError := '';
  FFinalAttempt := Default(TSubmissionAttempt);

  FUiQueue := nil;
  FDispatchQueued := False;

  if AStartImmediately then
    Start;
end;

destructor TGradingRunnerThread.Destroy;
begin
  if not Finished then
  begin
    RequestCancel;
    Terminate;
  end;
  inherited Destroy;

  { Hapus event antrean yang belum diproses agar tidak memicu callback pada objek mati }
  TThread.RemoveQueuedEvents(Self);

  EnterCriticalSection(FStateLock);
  try
    FreeAndNil(FActiveJob);
  finally
    LeaveCriticalSection(FStateLock);
  end;

  if (FCancelEvent <> 0) and (FCancelEvent <> INVALID_HANDLE_VALUE) then
  begin
    CloseHandle(FCancelEvent);
    FCancelEvent := 0;
  end;

  FUiQueue := nil;
  DeleteCriticalSection(FQueueLock);
  DeleteCriticalSection(FStateLock);
end;

function TGradingRunnerThread.GetIsRunning: Boolean;
begin
  EnterCriticalSection(FStateLock);
  try
    Result := FIsRunning;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

function TGradingRunnerThread.IsCancelRequested: Boolean;
begin
  Result := Terminated or
    ((FCancelEvent <> 0) and (WaitForSingleObject(FCancelEvent, 0) = WAIT_OBJECT_0));
end;

function TGradingRunnerThread.ResolveEffectiveTimeout(
  const ATestCase: TTestCaseDef): Integer;
var
  RawTimeout: Integer;
begin
  if ATestCase.TimeoutMs > 0 then
    RawTimeout := ATestCase.TimeoutMs
  else
    RawTimeout := FOptions.LessonDefaultTimeoutMs;

  Result := ClampInt(RawTimeout, FOptions.MinTimeoutMs, FOptions.MaxTimeoutMs);
end;

procedure TGradingRunnerThread.TerminateActiveJobLocked(AExitCode: Cardinal);
begin
  if FActiveJobAssigned and (FActiveJob <> nil) and FActiveJob.IsActive then
    FActiveJob.Terminate(AExitCode)
  else if (FActiveProcessHandle <> 0) and (FActiveProcessHandle <> INVALID_HANDLE_VALUE) then
    TerminateProcess(FActiveProcessHandle, AExitCode);
end;

procedure TGradingRunnerThread.EnqueueUiEvent(const AEvent: TUiEventItem);
var
  Len: Integer;
  NeedQueue: Boolean;
begin
  NeedQueue := False;
  EnterCriticalSection(FQueueLock);
  try
    Len := Length(FUiQueue);
    SetLength(FUiQueue, Len + 1);
    FUiQueue[Len] := AEvent;

    if not FDispatchQueued then
    begin
      FDispatchQueued := True;
      NeedQueue := True;
    end;
  finally
    LeaveCriticalSection(FQueueLock);
  end;

  if NeedQueue then
    TThread.Queue(Self, @DispatchUiEvents);
end;

procedure TGradingRunnerThread.EmitProgress(AStepIndex, ATotalSteps: Integer;
  const AStatusText: string);
var
  Ev: TUiEventItem;
begin
  if not Assigned(FOnProgress) then
    Exit;
  Ev := Default(TUiEventItem);
  Ev.Kind := uekProgress;
  Ev.StepIndex := AStepIndex;
  Ev.TotalSteps := ATotalSteps;
  Ev.StatusText := AStatusText;
  EnqueueUiEvent(Ev);
end;

procedure TGradingRunnerThread.EmitStepResult(const AResult: TTestCaseResult);
var
  Ev: TUiEventItem;
begin
  if not Assigned(FOnStepResult) then
    Exit;
  Ev := Default(TUiEventItem);
  Ev.Kind := uekStepResult;
  Ev.StepResult := AResult;
  EnqueueUiEvent(Ev);
end;

procedure TGradingRunnerThread.EmitCompleted(const AAttempt: TSubmissionAttempt);
var
  Ev: TUiEventItem;
begin
  if not Assigned(FOnCompleted) then
    Exit;
  Ev := Default(TUiEventItem);
  Ev.Kind := uekCompleted;
  Ev.Attempt := AAttempt;
  EnqueueUiEvent(Ev);
end;

procedure TGradingRunnerThread.DispatchUiEvents;
var
  Batch: TUiEventArray;
  I: Integer;
begin
  Batch := nil;
  EnterCriticalSection(FQueueLock);
  try
    if Length(FUiQueue) > 0 then
    begin
      Batch := FUiQueue;
      FUiQueue := nil;
    end;
    FDispatchQueued := False;
  finally
    LeaveCriticalSection(FQueueLock);
  end;

  for I := 0 to High(Batch) do
  begin
    case Batch[I].Kind of
      uekProgress:
        if Assigned(FOnProgress) then
          FOnProgress(Batch[I].StepIndex, Batch[I].TotalSteps, Batch[I].StatusText);
      uekStepResult:
        if Assigned(FOnStepResult) then
          FOnStepResult(Batch[I].StepResult);
      uekCompleted:
        if Assigned(FOnCompleted) then
          FOnCompleted(Batch[I].Attempt);
    end;
  end;
end;

function TGradingRunnerThread.RunIsolatedHarnessProcess(
  const ACommandLine, AWorkingDir: string; ATimeoutMs: Cardinal): TProcessRunResult;
var
  SA: TSecurityAttributes;
  HOutRead, HOutWrite: THandle;
  HErrRead, HErrWrite: THandle;
  HNulIn: THandle;
  SI: TStartupInfoW;
  PI: TProcessInformation;
  CmdW, WorkDirW: UnicodeString;
  PWorkDir: PWideChar;
  LocalJob: TWinJobObject;
  StdOutDrainer, StdErrDrainer: TPipeDrainerThread;
  WaitHandles: array[0..1] of THandle;
  WaitRes, ProcExitCode, WinErr: DWORD;
  StartTick, Deadline, NowTick, Remaining: QWord;
  WaitSlice: DWORD;
begin
  Result := Default(TProcessRunResult);
  Result.ExitCode := EXIT_HARNESS_ERROR;

  HOutRead := INVALID_HANDLE_VALUE;
  HOutWrite := INVALID_HANDLE_VALUE;
  HErrRead := INVALID_HANDLE_VALUE;
  HErrWrite := INVALID_HANDLE_VALUE;
  HNulIn := INVALID_HANDLE_VALUE;
  LocalJob := nil;
  StdOutDrainer := nil;
  StdErrDrainer := nil;
  StartTick := GetTickCount64;

  try
    { 1. Buat pipa anonim stdout/stderr dengan penguncian pewarisan ujung baca Host }
    FillChar(SA, SizeOf(SA), 0);
    SA.nLength := SizeOf(SA);
    SA.bInheritHandle := True;

    if (not CreatePipe(HOutRead, HOutWrite, @SA, 0)) or
       (not CreatePipe(HErrRead, HErrWrite, @SA, 0)) then
    begin
      WinErr := GetLastError;
      Result.StdErr := Format('CreatePipe failed (WinError %d).', [WinErr]);
      Exit;
    end;

    SetHandleInformation(HOutRead, HANDLE_FLAG_INHERIT, 0);
    SetHandleInformation(HErrRead, HANDLE_FLAG_INHERIT, 0);

    { Arahkan stdin proses harness ke NUL karena simulasi stdin ditangani internal harness }
    HNulIn := CreateFileW('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE,
      @SA, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);

    { 2. Buat & konfigurasi Windows Job Object baru khusus proses ini }
    LocalJob := TWinJobObject.Create;
    if not LocalJob.CreateAndConfigure(
      MakeWinJobLimits(FOptions.JobMemoryLimitMB, FOptions.MaxActiveProcesses),
      True, True, '') then
    begin
      FreeAndNil(LocalJob);
    end;

    { 3. Luncurkan proses Python dalam keadaan CREATE_SUSPENDED untuk menutup race condition }
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
    SI.wShowWindow := SW_HIDE;
    if HNulIn <> INVALID_HANDLE_VALUE then
      SI.hStdInput := HNulIn
    else
      SI.hStdInput := 0;
    SI.hStdOutput := HOutWrite;
    SI.hStdError := HErrWrite;

    FillChar(PI, SizeOf(PI), 0);
    CmdW := UnicodeString(ACommandLine);
    UniqueString(CmdW);

    if Trim(AWorkingDir) <> '' then
    begin
      WorkDirW := UnicodeString(AWorkingDir);
      PWorkDir := PWideChar(WorkDirW);
    end
    else
      PWorkDir := nil;

    StartTick := GetTickCount64;
    if not CreateProcessW(nil, PWideChar(CmdW), nil, nil, True,
      CREATE_SUSPENDED or CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT,
      nil, PWorkDir, SI, PI) then
    begin
      WinErr := GetLastError;
      Result.StdErr := Format('CreateProcessW failed (WinError %d: %s)',
        [WinErr, SysErrorMessage(WinErr)]);
      Exit;
    end;

    { Tutup ujung tulis pipa & NUL di sisi Host segera setelah proses anak dibuat }
    CloseHandle(HOutWrite); HOutWrite := INVALID_HANDLE_VALUE;
    CloseHandle(HErrWrite); HErrWrite := INVALID_HANDLE_VALUE;
    if HNulIn <> INVALID_HANDLE_VALUE then
    begin
      CloseHandle(HNulIn);
      HNulIn := INVALID_HANDLE_VALUE;
    end;

    { 4. Ikat proses anak ke Job Object sebelum ResumeThread }
    EnterCriticalSection(FStateLock);
    try
      FActiveProcessHandle := PI.hProcess;
      FActiveJob := LocalJob;
      LocalJob := nil;
      FActiveJobAssigned := (FActiveJob <> nil) and FActiveJob.AssignProcess(PI.hProcess);
    finally
      LeaveCriticalSection(FStateLock);
    end;

    if IsCancelRequested then
    begin
      EnterCriticalSection(FStateLock);
      try
        TerminateActiveJobLocked(EXIT_CODE_CANCELLED);
      finally
        LeaveCriticalSection(FStateLock);
      end;
      CloseHandle(PI.hThread);
      WaitForSingleObject(PI.hProcess, 500);
      Result.Cancelled := True;
      Result.ExitCode := EXIT_CODE_CANCELLED;
      Exit;
    end;

    { 5. Mulai 2 Bounded Pipe Drainer Threads lalu lepaskan thread utama proses Python }
    StdOutDrainer := TPipeDrainerThread.Create(
      HOutRead, FOptions.MaxCaptureBytes, False, True, nil, True);
    HOutRead := INVALID_HANDLE_VALUE;

    StdErrDrainer := TPipeDrainerThread.Create(
      HErrRead, FOptions.MaxCaptureBytes, True, True, nil, True);
    HErrRead := INVALID_HANDLE_VALUE;

    ResumeThread(PI.hThread);
    CloseHandle(PI.hThread);

    { 6. Pantau proses & sinyal pembatalan menggunakan waktu monotonik GetTickCount64 }
    WaitHandles[0] := PI.hProcess;
    WaitHandles[1] := FCancelEvent;
    Deadline := StartTick + QWord(ATimeoutMs);

    while True do
    begin
      NowTick := GetTickCount64;
      if NowTick >= Deadline then
      begin
        Result.TimedOut := True;
        Result.ExitCode := EXIT_CODE_TIMEOUT;
        EnterCriticalSection(FStateLock);
        try
          TerminateActiveJobLocked(EXIT_CODE_TIMEOUT);
        finally
          LeaveCriticalSection(FStateLock);
        end;
        WaitForSingleObject(PI.hProcess, 500);
        Break;
      end;

      Remaining := Deadline - NowTick;
      if Remaining > 100 then
        WaitSlice := 100
      else
        WaitSlice := DWORD(Remaining);

      WaitRes := WaitForMultipleObjects(2, @WaitHandles[0], False, WaitSlice);
      if WaitRes = WAIT_OBJECT_0 then
      begin
        { Proses berakhir alami sebelum batas waktu }
        Break;
      end
      else if WaitRes = WAIT_OBJECT_0 + 1 then
      begin
        { Pengguna menekan Stop / Batal }
        Result.Cancelled := True;
        Result.ExitCode := EXIT_CODE_CANCELLED;
        EnterCriticalSection(FStateLock);
        try
          TerminateActiveJobLocked(EXIT_CODE_CANCELLED);
        finally
          LeaveCriticalSection(FStateLock);
        end;
        WaitForSingleObject(PI.hProcess, 500);
        Break;
      end
      else if WaitRes = WAIT_TIMEOUT then
      begin
        if Terminated then
          SetEvent(FCancelEvent);
      end
      else
      begin
        Result.StdErr := Format('WaitForMultipleObjects failed (WinError %d).', [GetLastError]);
        Break;
      end;
    end;

    { Tunggu Pipe Drainer menguras sisa pipa sampai EOF atau batas PipeDrainWaitMs }
    if StdOutDrainer <> nil then
      StdOutDrainer.WaitForDrain(FOptions.PipeDrainWaitMs);
    if StdErrDrainer <> nil then
      StdErrDrainer.WaitForDrain(FOptions.PipeDrainWaitMs);

    if StdOutDrainer <> nil then
      Result.StdOut := StdOutDrainer.CapturedText;
    if StdErrDrainer <> nil then
      Result.StdErr := StdErrDrainer.CapturedText;

    Result.OutputTruncated :=
      ((StdOutDrainer <> nil) and StdOutDrainer.OutputTruncated) or
      ((StdErrDrainer <> nil) and StdErrDrainer.OutputTruncated);

    if (not Result.TimedOut) and (not Result.Cancelled) then
    begin
      ProcExitCode := EXIT_HARNESS_ERROR;
      if GetExitCodeProcess(PI.hProcess, ProcExitCode) then
        Result.ExitCode := ProcExitCode;
    end;
  finally
    Result.DurationMs := Int64(GetTickCount64 - StartTick);

    FreeAndNil(StdOutDrainer);
    FreeAndNil(StdErrDrainer);

    if HOutRead <> INVALID_HANDLE_VALUE then CloseHandle(HOutRead);
    if HOutWrite <> INVALID_HANDLE_VALUE then CloseHandle(HOutWrite);
    if HErrRead <> INVALID_HANDLE_VALUE then CloseHandle(HErrRead);
    if HErrWrite <> INVALID_HANDLE_VALUE then CloseHandle(HErrWrite);
    if HNulIn <> INVALID_HANDLE_VALUE then CloseHandle(HNulIn);

    EnterCriticalSection(FStateLock);
    try
      if (FActiveProcessHandle <> 0) and (FActiveProcessHandle <> INVALID_HANDLE_VALUE) then
      begin
        CloseHandle(FActiveProcessHandle);
        FActiveProcessHandle := 0;
      end;
      FreeAndNil(FActiveJob);
      FActiveJobAssigned := False;
    finally
      LeaveCriticalSection(FStateLock);
    end;

    FreeAndNil(LocalJob);
  end;
end;

procedure TGradingRunnerThread.Execute;
var
  Workspace: TEphemeralWorkspace;
  WorkspaceCreated: Boolean;
  TotalTests, AstCount, I, J, StepCounter, EffTimeout: Integer;
  AstCases: TTestCaseDefArray;
  AstOrigIdx: array of Integer;
  FinalResults: TTestCaseResultArray;
  AssignedFlags: array of Boolean;
  SessionStartTick: QWord;
  SyntaxError, CancelledFlag, AbortDynamic: Boolean;
  SyntaxSummary, RunToken, TaskPath, ReportPath, CmdLine, ErrMsg: string;
  ProcRes: TProcessRunResult;
  PreflightRep: TPreflightReport;
  StepRes: TTestCaseResult;
  FirstVisibleMarked: Boolean;

  procedure MarkRemainingSkipped(const AMessage: string; const ATraceback: string = '');
  var
    K: Integer;
    TbForRow: string;
  begin
    for K := 0 to TotalTests - 1 do
    begin
      if AssignedFlags[K] then
        Continue;

      TbForRow := '';
      if (ATraceback <> '') and (not FirstVisibleMarked) and (not FOptions.TestCases[K].IsHidden) then
      begin
        TbForRow := ATraceback;
        FirstVisibleMarked := True;
      end;

      FinalResults[K] := TGradingContract.MakeSyntheticResult(
        FOptions.TestCases[K], trsSkipped, 0, AMessage, TbForRow, False
      );
      AssignedFlags[K] := True;
      EmitStepResult(FinalResults[K]);
    end;
  end;

  procedure MarkRemainingError(const AMessage, ATraceback: string; ADurationMs: Integer);
  var
    K: Integer;
    FirstErr: Boolean;
    TbForRow: string;
  begin
    FirstErr := True;
    for K := 0 to TotalTests - 1 do
    begin
      if AssignedFlags[K] then
        Continue;

      if FirstErr and (not FOptions.TestCases[K].IsHidden) then
      begin
        TbForRow := ATraceback;
        FirstErr := False;
      end
      else
        TbForRow := '';

      FinalResults[K] := TGradingContract.MakeSyntheticResult(
        FOptions.TestCases[K], trsError, ADurationMs, AMessage, TbForRow, False
      );
      AssignedFlags[K] := True;
      EmitStepResult(FinalResults[K]);
    end;
  end;

begin
  Workspace := Default(TEphemeralWorkspace);
  WorkspaceCreated := False;
  SessionStartTick := GetTickCount64;
  TotalTests := Length(FOptions.TestCases);
  SetLength(FinalResults, TotalTests);
  SetLength(AssignedFlags, TotalTests);
  for I := 0 to TotalTests - 1 do
    AssignedFlags[I] := False;

  SyntaxError := False;
  CancelledFlag := False;
  AbortDynamic := False;
  SyntaxSummary := '';
  FirstVisibleMarked := False;

  EnterCriticalSection(FStateLock);
  try
    FIsRunning := True;
    FCancelled := False;
    FLastError := '';
  finally
    LeaveCriticalSection(FStateLock);
  end;

  try
    { Validasi prasyarat biner Python 64-bit dan skrip test harness }
    if not FileExists(FOptions.PythonExePath) then
    begin
      FLastError := TrFmt('error.python_missing', [FOptions.PythonExePath],
        'Python interpreter not found: ' + FOptions.PythonExePath);
      MarkRemainingError(FLastError, '', 0);
      AbortDynamic := True;
    end
    else if not FileExists(FOptions.HarnessScriptPath) then
    begin
      FLastError := TrFmt('error.harness_missing', [FOptions.HarnessScriptPath],
        'Test harness not found: ' + FOptions.HarnessScriptPath);
      MarkRemainingError(FLastError, '', 0);
      AbortDynamic := True;
    end
    else
    begin
      { Buat workspace terisolasi di %TEMP%\PyTrainer_Eval\<request_id>\ }
      if not TGradingContract.CreateWorkspace(
        FOptions.UserCode, FOptions.TempWorkspacePrefix, Workspace, ErrMsg) then
      begin
        FLastError := ErrMsg;
        MarkRemainingError(FLastError, '', 0);
        AbortDynamic := True;
      end
      else
        WorkspaceCreated := True;
    end;

    { ==================== TAHAP 0: PRE-FLIGHT (STATIS) ==================== }
    if (not AbortDynamic) and (not IsCancelRequested) then
    begin
      EmitProgress(0, TotalTests, Tr('output.grading_running_preflight',
        'Pre-Flight: memeriksa sintaks dan struktur AST...'));

      { Kumpulkan seluruh kasus uji bertipe ast_check sambil menyimpan indeks aslinya }
      AstCount := 0;
      SetLength(AstCases, TotalTests);
      SetLength(AstOrigIdx, TotalTests);
      for I := 0 to TotalTests - 1 do
      begin
        if FOptions.TestCases[I].TestType = ttAstCheck then
        begin
          AstCases[AstCount] := FOptions.TestCases[I];
          AstOrigIdx[AstCount] := I;
          Inc(AstCount);
        end;
      end;
      SetLength(AstCases, AstCount);
      SetLength(AstOrigIdx, AstCount);

      RunToken := TGradingContract.GenerateRunTokenHex;
      TaskPath := Workspace.RootDir + EVAL_PREFLIGHT_TASK_FILE;
      ReportPath := Workspace.RootDir + EVAL_PREFLIGHT_RES_FILE;

      if not TGradingContract.WritePreflightTaskFile(
        TaskPath, RunToken, Workspace.SourceFilePath,
        FOptions.MaxCaptureBytes, AstCases, ErrMsg) then
      begin
        FLastError := ErrMsg;
        MarkRemainingError(FLastError, '', 0);
        AbortDynamic := True;
      end
      else
      begin
        CmdLine := TGradingContract.BuildHarnessCommandLine(
          FOptions.PythonExePath, FOptions.HarnessScriptPath,
          HARNESS_MODE_PREFLIGHT, TaskPath, ReportPath
        );
        ProcRes := RunIsolatedHarnessProcess(
          CmdLine, Workspace.SandboxCwd, Cardinal(FOptions.PreFlightTimeoutMs)
        );

        if ProcRes.Cancelled then
        begin
          CancelledFlag := True;
          AbortDynamic := True;
          MarkRemainingSkipped(Tr('grading.cancelled_by_user', 'Evaluasi dibatalkan oleh pengguna.'));
        end
        else if ProcRes.TimedOut then
        begin
          AbortDynamic := True;
          MarkRemainingError(
            TrFmt('grading.timeout_exceeded', [FOptions.PreFlightTimeoutMs],
              Format('Pre-flight melewati batas waktu (%d ms).', [FOptions.PreFlightTimeoutMs])),
            ClipStderrSnippet(ProcRes.StdErr),
            Integer(ProcRes.DurationMs)
          );
        end
        else if ProcRes.ExitCode = EXIT_OK then
        begin
          if TGradingContract.ParsePreflightReportFile(
            ReportPath, RunToken, AstCases, PreflightRep, ErrMsg) then
          begin
            if not PreflightRep.SyntaxOk then
            begin
              { Fail-fast: kesalahan sintaks menggagalkan sesi dan melewati semua uji dinamis }
              SyntaxError := True;
              if Trim(PreflightRep.SummaryMessage) <> '' then
                SyntaxSummary := PreflightRep.SummaryMessage
              else
                SyntaxSummary := Tr('grading.syntax_fail_fast', 'Terjadi SyntaxError pada kode.');
              AbortDynamic := True;
              MarkRemainingSkipped(SyntaxSummary, PreflightRep.Traceback);
            end
            else
            begin
              { Salin hasil tiap ast_check ke posisi aslinya agar urutan konsisten }
              for I := 0 to High(PreflightRep.Results) do
              begin
                for J := 0 to AstCount - 1 do
                  if SameText(AstCases[J].TestCaseId, PreflightRep.Results[I].TestCaseId) then
                  begin
                    FinalResults[AstOrigIdx[J]] := PreflightRep.Results[I];
                    AssignedFlags[AstOrigIdx[J]] := True;
                    EmitStepResult(FinalResults[AstOrigIdx[J]]);
                    Break;
                  end;
              end;

              { Pengaman jika ada ast_check yang tidak hadir di laporan }
              for J := 0 to AstCount - 1 do
                if not AssignedFlags[AstOrigIdx[J]] then
                begin
                  FinalResults[AstOrigIdx[J]] := TGradingContract.MakeSyntheticResult(
                    AstCases[J], trsError, 0,
                    Tr('grading.invalid_token', 'Hasil AST tidak ditemukan pada laporan pre-flight.'),
                    '', False
                  );
                  AssignedFlags[AstOrigIdx[J]] := True;
                  EmitStepResult(FinalResults[AstOrigIdx[J]]);
                end;
            end;
          end
          else
          begin
            FLastError := ErrMsg;
            AbortDynamic := True;
            MarkRemainingError(
              Tr('grading.invalid_token', ErrMsg),
              ClipStderrSnippet(ProcRes.StdErr),
              Integer(ProcRes.DurationMs)
            );
          end;
        end
        else if ProcRes.ExitCode = EXIT_HARNESS_ERROR then
        begin
          AbortDynamic := True;
          MarkRemainingError(
            TrFmt('grading.harness_error', [ProcRes.ExitCode],
              Format('Kesalahan internal test harness (exit code %d).', [ProcRes.ExitCode])),
            ClipStderrSnippet(ProcRes.StdErr),
            Integer(ProcRes.DurationMs)
          );
        end
        else
        begin
          AbortDynamic := True;
          MarkRemainingError(
            TrFmt('grading.unexpected_crash', [ProcRes.ExitCode],
              Format('Proses pre-flight berhenti tak terduga (exit code %d).', [ProcRes.ExitCode])),
            ClipStderrSnippet(ProcRes.StdErr),
            Integer(ProcRes.DurationMs)
          );
        end;
      end;
    end;

    { ==================== TAHAP 1..N: EVALUASI DINAMIS TERISOLASI ==================== }
    if (not AbortDynamic) and (not CancelledFlag) then
    begin
      StepCounter := 0;
      for I := 0 to TotalTests - 1 do
      begin
        if AssignedFlags[I] then
        begin
          Inc(StepCounter);
          Continue;
        end;

        if IsCancelRequested then
        begin
          CancelledFlag := True;
          MarkRemainingSkipped(Tr('grading.cancelled_by_user', 'Evaluasi dibatalkan oleh pengguna.'));
          Break;
        end;

        Inc(StepCounter);
        EmitProgress(StepCounter, TotalTests, TrFmt('output.grading_running_test',
          [StepCounter, TotalTests, FOptions.TestCases[I].Title],
          Format('Menjalankan uji %d dari %d: %s...',
            [StepCounter, TotalTests, FOptions.TestCases[I].Title])));

        EffTimeout := ResolveEffectiveTimeout(FOptions.TestCases[I]);
        RunToken := TGradingContract.GenerateRunTokenHex;
        TaskPath := TGradingContract.GetStepTaskPath(Workspace, StepCounter);
        ReportPath := TGradingContract.GetStepReportPath(Workspace, StepCounter);

        if not TGradingContract.WriteSingleTestTaskFile(
          TaskPath, RunToken, Workspace.SourceFilePath,
          FOptions.MaxCaptureBytes, FOptions.TestCases[I], ErrMsg) then
        begin
          FinalResults[I] := TGradingContract.MakeSyntheticResult(
            FOptions.TestCases[I], trsError, 0, ErrMsg, '', False
          );
          AssignedFlags[I] := True;
          EmitStepResult(FinalResults[I]);
          Continue;
        end;

        CmdLine := TGradingContract.BuildHarnessCommandLine(
          FOptions.PythonExePath, FOptions.HarnessScriptPath,
          HARNESS_MODE_SINGLE_TEST, TaskPath, ReportPath
        );
        ProcRes := RunIsolatedHarnessProcess(
          CmdLine, Workspace.SandboxCwd, Cardinal(EffTimeout)
        );

        if ProcRes.Cancelled then
        begin
          CancelledFlag := True;
          MarkRemainingSkipped(Tr('grading.cancelled_by_user', 'Evaluasi dibatalkan oleh pengguna.'));
          Break;
        end
        else if ProcRes.TimedOut then
        begin
          { Timeout pada 1 kasus uji tidak menghentikan kasus uji berikutnya }
          FinalResults[I] := TGradingContract.MakeSyntheticResult(
            FOptions.TestCases[I], trsTimeout, Integer(ProcRes.DurationMs),
            TrFmt('grading.timeout_exceeded', [EffTimeout],
              Format('Eksekusi melewati batas waktu (%d ms).', [EffTimeout])),
            '', ProcRes.OutputTruncated
          );
        end
        else if ProcRes.ExitCode = EXIT_OK then
        begin
          if TGradingContract.ParseSingleTestReportFile(
            ReportPath, RunToken, FOptions.TestCases[I], StepRes, ErrMsg) then
          begin
            if ProcRes.OutputTruncated then
              StepRes.OutputTruncated := True;
            FinalResults[I] := StepRes;
          end
          else
          begin
            FinalResults[I] := TGradingContract.MakeSyntheticResult(
              FOptions.TestCases[I], trsError, Integer(ProcRes.DurationMs),
              Tr('grading.invalid_token', ErrMsg),
              ClipStderrSnippet(ProcRes.StdErr), ProcRes.OutputTruncated
            );
          end;
        end
        else if ProcRes.ExitCode = EXIT_HARNESS_ERROR then
        begin
          FinalResults[I] := TGradingContract.MakeSyntheticResult(
            FOptions.TestCases[I], trsError, Integer(ProcRes.DurationMs),
            TrFmt('grading.harness_error', [ProcRes.ExitCode],
              Format('Kesalahan internal test harness (exit code %d).', [ProcRes.ExitCode])),
            ClipStderrSnippet(ProcRes.StdErr), ProcRes.OutputTruncated
          );
        end
        else
        begin
          FinalResults[I] := TGradingContract.MakeSyntheticResult(
            FOptions.TestCases[I], trsError, Integer(ProcRes.DurationMs),
            TrFmt('grading.unexpected_crash', [ProcRes.ExitCode],
              Format('Proses berhenti mendadak atau melebihi batas memori (exit code %d).',
                [ProcRes.ExitCode])),
            ClipStderrSnippet(ProcRes.StdErr), ProcRes.OutputTruncated
          );
        end;

        AssignedFlags[I] := True;
        EmitStepResult(FinalResults[I]);
      end;
    end;

    { Pastikan tidak ada slot hasil yang belum terisi sebelum agregasi }
    if IsCancelRequested and (not CancelledFlag) then
      CancelledFlag := True;

    MarkRemainingSkipped(Tr('grading.cancelled_by_user', 'Pengujian dilewati.'));

    { ==================== AGREGASI & PENYIMPANAN TRANSAKSI ==================== }
    FFinalAttempt := TGradingContract.AggregateAttempt(
      FOptions.LessonId,
      FOptions.UserCode,
      FinalResults,
      Integer(GetTickCount64 - SessionStartTick),
      SyntaxError,
      CancelledFlag,
      SyntaxSummary
    );

    if FOptions.PersistToDatabase and
       (Trim(FOptions.CurriculumId) <> '') and
       (Trim(FOptions.LessonId) <> '') then
    begin
      try
        ProgressRepo.RecordSubmissionAttempt(
          FOptions.CurriculumId,
          FFinalAttempt,
          FOptions.UnlockSolutionAfterAttempts,
          FOptions.MaxRetainedAttempts
        );
      except
        on E: Exception do
          FLastError := E.Message;
      end;
    end;
  finally
    if WorkspaceCreated then
      TGradingContract.CleanupWorkspace(Workspace);

    EnterCriticalSection(FStateLock);
    try
      FCancelled := CancelledFlag;
      FIsRunning := False;
    finally
      LeaveCriticalSection(FStateLock);
    end;

    EmitCompleted(FFinalAttempt);
  end;
end;

procedure TGradingRunnerThread.RequestCancel;
begin
  EnterCriticalSection(FStateLock);
  try
    FCancelled := True;
    if (FCancelEvent <> 0) and (FCancelEvent <> INVALID_HANDLE_VALUE) then
      SetEvent(FCancelEvent);
    TerminateActiveJobLocked(EXIT_CODE_CANCELLED);
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

end.

