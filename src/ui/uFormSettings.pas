unit uFormSettings;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Forms,
  Controls,
  Graphics,
  Dialogs,
  ComCtrls,
  StdCtrls,
  ExtCtrls,
  Spin,
  LCLType,
  uAppConsts,
  uAppTypes;

type
  TFormSettings = class(TForm)
    btnAddProfile: TButton;
    btnApply: TButton;
    btnBrowsePython: TButton;
    btnCancel: TButton;
    btnDeleteProfile: TButton;
    btnDetectPython: TButton;
    btnOk: TButton;
    btnResetDefaults: TButton;
    btnSetActiveProfile: TButton;
    btnTestAiConnection: TButton;
    btnTestSfx: TButton;
    cbAccessPolicy: TComboBox;
    cbDetectedPythons: TComboBox;
    cbEditorFont: TComboBox;
    cbLanguage: TComboBox;
    cbProviderType: TComboBox;
    cbTestSfx: TComboBox;
    chkAiIncludeError: TCheckBox;
    chkAiIncludeFailedTests: TCheckBox;
    chkAiSendSelection: TCheckBox;
    chkAiStream: TCheckBox;
    chkAiTutorMode: TCheckBox;
    chkAudioEnabled: TCheckBox;
    chkAutoDetectPython: TCheckBox;
    chkAutoIndent: TCheckBox;
    chkAutoSaveBeforeRun: TCheckBox;
    chkCodeFolding: TCheckBox;
    chkEnforceUtf8: TCheckBox;
    chkHighlightBrackets: TCheckBox;
    chkIndentWithSpaces: TCheckBox;
    chkPrefer64Bit: TCheckBox;
    chkRestoreSession: TCheckBox;
    chkShowApiKey: TCheckBox;
    chkShowLineNumbers: TCheckBox;
    chkUnbufferedIO: TCheckBox;
    chkWordWrap: TCheckBox;
    dlgOpenPython: TOpenDialog;
    edtApiKey: TEdit;
    edtBaseUrl: TEdit;
    edtModel: TEdit;
    edtProfileName: TEdit;
    edtPythonPath: TEdit;
    fseTemperature: TFloatSpinEdit;
    gbAiBehavior: TGroupBox;
    gbAiProfiles: TGroupBox;
    gbAudioSfx: TGroupBox;
    gbEditorBehavior: TGroupBox;
    gbEditorFont: TGroupBox;
    gbGeneralApp: TGroupBox;
    gbGeneralNote: TGroupBox;
    gbGradingLimits: TGroupBox;
    gbPythonRuntime: TGroupBox;
    lbAiProfiles: TListBox;
    lblAccessPolicy: TLabel;
    lblAiConnectTimeout: TLabel;
    lblAiReceiveTimeout: TLabel;
    lblAiTestStatus: TLabel;
    lblApiKey: TLabel;
    lblAudioVolume: TLabel;
    lblBaseUrl: TLabel;
    lblConsoleBufferKB: TLabel;
    lblDefaultTimeout: TLabel;
    lblDetectedPythons: TLabel;
    lblEditorFont: TLabel;
    lblEditorFontSize: TLabel;
    lblEnvInfo: TLabel;
    lblJobMemoryMB: TLabel;
    lblLanguage: TLabel;
    lblMaxProcs: TLabel;
    lblMaxTokens: TLabel;
    lblModel: TLabel;
    lblProfileName: TLabel;
    lblProviderType: TLabel;
    lblPythonPath: TLabel;
    lblPythonStatus: TLabel;
    lblRetainedAttempts: TLabel;
    lblTabWidth: TLabel;
    lblTemperature: TLabel;
    lblTestSfx: TLabel;
    lblVolumeValue: TLabel;
    pcSettings: TPageControl;
    pnlFooter: TPanel;
    seAiConnectTimeout: TSpinEdit;
    seAiReceiveTimeout: TSpinEdit;
    seConsoleBufferKB: TSpinEdit;
    seDefaultTimeout: TSpinEdit;
    seEditorFontSize: TSpinEdit;
    seJobMemoryMB: TSpinEdit;
    seMaxProcs: TSpinEdit;
    seMaxTokens: TSpinEdit;
    seRetainedAttempts: TSpinEdit;
    seTabWidth: TSpinEdit;
    tbAudioVolume: TTrackBar;
    tsAi: TTabSheet;
    tsAudio: TTabSheet;
    tsEditor: TTabSheet;
    tsGeneral: TTabSheet;
    tsPython: TTabSheet;

    procedure AiProfileFieldChanged(Sender: TObject);
    procedure btnAddProfileClick(Sender: TObject);
    procedure btnApplyClick(Sender: TObject);
    procedure btnBrowsePythonClick(Sender: TObject);
    procedure btnDeleteProfileClick(Sender: TObject);
    procedure btnDetectPythonClick(Sender: TObject);
    procedure btnOkClick(Sender: TObject);
    procedure btnResetDefaultsClick(Sender: TObject);
    procedure btnSetActiveProfileClick(Sender: TObject);
    procedure btnTestAiConnectionClick(Sender: TObject);
    procedure btnTestSfxClick(Sender: TObject);
    procedure cbDetectedPythonsChange(Sender: TObject);
    procedure cbProviderTypeChange(Sender: TObject);
    procedure chkShowApiKeyChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lbAiProfilesSelectionChange(Sender: TObject; User: boolean);
    procedure tbAudioVolumeChange(Sender: TObject);
  private
    FWorkingCfg: TAppConfig;
    FWorkingProfiles: TAiProfileArray;
    FDetectedPythons: TPythonInstallationArray;
    FLoadingUI: Boolean;
    FLoadingProfileUI: Boolean;
    FSelectedProfileIdx: Integer;
    FHasApplied: Boolean;
    FAudioPreviewTouched: Boolean;
    FConnTestThread: TThread;
    FOnSettingsApplied: TNotifyEvent;

    procedure ApplyLocalization;
    procedure PopulateStaticCombos;
    procedure LoadFromConfigManager;
    procedure PopulateUiFromWorking;
    procedure CollectWorkingFromUi;
    procedure WipeWorkingProfileKeys;

    procedure RefreshPythonStatus(const AExePath: string);
    procedure RefreshAiProfileList(ASelectIndex: Integer);
    procedure DisplayProfileDetails(AIndex: Integer);
    procedure SaveCurrentProfileFromUi;
    procedure ApplyProviderDefaults(var AProf: TAiProfile; AProvider: TAiProviderType);
    procedure UpdateProfileActionButtons;

    function CommitToConfigManager: Boolean;
    procedure HandleConnTestFinished(ASuccess: Boolean; AHttpStatus: Integer;
      const AMessage: string; ALatencyMs: Int64);
    procedure WaitAndFreeConnTestThread;
  public
    { Membuka dialog pengaturan ke tab tertentu; mengembalikan True bila ada perubahan diterapkan. }
    function ExecuteDialog(AInitialTabIndex: Integer = 0;
      AOnApplied: TNotifyEvent = nil): Boolean;

    property HasApplied: Boolean read FHasApplied;
    property OnSettingsApplied: TNotifyEvent read FOnSettingsApplied write FOnSettingsApplied;
  end;

var
  FormSettings: TFormSettings;

implementation

{$R *.lfm}

uses
  uLocalization,
  uConfigManager,
  uAudioManager,
  uPythonDetector,
  uAiWorkerThread,
  uCryptoDPAPI;

type
  TAiConnTestResultEvent = procedure(ASuccess: Boolean; AHttpStatus: Integer;
    const AMessage: string; ALatencyMs: Int64) of object;

  { Thread uji koneksi profil AI non-blocking agar dialog Pengaturan tidak membeku. }
  TAiConnTestThread = class(TThread)
  private
    FProfile: TAiProfile;
    FOnDone: TAiConnTestResultEvent;
    FSuccess: Boolean;
    FHttpStatus: Integer;
    FMessage: string;
    FLatencyMs: Int64;
    procedure NotifyMainThread;
  protected
    procedure Execute; override;
  public
    constructor Create(const AProfile: TAiProfile; AOnDone: TAiConnTestResultEvent);
    destructor Destroy; override;
  end;

const
  MONOSPACE_FONTS: array[0..7] of string = (
    'Consolas',
    'Cascadia Mono',
    'Courier New',
    'JetBrains Mono',
    'Fira Code',
    'Lucida Console',
    'DejaVu Sans Mono',
    'Fixedsys'
  );

procedure WipeSecretStr(var AStr: string);
begin
  if Length(AStr) > 0 then
  begin
    UniqueString(AStr);
    SecureWipeMemory(Pointer(AStr), Length(AStr));
    AStr := '';
  end;
end;

{ TAiConnTestThread }

constructor TAiConnTestThread.Create(const AProfile: TAiProfile;
  AOnDone: TAiConnTestResultEvent);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FProfile := AProfile;
  FOnDone := AOnDone;
  FSuccess := False;
  FHttpStatus := 0;
  FMessage := '';
  FLatencyMs := 0;
  Start;
end;

destructor TAiConnTestThread.Destroy;
begin
  WipeSecretStr(FProfile.ApiKeyPlain);
  inherited Destroy;
end;

procedure TAiConnTestThread.NotifyMainThread;
begin
  if (not Terminated) and Assigned(FOnDone) then
    FOnDone(FSuccess, FHttpStatus, FMessage, FLatencyMs);
end;

procedure TAiConnTestThread.Execute;
begin
  try
    FSuccess := TAiWorkerThread.TestProfileConnection(
      FProfile, FHttpStatus, FMessage, FLatencyMs
    );
  except
    on E: Exception do
    begin
      FSuccess := False;
      FHttpStatus := 0;
      FMessage := E.Message;
    end;
  end;

  if not Terminated then
    TThread.Synchronize(Self, @NotifyMainThread);
end;

{ TFormSettings }

procedure TFormSettings.FormCreate(Sender: TObject);
begin
  FLoadingUI := False;
  FLoadingProfileUI := False;
  FSelectedProfileIdx := -1;
  FHasApplied := False;
  FAudioPreviewTouched := False;
  FConnTestThread := nil;
  FWorkingProfiles := nil;
  FDetectedPythons := nil;

  PopulateStaticCombos;
  ApplyLocalization;
  LoadFromConfigManager;
  PopulateUiFromWorking;
end;

procedure TFormSettings.FormDestroy(Sender: TObject);
begin
  WaitAndFreeConnTestThread;
  if FAudioPreviewTouched and (not FHasApplied) then
    AudioMgr.ApplyConfig(ConfigMgr.Config.Audio);
  WipeWorkingProfileKeys;
  FWorkingProfiles := nil;
  FDetectedPythons := nil;
end;

procedure TFormSettings.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TFormSettings.WaitAndFreeConnTestThread;
begin
  if FConnTestThread <> nil then
  begin
    FConnTestThread.Terminate;
    FConnTestThread.WaitFor;
    FreeAndNil(FConnTestThread);
  end;
end;

procedure TFormSettings.WipeWorkingProfileKeys;
var
  I: Integer;
begin
  for I := 0 to High(FWorkingProfiles) do
    WipeSecretStr(FWorkingProfiles[I].ApiKeyPlain);
end;

procedure TFormSettings.PopulateStaticCombos;
var
  I: Integer;
begin
  cbLanguage.Items.BeginUpdate;
  try
    cbLanguage.Items.Clear;
    cbLanguage.Items.Add('Bahasa Indonesia (id)');
    cbLanguage.Items.Add('English (en)');
  finally
    cbLanguage.Items.EndUpdate;
  end;

  cbEditorFont.Items.BeginUpdate;
  try
    cbEditorFont.Items.Clear;
    for I := Low(MONOSPACE_FONTS) to High(MONOSPACE_FONTS) do
      cbEditorFont.Items.Add(MONOSPACE_FONTS[I]);
  finally
    cbEditorFont.Items.EndUpdate;
  end;

  cbProviderType.Items.BeginUpdate;
  try
    cbProviderType.Items.Clear;
    cbProviderType.Items.Add('Ollama');
    cbProviderType.Items.Add('LM Studio');
    cbProviderType.Items.Add('Google Gemini');
    cbProviderType.Items.Add('OpenAI');
  finally
    cbProviderType.Items.EndUpdate;
  end;
end;

procedure TFormSettings.ApplyLocalization;
var
  SavedAccessIdx, SavedSfxIdx: Integer;
begin
  Caption := Tr('settings.title', 'Pengaturan');

  tsGeneral.Caption := Tr('settings.tab_general', 'Umum');
  tsEditor.Caption := Tr('settings.tab_editor', 'Editor');
  tsPython.Caption := Tr('settings.tab_python', 'Python & Evaluasi');
  tsAi.Caption := Tr('settings.tab_ai', 'Asisten AI');
  tsAudio.Caption := Tr('settings.tab_audio', 'Audio');

  { Tab Umum }
  gbGeneralApp.Caption := Tr('settings.general_app_group', 'Preferensi Aplikasi');
  lblLanguage.Caption := Tr('settings.language', 'Bahasa Antarmuka:');
  lblAccessPolicy.Caption := Tr('settings.access_policy', 'Kebijakan Akses Materi:');
  chkAutoSaveBeforeRun.Caption := Tr('settings.autosave_before_run', 'Simpan otomatis berkas/draf sebelum menjalankan kode');
  chkRestoreSession.Caption := Tr('settings.restore_session', 'Pulihkan sesi latihan dan folder terakhir saat aplikasi dibuka');
  gbGeneralNote.Caption := Tr('settings.env_info_group', 'Informasi Lingkungan');
  lblEnvInfo.Caption := Format('%s v%s (%s) | SQLite3 + WinHTTP + Win64 Job Object + BASS',
    [APP_NAME, APP_VERSION, APP_PLATFORM_TAG]);

  SavedAccessIdx := cbAccessPolicy.ItemIndex;
  cbAccessPolicy.Items.BeginUpdate;
  try
    cbAccessPolicy.Items.Clear;
    cbAccessPolicy.Items.Add(Tr('settings.policy_curriculum_default', 'Ikuti Bawaan Kurikulum'));
    cbAccessPolicy.Items.Add(Tr('settings.policy_free', 'Bebas (Semua Bab Terbuka)'));
    cbAccessPolicy.Items.Add(Tr('settings.policy_prerequisite', 'Berjenjang (Prasyarat Bab)'));
  finally
    cbAccessPolicy.Items.EndUpdate;
  end;
  if (SavedAccessIdx >= 0) and (SavedAccessIdx < cbAccessPolicy.Items.Count) then
    cbAccessPolicy.ItemIndex := SavedAccessIdx;

  { Tab Editor }
  gbEditorFont.Caption := Tr('settings.editor_font_group', 'Tipografi & Indentasi');
  lblEditorFont.Caption := Tr('settings.editor_font', 'Font Editor:');
  lblEditorFontSize.Caption := Tr('settings.editor_font_size', 'Ukuran Font:');
  lblTabWidth.Caption := Tr('settings.editor_tab_width', 'Lebar Tab (Spasi):');
  gbEditorBehavior.Caption := Tr('settings.editor_behavior_group', 'Perilaku & Tampilan Editor');
  chkIndentWithSpaces.Caption := Tr('settings.editor_indent_spaces', 'Gunakan spasi sebagai pengganti karakter Tab');
  chkAutoIndent.Caption := Tr('settings.editor_auto_indent', 'Indentasi otomatis (Auto-Indent)');
  chkShowLineNumbers.Caption := Tr('settings.editor_line_numbers', 'Tampilkan nomor baris di gutter kiri');
  chkWordWrap.Caption := Tr('settings.editor_word_wrap', 'Bungkus baris panjang (Word Wrap)');
  chkHighlightBrackets.Caption := Tr('settings.editor_brackets', 'Sorot pasangan kurung yang cocok');
  chkCodeFolding.Caption := Tr('settings.editor_folding', 'Aktifkan pelipatan blok kode (Code Folding)');

  { Tab Python & Evaluasi }
  gbPythonRuntime.Caption := Tr('settings.python_runtime_group', 'Interpreter Python (64-bit)');
  lblPythonPath.Caption := Tr('settings.python_path', 'Path python.exe:');
  btnBrowsePython.Caption := Tr('common.browse', 'Cari...');
  lblDetectedPythons.Caption := Tr('settings.python_detected', 'Instalasi Terdeteksi:');
  btnDetectPython.Caption := Tr('settings.python_detect_btn', 'Deteksi');
  chkAutoDetectPython.Caption := Tr('settings.python_autodetect', 'Deteksi interpreter otomatis saat aplikasi dijalankan');
  chkPrefer64Bit.Caption := Tr('settings.python_prefer_64bit', 'Prioritaskan instalasi Python 64-bit');
  chkEnforceUtf8.Caption := Tr('settings.python_enforce_utf8', 'Paksa mode UTF-8 (-X utf8)');
  chkUnbufferedIO.Caption := Tr('settings.python_unbuffered', 'Output konsol real-time tanpa buffer (-u)');

  gbGradingLimits.Caption := Tr('settings.grading_limits_group', 'Batas Sumber Daya & Isolasi Auto-Grading (Windows Job Object)');
  lblDefaultTimeout.Caption := Tr('settings.grading_timeout', 'Timeout Uji Default (ms):');
  lblJobMemoryMB.Caption := Tr('settings.grading_memory_mb', 'Batas Memori Job (MB):');
  lblMaxProcs.Caption := Tr('settings.grading_max_procs', 'Maks Proses Aktif dalam Job:');
  lblConsoleBufferKB.Caption := Tr('settings.console_buffer_kb', 'Batas Buffer Konsol (KB):');
  lblRetainedAttempts.Caption := Tr('settings.retained_attempts', 'Riwayat Percobaan Disimpan:');

  { Tab Asisten AI }
  gbAiProfiles.Caption := Tr('settings.ai_profiles_group', 'Profil Provider AI (API Key Dienkripsi Windows DPAPI)');
  btnAddProfile.Caption := Tr('common.add', 'Tambah');
  btnDeleteProfile.Caption := Tr('common.delete', 'Hapus');
  lblProfileName.Caption := Tr('settings.ai_profile_name', 'Nama Profil:');
  lblProviderType.Caption := Tr('settings.ai_provider', 'Provider:');
  lblBaseUrl.Caption := Tr('settings.ai_base_url', 'Base URL:');
  lblModel.Caption := Tr('settings.ai_model', 'Nama Model:');
  lblApiKey.Caption := Tr('settings.ai_api_key', 'API Key:');
  chkShowApiKey.Caption := Tr('settings.ai_show_key', 'Lihat');
  lblTemperature.Caption := Tr('settings.ai_temperature', 'Temperature:');
  lblMaxTokens.Caption := Tr('settings.ai_max_tokens', 'Maks Token:');
  chkAiStream.Caption := Tr('settings.ai_stream', 'Stream');
  lblAiConnectTimeout.Caption := Tr('settings.ai_connect_timeout', 'Timeout Koneksi:');
  lblAiReceiveTimeout.Caption := Tr('settings.ai_receive_timeout', 'Timeout Baca:');
  btnSetActiveProfile.Caption := Tr('settings.ai_set_active', 'Jadikan Profil Aktif');
  btnTestAiConnection.Caption := Tr('settings.ai_test_conn', 'Uji Koneksi');
  gbAiBehavior.Caption := Tr('settings.ai_behavior_group', 'Konteks & Perilaku Tutor AI');
  chkAiTutorMode.Caption := Tr('settings.ai_tutor_mode', 'Aktifkan Mode Tutor (bimbingan bertahap, tanpa bocoran)');
  chkAiSendSelection.Caption := Tr('settings.ai_send_selection', 'Sertakan potongan kode yang diseleksi di editor');
  chkAiIncludeError.Caption := Tr('settings.ai_include_error', 'Sertakan otomatis traceback error konsol terakhir');
  chkAiIncludeFailedTests.Caption := Tr('settings.ai_include_failed_tests', 'Sertakan ringkasan kasus uji gagal (tersanitasi)');

  { Tab Audio }
  gbAudioSfx.Caption := Tr('settings.audio_group', 'Efek Suara Antarmuka (BASS 64-bit)');
  chkAudioEnabled.Caption := Tr('settings.audio_enabled', 'Aktifkan efek suara (SFX klik, run, lulus, gagal, notifikasi)');
  lblAudioVolume.Caption := Tr('settings.audio_volume', 'Volume Efek:');
  lblTestSfx.Caption := Tr('settings.audio_test_sfx', 'Uji Efek Suara:');
  btnTestSfx.Caption := Tr('settings.audio_play_btn', 'Putar Suara');

  SavedSfxIdx := cbTestSfx.ItemIndex;
  cbTestSfx.Items.BeginUpdate;
  try
    cbTestSfx.Items.Clear;
    cbTestSfx.Items.Add('Click (' + FWorkingCfg.Audio.SfxClick + ')');
    cbTestSfx.Items.Add('Run (' + FWorkingCfg.Audio.SfxRun + ')');
    cbTestSfx.Items.Add('Pass (' + FWorkingCfg.Audio.SfxPass + ')');
    cbTestSfx.Items.Add('Fail (' + FWorkingCfg.Audio.SfxFail + ')');
    cbTestSfx.Items.Add('Notify (' + FWorkingCfg.Audio.SfxNotify + ')');
  finally
    cbTestSfx.Items.EndUpdate;
  end;
  if (SavedSfxIdx >= 0) and (SavedSfxIdx < cbTestSfx.Items.Count) then
    cbTestSfx.ItemIndex := SavedSfxIdx
  else if cbTestSfx.Items.Count > 0 then
    cbTestSfx.ItemIndex := 2;

  { Footer }
  btnResetDefaults.Caption := Tr('settings.reset_defaults', 'Reset Default');
  btnOk.Caption := Tr('common.ok', 'OK');
  btnApply.Caption := Tr('common.apply', 'Terapkan');
  btnCancel.Caption := Tr('common.cancel', 'Batal');
end;

procedure TFormSettings.LoadFromConfigManager;
var
  SrcProfiles: TAiProfileArray;
begin
  FWorkingCfg := ConfigMgr.Config;
  WipeWorkingProfileKeys;
  SrcProfiles := ConfigMgr.AiProfiles;
  if Length(SrcProfiles) > 0 then
    FWorkingProfiles := Copy(SrcProfiles, 0, Length(SrcProfiles))
  else
    FWorkingProfiles := nil;
end;

procedure TFormSettings.PopulateUiFromWorking;
var
  Idx, ActiveIdx, I: Integer;
begin
  FLoadingUI := True;
  try
    { Umum }
    if SameText(FWorkingCfg.Language, 'en') then
      cbLanguage.ItemIndex := 1
    else
      cbLanguage.ItemIndex := 0;

    if SameText(Trim(FWorkingCfg.AccessPolicyOverride), ACCESS_FREE) then
      cbAccessPolicy.ItemIndex := 1
    else if SameText(Trim(FWorkingCfg.AccessPolicyOverride), ACCESS_PREREQUISITE) then
      cbAccessPolicy.ItemIndex := 2
    else
      cbAccessPolicy.ItemIndex := 0;

    chkAutoSaveBeforeRun.Checked := FWorkingCfg.AutoSaveBeforeRun;
    chkRestoreSession.Checked := FWorkingCfg.RestoreSession;

    { Editor }
    Idx := cbEditorFont.Items.IndexOf(FWorkingCfg.Editor.FontName);
    if Idx < 0 then
      cbEditorFont.Items.Insert(0, FWorkingCfg.Editor.FontName);
    cbEditorFont.Text := FWorkingCfg.Editor.FontName;
    seEditorFontSize.Value := FWorkingCfg.Editor.FontSize;
    seTabWidth.Value := FWorkingCfg.Editor.TabWidth;
    chkIndentWithSpaces.Checked := FWorkingCfg.Editor.IndentWithSpaces;
    chkAutoIndent.Checked := FWorkingCfg.Editor.AutoIndent;
    chkShowLineNumbers.Checked := FWorkingCfg.Editor.ShowLineNumbers;
    chkWordWrap.Checked := FWorkingCfg.Editor.WordWrap;
    chkHighlightBrackets.Checked := FWorkingCfg.Editor.HighlightBrackets;
    chkCodeFolding.Checked := FWorkingCfg.Editor.CodeFolding;

    { Python & Grading }
    edtPythonPath.Text := FWorkingCfg.Python.InterpreterPath;
    chkAutoDetectPython.Checked := FWorkingCfg.Python.AutoDetectOnStartup;
    chkPrefer64Bit.Checked := FWorkingCfg.Python.Prefer64Bit;
    chkEnforceUtf8.Checked := FWorkingCfg.Python.EnforceUtf8;
    chkUnbufferedIO.Checked := FWorkingCfg.Python.UnbufferedIO;

    seDefaultTimeout.Value := FWorkingCfg.Grading.DefaultTimeoutMs;
    seJobMemoryMB.Value := FWorkingCfg.Grading.JobMemoryLimitMB;
    seMaxProcs.Value := FWorkingCfg.Grading.MaxActiveProcesses;
    seConsoleBufferKB.Value := FWorkingCfg.Python.ConsoleMaxBufferKB;
    seRetainedAttempts.Value := FWorkingCfg.Grading.MaxRetainedAttempts;

    RefreshPythonStatus(FWorkingCfg.Python.InterpreterPath);

    { Asisten AI }
    chkAiTutorMode.Checked := FWorkingCfg.AI.TutorMode;
    chkAiSendSelection.Checked := FWorkingCfg.AI.SendSelectionIfPresent;
    chkAiIncludeError.Checked := FWorkingCfg.AI.AutoIncludeLastError;
    chkAiIncludeFailedTests.Checked := FWorkingCfg.AI.AutoIncludeFailedTests;

    ActiveIdx := 0;
    for I := 0 to High(FWorkingProfiles) do
      if SameText(FWorkingProfiles[I].ProfileId, FWorkingCfg.AI.ActiveProfileId) then
      begin
        ActiveIdx := I;
        Break;
      end;
    RefreshAiProfileList(ActiveIdx);
    lblAiTestStatus.Caption := '';

    { Audio }
    chkAudioEnabled.Checked := FWorkingCfg.Audio.Enabled;
    tbAudioVolume.Position := FWorkingCfg.Audio.Volume;
    lblVolumeValue.Caption := Format('%d%%', [tbAudioVolume.Position]);
    if (cbTestSfx.Items.Count > 0) and (cbTestSfx.ItemIndex < 0) then
      cbTestSfx.ItemIndex := 2;
  finally
    FLoadingUI := False;
  end;
end;

procedure TFormSettings.CollectWorkingFromUi;
begin
  SaveCurrentProfileFromUi;

  { Umum }
  if cbLanguage.ItemIndex = 1 then
    FWorkingCfg.Language := 'en'
  else
    FWorkingCfg.Language := 'id';

  case cbAccessPolicy.ItemIndex of
    1: FWorkingCfg.AccessPolicyOverride := ACCESS_FREE;
    2: FWorkingCfg.AccessPolicyOverride := ACCESS_PREREQUISITE;
  else
    FWorkingCfg.AccessPolicyOverride := '';
  end;

  FWorkingCfg.AutoSaveBeforeRun := chkAutoSaveBeforeRun.Checked;
  FWorkingCfg.RestoreSession := chkRestoreSession.Checked;

  { Editor }
  if Trim(cbEditorFont.Text) <> '' then
    FWorkingCfg.Editor.FontName := Trim(cbEditorFont.Text);
  FWorkingCfg.Editor.FontSize := seEditorFontSize.Value;
  FWorkingCfg.Editor.TabWidth := seTabWidth.Value;
  FWorkingCfg.Editor.IndentWithSpaces := chkIndentWithSpaces.Checked;
  FWorkingCfg.Editor.AutoIndent := chkAutoIndent.Checked;
  FWorkingCfg.Editor.ShowLineNumbers := chkShowLineNumbers.Checked;
  FWorkingCfg.Editor.WordWrap := chkWordWrap.Checked;
  FWorkingCfg.Editor.HighlightBrackets := chkHighlightBrackets.Checked;
  FWorkingCfg.Editor.CodeFolding := chkCodeFolding.Checked;

  { Python & Grading }
  FWorkingCfg.Python.InterpreterPath := Trim(edtPythonPath.Text);
  FWorkingCfg.Python.AutoDetectOnStartup := chkAutoDetectPython.Checked;
  FWorkingCfg.Python.Prefer64Bit := chkPrefer64Bit.Checked;
  FWorkingCfg.Python.EnforceUtf8 := chkEnforceUtf8.Checked;
  FWorkingCfg.Python.UnbufferedIO := chkUnbufferedIO.Checked;
  FWorkingCfg.Python.ConsoleMaxBufferKB := seConsoleBufferKB.Value;

  FWorkingCfg.Grading.DefaultTimeoutMs := seDefaultTimeout.Value;
  FWorkingCfg.Grading.JobMemoryLimitMB := seJobMemoryMB.Value;
  FWorkingCfg.Grading.MaxActiveProcesses := seMaxProcs.Value;
  FWorkingCfg.Grading.MaxRetainedAttempts := seRetainedAttempts.Value;

  { Asisten AI }
  FWorkingCfg.AI.TutorMode := chkAiTutorMode.Checked;
  FWorkingCfg.AI.SendSelectionIfPresent := chkAiSendSelection.Checked;
  FWorkingCfg.AI.AutoIncludeLastError := chkAiIncludeError.Checked;
  FWorkingCfg.AI.AutoIncludeFailedTests := chkAiIncludeFailedTests.Checked;

  { Audio }
  FWorkingCfg.Audio.Enabled := chkAudioEnabled.Checked;
  FWorkingCfg.Audio.Volume := tbAudioVolume.Position;
end;

procedure TFormSettings.RefreshPythonStatus(const AExePath: string);
var
  Info: TPythonInstallation;
  ArchTag: string;
begin
  if Trim(AExePath) = '' then
  begin
    lblPythonStatus.Font.Color := clGrayText;
    lblPythonStatus.Caption := Tr('settings.python_status_empty',
      'Status: Belum dipilih (akan dideteksi otomatis bila diaktifkan).');
    Exit;
  end;

  Info := TPythonDetector.InspectExecutable(AExePath, 'Configured');
  if Info.IsValid then
  begin
    if Info.Is64Bit then
      ArchTag := '64-bit'
    else
      ArchTag := '32-bit';

    if Info.Is64Bit then
      lblPythonStatus.Font.Color := CLR_PASS_BADGE
    else
      lblPythonStatus.Font.Color := CLR_WARN_BADGE;

    lblPythonStatus.Caption := Format('Python %s (%s) - Valid', [Info.VersionStr, ArchTag]);
  end
  else
  begin
    lblPythonStatus.Font.Color := CLR_FAIL_BADGE;
    lblPythonStatus.Caption := Tr('settings.python_status_invalid',
      'Status: Interpreter Python 3 tidak valid atau berkas tidak ditemukan.');
  end;
end;

procedure TFormSettings.RefreshAiProfileList(ASelectIndex: Integer);
var
  I, TargetIdx: Integer;
  LabelText: string;
begin
  FLoadingProfileUI := True;
  try
    lbAiProfiles.Items.BeginUpdate;
    try
      lbAiProfiles.Items.Clear;
      for I := 0 to High(FWorkingProfiles) do
      begin
        LabelText := FWorkingProfiles[I].DisplayName;
        if Trim(LabelText) = '' then
          LabelText := FWorkingProfiles[I].ProfileId;
        if SameText(FWorkingProfiles[I].ProfileId, FWorkingCfg.AI.ActiveProfileId) then
          LabelText := '* ' + LabelText;
        lbAiProfiles.Items.Add(LabelText);
      end;
    finally
      lbAiProfiles.Items.EndUpdate;
    end;

    if Length(FWorkingProfiles) = 0 then
    begin
      FSelectedProfileIdx := -1;
      lbAiProfiles.ItemIndex := -1;
      DisplayProfileDetails(-1);
      Exit;
    end;

    TargetIdx := ASelectIndex;
    if (TargetIdx < 0) or (TargetIdx > High(FWorkingProfiles)) then
      TargetIdx := 0;

    FSelectedProfileIdx := TargetIdx;
    lbAiProfiles.ItemIndex := TargetIdx;
    DisplayProfileDetails(TargetIdx);
  finally
    FLoadingProfileUI := False;
  end;
end;

procedure TFormSettings.DisplayProfileDetails(AIndex: Integer);
var
  HasItem: Boolean;
  P: TAiProfile;
begin
  FLoadingProfileUI := True;
  try
    HasItem := (AIndex >= 0) and (AIndex <= High(FWorkingProfiles));

    edtProfileName.Enabled := HasItem;
    cbProviderType.Enabled := HasItem;
    edtBaseUrl.Enabled := HasItem;
    edtModel.Enabled := HasItem;
    edtApiKey.Enabled := HasItem;
    chkShowApiKey.Enabled := HasItem;
    fseTemperature.Enabled := HasItem;
    seMaxTokens.Enabled := HasItem;
    chkAiStream.Enabled := HasItem;
    seAiConnectTimeout.Enabled := HasItem;
    seAiReceiveTimeout.Enabled := HasItem;
    btnSetActiveProfile.Enabled := HasItem;
    btnTestAiConnection.Enabled := HasItem and (FConnTestThread = nil);
    btnDeleteProfile.Enabled := HasItem and (Length(FWorkingProfiles) > 1);

    if not HasItem then
    begin
      edtProfileName.Text := '';
      cbProviderType.ItemIndex := -1;
      edtBaseUrl.Text := '';
      edtModel.Text := '';
      edtApiKey.Text := '';
      Exit;
    end;

    P := FWorkingProfiles[AIndex];
    edtProfileName.Text := P.DisplayName;
    case P.ProviderType of
      aptOllama:   cbProviderType.ItemIndex := 0;
      aptLmStudio: cbProviderType.ItemIndex := 1;
      aptGemini:   cbProviderType.ItemIndex := 2;
      aptOpenAI:   cbProviderType.ItemIndex := 3;
    else
      cbProviderType.ItemIndex := 0;
    end;

    edtBaseUrl.Text := P.BaseUrl;
    edtModel.Text := P.Model;
    edtApiKey.Text := P.ApiKeyPlain;
    fseTemperature.Value := P.Temperature;
    seMaxTokens.Value := P.MaxTokens;
    chkAiStream.Checked := P.Stream;
    seAiConnectTimeout.Value := P.ConnectTimeoutMs;
    seAiReceiveTimeout.Value := P.ReceiveTimeoutMs;

    UpdateProfileActionButtons;
  finally
    FLoadingProfileUI := False;
  end;
end;

procedure TFormSettings.UpdateProfileActionButtons;
var
  HasItem, IsActive: Boolean;
begin
  HasItem := (FSelectedProfileIdx >= 0) and (FSelectedProfileIdx <= High(FWorkingProfiles));
  IsActive := HasItem and
    SameText(FWorkingProfiles[FSelectedProfileIdx].ProfileId, FWorkingCfg.AI.ActiveProfileId);

  btnSetActiveProfile.Enabled := HasItem and (not IsActive);
  btnDeleteProfile.Enabled := HasItem and (Length(FWorkingProfiles) > 1);
  btnTestAiConnection.Enabled := HasItem and (FConnTestThread = nil);
end;

procedure TFormSettings.ApplyProviderDefaults(var AProf: TAiProfile;
  AProvider: TAiProviderType);
begin
  AProf.ProviderType := AProvider;
  case AProvider of
    aptOllama:
      begin
        AProf.IsLocal := True;
        AProf.RequiresApiKey := False;
        AProf.AuthType := aatNone;
        AProf.AuthHeader := '';
        AProf.ChatEndpoint := '/api/chat';
        AProf.StreamEndpoint := '/api/chat';
        AProf.HealthEndpoint := '/api/version';
        if Trim(AProf.BaseUrl) = '' then
          AProf.BaseUrl := 'http://localhost:11434';
      end;
    aptLmStudio:
      begin
        AProf.IsLocal := True;
        AProf.RequiresApiKey := False;
        AProf.AuthType := aatBearer;
        AProf.AuthHeader := 'Authorization';
        AProf.ChatEndpoint := '/chat/completions';
        AProf.StreamEndpoint := '/chat/completions';
        AProf.HealthEndpoint := '/models';
        if Trim(AProf.BaseUrl) = '' then
          AProf.BaseUrl := 'http://localhost:1234/v1';
      end;
    aptGemini:
      begin
        AProf.IsLocal := False;
        AProf.RequiresApiKey := True;
        AProf.AuthType := aatHeaderKey;
        AProf.AuthHeader := 'x-goog-api-key';
        AProf.ChatEndpoint := '/models/{model}:generateContent';
        AProf.StreamEndpoint := '/models/{model}:streamGenerateContent?alt=sse';
        AProf.HealthEndpoint := '/models';
        if Trim(AProf.BaseUrl) = '' then
          AProf.BaseUrl := 'https://generativelanguage.googleapis.com/v1beta';
      end;
    aptOpenAI:
      begin
        AProf.IsLocal := False;
        AProf.RequiresApiKey := True;
        AProf.AuthType := aatBearer;
        AProf.AuthHeader := 'Authorization';
        AProf.ChatEndpoint := '/chat/completions';
        AProf.StreamEndpoint := '/chat/completions';
        AProf.HealthEndpoint := '/models';
        if Trim(AProf.BaseUrl) = '' then
          AProf.BaseUrl := 'https://api.openai.com/v1';
      end;
  end;
end;

procedure TFormSettings.SaveCurrentProfileFromUi;
var
  Idx: Integer;
  NewProvider: TAiProviderType;
  DisplayLabel, NewKey: string;
begin
  if FLoadingProfileUI then
    Exit;
  Idx := FSelectedProfileIdx;
  if (Idx < 0) or (Idx > High(FWorkingProfiles)) then
    Exit;

  FWorkingProfiles[Idx].DisplayName := Trim(edtProfileName.Text);
  if FWorkingProfiles[Idx].DisplayName = '' then
    FWorkingProfiles[Idx].DisplayName := FWorkingProfiles[Idx].ProfileId;

  case cbProviderType.ItemIndex of
    0: NewProvider := aptOllama;
    1: NewProvider := aptLmStudio;
    2: NewProvider := aptGemini;
    3: NewProvider := aptOpenAI;
  else
    NewProvider := FWorkingProfiles[Idx].ProviderType;
  end;

  if NewProvider <> FWorkingProfiles[Idx].ProviderType then
    ApplyProviderDefaults(FWorkingProfiles[Idx], NewProvider);

  FWorkingProfiles[Idx].BaseUrl := Trim(edtBaseUrl.Text);
  FWorkingProfiles[Idx].Model := Trim(edtModel.Text);

  NewKey := Trim(edtApiKey.Text);
  if NewKey <> FWorkingProfiles[Idx].ApiKeyPlain then
  begin
    WipeSecretStr(FWorkingProfiles[Idx].ApiKeyPlain);
    FWorkingProfiles[Idx].ApiKeyPlain := NewKey;
    if NewKey = '' then
      FWorkingProfiles[Idx].ApiKeyDpapi := '';
  end;

  FWorkingProfiles[Idx].Temperature := fseTemperature.Value;
  FWorkingProfiles[Idx].MaxTokens := seMaxTokens.Value;
  FWorkingProfiles[Idx].Stream := chkAiStream.Checked;
  FWorkingProfiles[Idx].ConnectTimeoutMs := seAiConnectTimeout.Value;
  FWorkingProfiles[Idx].ReceiveTimeoutMs := seAiReceiveTimeout.Value;

  if (Idx >= 0) and (Idx < lbAiProfiles.Items.Count) then
  begin
    DisplayLabel := FWorkingProfiles[Idx].DisplayName;
    if SameText(FWorkingProfiles[Idx].ProfileId, FWorkingCfg.AI.ActiveProfileId) then
      DisplayLabel := '* ' + DisplayLabel;
    if lbAiProfiles.Items[Idx] <> DisplayLabel then
      lbAiProfiles.Items[Idx] := DisplayLabel;
  end;
end;

procedure TFormSettings.btnBrowsePythonClick(Sender: TObject);
begin
  if (Trim(edtPythonPath.Text) <> '') and DirectoryExists(ExtractFileDir(edtPythonPath.Text)) then
    dlgOpenPython.InitialDir := ExtractFileDir(edtPythonPath.Text);
  if dlgOpenPython.Execute then
  begin
    edtPythonPath.Text := dlgOpenPython.FileName;
    RefreshPythonStatus(dlgOpenPython.FileName);
  end;
end;

procedure TFormSettings.btnDetectPythonClick(Sender: TObject);
var
  I: Integer;
  ArchTag, LabelItem: string;
begin
  Screen.Cursor := crHourGlass;
  try
    FDetectedPythons := TPythonDetector.DetectInstallations(
      chkPrefer64Bit.Checked, FWorkingCfg.LastProjectFolder
    );
  finally
    Screen.Cursor := crDefault;
  end;

  cbDetectedPythons.Items.BeginUpdate;
  try
    cbDetectedPythons.Items.Clear;
    for I := 0 to High(FDetectedPythons) do
    begin
      if FDetectedPythons[I].Is64Bit then
        ArchTag := '64-bit'
      else
        ArchTag := '32-bit';
      LabelItem := Format('Python %s (%s) [%s] - %s', [
        FDetectedPythons[I].VersionStr,
        ArchTag,
        FDetectedPythons[I].SourceLabel,
        FDetectedPythons[I].ExePath
      ]);
      cbDetectedPythons.Items.Add(LabelItem);
    end;
  finally
    cbDetectedPythons.Items.EndUpdate;
  end;

  if Length(FDetectedPythons) > 0 then
  begin
    cbDetectedPythons.ItemIndex := 0;
    edtPythonPath.Text := FDetectedPythons[0].ExePath;
    RefreshPythonStatus(FDetectedPythons[0].ExePath);
  end
  else
  begin
    lblPythonStatus.Font.Color := CLR_FAIL_BADGE;
    lblPythonStatus.Caption := Tr('settings.python_none_found',
      'Status: Tidak ada instalasi Python 3 yang ditemukan pada sistem.');
  end;
end;

procedure TFormSettings.cbDetectedPythonsChange(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := cbDetectedPythons.ItemIndex;
  if (Idx >= 0) and (Idx <= High(FDetectedPythons)) then
  begin
    edtPythonPath.Text := FDetectedPythons[Idx].ExePath;
    RefreshPythonStatus(FDetectedPythons[Idx].ExePath);
  end;
end;

procedure TFormSettings.lbAiProfilesSelectionChange(Sender: TObject;
  User: boolean);
var
  NewIdx: Integer;
begin
  if FLoadingProfileUI then
    Exit;

  SaveCurrentProfileFromUi;
  NewIdx := lbAiProfiles.ItemIndex;
  if (NewIdx >= 0) and (NewIdx <= High(FWorkingProfiles)) then
  begin
    FSelectedProfileIdx := NewIdx;
    DisplayProfileDetails(NewIdx);
    lblAiTestStatus.Caption := '';
  end;
end;

procedure TFormSettings.AiProfileFieldChanged(Sender: TObject);
begin
  SaveCurrentProfileFromUi;
end;

procedure TFormSettings.cbProviderTypeChange(Sender: TObject);
var
  Idx: Integer;
  NewProv: TAiProviderType;
begin
  if FLoadingProfileUI then
    Exit;

  Idx := FSelectedProfileIdx;
  if (Idx < 0) or (Idx > High(FWorkingProfiles)) then
    Exit;

  case cbProviderType.ItemIndex of
    0: NewProv := aptOllama;
    1: NewProv := aptLmStudio;
    2: NewProv := aptGemini;
    3: NewProv := aptOpenAI;
  else
    Exit;
  end;

  { Terapkan default endpoint & URL jika berubah tipe provider }
  FWorkingProfiles[Idx].BaseUrl := '';
  ApplyProviderDefaults(FWorkingProfiles[Idx], NewProv);
  DisplayProfileDetails(Idx);
end;

procedure TFormSettings.chkShowApiKeyChange(Sender: TObject);
begin
  if chkShowApiKey.Checked then
  begin
    edtApiKey.EchoMode := emNormal;
    edtApiKey.PasswordChar := #0;
  end
  else
  begin
    edtApiKey.EchoMode := emPassword;
    edtApiKey.PasswordChar := '*';
  end;
end;

procedure TFormSettings.btnAddProfileClick(Sender: TObject);
var
  NewProf: TAiProfile;
  NewId: string;
  Counter, Len, I: Integer;
  Exists: Boolean;
begin
  SaveCurrentProfileFromUi;

  Counter := Length(FWorkingProfiles) + 1;
  repeat
    NewId := 'custom_profile_' + IntToStr(Counter);
    Exists := False;
    for I := 0 to High(FWorkingProfiles) do
      if SameText(FWorkingProfiles[I].ProfileId, NewId) then
      begin
        Exists := True;
        Break;
      end;
    Inc(Counter);
  until not Exists;

  NewProf := Default(TAiProfile);
  NewProf.ProfileId := NewId;
  NewProf.DisplayName := 'Profil AI Baru';
  NewProf.Enabled := True;
  NewProf.Model := 'local-model';
  NewProf.Stream := True;
  NewProf.Temperature := 0.3;
  NewProf.MaxTokens := DEFAULT_AI_MAX_TOKENS;
  NewProf.ConnectTimeoutMs := DEFAULT_AI_CONNECT_MS;
  NewProf.ReceiveTimeoutMs := DEFAULT_AI_RECEIVE_MS;
  ApplyProviderDefaults(NewProf, aptOllama);

  Len := Length(FWorkingProfiles);
  SetLength(FWorkingProfiles, Len + 1);
  FWorkingProfiles[Len] := NewProf;

  RefreshAiProfileList(Len);
  if edtProfileName.CanFocus then
  begin
    edtProfileName.SetFocus;
    edtProfileName.SelectAll;
  end;
end;

procedure TFormSettings.btnDeleteProfileClick(Sender: TObject);
var
  Idx, LastIdx, I: Integer;
  RemovedId: string;
begin
  Idx := FSelectedProfileIdx;
  if (Idx < 0) or (Idx > High(FWorkingProfiles)) or (Length(FWorkingProfiles) <= 1) then
    Exit;

  RemovedId := FWorkingProfiles[Idx].ProfileId;
  WipeSecretStr(FWorkingProfiles[Idx].ApiKeyPlain);

  LastIdx := High(FWorkingProfiles);
  for I := Idx to LastIdx - 1 do
    FWorkingProfiles[I] := FWorkingProfiles[I + 1];
  SetLength(FWorkingProfiles, LastIdx);

  if SameText(FWorkingCfg.AI.ActiveProfileId, RemovedId) and (Length(FWorkingProfiles) > 0) then
    FWorkingCfg.AI.ActiveProfileId := FWorkingProfiles[0].ProfileId;

  if Idx >= Length(FWorkingProfiles) then
    Idx := High(FWorkingProfiles);
  RefreshAiProfileList(Idx);
end;

procedure TFormSettings.btnSetActiveProfileClick(Sender: TObject);
var
  Idx: Integer;
begin
  SaveCurrentProfileFromUi;
  Idx := FSelectedProfileIdx;
  if (Idx < 0) or (Idx > High(FWorkingProfiles)) then
    Exit;

  FWorkingCfg.AI.ActiveProfileId := FWorkingProfiles[Idx].ProfileId;
  RefreshAiProfileList(Idx);
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormSettings.btnTestAiConnectionClick(Sender: TObject);
var
  Idx: Integer;
begin
  SaveCurrentProfileFromUi;
  Idx := FSelectedProfileIdx;
  if (Idx < 0) or (Idx > High(FWorkingProfiles)) then
    Exit;

  WaitAndFreeConnTestThread;

  lblAiTestStatus.Font.Color := CLR_ACCENT_BLUE;
  lblAiTestStatus.Caption := Tr('settings.ai_testing', 'Menguji koneksi ke endpoint AI...');
  btnTestAiConnection.Enabled := False;

  FConnTestThread := TAiConnTestThread.Create(
    FWorkingProfiles[Idx], @HandleConnTestFinished
  );
end;

procedure TFormSettings.HandleConnTestFinished(ASuccess: Boolean;
  AHttpStatus: Integer; const AMessage: string; ALatencyMs: Int64);
begin
  if ASuccess then
  begin
    lblAiTestStatus.Font.Color := CLR_PASS_BADGE;
    lblAiTestStatus.Caption := TrFmt('settings.ai_test_ok', [AHttpStatus, ALatencyMs],
      Format('Koneksi berhasil (HTTP %d, %d ms).', [AHttpStatus, ALatencyMs]));
    AudioMgr.PlaySfx(sfxPass);
  end
  else
  begin
    lblAiTestStatus.Font.Color := CLR_FAIL_BADGE;
    lblAiTestStatus.Caption := AMessage;
    AudioMgr.PlaySfx(sfxFail);
  end;

  WaitAndFreeConnTestThread;
  UpdateProfileActionButtons;
end;

procedure TFormSettings.tbAudioVolumeChange(Sender: TObject);
begin
  lblVolumeValue.Caption := Format('%d%%', [tbAudioVolume.Position]);
end;

procedure TFormSettings.btnTestSfxClick(Sender: TObject);
var
  Kind: TSfxKind;
begin
  if not AudioMgr.Initialized then
  begin
    MessageDlg(
      Tr('settings.audio_unavailable',
        'Sistem audio BASS tidak tersedia atau perangkat audio tidak terdeteksi.'),
      mtInformation, [mbOK], 0
    );
    Exit;
  end;

  case cbTestSfx.ItemIndex of
    0: Kind := sfxClick;
    1: Kind := sfxRun;
    2: Kind := sfxPass;
    3: Kind := sfxFail;
    4: Kind := sfxNotify;
  else
    Kind := sfxPass;
  end;

  FAudioPreviewTouched := True;
  AudioMgr.Enabled := True;
  AudioMgr.Volume := tbAudioVolume.Position;
  AudioMgr.PlaySfx(Kind);
end;

procedure TFormSettings.btnResetDefaultsClick(Sender: TObject);
var
  SavedPyPath, SavedLastFolder, SavedLastLesson: string;
begin
  if MessageDlg(
    Tr('settings.confirm_reset',
      'Kembalikan semua pengaturan ke nilai standar? Profil AI dan kunci API tetap dipertahankan.'),
    mtConfirmation, [mbYes, mbNo], 0
  ) <> mrYes then
    Exit;

  SavedPyPath := FWorkingCfg.Python.InterpreterPath;
  SavedLastFolder := FWorkingCfg.LastProjectFolder;
  SavedLastLesson := FWorkingCfg.LastOpenLessonId;

  InitDefaultAppConfig(FWorkingCfg);
  FWorkingCfg.Python.InterpreterPath := SavedPyPath;
  FWorkingCfg.LastProjectFolder := SavedLastFolder;
  FWorkingCfg.LastOpenLessonId := SavedLastLesson;

  PopulateUiFromWorking;
  AudioMgr.PlaySfx(sfxClick);
end;

function TFormSettings.CommitToConfigManager: Boolean;
var
  OldProfiles: TAiProfileArray;
  I, J: Integer;
  StillExists, LangChanged: Boolean;
begin
  CollectWorkingFromUi;

  LangChanged := not SameText(ConfigMgr.Config.Language, FWorkingCfg.Language);

  { Sinkronkan penghapusan profil yang tidak ada lagi di daftar kerja }
  OldProfiles := ConfigMgr.AiProfiles;
  for I := 0 to High(OldProfiles) do
  begin
    StillExists := False;
    for J := 0 to High(FWorkingProfiles) do
      if SameText(OldProfiles[I].ProfileId, FWorkingProfiles[J].ProfileId) then
      begin
        StillExists := True;
        Break;
      end;
    if not StillExists then
      ConfigMgr.DeleteAiProfile(OldProfiles[I].ProfileId);
  end;

  { Simpan seluruh profil kerja (API key plaintext akan dienkripsi otomatis via DPAPI) }
  for I := 0 to High(FWorkingProfiles) do
    ConfigMgr.UpsertAiProfile(FWorkingProfiles[I]);

  ConfigMgr.Config := FWorkingCfg;
  ConfigMgr.SetActiveAiProfile(FWorkingCfg.AI.ActiveProfileId);

  Result := ConfigMgr.SaveAll;
  if not Result then
  begin
    MessageDlg(
      TrFmt('error.save_config_failed', [ConfigMgr.LastError],
        'Gagal menyimpan pengaturan: ' + ConfigMgr.LastError),
      mtError, [mbOK], 0
    );
    Exit;
  end;

  FHasApplied := True;
  FAudioPreviewTouched := False;

  AudioMgr.ApplyConfig(ConfigMgr.Config.Audio);
  if LangChanged then
  begin
    Loc.LoadLanguage(ConfigMgr.Config.Language, True);
    ApplyLocalization;
  end;

  if Assigned(FOnSettingsApplied) then
    FOnSettingsApplied(Self);
end;

procedure TFormSettings.btnApplyClick(Sender: TObject);
begin
  if CommitToConfigManager then
    AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormSettings.btnOkClick(Sender: TObject);
begin
  if CommitToConfigManager then
  begin
    AudioMgr.PlaySfx(sfxClick);
    ModalResult := mrOK;
  end;
end;

function TFormSettings.ExecuteDialog(AInitialTabIndex: Integer;
  AOnApplied: TNotifyEvent): Boolean;
begin
  FOnSettingsApplied := AOnApplied;
  FHasApplied := False;
  FAudioPreviewTouched := False;

  LoadFromConfigManager;
  ApplyLocalization;
  PopulateUiFromWorking;

  if (AInitialTabIndex >= 0) and (AInitialTabIndex < pcSettings.PageCount) then
    pcSettings.ActivePageIndex := AInitialTabIndex;

  ShowModal;
  Result := FHasApplied;
end;

end.

