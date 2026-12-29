unit uConfigManager;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  uAppConsts,
  uAppTypes;

type
  PAppConfig = ^TAppConfig;

  { Pengelola konfigurasi utama aplikasi (app_config.ini) dan profil AI (ai_profiles.json)
    dengan proteksi kunci API berbasis Windows DPAPI dan penulisan atomik Win64. }
  TConfigManager = class
  private
    FBaseDir: string;
    FConfigFilePath: string;
    FAiProfilesFilePath: string;
    FLastError: string;
    FConfig: TAppConfig;
    FAiProfiles: TAiProfileArray;

    procedure PopulateDefaultAiProfiles;
    procedure NormalizeConfig;
    procedure WipeSensitiveKeys;
    function GetAiProfilesPathResolved: string;
  public
    constructor Create;
    destructor Destroy; override;

    { Tetapkan direktori dasar aplikasi (umumnya folder bin\ tempat .exe berada). }
    procedure Initialize(const ABaseDir: string);

    { Mengubah path relatif terhadap BaseDir menjadi path absolut yang ternormalisasi. }
    function ResolvePath(const ARelOrAbsPath: string): string;

    { Memuat / menyimpan sekaligus app_config.ini dan ai_profiles.json. }
    function LoadAll: Boolean;
    function SaveAll: Boolean;

    { Memuat / menyimpan konfigurasi utama INI. }
    function LoadConfig: Boolean;
    function SaveConfig: Boolean;

    { Memuat / menyimpan daftar profil AI JSON (enkripsi/dekripsi API key via DPAPI). }
    function LoadAiProfiles: Boolean;
    function SaveAiProfiles: Boolean;

    { Operasi manajemen profil AI. }
    function GetAiProfileCount: Integer; inline;
    function FindAiProfileIndex(const AProfileId: string): Integer;
    function GetAiProfile(const AProfileId: string; out AProfile: TAiProfile): Boolean;
    function GetActiveAiProfile(out AProfile: TAiProfile): Boolean;
    function SetActiveAiProfile(const AProfileId: string): Boolean;
    function UpsertAiProfile(const AProfile: TAiProfile): Boolean;
    function DeleteAiProfile(const AProfileId: string): Boolean;
    function SetProfileApiKey(const AProfileId, APlainApiKey: string): Boolean;

    { Helper path sumber daya yang sudah di-resolve ke path absolut. }
    function GetCurriculumDbPath: string;
    function GetProgressDbPath: string;
    function GetHarnessScriptPath: string;
    function GetAudioDir: string;
    function GetSfxFilePath(AKind: TSfxKind): string;

    { Pointer langsung ke record konfigurasi agar perubahan field efisien tanpa salin ulang. }
    function ConfigPtr: PAppConfig; inline;

    property BaseDir: string read FBaseDir;
    property ConfigFilePath: string read FConfigFilePath;
    property AiProfilesFilePath: string read FAiProfilesFilePath;
    property LastError: string read FLastError;
    property Config: TAppConfig read FConfig write FConfig;
    property AiProfiles: TAiProfileArray read FAiProfiles;
  end;

{ Singleton global untuk akses konfigurasi dari seluruh modul. }
function ConfigMgr: TConfigManager;

implementation

uses
  Windows,
  IniFiles,
  fpjson,
  jsonparser,
  uCryptoDPAPI;

const
  MOVEFILE_WRITE_THROUGH = $00000008;

var
  GConfigManager: TConfigManager = nil;

function ClampInt(AValue, AMin, AMax: Integer): Integer; inline;
begin
  if AValue < AMin then
    Result := AMin
  else if AValue > AMax then
    Result := AMax
  else
    Result := AValue;
end;

function IsAbsoluteWinPath(const APath: string): Boolean;
begin
  Result := False;
  if Length(APath) >= 2 then
  begin
    { Path drive (C:\...) atau UNC (\\server\share) }
    if (APath[2] = ':') or ((APath[1] = '\') and (APath[2] = '\')) then
      Exit(True);
  end;
  if (Length(APath) >= 1) and ((APath[1] = '\') or (APath[1] = '/')) then
    Result := True;
end;

function ReadUtf8FileNoBom(const AFilePath: string): RawByteString;
var
  FS: TFileStream;
  Len: Int64;
  Raw: RawByteString;
begin
  Result := '';
  FS := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyNone);
  try
    Len := FS.Size;
    if Len <= 0 then
      Exit;
    SetLength(Raw, Len);
    FS.ReadBuffer(Raw[1], Len);
  finally
    FS.Free;
  end;

  if (Length(Raw) >= 3) and (Byte(Raw[1]) = $EF) and
     (Byte(Raw[2]) = $BB) and (Byte(Raw[3]) = $BF) then
    Delete(Raw, 1, 3);

  SetCodePage(Raw, CP_UTF8, False);
  Result := Raw;
end;

procedure WriteUtf8FileAtomic(const AFilePath, AContent: string);
var
  DirPath, TmpPath: string;
  Utf8Data: UTF8String;
  FS: TFileStream;
  WTmp, WDst: UnicodeString;
begin
  DirPath := ExtractFileDir(AFilePath);
  if (DirPath <> '') and (not DirectoryExists(DirPath)) then
    ForceDirectories(DirPath);

  TmpPath := AFilePath + '.tmp';
  Utf8Data := UTF8String(AContent);

  FS := TFileStream.Create(TmpPath, fmCreate or fmShareExclusive);
  try
    if Length(Utf8Data) > 0 then
      FS.WriteBuffer(Utf8Data[1], Length(Utf8Data));
  finally
    FS.Free;
  end;

  WTmp := UnicodeString(TmpPath);
  WDst := UnicodeString(AFilePath);
  if not MoveFileExW(PWideChar(WTmp), PWideChar(WDst),
    MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
  begin
    { Fallback jika sistem berkas tidak mendukung replace atomik langsung }
    if FileExists(AFilePath) then
      SysUtils.DeleteFile(AFilePath);
    if not RenameFile(TmpPath, AFilePath) then
    begin
      SysUtils.DeleteFile(TmpPath);
      raise EInOutError.CreateFmt('Failed to replace configuration file: %s', [AFilePath]);
    end;
  end;
end;

function ReadIniBool01(AIni: TCustomIniFile; const ASec, AKey: string;
  ADefault: Boolean): Boolean;
var
  S: string;
begin
  S := Trim(LowerCase(AIni.ReadString(ASec, AKey, '')));
  if S = '' then
    Exit(ADefault);
  Result := (S = '1') or (S = 'true') or (S = 'yes');
end;

procedure WriteIniBool01(AIni: TCustomIniFile; const ASec, AKey: string;
  AValue: Boolean); inline;
begin
  if AValue then
    AIni.WriteInteger(ASec, AKey, 1)
  else
    AIni.WriteInteger(ASec, AKey, 0);
end;

procedure WipeString(var AStr: string);
begin
  if Length(AStr) > 0 then
  begin
    UniqueString(AStr);
    SecureWipeMemory(Pointer(AStr), Length(AStr));
    AStr := '';
  end;
end;

{ TConfigManager }

constructor TConfigManager.Create;
begin
  inherited Create;
  FBaseDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  FConfigFilePath := FBaseDir + REL_FILE_CONFIG_INI;
  FAiProfilesFilePath := FBaseDir + REL_FILE_AI_PROFILES;
  FLastError := '';
  InitDefaultAppConfig(FConfig);
  FAiProfiles := nil;
end;

destructor TConfigManager.Destroy;
begin
  WipeSensitiveKeys;
  FAiProfiles := nil;
  inherited Destroy;
end;

procedure TConfigManager.WipeSensitiveKeys;
var
  I: Integer;
begin
  for I := 0 to High(FAiProfiles) do
    WipeString(FAiProfiles[I].ApiKeyPlain);
end;

procedure TConfigManager.Initialize(const ABaseDir: string);
begin
  if Trim(ABaseDir) <> '' then
    FBaseDir := IncludeTrailingPathDelimiter(ExpandFileName(ABaseDir))
  else
    FBaseDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));

  FConfigFilePath := FBaseDir + REL_FILE_CONFIG_INI;
  FAiProfilesFilePath := GetAiProfilesPathResolved;
end;

function TConfigManager.ResolvePath(const ARelOrAbsPath: string): string;
var
  Cleaned: string;
begin
  Cleaned := Trim(ARelOrAbsPath);
  if Cleaned = '' then
    Exit('');
  if IsAbsoluteWinPath(Cleaned) then
    Result := ExpandFileName(Cleaned)
  else
    Result := ExpandFileName(FBaseDir + Cleaned);
end;

function TConfigManager.GetAiProfilesPathResolved: string;
begin
  if Trim(FConfig.AI.ProfilesFile) <> '' then
    Result := ResolvePath(FConfig.AI.ProfilesFile)
  else
    Result := FBaseDir + REL_FILE_AI_PROFILES;
end;

procedure TConfigManager.NormalizeConfig;
begin
  FConfig.SchemaVersion := CONFIG_SCHEMA_VERSION;
  FConfig.Language := LowerCase(Trim(FConfig.Language));
  if FConfig.Language = '' then
    FConfig.Language := DEFAULT_LANGUAGE_CODE;

  if Trim(FConfig.ActiveCurriculumId) = '' then
    FConfig.ActiveCurriculumId := DEFAULT_CURRICULUM_ID;

  FConfig.Layout.WindowWidth := ClampInt(FConfig.Layout.WindowWidth, MIN_WINDOW_WIDTH, 7680);
  FConfig.Layout.WindowHeight := ClampInt(FConfig.Layout.WindowHeight, MIN_WINDOW_HEIGHT, 4320);
  FConfig.Layout.LeftPanelWidth := ClampInt(FConfig.Layout.LeftPanelWidth, 160, 640);
  FConfig.Layout.RightPanelWidth := ClampInt(FConfig.Layout.RightPanelWidth, 180, 720);
  FConfig.Layout.OutputPanelHeight := ClampInt(FConfig.Layout.OutputPanelHeight, 100, 600);
  FConfig.Layout.NavActiveTab := ClampInt(FConfig.Layout.NavActiveTab, 0, 1);

  if Trim(FConfig.Editor.FontName) = '' then
    FConfig.Editor.FontName := DEFAULT_EDITOR_FONT;
  FConfig.Editor.FontSize := ClampInt(FConfig.Editor.FontSize, MIN_EDITOR_FONT_SIZE, MAX_EDITOR_FONT_SIZE);
  FConfig.Editor.TabWidth := ClampInt(FConfig.Editor.TabWidth, 2, 8);

  FConfig.Python.ConsoleMaxBufferKB := ClampInt(FConfig.Python.ConsoleMaxBufferKB, 64, 8192);

  if Trim(FConfig.Grading.CurriculumDbPath) = '' then
    FConfig.Grading.CurriculumDbPath := REL_FILE_CURRICULUM_DB;
  if Trim(FConfig.Grading.ProgressDbPath) = '' then
    FConfig.Grading.ProgressDbPath := REL_FILE_PROGRESS_DB;
  if Trim(FConfig.Grading.HarnessScriptPath) = '' then
    FConfig.Grading.HarnessScriptPath := REL_FILE_HARNESS_PY;
  if Trim(FConfig.Grading.TempWorkspacePrefix) = '' then
    FConfig.Grading.TempWorkspacePrefix := DEFAULT_TEMP_WS_PREFIX;

  FConfig.Grading.MinTimeoutMs := ClampInt(FConfig.Grading.MinTimeoutMs, MIN_TEST_TIMEOUT_MS, MAX_TEST_TIMEOUT_MS);
  FConfig.Grading.MaxTimeoutMs := ClampInt(FConfig.Grading.MaxTimeoutMs, FConfig.Grading.MinTimeoutMs, 120000);
  FConfig.Grading.PreFlightTimeoutMs := ClampInt(FConfig.Grading.PreFlightTimeoutMs, MIN_TEST_TIMEOUT_MS, FConfig.Grading.MaxTimeoutMs);
  FConfig.Grading.DefaultTimeoutMs := ClampInt(FConfig.Grading.DefaultTimeoutMs, FConfig.Grading.MinTimeoutMs, FConfig.Grading.MaxTimeoutMs);
  FConfig.Grading.JobMemoryLimitMB := ClampInt(FConfig.Grading.JobMemoryLimitMB, MIN_JOB_MEMORY_MB, MAX_JOB_MEMORY_MB);
  FConfig.Grading.MaxActiveProcesses := ClampInt(FConfig.Grading.MaxActiveProcesses, 1, 32);
  FConfig.Grading.MaxCaptureBytes := ClampInt(FConfig.Grading.MaxCaptureBytes, 16384, 4194304);
  FConfig.Grading.PipeDrainWaitMs := ClampInt(FConfig.Grading.PipeDrainWaitMs, 100, 5000);
  FConfig.Grading.MaxRetainedAttempts := ClampInt(FConfig.Grading.MaxRetainedAttempts, 5, 200);
  FConfig.Grading.UiQueueThrottleMs := ClampInt(FConfig.Grading.UiQueueThrottleMs, 16, 500);

  if Trim(FConfig.AI.ProfilesFile) = '' then
    FConfig.AI.ProfilesFile := REL_FILE_AI_PROFILES;
  if Trim(FConfig.AI.ActiveProfileId) = '' then
    FConfig.AI.ActiveProfileId := DEFAULT_AI_PROFILE_ID;
  FConfig.AI.ConnectTimeoutMs := ClampInt(FConfig.AI.ConnectTimeoutMs, 1000, 60000);
  FConfig.AI.ReceiveTimeoutMs := ClampInt(FConfig.AI.ReceiveTimeoutMs, 5000, 300000);
  FConfig.AI.MaxChatHistoryItems := ClampInt(FConfig.AI.MaxChatHistoryItems, 4, 200);

  FConfig.Audio.Volume := ClampInt(FConfig.Audio.Volume, MIN_AUDIO_VOLUME, MAX_AUDIO_VOLUME);
  if Trim(FConfig.Audio.AudioDir) = '' then
    FConfig.Audio.AudioDir := REL_DIR_AUDIO;
  if Trim(FConfig.Audio.SfxClick) = '' then
    FConfig.Audio.SfxClick := DEFAULT_SFX_CLICK;
  if Trim(FConfig.Audio.SfxRun) = '' then
    FConfig.Audio.SfxRun := DEFAULT_SFX_RUN;
  if Trim(FConfig.Audio.SfxPass) = '' then
    FConfig.Audio.SfxPass := DEFAULT_SFX_PASS;
  if Trim(FConfig.Audio.SfxFail) = '' then
    FConfig.Audio.SfxFail := DEFAULT_SFX_FAIL;
  if Trim(FConfig.Audio.SfxNotify) = '' then
    FConfig.Audio.SfxNotify := DEFAULT_SFX_NOTIFY;
end;

procedure TConfigManager.PopulateDefaultAiProfiles;
begin
  WipeSensitiveKeys;
  SetLength(FAiProfiles, 4);

  { 1. Ollama Lokal }
  FAiProfiles[0] := Default(TAiProfile);
  FAiProfiles[0].ProfileId := 'ollama_local';
  FAiProfiles[0].DisplayName := 'Ollama (Lokal)';
  FAiProfiles[0].ProviderType := aptOllama;
  FAiProfiles[0].IsLocal := True;
  FAiProfiles[0].Enabled := True;
  FAiProfiles[0].BaseUrl := 'http://localhost:11434';
  FAiProfiles[0].ChatEndpoint := '/api/chat';
  FAiProfiles[0].StreamEndpoint := '/api/chat';
  FAiProfiles[0].HealthEndpoint := '/api/version';
  FAiProfiles[0].Model := 'qwen3.5:9b';
  FAiProfiles[0].RequiresApiKey := False;
  FAiProfiles[0].AuthType := aatNone;
  FAiProfiles[0].AuthHeader := '';
  FAiProfiles[0].Stream := True;
  FAiProfiles[0].Temperature := 0.3;
  FAiProfiles[0].MaxTokens := 1024;
  FAiProfiles[0].ConnectTimeoutMs := 5000;
  FAiProfiles[0].ReceiveTimeoutMs := 60000;

  { 2. LM Studio Lokal }
  FAiProfiles[1] := Default(TAiProfile);
  FAiProfiles[1].ProfileId := 'lmstudio_local';
  FAiProfiles[1].DisplayName := 'LM Studio (Lokal)';
  FAiProfiles[1].ProviderType := aptLmStudio;
  FAiProfiles[1].IsLocal := True;
  FAiProfiles[1].Enabled := True;
  FAiProfiles[1].BaseUrl := 'http://localhost:1234/v1';
  FAiProfiles[1].ChatEndpoint := '/chat/completions';
  FAiProfiles[1].StreamEndpoint := '/chat/completions';
  FAiProfiles[1].HealthEndpoint := '/models';
  FAiProfiles[1].Model := 'local-model';
  FAiProfiles[1].RequiresApiKey := False;
  FAiProfiles[1].AuthType := aatBearer;
  FAiProfiles[1].AuthHeader := 'Authorization';
  FAiProfiles[1].Stream := True;
  FAiProfiles[1].Temperature := 0.3;
  FAiProfiles[1].MaxTokens := 1024;
  FAiProfiles[1].ConnectTimeoutMs := 5000;
  FAiProfiles[1].ReceiveTimeoutMs := 60000;

  { 3. Google Gemini Cloud }
  FAiProfiles[2] := Default(TAiProfile);
  FAiProfiles[2].ProfileId := 'gemini_cloud';
  FAiProfiles[2].DisplayName := 'Google Gemini (Cloud)';
  FAiProfiles[2].ProviderType := aptGemini;
  FAiProfiles[2].IsLocal := False;
  FAiProfiles[2].Enabled := True;
  FAiProfiles[2].BaseUrl := 'https://generativelanguage.googleapis.com/v1beta';
  FAiProfiles[2].ChatEndpoint := '/models/{model}:generateContent';
  FAiProfiles[2].StreamEndpoint := '/models/{model}:streamGenerateContent?alt=sse';
  FAiProfiles[2].HealthEndpoint := '/models';
  FAiProfiles[2].Model := 'gemini-3.8-flash';
  FAiProfiles[2].RequiresApiKey := True;
  FAiProfiles[2].AuthType := aatHeaderKey;
  FAiProfiles[2].AuthHeader := 'x-goog-api-key';
  FAiProfiles[2].Stream := True;
  FAiProfiles[2].Temperature := 1.0;
  FAiProfiles[2].MaxTokens := 2048;
  FAiProfiles[2].ConnectTimeoutMs := 10000;
  FAiProfiles[2].ReceiveTimeoutMs := 60000;

  { 4. OpenAI Cloud }
  FAiProfiles[3] := Default(TAiProfile);
  FAiProfiles[3].ProfileId := 'openai_cloud';
  FAiProfiles[3].DisplayName := 'OpenAI (Cloud)';
  FAiProfiles[3].ProviderType := aptOpenAI;
  FAiProfiles[3].IsLocal := False;
  FAiProfiles[3].Enabled := True;
  FAiProfiles[3].BaseUrl := 'https://api.openai.com/v1';
  FAiProfiles[3].ChatEndpoint := '/chat/completions';
  FAiProfiles[3].StreamEndpoint := '/chat/completions';
  FAiProfiles[3].HealthEndpoint := '/models';
  FAiProfiles[3].Model := 'gpt-6.2-sol';
  FAiProfiles[3].RequiresApiKey := True;
  FAiProfiles[3].AuthType := aatBearer;
  FAiProfiles[3].AuthHeader := 'Authorization';
  FAiProfiles[3].Stream := True;
  FAiProfiles[3].Temperature := 0.3;
  FAiProfiles[3].MaxTokens := 2048;
  FAiProfiles[3].ConnectTimeoutMs := 10000;
  FAiProfiles[3].ReceiveTimeoutMs := 60000;
end;

function TConfigManager.LoadAll: Boolean;
var
  CfgOk, AiOk: Boolean;
begin
  CfgOk := LoadConfig;
  AiOk := LoadAiProfiles;
  Result := CfgOk and AiOk;
end;

function TConfigManager.SaveAll: Boolean;
var
  CfgOk, AiOk: Boolean;
begin
  CfgOk := SaveConfig;
  AiOk := SaveAiProfiles;
  Result := CfgOk and AiOk;
end;

function TConfigManager.LoadConfig: Boolean;
var
  Ini: TMemIniFile;
begin
  InitDefaultAppConfig(FConfig);
  FLastError := '';

  if not FileExists(FConfigFilePath) then
  begin
    FAiProfilesFilePath := GetAiProfilesPathResolved;
    Exit(SaveConfig);
  end;

  try
    Ini := TMemIniFile.Create(FConfigFilePath);
    try
      { [General] }
      FConfig.SchemaVersion := Ini.ReadInteger(INI_SEC_GENERAL, 'SchemaVersion', FConfig.SchemaVersion);
      FConfig.Language := Ini.ReadString(INI_SEC_GENERAL, 'Language', FConfig.Language);
      FConfig.AutoSaveBeforeRun := ReadIniBool01(Ini, INI_SEC_GENERAL, 'AutoSaveBeforeRun', FConfig.AutoSaveBeforeRun);
      FConfig.RestoreSession := ReadIniBool01(Ini, INI_SEC_GENERAL, 'RestoreSession', FConfig.RestoreSession);
      FConfig.ActiveCurriculumId := Ini.ReadString(INI_SEC_GENERAL, 'ActiveCurriculumId', FConfig.ActiveCurriculumId);
      FConfig.LastProjectFolder := Ini.ReadString(INI_SEC_GENERAL, 'LastProjectFolder', FConfig.LastProjectFolder);
      FConfig.LastOpenLessonId := Ini.ReadString(INI_SEC_GENERAL, 'LastOpenLessonId', FConfig.LastOpenLessonId);
      FConfig.AccessPolicyOverride := Ini.ReadString(INI_SEC_GENERAL, 'AccessPolicyOverride', FConfig.AccessPolicyOverride);

      { [Layout] }
      FConfig.Layout.WindowWidth := Ini.ReadInteger(INI_SEC_LAYOUT, 'WindowWidth', FConfig.Layout.WindowWidth);
      FConfig.Layout.WindowHeight := Ini.ReadInteger(INI_SEC_LAYOUT, 'WindowHeight', FConfig.Layout.WindowHeight);
      FConfig.Layout.WindowMaximized := ReadIniBool01(Ini, INI_SEC_LAYOUT, 'WindowMaximized', FConfig.Layout.WindowMaximized);
      FConfig.Layout.LeftPanelWidth := Ini.ReadInteger(INI_SEC_LAYOUT, 'LeftPanelWidth', FConfig.Layout.LeftPanelWidth);
      FConfig.Layout.RightPanelWidth := Ini.ReadInteger(INI_SEC_LAYOUT, 'RightPanelWidth', FConfig.Layout.RightPanelWidth);
      FConfig.Layout.OutputPanelHeight := Ini.ReadInteger(INI_SEC_LAYOUT, 'OutputPanelHeight', FConfig.Layout.OutputPanelHeight);
      FConfig.Layout.ShowNavPanel := ReadIniBool01(Ini, INI_SEC_LAYOUT, 'ShowNavPanel', FConfig.Layout.ShowNavPanel);
      FConfig.Layout.ShowOutputPanel := ReadIniBool01(Ini, INI_SEC_LAYOUT, 'ShowOutputPanel', FConfig.Layout.ShowOutputPanel);
      FConfig.Layout.ShowAiPanel := ReadIniBool01(Ini, INI_SEC_LAYOUT, 'ShowAiPanel', FConfig.Layout.ShowAiPanel);
      FConfig.Layout.ShowInstructionPanel := ReadIniBool01(Ini, INI_SEC_LAYOUT, 'ShowInstructionPanel', FConfig.Layout.ShowInstructionPanel);
      FConfig.Layout.NavActiveTab := Ini.ReadInteger(INI_SEC_LAYOUT, 'NavActiveTab', FConfig.Layout.NavActiveTab);

      { [Editor] }
      FConfig.Editor.FontName := Ini.ReadString(INI_SEC_EDITOR, 'FontName', FConfig.Editor.FontName);
      FConfig.Editor.FontSize := Ini.ReadInteger(INI_SEC_EDITOR, 'FontSize', FConfig.Editor.FontSize);
      FConfig.Editor.TabWidth := Ini.ReadInteger(INI_SEC_EDITOR, 'TabWidth', FConfig.Editor.TabWidth);
      FConfig.Editor.IndentWithSpaces := ReadIniBool01(Ini, INI_SEC_EDITOR, 'IndentWithSpaces', FConfig.Editor.IndentWithSpaces);
      FConfig.Editor.AutoIndent := ReadIniBool01(Ini, INI_SEC_EDITOR, 'AutoIndent', FConfig.Editor.AutoIndent);
      FConfig.Editor.ShowLineNumbers := ReadIniBool01(Ini, INI_SEC_EDITOR, 'ShowLineNumbers', FConfig.Editor.ShowLineNumbers);
      FConfig.Editor.WordWrap := ReadIniBool01(Ini, INI_SEC_EDITOR, 'WordWrap', FConfig.Editor.WordWrap);
      FConfig.Editor.HighlightBrackets := ReadIniBool01(Ini, INI_SEC_EDITOR, 'HighlightBrackets', FConfig.Editor.HighlightBrackets);
      FConfig.Editor.CodeFolding := ReadIniBool01(Ini, INI_SEC_EDITOR, 'CodeFolding', FConfig.Editor.CodeFolding);

      { [Python] }
      FConfig.Python.InterpreterPath := Ini.ReadString(INI_SEC_PYTHON, 'InterpreterPath', FConfig.Python.InterpreterPath);
      FConfig.Python.AutoDetectOnStartup := ReadIniBool01(Ini, INI_SEC_PYTHON, 'AutoDetectOnStartup', FConfig.Python.AutoDetectOnStartup);
      FConfig.Python.Prefer64Bit := ReadIniBool01(Ini, INI_SEC_PYTHON, 'Prefer64Bit', FConfig.Python.Prefer64Bit);
      FConfig.Python.EnforceUtf8 := ReadIniBool01(Ini, INI_SEC_PYTHON, 'EnforceUtf8', FConfig.Python.EnforceUtf8);
      FConfig.Python.UnbufferedIO := ReadIniBool01(Ini, INI_SEC_PYTHON, 'UnbufferedIO', FConfig.Python.UnbufferedIO);
      FConfig.Python.ConsoleMaxBufferKB := Ini.ReadInteger(INI_SEC_PYTHON, 'ConsoleMaxBufferKB', FConfig.Python.ConsoleMaxBufferKB);

      { [Grading] }
      FConfig.Grading.CurriculumDbPath := Ini.ReadString(INI_SEC_GRADING, 'CurriculumDbPath', FConfig.Grading.CurriculumDbPath);
      FConfig.Grading.ProgressDbPath := Ini.ReadString(INI_SEC_GRADING, 'ProgressDbPath', FConfig.Grading.ProgressDbPath);
      FConfig.Grading.HarnessScriptPath := Ini.ReadString(INI_SEC_GRADING, 'HarnessScriptPath', FConfig.Grading.HarnessScriptPath);
      FConfig.Grading.TempWorkspacePrefix := Ini.ReadString(INI_SEC_GRADING, 'TempWorkspacePrefix', FConfig.Grading.TempWorkspacePrefix);
      FConfig.Grading.PreFlightTimeoutMs := Ini.ReadInteger(INI_SEC_GRADING, 'PreFlightTimeoutMs', FConfig.Grading.PreFlightTimeoutMs);
      FConfig.Grading.DefaultTimeoutMs := Ini.ReadInteger(INI_SEC_GRADING, 'DefaultTimeoutMs', FConfig.Grading.DefaultTimeoutMs);
      FConfig.Grading.MinTimeoutMs := Ini.ReadInteger(INI_SEC_GRADING, 'MinTimeoutMs', FConfig.Grading.MinTimeoutMs);
      FConfig.Grading.MaxTimeoutMs := Ini.ReadInteger(INI_SEC_GRADING, 'MaxTimeoutMs', FConfig.Grading.MaxTimeoutMs);
      FConfig.Grading.JobMemoryLimitMB := Ini.ReadInteger(INI_SEC_GRADING, 'JobMemoryLimitMB', FConfig.Grading.JobMemoryLimitMB);
      FConfig.Grading.MaxActiveProcesses := Ini.ReadInteger(INI_SEC_GRADING, 'MaxActiveProcesses', FConfig.Grading.MaxActiveProcesses);
      FConfig.Grading.MaxCaptureBytes := Ini.ReadInteger(INI_SEC_GRADING, 'MaxCaptureBytes', FConfig.Grading.MaxCaptureBytes);
      FConfig.Grading.PipeDrainWaitMs := Ini.ReadInteger(INI_SEC_GRADING, 'PipeDrainWaitMs', FConfig.Grading.PipeDrainWaitMs);
      FConfig.Grading.MaxRetainedAttempts := Ini.ReadInteger(INI_SEC_GRADING, 'MaxRetainedAttempts', FConfig.Grading.MaxRetainedAttempts);
      FConfig.Grading.UiQueueThrottleMs := Ini.ReadInteger(INI_SEC_GRADING, 'UiQueueThrottleMs', FConfig.Grading.UiQueueThrottleMs);

      { [AI] }
      FConfig.AI.ProfilesFile := Ini.ReadString(INI_SEC_AI, 'ProfilesFile', FConfig.AI.ProfilesFile);
      FConfig.AI.ActiveProfileId := Ini.ReadString(INI_SEC_AI, 'ActiveProfileId', FConfig.AI.ActiveProfileId);
      FConfig.AI.TutorMode := ReadIniBool01(Ini, INI_SEC_AI, 'TutorMode', FConfig.AI.TutorMode);
      FConfig.AI.SendSelectionIfPresent := ReadIniBool01(Ini, INI_SEC_AI, 'SendSelectionIfPresent', FConfig.AI.SendSelectionIfPresent);
      FConfig.AI.AutoIncludeLastError := ReadIniBool01(Ini, INI_SEC_AI, 'AutoIncludeLastError', FConfig.AI.AutoIncludeLastError);
      FConfig.AI.AutoIncludeFailedTests := ReadIniBool01(Ini, INI_SEC_AI, 'AutoIncludeFailedTests', FConfig.AI.AutoIncludeFailedTests);
      FConfig.AI.ConnectTimeoutMs := Ini.ReadInteger(INI_SEC_AI, 'ConnectTimeoutMs', FConfig.AI.ConnectTimeoutMs);
      FConfig.AI.ReceiveTimeoutMs := Ini.ReadInteger(INI_SEC_AI, 'ReceiveTimeoutMs', FConfig.AI.ReceiveTimeoutMs);
      FConfig.AI.MaxChatHistoryItems := Ini.ReadInteger(INI_SEC_AI, 'MaxChatHistoryItems', FConfig.AI.MaxChatHistoryItems);

      { [Audio] }
      FConfig.Audio.Enabled := ReadIniBool01(Ini, INI_SEC_AUDIO, 'Enabled', FConfig.Audio.Enabled);
      FConfig.Audio.Volume := Ini.ReadInteger(INI_SEC_AUDIO, 'Volume', FConfig.Audio.Volume);
      FConfig.Audio.AudioDir := Ini.ReadString(INI_SEC_AUDIO, 'AudioDir', FConfig.Audio.AudioDir);
      FConfig.Audio.SfxClick := Ini.ReadString(INI_SEC_AUDIO, 'SfxClick', FConfig.Audio.SfxClick);
      FConfig.Audio.SfxRun := Ini.ReadString(INI_SEC_AUDIO, 'SfxRun', FConfig.Audio.SfxRun);
      FConfig.Audio.SfxPass := Ini.ReadString(INI_SEC_AUDIO, 'SfxPass', FConfig.Audio.SfxPass);
      FConfig.Audio.SfxFail := Ini.ReadString(INI_SEC_AUDIO, 'SfxFail', FConfig.Audio.SfxFail);
      FConfig.Audio.SfxNotify := Ini.ReadString(INI_SEC_AUDIO, 'SfxNotify', FConfig.Audio.SfxNotify);
    finally
      Ini.Free;
    end;

    NormalizeConfig;
    FAiProfilesFilePath := GetAiProfilesPathResolved;
    Result := True;
  except
    on E: Exception do
    begin
      FLastError := E.Message;
      NormalizeConfig;
      FAiProfilesFilePath := GetAiProfilesPathResolved;
      Result := False;
    end;
  end;
end;

function TConfigManager.SaveConfig: Boolean;
var
  DirPath: string;
  Ini: TMemIniFile;
begin
  Result := False;
  FLastError := '';
  NormalizeConfig;

  try
    DirPath := ExtractFileDir(FConfigFilePath);
    if (DirPath <> '') and (not DirectoryExists(DirPath)) then
      ForceDirectories(DirPath);

    Ini := TMemIniFile.Create(FConfigFilePath);
    try
      { [General] }
      Ini.WriteInteger(INI_SEC_GENERAL, 'SchemaVersion', FConfig.SchemaVersion);
      Ini.WriteString(INI_SEC_GENERAL, 'Language', FConfig.Language);
      WriteIniBool01(Ini, INI_SEC_GENERAL, 'AutoSaveBeforeRun', FConfig.AutoSaveBeforeRun);
      WriteIniBool01(Ini, INI_SEC_GENERAL, 'RestoreSession', FConfig.RestoreSession);
      Ini.WriteString(INI_SEC_GENERAL, 'ActiveCurriculumId', FConfig.ActiveCurriculumId);
      Ini.WriteString(INI_SEC_GENERAL, 'LastProjectFolder', FConfig.LastProjectFolder);
      Ini.WriteString(INI_SEC_GENERAL, 'LastOpenLessonId', FConfig.LastOpenLessonId);
      Ini.WriteString(INI_SEC_GENERAL, 'AccessPolicyOverride', FConfig.AccessPolicyOverride);

      { [Layout] }
      Ini.WriteInteger(INI_SEC_LAYOUT, 'WindowWidth', FConfig.Layout.WindowWidth);
      Ini.WriteInteger(INI_SEC_LAYOUT, 'WindowHeight', FConfig.Layout.WindowHeight);
      WriteIniBool01(Ini, INI_SEC_LAYOUT, 'WindowMaximized', FConfig.Layout.WindowMaximized);
      Ini.WriteInteger(INI_SEC_LAYOUT, 'LeftPanelWidth', FConfig.Layout.LeftPanelWidth);
      Ini.WriteInteger(INI_SEC_LAYOUT, 'RightPanelWidth', FConfig.Layout.RightPanelWidth);
      Ini.WriteInteger(INI_SEC_LAYOUT, 'OutputPanelHeight', FConfig.Layout.OutputPanelHeight);
      WriteIniBool01(Ini, INI_SEC_LAYOUT, 'ShowNavPanel', FConfig.Layout.ShowNavPanel);
      WriteIniBool01(Ini, INI_SEC_LAYOUT, 'ShowOutputPanel', FConfig.Layout.ShowOutputPanel);
      WriteIniBool01(Ini, INI_SEC_LAYOUT, 'ShowAiPanel', FConfig.Layout.ShowAiPanel);
      WriteIniBool01(Ini, INI_SEC_LAYOUT, 'ShowInstructionPanel', FConfig.Layout.ShowInstructionPanel);
      Ini.WriteInteger(INI_SEC_LAYOUT, 'NavActiveTab', FConfig.Layout.NavActiveTab);

      { [Editor] }
      Ini.WriteString(INI_SEC_EDITOR, 'FontName', FConfig.Editor.FontName);
      Ini.WriteInteger(INI_SEC_EDITOR, 'FontSize', FConfig.Editor.FontSize);
      Ini.WriteInteger(INI_SEC_EDITOR, 'TabWidth', FConfig.Editor.TabWidth);
      WriteIniBool01(Ini, INI_SEC_EDITOR, 'IndentWithSpaces', FConfig.Editor.IndentWithSpaces);
      WriteIniBool01(Ini, INI_SEC_EDITOR, 'AutoIndent', FConfig.Editor.AutoIndent);
      WriteIniBool01(Ini, INI_SEC_EDITOR, 'ShowLineNumbers', FConfig.Editor.ShowLineNumbers);
      WriteIniBool01(Ini, INI_SEC_EDITOR, 'WordWrap', FConfig.Editor.WordWrap);
      WriteIniBool01(Ini, INI_SEC_EDITOR, 'HighlightBrackets', FConfig.Editor.HighlightBrackets);
      WriteIniBool01(Ini, INI_SEC_EDITOR, 'CodeFolding', FConfig.Editor.CodeFolding);

      { [Python] }
      Ini.WriteString(INI_SEC_PYTHON, 'InterpreterPath', FConfig.Python.InterpreterPath);
      WriteIniBool01(Ini, INI_SEC_PYTHON, 'AutoDetectOnStartup', FConfig.Python.AutoDetectOnStartup);
      WriteIniBool01(Ini, INI_SEC_PYTHON, 'Prefer64Bit', FConfig.Python.Prefer64Bit);
      WriteIniBool01(Ini, INI_SEC_PYTHON, 'EnforceUtf8', FConfig.Python.EnforceUtf8);
      WriteIniBool01(Ini, INI_SEC_PYTHON, 'UnbufferedIO', FConfig.Python.UnbufferedIO);
      Ini.WriteInteger(INI_SEC_PYTHON, 'ConsoleMaxBufferKB', FConfig.Python.ConsoleMaxBufferKB);

      { [Grading] }
      Ini.WriteString(INI_SEC_GRADING, 'CurriculumDbPath', FConfig.Grading.CurriculumDbPath);
      Ini.WriteString(INI_SEC_GRADING, 'ProgressDbPath', FConfig.Grading.ProgressDbPath);
      Ini.WriteString(INI_SEC_GRADING, 'HarnessScriptPath', FConfig.Grading.HarnessScriptPath);
      Ini.WriteString(INI_SEC_GRADING, 'TempWorkspacePrefix', FConfig.Grading.TempWorkspacePrefix);
      Ini.WriteInteger(INI_SEC_GRADING, 'PreFlightTimeoutMs', FConfig.Grading.PreFlightTimeoutMs);
      Ini.WriteInteger(INI_SEC_GRADING, 'DefaultTimeoutMs', FConfig.Grading.DefaultTimeoutMs);
      Ini.WriteInteger(INI_SEC_GRADING, 'MinTimeoutMs', FConfig.Grading.MinTimeoutMs);
      Ini.WriteInteger(INI_SEC_GRADING, 'MaxTimeoutMs', FConfig.Grading.MaxTimeoutMs);
      Ini.WriteInteger(INI_SEC_GRADING, 'JobMemoryLimitMB', FConfig.Grading.JobMemoryLimitMB);
      Ini.WriteInteger(INI_SEC_GRADING, 'MaxActiveProcesses', FConfig.Grading.MaxActiveProcesses);
      Ini.WriteInteger(INI_SEC_GRADING, 'MaxCaptureBytes', FConfig.Grading.MaxCaptureBytes);
      Ini.WriteInteger(INI_SEC_GRADING, 'PipeDrainWaitMs', FConfig.Grading.PipeDrainWaitMs);
      Ini.WriteInteger(INI_SEC_GRADING, 'MaxRetainedAttempts', FConfig.Grading.MaxRetainedAttempts);
      Ini.WriteInteger(INI_SEC_GRADING, 'UiQueueThrottleMs', FConfig.Grading.UiQueueThrottleMs);

      { [AI] }
      Ini.WriteString(INI_SEC_AI, 'ProfilesFile', FConfig.AI.ProfilesFile);
      Ini.WriteString(INI_SEC_AI, 'ActiveProfileId', FConfig.AI.ActiveProfileId);
      WriteIniBool01(Ini, INI_SEC_AI, 'TutorMode', FConfig.AI.TutorMode);
      WriteIniBool01(Ini, INI_SEC_AI, 'SendSelectionIfPresent', FConfig.AI.SendSelectionIfPresent);
      WriteIniBool01(Ini, INI_SEC_AI, 'AutoIncludeLastError', FConfig.AI.AutoIncludeLastError);
      WriteIniBool01(Ini, INI_SEC_AI, 'AutoIncludeFailedTests', FConfig.AI.AutoIncludeFailedTests);
      Ini.WriteInteger(INI_SEC_AI, 'ConnectTimeoutMs', FConfig.AI.ConnectTimeoutMs);
      Ini.WriteInteger(INI_SEC_AI, 'ReceiveTimeoutMs', FConfig.AI.ReceiveTimeoutMs);
      Ini.WriteInteger(INI_SEC_AI, 'MaxChatHistoryItems', FConfig.AI.MaxChatHistoryItems);

      { [Audio] }
      WriteIniBool01(Ini, INI_SEC_AUDIO, 'Enabled', FConfig.Audio.Enabled);
      Ini.WriteInteger(INI_SEC_AUDIO, 'Volume', FConfig.Audio.Volume);
      Ini.WriteString(INI_SEC_AUDIO, 'AudioDir', FConfig.Audio.AudioDir);
      Ini.WriteString(INI_SEC_AUDIO, 'SfxClick', FConfig.Audio.SfxClick);
      Ini.WriteString(INI_SEC_AUDIO, 'SfxRun', FConfig.Audio.SfxRun);
      Ini.WriteString(INI_SEC_AUDIO, 'SfxPass', FConfig.Audio.SfxPass);
      Ini.WriteString(INI_SEC_AUDIO, 'SfxFail', FConfig.Audio.SfxFail);
      Ini.WriteString(INI_SEC_AUDIO, 'SfxNotify', FConfig.Audio.SfxNotify);

      Ini.UpdateFile;
      Result := True;
    finally
      Ini.Free;
    end;
  except
    on E: Exception do
    begin
      FLastError := E.Message;
      Result := False;
    end;
  end;
end;

function TConfigManager.LoadAiProfiles: Boolean;
var
  Raw: RawByteString;
  RootData: TJSONData;
  RootObj, ProfObj: TJSONObject;
  Arr: TJSONArray;
  I, OutIdx: Integer;
  ActiveId, PlainKey: string;
  P: TAiProfile;
begin
  FLastError := '';
  FAiProfilesFilePath := GetAiProfilesPathResolved;

  if not FileExists(FAiProfilesFilePath) then
  begin
    PopulateDefaultAiProfiles;
    Exit(SaveAiProfiles);
  end;

  try
    Raw := ReadUtf8FileNoBom(FAiProfilesFilePath);
    RootData := GetJSON(Raw, True);
    if (RootData = nil) or (RootData.JSONType <> jtObject) then
    begin
      RootData.Free;
      PopulateDefaultAiProfiles;
      Exit(False);
    end;

    try
      RootObj := TJSONObject(RootData);
      ActiveId := Trim(RootObj.Get('active_profile_id', ''));
      if (ActiveId <> '') and (FConfig.AI.ActiveProfileId = '') then
        FConfig.AI.ActiveProfileId := ActiveId;

      Arr := RootObj.Find('profiles', jtArray) as TJSONArray;
      if (Arr = nil) or (Arr.Count = 0) then
      begin
        PopulateDefaultAiProfiles;
        Exit(True);
      end;

      WipeSensitiveKeys;
      SetLength(FAiProfiles, Arr.Count);
      OutIdx := 0;

      for I := 0 to Arr.Count - 1 do
      begin
        if Arr.Items[I].JSONType <> jtObject then
          Continue;

        ProfObj := TJSONObject(Arr.Items[I]);
        P := Default(TAiProfile);
        P.ProfileId := Trim(ProfObj.Get('profile_id', ''));
        if P.ProfileId = '' then
          Continue;

        P.DisplayName := ProfObj.Get('display_name', P.ProfileId);
        P.ProviderType := StrToAiProvider(ProfObj.Get('provider_type', AI_PROVIDER_OLLAMA));
        P.IsLocal := ProfObj.Get('is_local', P.ProviderType in [aptOllama, aptLmStudio]);
        P.Enabled := ProfObj.Get('enabled', True);
        P.BaseUrl := Trim(ProfObj.Get('base_url', ''));
        P.ChatEndpoint := ProfObj.Get('chat_endpoint', '');
        P.StreamEndpoint := ProfObj.Get('stream_endpoint', P.ChatEndpoint);
        P.HealthEndpoint := ProfObj.Get('health_endpoint', '');
        P.Model := Trim(ProfObj.Get('model', ''));
        P.RequiresApiKey := ProfObj.Get('requires_api_key', not P.IsLocal);
        P.AuthType := StrToAiAuthType(ProfObj.Get('auth_type', AI_AUTH_NONE));
        P.AuthHeader := ProfObj.Get('auth_header', '');
        P.ApiKeyDpapi := Trim(ProfObj.Get('api_key_dpapi', ''));
        P.ApiKeyPlain := '';
        if (P.ApiKeyDpapi <> '') and TryDecryptStringDPAPI(P.ApiKeyDpapi, PlainKey) then
          P.ApiKeyPlain := PlainKey;

        P.Stream := ProfObj.Get('stream', True);
        P.Temperature := ProfObj.Get('temperature', 0.3);
        P.MaxTokens := ClampInt(ProfObj.Get('max_tokens', DEFAULT_AI_MAX_TOKENS), 64, 32768);
        P.ConnectTimeoutMs := ClampInt(ProfObj.Get('connect_timeout_ms', FConfig.AI.ConnectTimeoutMs), 1000, 60000);
        P.ReceiveTimeoutMs := ClampInt(ProfObj.Get('receive_timeout_ms', FConfig.AI.ReceiveTimeoutMs), 5000, 300000);

        FAiProfiles[OutIdx] := P;
        Inc(OutIdx);
      end;

      SetLength(FAiProfiles, OutIdx);
      if OutIdx = 0 then
        PopulateDefaultAiProfiles;

      { Pastikan ActiveProfileId selalu menunjuk profil valid }
      if (FindAiProfileIndex(FConfig.AI.ActiveProfileId) < 0) and (Length(FAiProfiles) > 0) then
      begin
        if (ActiveId <> '') and (FindAiProfileIndex(ActiveId) >= 0) then
          FConfig.AI.ActiveProfileId := ActiveId
        else
          FConfig.AI.ActiveProfileId := FAiProfiles[0].ProfileId;
      end;

      Result := True;
    finally
      RootData.Free;
    end;
  except
    on E: Exception do
    begin
      FLastError := E.Message;
      PopulateDefaultAiProfiles;
      Result := False;
    end;
  end;
end;

function TConfigManager.SaveAiProfiles: Boolean;
var
  RootObj, DefObj, ProfObj: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
  CipherText: string;
begin
  Result := False;
  FLastError := '';
  FAiProfilesFilePath := GetAiProfilesPathResolved;

  RootObj := TJSONObject.Create;
  try
    try
      RootObj.Add('schema_version', AI_PROFILES_SCHEMA_VER);
      RootObj.Add('active_profile_id', FConfig.AI.ActiveProfileId);

      DefObj := TJSONObject.Create;
      DefObj.Add('connect_timeout_ms', FConfig.AI.ConnectTimeoutMs);
      DefObj.Add('receive_timeout_ms', FConfig.AI.ReceiveTimeoutMs);
      DefObj.Add('max_output_tokens', DEFAULT_AI_MAX_TOKENS);
      DefObj.Add('max_chat_history_items', FConfig.AI.MaxChatHistoryItems);
      DefObj.Add('stream', True);
      DefObj.Add('strip_hidden_tests', True);
      DefObj.Add('strip_solution_code', True);
      RootObj.Add('defaults', DefObj);

      Arr := TJSONArray.Create;
      for I := 0 to High(FAiProfiles) do
      begin
        { Enkripsi ulang jika kunci plaintext tersedia agar file JSON tidak pernah menyimpan teks mentah }
        if FAiProfiles[I].ApiKeyPlain <> '' then
        begin
          if TryEncryptStringDPAPI(FAiProfiles[I].ApiKeyPlain, CipherText) then
            FAiProfiles[I].ApiKeyDpapi := CipherText;
        end
        else if FAiProfiles[I].ApiKeyDpapi = '' then
          FAiProfiles[I].ApiKeyDpapi := '';

        ProfObj := TJSONObject.Create;
        ProfObj.Add('profile_id', FAiProfiles[I].ProfileId);
        ProfObj.Add('display_name', FAiProfiles[I].DisplayName);
        ProfObj.Add('provider_type', AiProviderToStr(FAiProfiles[I].ProviderType));
        ProfObj.Add('is_local', FAiProfiles[I].IsLocal);
        ProfObj.Add('enabled', FAiProfiles[I].Enabled);
        ProfObj.Add('base_url', FAiProfiles[I].BaseUrl);
        ProfObj.Add('chat_endpoint', FAiProfiles[I].ChatEndpoint);
        ProfObj.Add('stream_endpoint', FAiProfiles[I].StreamEndpoint);
        ProfObj.Add('health_endpoint', FAiProfiles[I].HealthEndpoint);
        ProfObj.Add('model', FAiProfiles[I].Model);
        ProfObj.Add('requires_api_key', FAiProfiles[I].RequiresApiKey);
        ProfObj.Add('auth_type', AiAuthTypeToStr(FAiProfiles[I].AuthType));
        ProfObj.Add('auth_header', FAiProfiles[I].AuthHeader);
        ProfObj.Add('api_key_dpapi', FAiProfiles[I].ApiKeyDpapi);
        ProfObj.Add('stream', FAiProfiles[I].Stream);
        ProfObj.Add('temperature', FAiProfiles[I].Temperature);
        ProfObj.Add('max_tokens', FAiProfiles[I].MaxTokens);
        ProfObj.Add('connect_timeout_ms', FAiProfiles[I].ConnectTimeoutMs);
        ProfObj.Add('receive_timeout_ms', FAiProfiles[I].ReceiveTimeoutMs);
        Arr.Add(ProfObj);
      end;
      RootObj.Add('profiles', Arr);

      WriteUtf8FileAtomic(FAiProfilesFilePath, RootObj.FormatJSON([], 2) + LineEnding);
      Result := True;
    except
      on E: Exception do
      begin
        FLastError := E.Message;
        Result := False;
      end;
    end;
  finally
    RootObj.Free;
  end;
end;

function TConfigManager.GetAiProfileCount: Integer;
begin
  Result := Length(FAiProfiles);
end;

function TConfigManager.FindAiProfileIndex(const AProfileId: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FAiProfiles) do
    if SameText(FAiProfiles[I].ProfileId, AProfileId) then
      Exit(I);
  Result := -1;
end;

function TConfigManager.GetAiProfile(const AProfileId: string;
  out AProfile: TAiProfile): Boolean;
var
  Idx: Integer;
begin
  Idx := FindAiProfileIndex(AProfileId);
  if Idx >= 0 then
  begin
    AProfile := FAiProfiles[Idx];
    Result := True;
  end
  else
  begin
    AProfile := Default(TAiProfile);
    Result := False;
  end;
end;

function TConfigManager.GetActiveAiProfile(out AProfile: TAiProfile): Boolean;
begin
  Result := GetAiProfile(FConfig.AI.ActiveProfileId, AProfile);
  if (not Result) and (Length(FAiProfiles) > 0) then
  begin
    AProfile := FAiProfiles[0];
    FConfig.AI.ActiveProfileId := AProfile.ProfileId;
    Result := True;
  end;
end;

function TConfigManager.SetActiveAiProfile(const AProfileId: string): Boolean;
begin
  Result := FindAiProfileIndex(AProfileId) >= 0;
  if Result then
    FConfig.AI.ActiveProfileId := AProfileId;
end;

function TConfigManager.UpsertAiProfile(const AProfile: TAiProfile): Boolean;
var
  Idx, Len: Integer;
  Item: TAiProfile;
  CipherText: string;
begin
  if Trim(AProfile.ProfileId) = '' then
    Exit(False);

  Item := AProfile;
  Item.ProfileId := Trim(Item.ProfileId);
  if Item.ApiKeyPlain <> '' then
  begin
    if TryEncryptStringDPAPI(Item.ApiKeyPlain, CipherText) then
      Item.ApiKeyDpapi := CipherText;
  end;

  Idx := FindAiProfileIndex(Item.ProfileId);
  if Idx >= 0 then
  begin
    WipeString(FAiProfiles[Idx].ApiKeyPlain);
    FAiProfiles[Idx] := Item;
  end
  else
  begin
    Len := Length(FAiProfiles);
    SetLength(FAiProfiles, Len + 1);
    FAiProfiles[Len] := Item;
  end;
  Result := True;
end;

function TConfigManager.DeleteAiProfile(const AProfileId: string): Boolean;
var
  Idx, LastIdx, I: Integer;
begin
  Idx := FindAiProfileIndex(AProfileId);
  if Idx < 0 then
    Exit(False);

  WipeString(FAiProfiles[Idx].ApiKeyPlain);
  LastIdx := High(FAiProfiles);
  for I := Idx to LastIdx - 1 do
    FAiProfiles[I] := FAiProfiles[I + 1];
  SetLength(FAiProfiles, LastIdx);

  if SameText(FConfig.AI.ActiveProfileId, AProfileId) then
  begin
    if Length(FAiProfiles) > 0 then
      FConfig.AI.ActiveProfileId := FAiProfiles[0].ProfileId
    else
      FConfig.AI.ActiveProfileId := '';
  end;
  Result := True;
end;

function TConfigManager.SetProfileApiKey(const AProfileId, APlainApiKey: string): Boolean;
var
  Idx: Integer;
  CipherText: string;
begin
  Idx := FindAiProfileIndex(AProfileId);
  if Idx < 0 then
    Exit(False);

  WipeString(FAiProfiles[Idx].ApiKeyPlain);
  if APlainApiKey = '' then
  begin
    FAiProfiles[Idx].ApiKeyDpapi := '';
    Exit(True);
  end;

  if not TryEncryptStringDPAPI(APlainApiKey, CipherText) then
    Exit(False);

  FAiProfiles[Idx].ApiKeyPlain := APlainApiKey;
  FAiProfiles[Idx].ApiKeyDpapi := CipherText;
  Result := True;
end;

function TConfigManager.GetCurriculumDbPath: string;
begin
  Result := ResolvePath(FConfig.Grading.CurriculumDbPath);
end;

function TConfigManager.GetProgressDbPath: string;
begin
  Result := ResolvePath(FConfig.Grading.ProgressDbPath);
end;

function TConfigManager.GetHarnessScriptPath: string;
begin
  Result := ResolvePath(FConfig.Grading.HarnessScriptPath);
end;

function TConfigManager.GetAudioDir: string;
begin
  Result := IncludeTrailingPathDelimiter(ResolvePath(FConfig.Audio.AudioDir));
end;

function TConfigManager.GetSfxFilePath(AKind: TSfxKind): string;
var
  FileName: string;
begin
  case AKind of
    sfxClick:  FileName := FConfig.Audio.SfxClick;
    sfxRun:    FileName := FConfig.Audio.SfxRun;
    sfxPass:   FileName := FConfig.Audio.SfxPass;
    sfxFail:   FileName := FConfig.Audio.SfxFail;
    sfxNotify: FileName := FConfig.Audio.SfxNotify;
  else
    FileName := '';
  end;

  if FileName = '' then
    Result := ''
  else if IsAbsoluteWinPath(FileName) then
    Result := FileName
  else
    Result := GetAudioDir + FileName;
end;

function TConfigManager.ConfigPtr: PAppConfig;
begin
  Result := @FConfig;
end;

function ConfigMgr: TConfigManager;
begin
  if GConfigManager = nil then
    GConfigManager := TConfigManager.Create;
  Result := GConfigManager;
end;

finalization
  FreeAndNil(GConfigManager);

end.
