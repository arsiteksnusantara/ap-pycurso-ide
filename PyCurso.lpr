program PyCurso;

{$mode objfpc}{$H+}
{$IFDEF MSWINDOWS}
  {$APPTYPE GUI}
{$ENDIF}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  {$IFDEF MSWINDOWS}
  Windows,
  {$ENDIF}
  SysUtils,
  Interfaces,
  Forms,
  Dialogs,
  uAppConsts,
  uAppTypes,
  uCryptoDPAPI,
  uConfigManager,
  uLocalization,
  uDatabaseManager,
  uCurriculumRepo,
  uProgressRepo,
  uPythonDetector,
  uWinJobObject,
  uPipeDrainerThread,
  uGradingContract,
  uPythonRunnerThread,
  uGradingRunnerThread,
  uWinHttpClient,
  uAiContextBuilder,
  uAiWorkerThread,
  uFormSettings,
  uFrameNavPanel,
  uFrameEditorWorkspace,
  uFrameOutputPanel,
  uFrameAiPanel,
  uMainForm, bass, uAudioManager;

{$R *.res}

const
  SINGLE_INSTANCE_MUTEX: UnicodeString = 'Local\PyTrainerIDE_Win64_SingleInstance';

function ResolveAssetPath(const ARelSubPath: string): string;
var
  ExeDir, Candidate: string;
begin
  ExeDir := ExtractFilePath(ParamStr(0));
  Candidate := ExeDir + ARelSubPath;
  if FileExists(Candidate) or DirectoryExists(Candidate) then
    Exit(Candidate);

  Candidate := ExpandFileName(ExeDir + '..' + PathDelim + ARelSubPath);
  if FileExists(Candidate) or DirectoryExists(Candidate) then
    Exit(Candidate);

  Result := ExeDir + ARelSubPath;
end;

function ResolveUserDataDir: string;
var
  ExeDir, AppData: string;
begin
  ExeDir := ExtractFilePath(ParamStr(0));
  if FileExists(ExeDir + 'portable.mode') then
    Result := ExeDir + 'data'
  else
  begin
    AppData := Trim(GetEnvironmentVariable('APPDATA'));
    if AppData <> '' then
      Result := IncludeTrailingPathDelimiter(AppData) + APP_NAME
    else
      Result := ExeDir + 'data';
  end;

  if not DirectoryExists(Result) then
    ForceDirectories(Result);
end;

{$IFDEF MSWINDOWS}
type
  PFindInstanceCtx = ^TFindInstanceCtx;
  TFindInstanceCtx = record
    SelfPid: DWORD;
    Prefix: UnicodeString;
    FoundWnd: HWND;
  end;

function EnumExistingInstanceProc(AWnd: HWND; ALParam: LPARAM): BOOL; stdcall;
var
  Ctx: PFindInstanceCtx;
  WndPid: DWORD;
  TitleBuf: array[0..255] of WideChar;
  Len: Integer;
  TitleW: UnicodeString;
begin
  Result := True;
  Ctx := PFindInstanceCtx(ALParam);
  if not IsWindowVisible(AWnd) then
    Exit;

  WndPid := 0;
  GetWindowThreadProcessId(AWnd, @WndPid);
  if WndPid = Ctx^.SelfPid then
    Exit;

  TitleBuf[0] := #0;
  Len := GetWindowTextW(AWnd, @TitleBuf[0], Length(TitleBuf));
  if Len >= Length(Ctx^.Prefix) then
  begin
    SetString(TitleW, PWideChar(@TitleBuf[0]), Len);
    if Pos(Ctx^.Prefix, TitleW) = 1 then
    begin
      Ctx^.FoundWnd := AWnd;
      Result := False;
    end;
  end;
end;

procedure ActivateExistingInstance;
var
  Ctx: TFindInstanceCtx;
begin
  Ctx.SelfPid := GetCurrentProcessId;
  Ctx.Prefix := UnicodeString(APP_NAME);
  Ctx.FoundWnd := 0;
  EnumWindows(@EnumExistingInstanceProc, LPARAM(@Ctx));
  if Ctx.FoundWnd <> 0 then
  begin
    if IsIconic(Ctx.FoundWnd) then
      ShowWindow(Ctx.FoundWnd, SW_RESTORE)
    else
      ShowWindow(Ctx.FoundWnd, SW_SHOW);
    SetForegroundWindow(Ctx.FoundWnd);
  end;
end;
{$ENDIF}

var
  {$IFDEF MSWINDOWS}
  InstanceMutex: THandle = 0;
  {$ENDIF}
  UserDataDir, CurrDbPath, ProgDbPath: string;

begin
  {$IFDEF MSWINDOWS}
  { Hindari dialog error sistem ketika memprobe DLL opsional (mis. bass.dll) }
  SetErrorMode(SEM_FAILCRITICALERRORS or SEM_NOOPENFILEERRORBOX);

  { Jaga satu instance aktif agar database SQLite3 dan config tidak saling mengunci }
  InstanceMutex := CreateMutexW(nil, True, PWideChar(SINGLE_INSTANCE_MUTEX));
  if (InstanceMutex <> 0) and (GetLastError = ERROR_ALREADY_EXISTS) then
  begin
    ActivateExistingInstance;
    CloseHandle(InstanceMutex);
    Halt(0);
  end;
  {$ENDIF}

  try
    RequireDerivedFormResource := True;
  Application.Scaled:=True;
    Application.Initialize;

    { Inisialisasi konfigurasi, lokalisasi, database SQLite3 WAL, dan audio BASS }
    ConfigMgr.LoadAll;
    Loc.LoadLanguage(ConfigMgr.Config.Language, True);

    UserDataDir := ResolveUserDataDir;
    CurrDbPath := ResolveAssetPath('data' + PathDelim + 'curriculum.db');
    ProgDbPath := IncludeTrailingPathDelimiter(UserDataDir) + 'progress.db';

    if not DbMgr.Initialize(CurrDbPath, ProgDbPath) then
      MessageDlg(
        Format('Gagal menginisialisasi basis data SQLite3:%s%s',
          [LineEnding, DbMgr.LastError]),
        mtError, [mbOK], 0
      );

    AudioMgr.Initialize(0);
    AudioMgr.ApplyConfig(ConfigMgr.Config.Audio);

    { Hanya buat MainForm secara otomatis; FormSettings dibuat modal sesuai kebutuhan }
    Application.CreateForm(TMainForm, MainForm);
    Application.Run;
  finally
    AudioMgr.Shutdown;
    DbMgr.Shutdown;
    {$IFDEF MSWINDOWS}
    if InstanceMutex <> 0 then
    begin
      ReleaseMutex(InstanceMutex);
      CloseHandle(InstanceMutex);
      InstanceMutex := 0;
    end;
    {$ENDIF}
  end;
end.
