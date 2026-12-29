unit uPythonRunnerThread;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  Classes,
  SysUtils,
  uAppConsts,
  uAppTypes,
  uWinJobObject,
  uPipeDrainerThread;

type
  { Parameter peluncuran skrip Python interaktif (mode Run). }
  TPythonRunOptions = record
    PythonExePath: string;
    ScriptPath: string;
    WorkingDir: string;
    ExtraArgs: string;
    EnforceUtf8: Boolean;
    UnbufferedIO: Boolean;
    MaxCaptureBytes: SizeInt;
    MemoryLimitMB: QWord;
    MaxActiveProcesses: Cardinal;
    PipeDrainWaitMs: Cardinal;
    UiThrottleMs: Cardinal;
  end;

  { Worker thread eksekusi skrip Python 64-bit secara non-blocking dengan:
    - Isolasi pohon proses via Windows Job Object (CREATE_SUSPENDED -> Assign -> Resume)
    - Pengurasan pipa stdout/stderr terpisah untuk mencegah pipe deadlock
    - Dukungan masukan interaktif stdin (UTF-8) secara thread-safe
    - Throttling output dan sinkronisasi LCL aman melalui TThread.Queue }
  TPythonRunnerThread = class(TThread)
  private
    type
      TPendingChunk = record
        Text: string;
        IsStdErr: Boolean;
      end;
      TPendingChunkArray = array of TPendingChunk;
  private
    FOptions: TPythonRunOptions;
    FOnOutput: TConsoleOutputEvent;
    FOnFinished: TProcessFinishedEvent;

    FStateLock: TRTLCriticalSection;
    FQueueLock: TRTLCriticalSection;
    FCancelEvent: THandle;
    FStdInWrite: THandle;
    FProcessHandle: THandle;
    FJobObject: TWinJobObject;
    FJobAssigned: Boolean;

    FIsRunning: Boolean;
    FCancelled: Boolean;
    FOutputTruncated: Boolean;
    FExitCode: Cardinal;
    FDurationMs: Int64;
    FLastError: string;

    FPendingChunks: TPendingChunkArray;
    FDispatchQueued: Boolean;
    FLastFlushTick: QWord;

    function BuildCommandLine: UnicodeString;
    procedure CloseStdInLocked;
    procedure EnqueueChunk(const AChunk: string; AIsStdErr: Boolean);
    procedure HandlePipeChunk(const AChunk: string; AIsStdErr: Boolean);
    procedure ScheduleOutputFlush(AForce: Boolean);
    procedure DispatchQueuedOutput;
    procedure DispatchFinished;
    procedure TerminateActiveProcessLocked(AExitCode: Cardinal);

    function GetIsRunning: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const AOptions: TPythonRunOptions;
      AOnOutput: TConsoleOutputEvent;
      AOnFinished: TProcessFinishedEvent;
      AStartImmediately: Boolean = True);
    destructor Destroy; override;

    { Hentikan paksa proses Python beserta seluruh anak prosesnya seketika. }
    procedure RequestStop;

    { Kirim teks/baris UTF-8 ke stdin proses Python yang sedang berjalan. }
    function SendStdin(const AText: string): Boolean;
    function SendStdinLine(const ALine: string): Boolean;

    { Tutup aliran stdin untuk mengirim EOF ke proses Python. }
    procedure CloseStdin;

    property IsRunning: Boolean read GetIsRunning;
    property Cancelled: Boolean read FCancelled;
    property OutputTruncated: Boolean read FOutputTruncated;
    property ExitCode: Cardinal read FExitCode;
    property DurationMs: Int64 read FDurationMs;
    property LastError: string read FLastError;
  end;

procedure InitDefaultPythonRunOptions(out AOpts: TPythonRunOptions);

implementation

procedure InitDefaultPythonRunOptions(out AOpts: TPythonRunOptions);
begin
  AOpts := Default(TPythonRunOptions);
  AOpts.EnforceUtf8 := True;
  AOpts.UnbufferedIO := True;
  AOpts.MaxCaptureBytes := SizeInt(DEFAULT_CONSOLE_MAX_KB) * 1024;
  AOpts.MemoryLimitMB := DEFAULT_JOB_MEMORY_MB;
  AOpts.MaxActiveProcesses := DEFAULT_MAX_ACTIVE_PROCS;
  AOpts.PipeDrainWaitMs := DEFAULT_PIPE_DRAIN_WAIT_MS;
  AOpts.UiThrottleMs := DEFAULT_UI_QUEUE_THROTTLE_MS;
end;

{ TPythonRunnerThread }

constructor TPythonRunnerThread.Create(const AOptions: TPythonRunOptions;
  AOnOutput: TConsoleOutputEvent; AOnFinished: TProcessFinishedEvent;
  AStartImmediately: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate := False;

  InitializeCriticalSection(FStateLock);
  InitializeCriticalSection(FQueueLock);

  FOptions := AOptions;
  if FOptions.MaxCaptureBytes <= 0 then
    FOptions.MaxCaptureBytes := SizeInt(DEFAULT_CONSOLE_MAX_KB) * 1024;
  if FOptions.PipeDrainWaitMs = 0 then
    FOptions.PipeDrainWaitMs := DEFAULT_PIPE_DRAIN_WAIT_MS;
  if FOptions.UiThrottleMs < 16 then
    FOptions.UiThrottleMs := DEFAULT_UI_QUEUE_THROTTLE_MS;

  FOnOutput := AOnOutput;
  FOnFinished := AOnFinished;

  FCancelEvent := CreateEventW(nil, True, False, nil);
  FStdInWrite := INVALID_HANDLE_VALUE;
  FProcessHandle := 0;
  FJobObject := nil;
  FJobAssigned := False;

  FIsRunning := False;
  FCancelled := False;
  FOutputTruncated := False;
  FExitCode := 0;
  FDurationMs := 0;
  FLastError := '';

  FPendingChunks := nil;
  FDispatchQueued := False;
  FLastFlushTick := 0;

  if AStartImmediately then
    Start;
end;

destructor TPythonRunnerThread.Destroy;
begin
  if not Finished then
  begin
    RequestStop;
    Terminate;
  end;
  inherited Destroy;

  EnterCriticalSection(FStateLock);
  try
    CloseStdInLocked;
    FreeAndNil(FJobObject);
  finally
    LeaveCriticalSection(FStateLock);
  end;

  if (FCancelEvent <> 0) and (FCancelEvent <> INVALID_HANDLE_VALUE) then
  begin
    CloseHandle(FCancelEvent);
    FCancelEvent := 0;
  end;

  FPendingChunks := nil;
  DeleteCriticalSection(FQueueLock);
  DeleteCriticalSection(FStateLock);
end;

function TPythonRunnerThread.BuildCommandLine: UnicodeString;
var
  Cmd: string;
begin
  Cmd := '"' + FOptions.PythonExePath + '"';
  if FOptions.UnbufferedIO then
    Cmd := Cmd + ' -u';
  if FOptions.EnforceUtf8 then
    Cmd := Cmd + ' -X utf8';
  Cmd := Cmd + ' "' + FOptions.ScriptPath + '"';
  if Trim(FOptions.ExtraArgs) <> '' then
    Cmd := Cmd + ' ' + Trim(FOptions.ExtraArgs);
  Result := UnicodeString(Cmd);
end;

procedure TPythonRunnerThread.CloseStdInLocked;
begin
  if (FStdInWrite <> 0) and (FStdInWrite <> INVALID_HANDLE_VALUE) then
  begin
    CloseHandle(FStdInWrite);
    FStdInWrite := INVALID_HANDLE_VALUE;
  end;
end;

procedure TPythonRunnerThread.TerminateActiveProcessLocked(AExitCode: Cardinal);
begin
  if FJobAssigned and (FJobObject <> nil) and FJobObject.IsActive then
    FJobObject.Terminate(AExitCode)
  else if (FProcessHandle <> 0) and (FProcessHandle <> INVALID_HANDLE_VALUE) then
    TerminateProcess(FProcessHandle, AExitCode);
end;

procedure TPythonRunnerThread.EnqueueChunk(const AChunk: string;
  AIsStdErr: Boolean);
var
  Len: Integer;
begin
  if (AChunk = '') or (not Assigned(FOnOutput)) then
    Exit;

  EnterCriticalSection(FQueueLock);
  try
    Len := Length(FPendingChunks);
    { Gabungkan chunk berurutan pada saluran yang sama agar jumlah panggilan UI minimal }
    if (Len > 0) and (FPendingChunks[Len - 1].IsStdErr = AIsStdErr) then
      FPendingChunks[Len - 1].Text := FPendingChunks[Len - 1].Text + AChunk
    else
    begin
      SetLength(FPendingChunks, Len + 1);
      FPendingChunks[Len].Text := AChunk;
      FPendingChunks[Len].IsStdErr := AIsStdErr;
    end;
  finally
    LeaveCriticalSection(FQueueLock);
  end;
end;

procedure TPythonRunnerThread.HandlePipeChunk(const AChunk: string;
  AIsStdErr: Boolean);
begin
  EnqueueChunk(AChunk, AIsStdErr);
  ScheduleOutputFlush(False);
end;

procedure TPythonRunnerThread.ScheduleOutputFlush(AForce: Boolean);
var
  ShouldQueue: Boolean;
  NowTick: QWord;
begin
  if not Assigned(FOnOutput) then
    Exit;

  ShouldQueue := False;
  NowTick := GetTickCount64;

  EnterCriticalSection(FQueueLock);
  try
    if (Length(FPendingChunks) > 0) and (not FDispatchQueued) then
    begin
      if AForce or (FLastFlushTick = 0) or
         (NowTick - FLastFlushTick >= QWord(FOptions.UiThrottleMs)) then
      begin
        FDispatchQueued := True;
        FLastFlushTick := NowTick;
        ShouldQueue := True;
      end;
    end;
  finally
    LeaveCriticalSection(FQueueLock);
  end;

  if ShouldQueue then
    TThread.Queue(Self, @DispatchQueuedOutput);
end;

procedure TPythonRunnerThread.DispatchQueuedOutput;
var
  Batch: TPendingChunkArray;
  I: Integer;
begin
  Batch := nil;
  EnterCriticalSection(FQueueLock);
  try
    if Length(FPendingChunks) > 0 then
    begin
      Batch := FPendingChunks;
      FPendingChunks := nil;
    end;
    FDispatchQueued := False;
  finally
    LeaveCriticalSection(FQueueLock);
  end;

  if Assigned(FOnOutput) then
    for I := 0 to High(Batch) do
      if Batch[I].Text <> '' then
        FOnOutput(Batch[I].Text, Batch[I].IsStdErr);
end;

procedure TPythonRunnerThread.DispatchFinished;
begin
  { Pastikan seluruh sisa potongan teks tampil di konsol sebelum event selesai }
  DispatchQueuedOutput;
  if Assigned(FOnFinished) then
    FOnFinished(FExitCode, FDurationMs, FCancelled, FOutputTruncated);
end;

procedure TPythonRunnerThread.Execute;
var
  SA: TSecurityAttributes;
  HInRead, HInWrite: THandle;
  HOutRead, HOutWrite: THandle;
  HErrRead, HErrWrite: THandle;
  SI: TStartupInfoW;
  PI: TProcessInformation;
  CmdLine, WorkDirW: UnicodeString;
  PWorkDir: PWideChar;
  StdOutDrainer, StdErrDrainer: TPipeDrainerThread;
  WaitHandles: array[0..1] of THandle;
  WaitRes, ProcExitCode, WinErr: DWORD;
  StartTick: QWord;
  LocalJob: TWinJobObject;
begin
  HInRead := INVALID_HANDLE_VALUE;
  HInWrite := INVALID_HANDLE_VALUE;
  HOutRead := INVALID_HANDLE_VALUE;
  HOutWrite := INVALID_HANDLE_VALUE;
  HErrRead := INVALID_HANDLE_VALUE;
  HErrWrite := INVALID_HANDLE_VALUE;
  StdOutDrainer := nil;
  StdErrDrainer := nil;
  LocalJob := nil;
  StartTick := GetTickCount64;

  EnterCriticalSection(FStateLock);
  try
    FIsRunning := True;
    FCancelled := False;
    FOutputTruncated := False;
    FExitCode := 1;
    FDurationMs := 0;
    FLastError := '';
  finally
    LeaveCriticalSection(FStateLock);
  end;

  try
    if not FileExists(FOptions.PythonExePath) then
    begin
      FLastError := 'Python interpreter not found: ' + FOptions.PythonExePath;
      EnqueueChunk(FLastError + LineEnding, True);
      Exit;
    end;

    if not FileExists(FOptions.ScriptPath) then
    begin
      FLastError := 'Python script file not found: ' + FOptions.ScriptPath;
      EnqueueChunk(FLastError + LineEnding, True);
      Exit;
    end;

    { 1. Buat pipa anonim stdin/stdout/stderr dengan penguncian pewarisan ujung Host }
    FillChar(SA, SizeOf(SA), 0);
    SA.nLength := SizeOf(SA);
    SA.bInheritHandle := True;

    if (not CreatePipe(HInRead, HInWrite, @SA, 0)) or
       (not CreatePipe(HOutRead, HOutWrite, @SA, 0)) or
       (not CreatePipe(HErrRead, HErrWrite, @SA, 0)) then
    begin
      WinErr := GetLastError;
      FLastError := Format('Failed to create process pipes (WinError %d).', [WinErr]);
      EnqueueChunk(FLastError + LineEnding, True);
      Exit;
    end;

    SetHandleInformation(HInWrite, HANDLE_FLAG_INHERIT, 0);
    SetHandleInformation(HOutRead, HANDLE_FLAG_INHERIT, 0);
    SetHandleInformation(HErrRead, HANDLE_FLAG_INHERIT, 0);

    { 2. Siapkan Windows Job Object sebelum meluncurkan proses anak }
    LocalJob := TWinJobObject.Create;
    if not LocalJob.CreateAndConfigure(
      MakeWinJobLimits(FOptions.MemoryLimitMB, FOptions.MaxActiveProcesses),
      True, True, '') then
    begin
      FreeAndNil(LocalJob);
    end;

    { 3. Luncurkan Python 64-bit dalam keadaan CREATE_SUSPENDED }
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
    SI.wShowWindow := SW_HIDE;
    SI.hStdInput := HInRead;
    SI.hStdOutput := HOutWrite;
    SI.hStdError := HErrWrite;

    FillChar(PI, SizeOf(PI), 0);
    CmdLine := BuildCommandLine;
    UniqueString(CmdLine);

    if Trim(FOptions.WorkingDir) <> '' then
      WorkDirW := UnicodeString(FOptions.WorkingDir)
    else
      WorkDirW := UnicodeString(ExtractFileDir(FOptions.ScriptPath));

    if WorkDirW <> '' then
      PWorkDir := PWideChar(WorkDirW)
    else
      PWorkDir := nil;

    StartTick := GetTickCount64;
    if not CreateProcessW(nil, PWideChar(CmdLine), nil, nil, True,
      CREATE_SUSPENDED or CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT,
      nil, PWorkDir, SI, PI) then
    begin
      WinErr := GetLastError;
      FLastError := Format('CreateProcessW failed (WinError %d: %s)',
        [WinErr, SysErrorMessage(WinErr)]);
      EnqueueChunk(FLastError + LineEnding, True);
      Exit;
    end;

    { Segera tutup ujung pipa milik proses anak di sisi Host agar EOF terdeteksi normal }
    CloseHandle(HInRead);  HInRead := INVALID_HANDLE_VALUE;
    CloseHandle(HOutWrite); HOutWrite := INVALID_HANDLE_VALUE;
    CloseHandle(HErrWrite); HErrWrite := INVALID_HANDLE_VALUE;

    { 4. Ikat proses ke Job Object & simpan handle kendali sebelum ResumeThread }
    EnterCriticalSection(FStateLock);
    try
      FProcessHandle := PI.hProcess;
      FStdInWrite := HInWrite;
      HInWrite := INVALID_HANDLE_VALUE;
      FJobObject := LocalJob;
      LocalJob := nil;
      FJobAssigned := (FJobObject <> nil) and FJobObject.AssignProcess(PI.hProcess);
    finally
      LeaveCriticalSection(FStateLock);
    end;

    { Jika Stop sudah diminta tepat sebelum proses sempat berjalan }
    if Terminated or (WaitForSingleObject(FCancelEvent, 0) = WAIT_OBJECT_0) then
    begin
      EnterCriticalSection(FStateLock);
      try
        FCancelled := True;
        TerminateActiveProcessLocked(EXIT_CODE_CANCELLED);
      finally
        LeaveCriticalSection(FStateLock);
      end;
      CloseHandle(PI.hThread);
      WaitForSingleObject(PI.hProcess, 500);
      FExitCode := EXIT_CODE_CANCELLED;
      Exit;
    end;

    { 5. Aktifkan 2 Bounded Pipe Drainer Threads lalu lepaskan eksekusi Python }
    StdOutDrainer := TPipeDrainerThread.Create(
      HOutRead, FOptions.MaxCaptureBytes, False, True, @HandlePipeChunk, False);
    HOutRead := INVALID_HANDLE_VALUE;

    StdErrDrainer := TPipeDrainerThread.Create(
      HErrRead, FOptions.MaxCaptureBytes, True, True, @HandlePipeChunk, False);
    HErrRead := INVALID_HANDLE_VALUE;

    ResumeThread(PI.hThread);
    CloseHandle(PI.hThread);

    { 6. Pantau proses dan sinyal pembatalan sekaligus menguras antrean UI secara berkala }
    WaitHandles[0] := PI.hProcess;
    WaitHandles[1] := FCancelEvent;

    while True do
    begin
      WaitRes := WaitForMultipleObjects(2, @WaitHandles[0], False, FOptions.UiThrottleMs);
      if WaitRes = WAIT_TIMEOUT then
      begin
        ScheduleOutputFlush(False);
        if Terminated then
        begin
          SetEvent(FCancelEvent);
          Continue;
        end;
      end
      else if WaitRes = WAIT_OBJECT_0 then
      begin
        { Proses berakhir secara alami }
        Break;
      end
      else if WaitRes = WAIT_OBJECT_0 + 1 then
      begin
        { Pengguna menekan tombol Stop }
        EnterCriticalSection(FStateLock);
        try
          FCancelled := True;
          CloseStdInLocked;
          TerminateActiveProcessLocked(EXIT_CODE_CANCELLED);
        finally
          LeaveCriticalSection(FStateLock);
        end;
        WaitForSingleObject(PI.hProcess, 1000);
        Break;
      end
      else
      begin
        FLastError := Format('WaitForMultipleObjects failed (WinError %d).', [GetLastError]);
        Break;
      end;
    end;

    { Tunggu pengurasan pipa selesai hingga batas PipeDrainWaitMs }
    if StdOutDrainer <> nil then
      StdOutDrainer.WaitForDrain(FOptions.PipeDrainWaitMs);
    if StdErrDrainer <> nil then
      StdErrDrainer.WaitForDrain(FOptions.PipeDrainWaitMs);

    FOutputTruncated :=
      ((StdOutDrainer <> nil) and StdOutDrainer.OutputTruncated) or
      ((StdErrDrainer <> nil) and StdErrDrainer.OutputTruncated);

    if FCancelled then
      FExitCode := EXIT_CODE_CANCELLED
    else
    begin
      ProcExitCode := 0;
      if GetExitCodeProcess(PI.hProcess, ProcExitCode) then
        FExitCode := ProcExitCode
      else
        FExitCode := 1;
    end;
  finally
    FDurationMs := Int64(GetTickCount64 - StartTick);

    { Bersihkan seluruh handle dan objek proses sebelum mengirim event selesai }
    FreeAndNil(StdOutDrainer);
    FreeAndNil(StdErrDrainer);

    if HInRead <> INVALID_HANDLE_VALUE then CloseHandle(HInRead);
    if HInWrite <> INVALID_HANDLE_VALUE then CloseHandle(HInWrite);
    if HOutRead <> INVALID_HANDLE_VALUE then CloseHandle(HOutRead);
    if HOutWrite <> INVALID_HANDLE_VALUE then CloseHandle(HOutWrite);
    if HErrRead <> INVALID_HANDLE_VALUE then CloseHandle(HErrRead);
    if HErrWrite <> INVALID_HANDLE_VALUE then CloseHandle(HErrWrite);

    EnterCriticalSection(FStateLock);
    try
      CloseStdInLocked;
      if (FProcessHandle <> 0) and (FProcessHandle <> INVALID_HANDLE_VALUE) then
      begin
        CloseHandle(FProcessHandle);
        FProcessHandle := 0;
      end;
      FreeAndNil(FJobObject);
      FJobAssigned := False;
      FIsRunning := False;
    finally
      LeaveCriticalSection(FStateLock);
    end;

    FreeAndNil(LocalJob);

    ScheduleOutputFlush(True);
    TThread.Queue(Self, @DispatchFinished);
  end;
end;

procedure TPythonRunnerThread.RequestStop;
begin
  EnterCriticalSection(FStateLock);
  try
    FCancelled := True;
    if (FCancelEvent <> 0) and (FCancelEvent <> INVALID_HANDLE_VALUE) then
      SetEvent(FCancelEvent);
    CloseStdInLocked;
    TerminateActiveProcessLocked(EXIT_CODE_CANCELLED);
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

function TPythonRunnerThread.SendStdin(const AText: string): Boolean;
var
  Utf8Data: UTF8String;
  TotalLen, Offset: SizeInt;
  Written: DWORD;
begin
  Result := False;
  if AText = '' then
    Exit(True);

  Utf8Data := UTF8String(AText);
  TotalLen := Length(Utf8Data);

  EnterCriticalSection(FStateLock);
  try
    if (FStdInWrite = 0) or (FStdInWrite = INVALID_HANDLE_VALUE) then
      Exit(False);

    Offset := 0;
    while Offset < TotalLen do
    begin
      Written := 0;
      if not WriteFile(FStdInWrite, Utf8Data[Offset + 1],
        DWORD(TotalLen - Offset), Written, nil) then
        Exit(False);
      if Written = 0 then
        Exit(False);
      Inc(Offset, SizeInt(Written));
    end;
    Result := True;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

function TPythonRunnerThread.SendStdinLine(const ALine: string): Boolean;
begin
  { Gunakan LF (#10) konsisten dengan flag -X utf8 Python }
  Result := SendStdin(ALine + #10);
end;

procedure TPythonRunnerThread.CloseStdin;
begin
  EnterCriticalSection(FStateLock);
  try
    CloseStdInLocked;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

function TPythonRunnerThread.GetIsRunning: Boolean;
begin
  EnterCriticalSection(FStateLock);
  try
    Result := FIsRunning;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

end.

