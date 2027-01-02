unit uTraceRunnerThread;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  Classes,
  SysUtils,
  uAppConsts,
  uAppTypes,
  uGradingContract;

type
  TTraceRunOptions = record
    PythonExePath: string;
    HarnessScriptPath: string;
    UserCode: string;
    StdinLines: TStringArray;
    MaxSteps: Integer;
    TimeoutMs: Integer;
    JobMemoryLimitMB: Integer;
    MaxActiveProcesses: Integer;
    MaxCaptureBytes: Integer;
    TempWorkspacePrefix: string;
  end;

  { Worker thread non-blocking untuk menjalankan Time-Travel Execution Tracer
    dalam isolasi Windows Job Object (batas memori, batas proses, kill-on-close,
    dan watchdog timeout) serta pembersihan workspace sementara otomatis. }
  TTraceRunnerThread = class(TThread)
  private
    FOptions: TTraceRunOptions;
    FOnProgress: TTraceProgressEvent;
    FOnCompleted: TTraceCompletedEvent;

    FStateLock: TRTLCriticalSection;
    FIsRunning: Boolean;
    FCancelled: Boolean;
    FActiveJobHandle: THandle;
    FActiveProcHandle: THandle;

    FProgressText: string;
    FReport: TTraceReport;

    function GetIsRunning: Boolean;
    function IsCancelRequested: Boolean; inline;
    procedure NotifyProgress(const AText: string);
    procedure DispatchProgress;
    procedure DispatchCompleted;
  protected
    procedure Execute; override;
  public
    constructor Create(const AOptions: TTraceRunOptions;
      AOnProgress: TTraceProgressEvent;
      AOnCompleted: TTraceCompletedEvent;
      AStartImmediately: Boolean = True);
    destructor Destroy; override;

    { Membatalkan proses trace seketika via TerminateJobObject secara thread-safe. }
    procedure RequestCancel;

    property IsRunning: Boolean read GetIsRunning;
    property Cancelled: Boolean read FCancelled;
    property Report: TTraceReport read FReport;
  end;

procedure InitDefaultTraceRunOptions(out AOpts: TTraceRunOptions);

implementation

const
  JOB_OBJECT_LIMIT_ACTIVE_PROCESS    = $00000008;
  JOB_OBJECT_LIMIT_PROCESS_MEMORY    = $00000100;
  JOB_OBJECT_LIMIT_JOB_MEMORY        = $00000200;
  JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = $00002000;
  JobObjectExtendedLimitInformation  = 9;

type
{$PUSH}
{$PACKRECORDS C}
  TJobObjectBasicLimitInfo = record
    PerProcessUserTimeLimit: Int64;
    PerJobUserTimeLimit: Int64;
    LimitFlags: DWORD;
    MinimumWorkingSetSize: PtrUInt;
    MaximumWorkingSetSize: PtrUInt;
    ActiveProcessLimit: DWORD;
    Affinity: PtrUInt;
    PriorityClass: DWORD;
    SchedulingClass: DWORD;
  end;

  TIoCounters64 = record
    ReadOperationCount: QWord;
    WriteOperationCount: QWord;
    OtherOperationCount: QWord;
    ReadTransferCount: QWord;
    WriteTransferCount: QWord;
    OtherTransferCount: QWord;
  end;

  TJobObjectExtendedLimitInfo = record
    BasicLimitInformation: TJobObjectBasicLimitInfo;
    IoInfo: TIoCounters64;
    ProcessMemoryLimit: PtrUInt;
    JobMemoryLimit: PtrUInt;
    PeakProcessMemoryUsed: PtrUInt;
    PeakJobMemoryUsed: PtrUInt;
  end;
{$POP}

function CreateJobObjectW(lpJobAttributes: PSecurityAttributes;
  lpName: PWideChar): THandle; stdcall; external 'kernel32.dll';
function SetInformationJobObject(hJob: THandle; JobObjectInfoClass: DWORD;
  lpJobObjectInfo: Pointer; cbJobObjectInfoLength: DWORD): BOOL; stdcall;
  external 'kernel32.dll';
function AssignProcessToJobObject(hJob, hProcess: THandle): BOOL; stdcall;
  external 'kernel32.dll';
function TerminateJobObject(hJob: THandle; uExitCode: UINT): BOOL; stdcall;
  external 'kernel32.dll';

procedure InitDefaultTraceRunOptions(out AOpts: TTraceRunOptions);
begin
  AOpts := Default(TTraceRunOptions);
  AOpts.MaxSteps := DEFAULT_TRACE_MAX_STEPS;
  AOpts.TimeoutMs := DEFAULT_TRACE_TIMEOUT_MS;
  AOpts.JobMemoryLimitMB := DEFAULT_JOB_MEMORY_MB;
  AOpts.MaxActiveProcesses := DEFAULT_MAX_ACTIVE_PROCS;
  AOpts.MaxCaptureBytes := DEFAULT_MAX_CAPTURE_BYTES;
  AOpts.TempWorkspacePrefix := DEFAULT_TEMP_WS_PREFIX;
end;

function CreateIsolatedJob(AMemoryMB: Integer; AMaxProcs: Integer): THandle;
var
  ExtInfo: TJobObjectExtendedLimitInfo;
  MemBytes: QWord;
begin
  Result := CreateJobObjectW(nil, nil);
  if Result = 0 then
    Exit;

  FillChar(ExtInfo, SizeOf(ExtInfo), 0);
  ExtInfo.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;

  if AMemoryMB >= MIN_JOB_MEMORY_MB then
  begin
    MemBytes := QWord(AMemoryMB) * BYTES_PER_MB;
    ExtInfo.BasicLimitInformation.LimitFlags :=
      ExtInfo.BasicLimitInformation.LimitFlags or
      JOB_OBJECT_LIMIT_PROCESS_MEMORY or JOB_OBJECT_LIMIT_JOB_MEMORY;
    ExtInfo.ProcessMemoryLimit := PtrUInt(MemBytes);
    ExtInfo.JobMemoryLimit := PtrUInt(MemBytes);
  end;

  if AMaxProcs > 0 then
  begin
    ExtInfo.BasicLimitInformation.LimitFlags :=
      ExtInfo.BasicLimitInformation.LimitFlags or JOB_OBJECT_LIMIT_ACTIVE_PROCESS;
    ExtInfo.BasicLimitInformation.ActiveProcessLimit := DWORD(AMaxProcs);
  end;

  SetInformationJobObject(Result, JobObjectExtendedLimitInformation,
    @ExtInfo, SizeOf(ExtInfo));
end;

{ TTraceRunnerThread }

constructor TTraceRunnerThread.Create(const AOptions: TTraceRunOptions;
  AOnProgress: TTraceProgressEvent; AOnCompleted: TTraceCompletedEvent;
  AStartImmediately: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate := False;

  InitializeCriticalSection(FStateLock);
  FOptions := AOptions;
  if Length(AOptions.StdinLines) > 0 then
    FOptions.StdinLines := Copy(AOptions.StdinLines, 0, Length(AOptions.StdinLines))
  else
    FOptions.StdinLines := nil;

  FOnProgress := AOnProgress;
  FOnCompleted := AOnCompleted;
  FIsRunning := False;
  FCancelled := False;
  FActiveJobHandle := 0;
  FActiveProcHandle := 0;
  FReport := Default(TTraceReport);

  if AStartImmediately then
    Start;
end;

destructor TTraceRunnerThread.Destroy;
begin
  if not Finished then
  begin
    RequestCancel;
    Terminate;
  end;
  inherited Destroy;
  TThread.RemoveQueuedEvents(Self);
  FOptions.StdinLines := nil;
  DeleteCriticalSection(FStateLock);
end;

function TTraceRunnerThread.GetIsRunning: Boolean;
begin
  EnterCriticalSection(FStateLock);
  try
    Result := FIsRunning;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

function TTraceRunnerThread.IsCancelRequested: Boolean;
begin
  EnterCriticalSection(FStateLock);
  try
    Result := FCancelled or Terminated;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

procedure TTraceRunnerThread.RequestCancel;
begin
  EnterCriticalSection(FStateLock);
  try
    FCancelled := True;
    if FActiveJobHandle <> 0 then
      TerminateJobObject(FActiveJobHandle, EXIT_CODE_CANCELLED)
    else if FActiveProcHandle <> 0 then
      TerminateProcess(FActiveProcHandle, EXIT_CODE_CANCELLED);
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

procedure TTraceRunnerThread.NotifyProgress(const AText: string);
begin
  if not Assigned(FOnProgress) then
    Exit;
  FProgressText := AText;
  TThread.Synchronize(Self, @DispatchProgress);
end;

procedure TTraceRunnerThread.DispatchProgress;
begin
  if Assigned(FOnProgress) then
    FOnProgress(FProgressText);
end;

procedure TTraceRunnerThread.DispatchCompleted;
begin
  if Assigned(FOnCompleted) then
    FOnCompleted(FReport, FCancelled);
end;

procedure TTraceRunnerThread.Execute;
var
  Ws: TEphemeralWorkspace;
  HasWs, TimedOut: Boolean;
  RunToken, TaskPath, ReportPath, CmdLine, ErrMsg: string;
  CmdLineW, WorkDirW: UnicodeString;
  SA: TSecurityAttributes;
  NullHandle, JobHandle: THandle;
  SI: TStartupInfoW;
  PI: TProcessInformation;
  StartTick, ElapsedMs: QWord;
  TimeoutMs: QWord;
  WaitRes, ExitCode: DWORD;
begin
  EnterCriticalSection(FStateLock);
  try
    FIsRunning := True;
    FCancelled := False;
    FActiveJobHandle := 0;
    FActiveProcHandle := 0;
  finally
    LeaveCriticalSection(FStateLock);
  end;

  FReport := Default(TTraceReport);
  HasWs := False;
  JobHandle := 0;
  NullHandle := INVALID_HANDLE_VALUE;
  FillChar(PI, SizeOf(PI), 0);

  try
    NotifyProgress('Menyiapkan sandbox Time-Travel Trace...');

    if not TGradingContract.CreateWorkspace(
      FOptions.UserCode, FOptions.TempWorkspacePrefix, Ws, ErrMsg) then
    begin
      FReport.Status := ATTEMPT_RUNTIME_ERROR;
      FReport.ErrorMessage := ErrMsg;
      Exit;
    end;
    HasWs := True;

    RunToken := TGradingContract.GenerateRunTokenHex;
    TaskPath := Ws.RootDir + EVAL_TRACE_TASK_FILE;
    ReportPath := Ws.RootDir + EVAL_TRACE_RES_FILE;

    if not TGradingContract.WriteTraceTaskFile(
      TaskPath, RunToken, Ws.SourceFilePath,
      FOptions.MaxCaptureBytes, FOptions.MaxSteps,
      FOptions.StdinLines, ErrMsg) then
    begin
      FReport.Status := ATTEMPT_RUNTIME_ERROR;
      FReport.ErrorMessage := ErrMsg;
      Exit;
    end;

    CmdLine := TGradingContract.BuildHarnessCommandLine(
      FOptions.PythonExePath, FOptions.HarnessScriptPath,
      HARNESS_MODE_TRACE, TaskPath, ReportPath
    );
    CmdLineW := UnicodeString(CmdLine);
    UniqueString(CmdLineW);
    WorkDirW := UnicodeString(Ws.SandboxCwd);

    FillChar(SA, SizeOf(SA), 0);
    SA.nLength := SizeOf(SA);
    SA.bInheritHandle := True;

    { Arahkan std handles ke NUL agar tidak ada deadlock pipa; output direkam ke report JSON }
    NullHandle := CreateFileW('NUL', GENERIC_READ or GENERIC_WRITE,
      FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING,
      FILE_ATTRIBUTE_NORMAL, 0);

    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESHOWWINDOW or STARTF_USESTDHANDLES;
    SI.wShowWindow := SW_HIDE;
    if NullHandle <> INVALID_HANDLE_VALUE then
    begin
      SI.hStdInput := NullHandle;
      SI.hStdOutput := NullHandle;
      SI.hStdError := NullHandle;
    end;

    NotifyProgress('Merekam langkah eksekusi Python...');
    StartTick := GetTickCount64;

    if not CreateProcessW(nil, PWideChar(CmdLineW), nil, nil, True,
      CREATE_NO_WINDOW or CREATE_SUSPENDED, nil, PWideChar(WorkDirW), SI, PI) then
    begin
      FReport.Status := ATTEMPT_RUNTIME_ERROR;
      FReport.ErrorMessage := Format('Gagal menjalankan Python harness (WinError %d).', [GetLastError]);
      Exit;
    end;

    JobHandle := CreateIsolatedJob(FOptions.JobMemoryLimitMB, FOptions.MaxActiveProcesses);
    if JobHandle <> 0 then
      AssignProcessToJobObject(JobHandle, PI.hProcess);

    EnterCriticalSection(FStateLock);
    try
      FActiveJobHandle := JobHandle;
      FActiveProcHandle := PI.hProcess;
    finally
      LeaveCriticalSection(FStateLock);
    end;

    ResumeThread(PI.hThread);

    if FOptions.TimeoutMs >= MIN_TEST_TIMEOUT_MS then
      TimeoutMs := QWord(FOptions.TimeoutMs)
    else
      TimeoutMs := QWord(DEFAULT_TRACE_TIMEOUT_MS);

    TimedOut := False;
    while True do
    begin
      WaitRes := WaitForSingleObject(PI.hProcess, DEFAULT_WAIT_POLL_MS);
      if WaitRes = WAIT_OBJECT_0 then
        Break;

      if IsCancelRequested then
      begin
        if JobHandle <> 0 then
          TerminateJobObject(JobHandle, EXIT_CODE_CANCELLED)
        else
          TerminateProcess(PI.hProcess, EXIT_CODE_CANCELLED);
        WaitForSingleObject(PI.hProcess, 500);
        Break;
      end;

      ElapsedMs := GetTickCount64 - StartTick;
      if ElapsedMs >= TimeoutMs then
      begin
        TimedOut := True;
        if JobHandle <> 0 then
          TerminateJobObject(JobHandle, EXIT_CODE_TIMEOUT)
        else
          TerminateProcess(PI.hProcess, EXIT_CODE_TIMEOUT);
        WaitForSingleObject(PI.hProcess, 500);
        Break;
      end;
    end;

    ExitCode := 0;
    GetExitCodeProcess(PI.hProcess, ExitCode);
    ElapsedMs := GetTickCount64 - StartTick;

    if IsCancelRequested then
    begin
      FReport.Status := ATTEMPT_CANCELLED;
      FReport.DurationMs := Int64(ElapsedMs);
      FReport.ErrorMessage := 'Rekaman trace dibatalkan oleh pengguna.';
      Exit;
    end;

    if TimedOut then
    begin
      FReport.Status := ATTEMPT_TIMEOUT;
      FReport.DurationMs := Int64(ElapsedMs);
      FReport.ErrorMessage := Format('Trace melebihi batas waktu %d ms (kemungkinan infinite loop).',
        [TimeoutMs]);
      Exit;
    end;

    if not TGradingContract.ParseTraceReportFile(ReportPath, RunToken, FReport, ErrMsg) then
    begin
      FReport.Status := ATTEMPT_RUNTIME_ERROR;
      FReport.DurationMs := Int64(ElapsedMs);
      FReport.ErrorMessage := Format('Gagal membaca laporan trace (exit %d): %s',
        [ExitCode, ErrMsg]);
    end;
  finally
    EnterCriticalSection(FStateLock);
    try
      FActiveJobHandle := 0;
      FActiveProcHandle := 0;
      FIsRunning := False;
    finally
      LeaveCriticalSection(FStateLock);
    end;

    if PI.hThread <> 0 then
      CloseHandle(PI.hThread);
    if PI.hProcess <> 0 then
      CloseHandle(PI.hProcess);
    if JobHandle <> 0 then
      CloseHandle(JobHandle);
    if NullHandle <> INVALID_HANDLE_VALUE then
      CloseHandle(NullHandles);

    if HasWs then
      TGradingContract.CleanupWorkspace(Ws);

    TThread.Queue(Self, @DispatchCompleted);
  end;
end;

end.
