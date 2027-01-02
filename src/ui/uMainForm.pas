unit uMainForm;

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
  Menus,
  LCLType,
  uAppConsts,
  uAppTypes,
  uPythonRunnerThread,
  uGradingRunnerThread,
  uTraceRunnerThread,
  uFrameNavPanel,
  uFrameEditorWorkspace,
  uFrameOutputPanel,
  uFrameAiPanel;

type
  TMainForm = class(TForm)
    btnTbCurrEditor: TButton;
    btnTbNew: TButton;
    btnTbNextLesson: TButton;
    btnTbOpen: TButton;
    btnTbPrevLesson: TButton;
    btnTbRun: TButton;
    btnTbSave: TButton;
    btnTbSettings: TButton;
    btnTbStop: TButton;
    btnTbToggleAi: TButton;
    btnTbTrace: TButton;
    btnTbVerify: TButton;
    bvlTb1: TBevel;
    bvlTb2: TBevel;
    dlgOpenPy: TOpenDialog;
    MainMenu1: TMainMenu;
    miAi: TMenuItem;
    miAiExplain: TMenuItem;
    miAiExplainTrace: TMenuItem;
    miAiFixError: TMenuItem;
    miAiGenCurriculum: TMenuItem;
    miAiHintFailed: TMenuItem;
    miAiRefactor: TMenuItem;
    miAiSep1: TMenuItem;
    miAiSettings: TMenuItem;
    miAiVariation: TMenuItem;
    miEdit: TMenuItem;
    miEditCopy: TMenuItem;
    miEditCut: TMenuItem;
    miEditFind: TMenuItem;
    miEditPaste: TMenuItem;
    miEditRedo: TMenuItem;
    miEditReplace: TMenuItem;
    miEditSelectAll: TMenuItem;
    miEditSep1: TMenuItem;
    miEditSep2: TMenuItem;
    miEditUndo: TMenuItem;
    miFile: TMenuItem;
    miFileCloseTab: TMenuItem;
    miFileExit: TMenuItem;
    miFileNew: TMenuItem;
    miFileOpen: TMenuItem;
    miFileOpenFolder: TMenuItem;
    miFileSave: TMenuItem;
    miFileSaveAll: TMenuItem;
    miFileSaveAs: TMenuItem;
    miFileSep1: TMenuItem;
    miFileSep2: TMenuItem;
    miFileSep3: TMenuItem;
    miHelp: TMenuItem;
    miHelpAbout: TMenuItem;
    miRun: TMenuItem;
    miRunClearConsole: TMenuItem;
    miRunExecute: TMenuItem;
    miRunSep1: TMenuItem;
    miRunStop: TMenuItem;
    miRunTrace: TMenuItem;
    miRunVerify: TMenuItem;
    miTools: TMenuItem;
    miToolsCurriculumEditor: TMenuItem;
    miToolsDetectPython: TMenuItem;
    miToolsSep1: TMenuItem;
    miToolsSettings: TMenuItem;
    miView: TMenuItem;
    miViewAiPanel: TMenuItem;
    miViewInstruction: TMenuItem;
    miViewNavPanel: TMenuItem;
    miViewOutputPanel: TMenuItem;
    pnlBottom: TPanel;
    pnlCenter: TPanel;
    pnlEditorHost: TPanel;
    pnlLeft: TPanel;
    pnlMain: TPanel;
    pnlRight: TPanel;
    pnlToolbar: TPanel;
    splBottom: TSplitter;
    splLeft: TSplitter;
    splRight: TSplitter;
    StatusBar1: TStatusBar;
    tmrAutoSave: TTimer;

    procedure btnTbNextLessonClick(Sender: TObject);
    procedure btnTbPrevLessonClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure miAiExplainClick(Sender: TObject);
    procedure miAiExplainTraceClick(Sender: TObject);
    procedure miAiFixErrorClick(Sender: TObject);
    procedure miAiGenCurriculumClick(Sender: TObject);
    procedure miAiHintFailedClick(Sender: TObject);
    procedure miAiRefactorClick(Sender: TObject);
    procedure miAiSettingsClick(Sender: TObject);
    procedure miAiVariationClick(Sender: TObject);
    procedure miEditCopyClick(Sender: TObject);
    procedure miEditCutClick(Sender: TObject);
    procedure miEditFindClick(Sender: TObject);
    procedure miEditPasteClick(Sender: TObject);
    procedure miEditRedoClick(Sender: TObject);
    procedure miEditReplaceClick(Sender: TObject);
    procedure miEditSelectAllClick(Sender: TObject);
    procedure miEditUndoClick(Sender: TObject);
    procedure miFileCloseTabClick(Sender: TObject);
    procedure miFileExitClick(Sender: TObject);
    procedure miFileNewClick(Sender: TObject);
    procedure miFileOpenClick(Sender: TObject);
    procedure miFileOpenFolderClick(Sender: TObject);
    procedure miFileSaveAllClick(Sender: TObject);
    procedure miFileSaveAsClick(Sender: TObject);
    procedure miFileSaveClick(Sender: TObject);
    procedure miHelpAboutClick(Sender: TObject);
    procedure miRunClearConsoleClick(Sender: TObject);
    procedure miRunExecuteClick(Sender: TObject);
    procedure miRunStopClick(Sender: TObject);
    procedure miRunTraceClick(Sender: TObject);
    procedure miRunVerifyClick(Sender: TObject);
    procedure miToolsCurriculumEditorClick(Sender: TObject);
    procedure miToolsDetectPythonClick(Sender: TObject);
    procedure miToolsSettingsClick(Sender: TObject);
    procedure miViewAiPanelClick(Sender: TObject);
    procedure miViewInstructionClick(Sender: TObject);
    procedure miViewNavPanelClick(Sender: TObject);
    procedure miViewOutputPanelClick(Sender: TObject);
    procedure tmrAutoSaveTimer(Sender: TObject);
  private
    FNavFrame: TFrameNavPanel;
    FEditorFrame: TFrameEditorWorkspace;
    FOutputFrame: TFrameOutputPanel;
    FAiFrame: TFrameAiPanel;

    FPythonRunner: TPythonRunnerThread;
    FGradingRunner: TGradingRunnerThread;
    FTraceRunner: TTraceRunnerThread;
    FActivePython: TPythonInstallation;
    FTempRunScriptPath: string;
    FShuttingDown: Boolean;

    procedure CreateChildFrames;
    procedure ApplyLocalization;
    procedure RestoreStartupSession;
    procedure SaveSessionState;

    procedure DetectAndApplyPython(AShowDialog: Boolean);
    function EnsurePythonReady: Boolean;
    function ResolveHarnessScriptPath: string;
    procedure CleanupTempRunScript;

    function IsExecutionBusy: Boolean; inline;
    procedure UpdateActionStates;
    procedure UpdateWindowTitle;
    procedure UpdateStatusBarAll;
    procedure UpdateStatusBarCaret;
    procedure UpdateStatusBarPython;
    procedure UpdateStatusBarAi;
    procedure SetStatusMessage(const AText: string);

    procedure OpenSettingsDialog(AInitialTabIndex: Integer);
    procedure OpenCurriculumEditorDialog(AOpenAiTab: Boolean = False);
    procedure HandleSettingsApplied(Sender: TObject);
    procedure OpenAdjacentLesson(ANext: Boolean);
    procedure EnsureAiPanelVisible;
    procedure EnsureOutputPanelVisible;
    procedure TriggerAiAction(AActionKind: TAiActionKind);

    { Callback Frame Navigasi }
    procedure HandleNavLessonSelected(Sender: TObject; const ALessonId: string);
    procedure HandleNavCurriculumChanged(Sender: TObject; const ACurriculumId: string);
    procedure HandleNavManageCurricula(Sender: TObject);
    procedure HandleNavFileSelected(Sender: TObject; const AFilePath: string);
    procedure HandleNavFolderChanged(Sender: TObject; const AFolderPath: string);
    procedure HandleNavFileRenamed(Sender: TObject; const AOldPath, ANewPath: string);
    procedure HandleNavFileDeleted(Sender: TObject; const AFilePath: string);

    { Callback Frame Editor }
    procedure HandleEditorActiveTabChanged(Sender: TObject);
    procedure HandleEditorCaretChanged(Sender: TObject);
    procedure HandleEditorLessonProgressChanged(Sender: TObject);

    { Callback Frame Output }
    procedure HandleOutputSendStdin(Sender: TObject; const ALine: string);
    procedure HandleOutputSendEof(Sender: TObject);
    procedure HandleOutputAskAiOnFail(Sender: TObject);
    procedure HandleOutputJumpToErrorLine(Sender: TObject;
      const AFilePath: string; ALineNumber: Integer);
    procedure HandleOutputTraceStepChanged(Sender: TObject; ALineNo: Integer;
      AIsError: Boolean);
    procedure HandleOutputAskAiOnTrace(Sender: TObject);
    procedure HandleOutputRequestRunTrace(Sender: TObject);

    { Callback Frame AI }
    procedure HandleAiBuildContext(Sender: TObject; AActionKind: TAiActionKind;
      const AUserPrompt: string; AHintLevel: Integer;
      out APayload: TAiContextPayload);
    procedure HandleAiOpenSettings(Sender: TObject);
    procedure HandleAiInsertCode(Sender: TObject; const ACode: string);
    procedure HandleAiTutorModeChanged(Sender: TObject);

    { Callback Worker Python, Auto-Grading, & Time-Travel Trace }
    procedure HandlePythonOutput(const AChunk: string; AIsStdErr: Boolean);
    procedure HandlePythonFinished(AExitCode: Cardinal; ADurationMs: Int64;
      ACancelled, AOutputTruncated: Boolean);
    procedure HandleGradingProgress(AStepIndex, ATotalSteps: Integer;
      const AStatusText: string);
    procedure HandleGradingStepResult(const AResult: TTestCaseResult);
    procedure HandleGradingCompleted(const AAttempt: TSubmissionAttempt);
    procedure HandleTraceProgress(const AStatusText: string);
    procedure HandleTraceCompleted(const AReport: TTraceReport; ACancelled: Boolean);

    procedure WaitAndFreePythonRunner;
    procedure WaitAndFreeGradingRunner;
    procedure WaitAndFreeTraceRunner;
  public
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

uses
  uLocalization,
  uConfigManager,
  uAudioManager,
  uCurriculumRepo,
  uProgressRepo,
  uPythonDetector,
  uGradingContract,
  uAiContextBuilder,
  uFormSettings,
  uFormCurriculumEditor;

{ TMainForm }

procedure TMainForm.FormCreate(Sender: TObject);
begin
  FPythonRunner := nil;
  FGradingRunner := nil;
  FTraceRunner := nil;
  FActivePython := Default(TPythonInstallation);
  FTempRunScriptPath := '';
  FShuttingDown := False;

  CreateChildFrames;
  ApplyLocalization;

  FNavFrame.InitializePanel;
  FEditorFrame.InitializeWorkspace;
  FOutputFrame.InitializePanel;
  FAiFrame.InitializePanel;

  miViewInstruction.Checked := ConfigMgr.Config.Layout.ShowInstructionPanel;
  FEditorFrame.SetInstructionPanelVisible(miViewInstruction.Checked);

  DetectAndApplyPython(False);
  RestoreStartupSession;

  UpdateWindowTitle;
  UpdateActionStates;
  UpdateStatusBarAll;
  WindowState:=wsMaximized;
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  FShuttingDown := True;
  tmrAutoSave.Enabled := False;

  WaitAndFreePythonRunner;
  WaitAndFreeGradingRunner;
  WaitAndFreeTraceRunner;
  if FAiFrame <> nil then
    FAiFrame.StopActiveRequest;
  CleanupTempRunScript;
end;

procedure TMainForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := False;

  if IsExecutionBusy or ((FAiFrame <> nil) and FAiFrame.IsBusy) then
  begin
    if MessageDlg(
      Tr('main.confirm_close_busy',
        'Proses Python, trace, evaluasi, atau AI sedang berjalan. Hentikan dan tutup aplikasi?'),
      mtConfirmation, [mbYes, mbNo], 0
    ) <> mrYes then
      Exit;

    if FPythonRunner <> nil then
      FPythonRunner.RequestStop;
    if FGradingRunner <> nil then
      FGradingRunner.RequestCancel;
    if FTraceRunner <> nil then
      FTraceRunner.RequestCancel;
    if FAiFrame <> nil then
      FAiFrame.StopActiveRequest;
  end;

  if not FEditorFrame.CanCloseAllTabs then
    Exit;

  SaveSessionState;
  CanClose := True;
end;

procedure TMainForm.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    if IsExecutionBusy then
    begin
      Key := 0;
      miRunStopClick(Sender);
    end;
  end;
end;

procedure TMainForm.CreateChildFrames;
begin
  FNavFrame := TFrameNavPanel.Create(Self);
  FNavFrame.Parent := pnlLeft;
  FNavFrame.Align := alClient;
  FNavFrame.OnLessonSelected := @HandleNavLessonSelected;
  FNavFrame.OnCurriculumChanged := @HandleNavCurriculumChanged;
  FNavFrame.OnManageCurricula := @HandleNavManageCurricula;
  FNavFrame.OnFileSelected := @HandleNavFileSelected;
  FNavFrame.OnFolderChanged := @HandleNavFolderChanged;
  FNavFrame.OnFileRenamed := @HandleNavFileRenamed;
  FNavFrame.OnFileDeleted := @HandleNavFileDeleted;

  FEditorFrame := TFrameEditorWorkspace.Create(Self);
  FEditorFrame.Parent := pnlEditorHost;
  FEditorFrame.Align := alClient;
  FEditorFrame.OnActiveTabChanged := @HandleEditorActiveTabChanged;
  FEditorFrame.OnCaretStatusChanged := @HandleEditorCaretChanged;
  FEditorFrame.OnLessonProgressChanged := @HandleEditorLessonProgressChanged;

  FOutputFrame := TFrameOutputPanel.Create(Self);
  FOutputFrame.Parent := pnlBottom;
  FOutputFrame.Align := alClient;
  FOutputFrame.OnSendStdin := @HandleOutputSendStdin;
  FOutputFrame.OnSendEof := @HandleOutputSendEof;
  FOutputFrame.OnAskAiOnFail := @HandleOutputAskAiOnFail;
  FOutputFrame.OnJumpToErrorLine := @HandleOutputJumpToErrorLine;
  FOutputFrame.OnTraceStepChanged := @HandleOutputTraceStepChanged;
  FOutputFrame.OnAskAiOnTrace := @HandleOutputAskAiOnTrace;
  FOutputFrame.OnRequestRunTrace := @HandleOutputRequestRunTrace;

  FAiFrame := TFrameAiPanel.Create(Self);
  FAiFrame.Parent := pnlRight;
  FAiFrame.Align := alClient;
  FAiFrame.OnBuildContext := @HandleAiBuildContext;
  FAiFrame.OnOpenAiSettings := @HandleAiOpenSettings;
  FAiFrame.OnInsertCode := @HandleAiInsertCode;
  FAiFrame.OnTutorModeChanged := @HandleAiTutorModeChanged;
end;

procedure TMainForm.ApplyLocalization;
begin
  { Menu Utama }
  miFile.Caption := Tr('menu.file', '&Berkas');
  miFileNew.Caption := Tr('menu.file_new', '&Baru');
  miFileOpen.Caption := Tr('menu.file_open', '&Buka Berkas...');
  miFileOpenFolder.Caption := Tr('menu.file_open_folder', 'Buka &Folder Proyek...');
  miFileSave.Caption := Tr('menu.file_save', '&Simpan');
  miFileSaveAs.Caption := Tr('menu.file_save_as', 'Simpan &Sebagai...');
  miFileSaveAll.Caption := Tr('menu.file_save_all', 'Simpan Sem&ua');
  miFileCloseTab.Caption := Tr('menu.file_close_tab', '&Tutup Tab Aktif');
  miFileExit.Caption := Tr('menu.file_exit', '&Keluar');

  miEdit.Caption := Tr('menu.edit', '&Edit');
  miEditUndo.Caption := Tr('menu.edit_undo', '&Urungkan');
  miEditRedo.Caption := Tr('menu.edit_redo', '&Ulangi');
  miEditCut.Caption := Tr('menu.edit_cut', '&Potong');
  miEditCopy.Caption := Tr('menu.edit_copy', '&Salin');
  miEditPaste.Caption := Tr('menu.edit_paste', '&Tempel');
  miEditSelectAll.Caption := Tr('menu.edit_select_all', 'Pilih Sem&ua');
  miEditFind.Caption := Tr('menu.edit_find', '&Cari...');
  miEditReplace.Caption := Tr('menu.edit_replace', '&Ganti...');

  miRun.Caption := Tr('menu.run', '&Jalankan');
  miRunExecute.Caption := Tr('menu.run_execute', '&Jalankan Kode (Konsol)');
  miRunVerify.Caption := Tr('menu.run_verify', '&Verifikasi Latihan (Auto-Grading)');
  miRunTrace.Caption := Tr('menu.run_trace', '&Trace Eksekusi (Time-Travel)');
  miRunStop.Caption := Tr('menu.run_stop', '&Hentikan Proses');
  miRunClearConsole.Caption := Tr('menu.run_clear_console', '&Bersihkan Konsol');

  miView.Caption := Tr('menu.view', '&Tampilan');
  miViewNavPanel.Caption := Tr('menu.view_nav', 'Panel &Navigasi');
  miViewOutputPanel.Caption := Tr('menu.view_output', 'Panel &Output & Hasil Uji');
  miViewAiPanel.Caption := Tr('menu.view_ai', 'Panel &Asisten AI');
  miViewInstruction.Caption := Tr('menu.view_instruction', 'Panel &Instruksi Latihan');

  miAi.Caption := Tr('menu.ai', '&Asisten AI');
  miAiExplain.Caption := Tr('ai.act_explain', '&Jelaskan Kode');
  miAiFixError.Caption := Tr('ai.act_fix_error', '&Perbaiki Error');
  miAiHintFailed.Caption := Tr('ai.act_hint_failed', '&Hint Uji Gagal');
  miAiExplainTrace.Caption := Tr('ai.act_explain_trace', 'Jelaskan &Langkah Trace');
  miAiVariation.Caption := Tr('ai.act_variation', '&Variasi Soal');
  miAiRefactor.Caption := Tr('ai.act_refactor', '&Refactor Kode');
  miAiGenCurriculum.Caption := Tr('menu.ai_gen_curriculum', '&Generator Kurikulum AI...');
  miAiSettings.Caption := Tr('menu.ai_settings', '&Konfigurasi Provider AI...');

  miTools.Caption := Tr('menu.tools', '&Alat');
  miToolsCurriculumEditor.Caption := Tr('menu.tools_curr_editor', '&Editor Kurikulum (Manual & AI)...');
  miToolsDetectPython.Caption := Tr('menu.tools_detect_python', '&Deteksi Interpreter Python...');
  miToolsSettings.Caption := Tr('menu.tools_settings', '&Pengaturan...');

  miHelp.Caption := Tr('menu.help', '&Bantuan');
  miHelpAbout.Caption := Tr('menu.help_about', '&Tentang PyTrainerIDE');

  { Toolbar }
  btnTbNew.Caption := Tr('tb.new', 'Baru');
  btnTbOpen.Caption := Tr('tb.open', 'Buka');
  btnTbSave.Caption := Tr('tb.save', 'Simpan');
  btnTbRun.Caption := Tr('tb.run', #$E2#$96#$B6' Jalankan');
  btnTbVerify.Caption := Tr('tb.verify', #$E2#$9C#$93' Verifikasi');
  btnTbTrace.Caption := Tr('tb.trace', #$E2#$86#$BA' Trace');
  btnTbStop.Caption := Tr('tb.stop', #$E2#$96#$A0' Stop');
  btnTbPrevLesson.Caption := Tr('tb.prev_lesson', #$E2#$97#$80' Sebelumnya');
  btnTbNextLesson.Caption := Tr('tb.next_lesson', 'Berikutnya '#$E2#$96#$B6);
  btnTbCurrEditor.Caption := Tr('tb.curr_editor', #$E2#$9C#$8E' Kurikulum');
  btnTbToggleAi.Caption := Tr('tb.ai_panel', 'Panel AI');
  btnTbSettings.Caption := Tr('tb.settings', 'Pengaturan');

  if FNavFrame <> nil then FNavFrame.ApplyLocalization;
  if FEditorFrame <> nil then FEditorFrame.ApplyLocalization;
  if FOutputFrame <> nil then FOutputFrame.ApplyLocalization;
  if FAiFrame <> nil then FAiFrame.ApplyLocalization;

  SetStatusMessage(Tr('status.ready', 'Siap'));
end;

procedure TMainForm.RestoreStartupSession;
var
  LessonToOpen: string;
begin
  if ConfigMgr.Config.RestoreSession then
  begin
    LessonToOpen := Trim(ConfigMgr.Config.LastOpenLessonId);
    if (LessonToOpen <> '') and FEditorFrame.OpenLesson(LessonToOpen) then
    begin
      FNavFrame.SelectLessonById(LessonToOpen);
      Exit;
    end;
  end;

  { Jika belum ada sesi terakhir, buka latihan pertama dari kurikulum aktif }
  LessonToOpen := CurriculumRepo.GetFirstLessonId(FNavFrame.ActiveCurriculumId);
  if (LessonToOpen <> '') and FEditorFrame.OpenLesson(LessonToOpen) then
    FNavFrame.SelectLessonById(LessonToOpen)
  else if not FEditorFrame.HasActiveTab then
    FEditorFrame.NewUntitledTab('');
end;

procedure TMainForm.SaveSessionState;
var
  Cfg: TAppConfig;
  CurLessonId: string;
begin
  Cfg := ConfigMgr.Config;
  if FNavFrame <> nil then
  begin
    if Trim(FNavFrame.ActiveCurriculumId) <> '' then
      Cfg.ActiveCurriculumId := FNavFrame.ActiveCurriculumId;
    if Trim(FNavFrame.ProjectFolder) <> '' then
      Cfg.LastProjectFolder := FNavFrame.ProjectFolder;
    Cfg.Layout.NavActiveTab := FNavFrame.ActiveTabIndex;
  end;

  if FEditorFrame <> nil then
  begin
    CurLessonId := FEditorFrame.GetActiveLessonId;
    if CurLessonId <> '' then
      Cfg.LastOpenLessonId := CurLessonId;
    Cfg.Layout.ShowInstructionPanel := FEditorFrame.ShowInstructionPref;
  end;

  if FActivePython.IsValid and (Trim(Cfg.Python.InterpreterPath) = '') then
    Cfg.Python.InterpreterPath := FActivePython.ExePath;

  ConfigMgr.Config := Cfg;
  ConfigMgr.SaveAll;
end;

procedure TMainForm.DetectAndApplyPython(AShowDialog: Boolean);
var
  Cfg: TAppConfig;
  ConfiguredPath, ArchTag: string;
  Found: TPythonInstallation;
begin
  Cfg := ConfigMgr.Config;
  ConfiguredPath := Trim(Cfg.Python.InterpreterPath);

  if (not AShowDialog) and (ConfiguredPath = '') and (not Cfg.Python.AutoDetectOnStartup) then
  begin
    FActivePython := Default(TPythonInstallation);
    UpdateStatusBarPython;
    Exit;
  end;

  Screen.Cursor := crHourGlass;
  try
    if AShowDialog then
      Found := TPythonDetector.FindBestInstallation(
        Cfg.Python.Prefer64Bit, '', Cfg.LastProjectFolder)
    else
      Found := TPythonDetector.FindBestInstallation(
        Cfg.Python.Prefer64Bit, ConfiguredPath, Cfg.LastProjectFolder);
  finally
    Screen.Cursor := crDefault;
  end;

  FActivePython := Found;
  if FActivePython.IsValid and
     ((ConfiguredPath = '') or AShowDialog) then
  begin
    Cfg.Python.InterpreterPath := FActivePython.ExePath;
    ConfigMgr.Config := Cfg;
    ConfigMgr.SaveAll;
  end;

  UpdateStatusBarPython;

  if AShowDialog then
  begin
    if FActivePython.IsValid then
    begin
      if FActivePython.Is64Bit then ArchTag := '64-bit' else ArchTag := '32-bit';
      AudioMgr.PlaySfx(sfxPass);
      MessageDlg(
        Format('Python %s (%s) ditemukan:%s%s',
          [FActivePython.VersionStr, ArchTag, LineEnding, FActivePython.ExePath]),
        mtInformation, [mbOK], 0
      );
    end
    else
    begin
      AudioMgr.PlaySfx(sfxFail);
      MessageDlg(
        Tr('error.python_not_found',
          'Instalasi Python 3 tidak ditemukan pada sistem. Silakan pilih python.exe secara manual melalui Pengaturan.'),
        mtWarning, [mbOK], 0
      );
    end;
  end;
end;

function TMainForm.EnsurePythonReady: Boolean;
begin
  if FActivePython.IsValid and FileExists(FActivePython.ExePath) then
    Exit(True);

  DetectAndApplyPython(False);
  if FActivePython.IsValid and FileExists(FActivePython.ExePath) then
    Exit(True);

  AudioMgr.PlaySfx(sfxFail);
  if MessageDlg(
    Tr('error.python_missing_prompt',
      'Interpreter Python 3 belum dikonfigurasi atau tidak ditemukan. Buka Pengaturan sekarang?'),
    mtWarning, [mbYes, mbNo], 0
  ) = mrYes then
    OpenSettingsDialog(2);

  Result := FActivePython.IsValid and FileExists(FActivePython.ExePath);
end;

function TMainForm.ResolveHarnessScriptPath: string;
var
  ExeDir, Candidate, CfgPath: string;
begin
  ExeDir := ExtractFilePath(ParamStr(0));

  CfgPath := Trim(ConfigMgr.Config.Grading.HarnessScriptPath);
  if CfgPath <> '' then
  begin
    if FileExists(CfgPath) then
      Exit(CfgPath);
    Candidate := ExeDir + CfgPath;
    if FileExists(Candidate) then
      Exit(Candidate);
  end;

  Candidate := ExeDir + 'tools' + PathDelim + 'pytrainer_harness.py';
  if FileExists(Candidate) then
    Exit(Candidate);

  Candidate := ExeDir + REL_FILE_HARNESS_PY;
  if FileExists(Candidate) then
    Exit(Candidate);

  Candidate := ExpandFileName(ExeDir + '..' + PathDelim + 'tools' + PathDelim + 'pytrainer_harness.py');
  if FileExists(Candidate) then
    Exit(Candidate);

  Result := ExeDir + 'tools' + PathDelim + 'pytrainer_harness.py';
end;

procedure TMainForm.CleanupTempRunScript;
begin
  if (FTempRunScriptPath <> '') and FileExists(FTempRunScriptPath) then
    DeleteFile(FTempRunScriptPath);
  FTempRunScriptPath := '';
end;

function TMainForm.IsExecutionBusy: Boolean;
begin
  Result := ((FPythonRunner <> nil) and FPythonRunner.IsRunning) or
            ((FGradingRunner <> nil) and FGradingRunner.IsRunning) or
            ((FTraceRunner <> nil) and FTraceRunner.IsRunning);
end;

procedure TMainForm.UpdateActionStates;
var
  Busy, HasTab, IsLesson, IsReadOnly: Boolean;
begin
  Busy := IsExecutionBusy;
  HasTab := (FEditorFrame <> nil) and FEditorFrame.HasActiveTab;
  IsLesson := HasTab and FEditorFrame.IsActiveTabLesson;
  IsReadOnly := HasTab and FEditorFrame.IsActiveTabReadOnly;

  btnTbSave.Enabled := HasTab and (not IsReadOnly);
  miFileSave.Enabled := HasTab and (not IsReadOnly);
  miFileSaveAs.Enabled := HasTab;
  miFileCloseTab.Enabled := HasTab;

  btnTbRun.Enabled := HasTab and (not Busy);
  miRunExecute.Enabled := HasTab and (not Busy);

  btnTbVerify.Enabled := IsLesson and (not Busy);
  miRunVerify.Enabled := IsLesson and (not Busy);

  btnTbTrace.Enabled := HasTab and (not Busy);
  miRunTrace.Enabled := HasTab and (not Busy);
  miAiExplainTrace.Enabled := (FOutputFrame <> nil) and FOutputFrame.HasTraceReport;

  if FOutputFrame <> nil then
    FOutputFrame.SetTraceBusy(Busy or (not HasTab));

  btnTbStop.Enabled := Busy;
  miRunStop.Enabled := Busy;

  btnTbPrevLesson.Enabled := IsLesson and (not Busy);
  btnTbNextLesson.Enabled := IsLesson and (not Busy);

  btnTbCurrEditor.Enabled := not Busy;
  miToolsCurriculumEditor.Enabled := not Busy;
  miAiGenCurriculum.Enabled := not Busy;
end;

procedure TMainForm.UpdateWindowTitle;
var
  Meta: TEditorTabMeta;
  TitleSuffix: string;
begin
  if (FEditorFrame <> nil) and FEditorFrame.GetActiveMeta(Meta) then
  begin
    TitleSuffix := Meta.DisplayTitle;
    if Meta.FilePath <> '' then
      TitleSuffix := TitleSuffix + ' - ' + Meta.FilePath;
    Caption := Format('%s v%s - %s', [APP_NAME, APP_VERSION, TitleSuffix]);
  end
  else
    Caption := Format('%s v%s (%s)', [APP_NAME, APP_VERSION, APP_PLATFORM_TAG]);
end;

procedure TMainForm.SetStatusMessage(const AText: string);
begin
  if StatusBar1.Panels.Count > 0 then
    StatusBar1.Panels[0].Text := AText;
end;

procedure TMainForm.UpdateStatusBarPython;
var
  ArchTag: string;
begin
  if StatusBar1.Panels.Count <= 1 then
    Exit;

  if FActivePython.IsValid then
  begin
    if FActivePython.Is64Bit then ArchTag := '64-bit' else ArchTag := '32-bit';
    StatusBar1.Panels[1].Text := Format('Python %s (%s)', [FActivePython.VersionStr, ArchTag]);
  end
  else
    StatusBar1.Panels[1].Text := Tr('status.python_missing', 'Python: Tidak ditemukan');
end;

procedure TMainForm.UpdateStatusBarCaret;
var
  Ln, Col: Integer;
begin
  if StatusBar1.Panels.Count <= 2 then
    Exit;

  if (FEditorFrame <> nil) and FEditorFrame.GetActiveCaretPos(Ln, Col) then
    StatusBar1.Panels[2].Text := Format('Ln %d, Col %d', [Ln, Col])
  else
    StatusBar1.Panels[2].Text := 'Ln -, Col -';
end;

procedure TMainForm.UpdateStatusBarAi;
var
  Profiles: TAiProfileArray;
  ActiveId, LabelName, ModeTag: string;
  I: Integer;
begin
  if StatusBar1.Panels.Count <= 3 then
    Exit;

  Profiles := ConfigMgr.AiProfiles;
  ActiveId := ConfigMgr.Config.AI.ActiveProfileId;
  LabelName := '-';

  for I := 0 to High(Profiles) do
    if SameText(Profiles[I].ProfileId, ActiveId) then
    begin
      LabelName := Profiles[I].DisplayName;
      Break;
    end;

  if ConfigMgr.Config.AI.TutorMode then
    ModeTag := 'Tutor'
  else
    ModeTag := 'Assist';

  StatusBar1.Panels[3].Text := Format('AI: %s [%s]', [LabelName, ModeTag]);
end;

procedure TMainForm.UpdateStatusBarAll;
begin
  UpdateStatusBarPython;
  UpdateStatusBarCaret;
  UpdateStatusBarAi;
  if StatusBar1.Panels.Count > 4 then
    StatusBar1.Panels[4].Text := 'UTF-8';
end;

procedure TMainForm.OpenSettingsDialog(AInitialTabIndex: Integer);
var
  Dlg: TFormSettings;
begin
  Dlg := TFormSettings.Create(Self);
  try
    Dlg.ExecuteDialog(AInitialTabIndex, @HandleSettingsApplied);
  finally
    Dlg.Free;
  end;
end;

procedure TMainForm.OpenCurriculumEditorDialog(AOpenAiTab: Boolean);
var
  Dlg: TFormCurriculumEditor;
  TargetCurrId, FirstLessonId: string;
  Cfg: TAppConfig;
begin
  if IsExecutionBusy then
    Exit;

  Dlg := TFormCurriculumEditor.Create(Self);
  try
    if Dlg.ExecuteDialog(FNavFrame.ActiveCurriculumId, AOpenAiTab) then
    begin
      TargetCurrId := Trim(Dlg.SelectedCurriculumId);
      if TargetCurrId = '' then
        TargetCurrId := FNavFrame.ActiveCurriculumId;

      if TargetCurrId <> '' then
      begin
        Cfg := ConfigMgr.Config;
        Cfg.ActiveCurriculumId := TargetCurrId;
        ConfigMgr.Config := Cfg;
        ConfigMgr.SaveAll;
      end;

      FNavFrame.ReloadCurricula(TargetCurrId);
      FEditorFrame.SyncOpenLessonsWithCurriculum;

      if not FEditorFrame.HasActiveTab then
      begin
        FirstLessonId := CurriculumRepo.GetFirstLessonId(FNavFrame.ActiveCurriculumId);
        if (FirstLessonId <> '') and FEditorFrame.OpenLesson(FirstLessonId) then
          FNavFrame.SelectLessonById(FirstLessonId);
      end;

      UpdateWindowTitle;
      UpdateActionStates;
      SetStatusMessage(Tr('main.curriculum_updated', 'Kurikulum diperbarui.'));
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TMainForm.HandleSettingsApplied(Sender: TObject);
begin
  ApplyLocalization;
  FEditorFrame.ApplyEditorConfig(ConfigMgr.Config.Editor);
  FOutputFrame.ApplyConsoleBufferLimitKB(ConfigMgr.Config.Python.ConsoleMaxBufferKB);
  FAiFrame.ReloadProfiles;
  FNavFrame.RefreshCurriculumTree(FEditorFrame.GetActiveLessonId);

  DetectAndApplyPython(False);
  UpdateStatusBarAll;
  UpdateActionStates;
end;

procedure TMainForm.OpenAdjacentLesson(ANext: Boolean);
var
  CurLessonId, CurrId, TargetLessonId: string;
begin
  CurLessonId := FEditorFrame.GetActiveLessonId;
  if CurLessonId = '' then
    Exit;

  CurrId := FNavFrame.ActiveCurriculumId;
  if CurrId = '' then
    CurrId := CurriculumRepo.GetLessonCurriculumId(CurLessonId);

  TargetLessonId := CurriculumRepo.GetAdjacentLessonId(CurrId, CurLessonId, ANext);
  if TargetLessonId = '' then
  begin
    AudioMgr.PlaySfx(sfxFail);
    Exit;
  end;

  if FEditorFrame.OpenLesson(TargetLessonId) then
  begin
    FNavFrame.SelectLessonById(TargetLessonId);
    AudioMgr.PlaySfx(sfxClick);
  end;
end;

procedure TMainForm.EnsureAiPanelVisible;
begin
  if not pnlRight.Visible then
  begin
    pnlRight.Visible := True;
    splRight.Visible := True;
    miViewAiPanel.Checked := True;
  end;
end;

procedure TMainForm.EnsureOutputPanelVisible;
begin
  if not pnlBottom.Visible then
  begin
    pnlBottom.Visible := True;
    splBottom.Visible := True;
    miViewOutputPanel.Checked := True;
  end;
end;

procedure TMainForm.TriggerAiAction(AActionKind: TAiActionKind);
begin
  EnsureAiPanelVisible;
  FAiFrame.TriggerQuickAction(AActionKind);
end;

{ ==================== CALLBACK FRAME NAVIGASI ==================== }

procedure TMainForm.HandleNavLessonSelected(Sender: TObject;
  const ALessonId: string);
begin
  if FEditorFrame.OpenLesson(ALessonId) then
    FNavFrame.SelectLessonById(ALessonId);
end;

procedure TMainForm.HandleNavCurriculumChanged(Sender: TObject;
  const ACurriculumId: string);
var
  Cfg: TAppConfig;
begin
  Cfg := ConfigMgr.Config;
  Cfg.ActiveCurriculumId := ACurriculumId;
  ConfigMgr.Config := Cfg;
end;

procedure TMainForm.HandleNavManageCurricula(Sender: TObject);
begin
  OpenCurriculumEditorDialog(False);
end;

procedure TMainForm.HandleNavFileSelected(Sender: TObject;
  const AFilePath: string);
begin
  FEditorFrame.OpenFile(AFilePath);
end;

procedure TMainForm.HandleNavFolderChanged(Sender: TObject;
  const AFolderPath: string);
var
  Cfg: TAppConfig;
begin
  Cfg := ConfigMgr.Config;
  Cfg.LastProjectFolder := AFolderPath;
  ConfigMgr.Config := Cfg;
end;

procedure TMainForm.HandleNavFileRenamed(Sender: TObject;
  const AOldPath, ANewPath: string);
begin
  FEditorFrame.HandleExternalFileRenamed(AOldPath, ANewPath);
end;

procedure TMainForm.HandleNavFileDeleted(Sender: TObject;
  const AFilePath: string);
begin
  FEditorFrame.HandleExternalFileDeleted(AFilePath);
end;

{ ==================== CALLBACK FRAME EDITOR ==================== }

procedure TMainForm.HandleEditorActiveTabChanged(Sender: TObject);
var
  LessonId: string;
  LastAtt: TSubmissionAttempt;
begin
  UpdateWindowTitle;
  UpdateStatusBarCaret;

  if not IsExecutionBusy then
  begin
    FEditorFrame.ClearTraceHighlight;
    FOutputFrame.ClearTraceView(False);
  end;

  LessonId := FEditorFrame.GetActiveLessonId;
  if LessonId <> '' then
  begin
    FNavFrame.SelectLessonById(LessonId);
    FAiFrame.ResetLessonHintLevel;
    FOutputFrame.LoadHistoryForLesson(LessonId);
    if not IsExecutionBusy then
    begin
      if ProgressRepo.GetLatestAttemptForLesson(LessonId, LastAtt, True) then
        FOutputFrame.ShowAttemptResult(LastAtt, False)
      else
        FOutputFrame.ClearGradingView;
    end;
  end
  else
  begin
    FOutputFrame.ClearHistoryView;
    if not IsExecutionBusy then
      FOutputFrame.ClearGradingView;
  end;

  UpdateActionStates;
end;

procedure TMainForm.HandleEditorCaretChanged(Sender: TObject);
begin
  UpdateStatusBarCaret;
end;

procedure TMainForm.HandleEditorLessonProgressChanged(Sender: TObject);
begin
  FNavFrame.RefreshCurriculumTree(FEditorFrame.GetActiveLessonId);
end;

{ ==================== CALLBACK FRAME OUTPUT ==================== }

procedure TMainForm.HandleOutputSendStdin(Sender: TObject; const ALine: string);
begin
  if (FPythonRunner <> nil) and FPythonRunner.IsRunning then
    FPythonRunner.SendStdinLine(ALine);
end;

procedure TMainForm.HandleOutputSendEof(Sender: TObject);
begin
  if (FPythonRunner <> nil) and FPythonRunner.IsRunning then
    FPythonRunner.CloseStdin;
end;

procedure TMainForm.HandleOutputAskAiOnFail(Sender: TObject);
begin
  TriggerAiAction(aakHintFailed);
end;

procedure TMainForm.HandleOutputJumpToErrorLine(Sender: TObject;
  const AFilePath: string; ALineNumber: Integer);
begin
  if (FTempRunScriptPath <> '') and SameText(ExpandFileName(AFilePath), ExpandFileName(FTempRunScriptPath)) then
  begin
    FEditorFrame.GotoLine(ALineNumber, 1);
    Exit;
  end;

  if FileExists(AFilePath) then
    FEditorFrame.OpenFile(AFilePath);
  FEditorFrame.GotoLine(ALineNumber, 1);
end;

procedure TMainForm.HandleOutputTraceStepChanged(Sender: TObject;
  ALineNo: Integer; AIsError: Boolean);
begin
  if FEditorFrame <> nil then
    FEditorFrame.HighlightTraceLine(ALineNo, AIsError, True);
  UpdateActionStates;
end;

procedure TMainForm.HandleOutputAskAiOnTrace(Sender: TObject);
begin
  TriggerAiAction(aakExplainTraceStep);
end;

procedure TMainForm.HandleOutputRequestRunTrace(Sender: TObject);
begin
  miRunTraceClick(Sender);
end;

{ ==================== CALLBACK FRAME AI ==================== }

procedure TMainForm.HandleAiBuildContext(Sender: TObject;
  AActionKind: TAiActionKind; const AUserPrompt: string; AHintLevel: Integer;
  out APayload: TAiContextPayload);
var
  Lesson: TLessonInfo;
  CurrId, ActiveName, TraceSummary, TraceFunc: string;
  HasLesson, HasTraceStep: Boolean;
  Meta: TEditorTabMeta;
  TraceStep: TTraceStep;
  TraceTotal, TraceIdx, TraceLine: Integer;
begin
  HasLesson := FEditorFrame.GetActiveLesson(Lesson, CurrId);
  if FEditorFrame.GetActiveMeta(Meta) then
    ActiveName := Meta.DisplayTitle
  else
    ActiveName := '';

  HasTraceStep := False;
  TraceIdx := -1;
  TraceLine := 0;
  TraceFunc := '';
  TraceSummary := '';

  if (FOutputFrame <> nil) and
     ((AActionKind = aakExplainTraceStep) or (FOutputFrame.ActiveTabIndex = 3)) and
     FOutputFrame.GetActiveTraceStep(TraceStep, TraceTotal) then
  begin
    HasTraceStep := True;
    TraceIdx := TraceStep.Index;
    TraceLine := TraceStep.LineNo;
    TraceFunc := TraceStep.FuncName;
    TraceSummary := TAiContextBuilder.FormatTraceStepSummary(TraceStep, TraceTotal);
  end;

  APayload := TAiContextBuilder.BuildPayload(
    AActionKind,
    AUserPrompt,
    ConfigMgr.Config.AI,
    ConfigMgr.Config.Language,
    ActiveName,
    FEditorFrame.GetActiveCode,
    FEditorFrame.GetSelectedCode,
    FOutputFrame.LastConsoleError,
    HasLesson,
    Lesson,
    FOutputFrame.HasLatestAttempt,
    FOutputFrame.LatestAttempt,
    AHintLevel,
    HasTraceStep,
    TraceIdx,
    TraceLine,
    TraceFunc,
    TraceSummary
  );
end;

procedure TMainForm.HandleAiOpenSettings(Sender: TObject);
begin
  OpenSettingsDialog(3);
end;

procedure TMainForm.HandleAiInsertCode(Sender: TObject; const ACode: string);
begin
  if FEditorFrame.IsActiveTabReadOnly then
  begin
    AudioMgr.PlaySfx(sfxFail);
    Exit;
  end;
  FEditorFrame.InsertTextAtCaret(ACode);
  FEditorFrame.FocusActiveEditor;
end;

procedure TMainForm.HandleAiTutorModeChanged(Sender: TObject);
begin
  UpdateStatusBarAi;
end;

{ ==================== WORKER EKSEKUSI PYTHON, GRADING, & TRACE ==================== }

procedure TMainForm.WaitAndFreePythonRunner;
begin
  if FPythonRunner <> nil then
  begin
    FPythonRunner.RequestStop;
    FPythonRunner.Terminate;
    FPythonRunner.WaitFor;
    FreeAndNil(FPythonRunner);
  end;
end;

procedure TMainForm.WaitAndFreeGradingRunner;
begin
  if FGradingRunner <> nil then
  begin
    FGradingRunner.RequestCancel;
    FGradingRunner.Terminate;
    FGradingRunner.WaitFor;
    FreeAndNil(FGradingRunner);
  end;
end;

procedure TMainForm.WaitAndFreeTraceRunner;
begin
  if FTraceRunner <> nil then
  begin
    FTraceRunner.RequestCancel;
    FTraceRunner.Terminate;
    FTraceRunner.WaitFor;
    FreeAndNil(FTraceRunner);
  end;
end;

procedure TMainForm.HandlePythonOutput(const AChunk: string; AIsStdErr: Boolean);
begin
  if FShuttingDown then
    Exit;
  FOutputFrame.AppendConsoleChunk(AChunk, AIsStdErr);
end;

procedure TMainForm.HandlePythonFinished(AExitCode: Cardinal;
  ADurationMs: Int64; ACancelled, AOutputTruncated: Boolean);
var
  Msg: string;
begin
  if FShuttingDown then
    Exit;

  FOutputFrame.SetStdinEnabled(False);
  CleanupTempRunScript;

  if ACancelled then
  begin
    Msg := Format('--- %s (%d ms) ---',
      [Tr('output.process_stopped', 'Proses dihentikan oleh pengguna'), ADurationMs]);
    FOutputFrame.AppendConsoleSystemLine(LineEnding + Msg);
    FOutputFrame.SetConsoleStatus(Tr('status.cancelled', 'Dibatalkan'), CLR_TEXT_MUTED);
  end
  else if AExitCode = 0 then
  begin
    Msg := Format('--- %s (exit code 0, %d ms) ---',
      [Tr('output.process_finished', 'Selesai'), ADurationMs]);
    FOutputFrame.AppendConsoleSystemLine(LineEnding + Msg);
    FOutputFrame.SetConsoleStatus(
      Format('%s (%d ms)', [Tr('output.process_finished', 'Selesai'), ADurationMs]),
      CLR_PASS_BADGE
    );
    AudioMgr.PlaySfx(sfxPass);
  end
  else
  begin
    Msg := Format('--- %s (exit code %d, %d ms) ---',
      [Tr('output.process_error', 'Berakhir dengan error'), AExitCode, ADurationMs]);
    FOutputFrame.AppendConsoleSystemLine(LineEnding + Msg);
    FOutputFrame.SetConsoleStatus(
      Format('Exit code %d (%d ms)', [AExitCode, ADurationMs]),
      CLR_FAIL_BADGE
    );
    AudioMgr.PlaySfx(sfxFail);
  end;

  if AOutputTruncated then
    FOutputFrame.AppendConsoleSystemLine(Tr('output.console_truncated',
      '[Output konsol dipotong karena melebihi batas buffer.]'));

  WaitAndFreePythonRunner;
  SetStatusMessage(Tr('status.ready', 'Siap'));
  UpdateActionStates;
end;

procedure TMainForm.HandleGradingProgress(AStepIndex, ATotalSteps: Integer;
  const AStatusText: string);
begin
  if FShuttingDown then
    Exit;
  FOutputFrame.UpdateGradingProgress(AStepIndex, ATotalSteps, AStatusText);
  SetStatusMessage(AStatusText);
end;

procedure TMainForm.HandleGradingStepResult(const AResult: TTestCaseResult);
begin
  if FShuttingDown then
    Exit;
  FOutputFrame.AddOrUpdateTestResult(AResult);
end;

procedure TMainForm.HandleGradingCompleted(const AAttempt: TSubmissionAttempt);
begin
  if FShuttingDown then
    Exit;

  FOutputFrame.ShowAttemptResult(AAttempt, True);
  FEditorFrame.RefreshActiveLessonStatus;
  FNavFrame.RefreshCurriculumTree(FEditorFrame.GetActiveLessonId);
  FOutputFrame.LoadHistoryForLesson(AAttempt.LessonId);

  case AAttempt.OverallStatus of
    asPassed:
      AudioMgr.PlaySfx(sfxPass);
    asCancelled:
      AudioMgr.PlaySfx(sfxClick);
  else
    AudioMgr.PlaySfx(sfxFail);
  end;

  WaitAndFreeGradingRunner;
  SetStatusMessage(AAttempt.SummaryMessage);
  UpdateActionStates;
end;

procedure TMainForm.HandleTraceProgress(const AStatusText: string);
begin
  if FShuttingDown then
    Exit;
  FOutputFrame.UpdateTraceProgress(AStatusText);
  SetStatusMessage(AStatusText);
end;

procedure TMainForm.HandleTraceCompleted(const AReport: TTraceReport;
  ACancelled: Boolean);
var
  StepCount: Integer;
begin
  if FShuttingDown then
    Exit;

  FOutputFrame.ShowTraceReport(AReport, ACancelled, True);
  StepCount := Length(AReport.Steps);

  if ACancelled or SameText(AReport.Status, ATTEMPT_CANCELLED) then
  begin
    AudioMgr.PlaySfx(sfxClick);
    SetStatusMessage(Tr('status.cancelled', 'Dibatalkan'));
  end
  else if (StepCount > 0) and
          (SameText(AReport.Status, TRACE_STATUS_OK) or SameText(AReport.Status, TRACE_STATUS_TRUNCATED)) then
  begin
    AudioMgr.PlaySfx(sfxPass);
    SetStatusMessage(Format('Trace selesai: %d langkah (%d ms)',
      [StepCount, AReport.DurationMs]));
  end
  else
  begin
    AudioMgr.PlaySfx(sfxFail);
    if Trim(AReport.ErrorMessage) <> '' then
      SetStatusMessage(AReport.ErrorMessage)
    else
      SetStatusMessage(Tr('trace.no_steps', 'Tidak ada langkah terekam.'));
  end;

  WaitAndFreeTraceRunner;
  UpdateActionStates;
end;

{ ==================== HANDLER MENU & TOOLBAR ==================== }

procedure TMainForm.miFileNewClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  FEditorFrame.NewUntitledTab('');
end;

procedure TMainForm.miFileOpenClick(Sender: TObject);
begin
  if DirectoryExists(FNavFrame.ProjectFolder) then
    dlgOpenPy.InitialDir := FNavFrame.ProjectFolder;
  if dlgOpenPy.Execute then
  begin
    AudioMgr.PlaySfx(sfxClick);
    FEditorFrame.OpenFile(dlgOpenPy.FileName);
  end;
end;

procedure TMainForm.miFileOpenFolderClick(Sender: TObject);
begin
  FNavFrame.ActiveTabIndex := 1;
  FNavFrame.btnOpenFolderClick(Sender);
end;

procedure TMainForm.miFileSaveClick(Sender: TObject);
begin
  if FEditorFrame.SaveActiveTab(False) then
  begin
    AudioMgr.PlaySfx(sfxClick);
    SetStatusMessage(Tr('status.saved', 'Tersimpan'));
  end;
end;

procedure TMainForm.miFileSaveAsClick(Sender: TObject);
begin
  if FEditorFrame.SaveActiveTab(True) then
  begin
    AudioMgr.PlaySfx(sfxClick);
    SetStatusMessage(Tr('status.saved', 'Tersimpan'));
  end;
end;

procedure TMainForm.miFileSaveAllClick(Sender: TObject);
begin
  if FEditorFrame.SaveAllModified then
  begin
    AudioMgr.PlaySfx(sfxClick);
    SetStatusMessage(Tr('status.all_saved', 'Semua tab tersimpan'));
  end;
end;

procedure TMainForm.miFileCloseTabClick(Sender: TObject);
begin
  FEditorFrame.CloseActiveTab(True);
end;

procedure TMainForm.miFileExitClick(Sender: TObject);
begin
  Close;
end;

procedure TMainForm.miEditUndoClick(Sender: TObject);
begin
  FEditorFrame.DoUndo;
end;

procedure TMainForm.miEditRedoClick(Sender: TObject);
begin
  FEditorFrame.DoRedo;
end;

procedure TMainForm.miEditCutClick(Sender: TObject);
begin
  FEditorFrame.DoCut;
end;

procedure TMainForm.miEditCopyClick(Sender: TObject);
begin
  FEditorFrame.DoCopy;
end;

procedure TMainForm.miEditPasteClick(Sender: TObject);
begin
  FEditorFrame.DoPaste;
end;

procedure TMainForm.miEditSelectAllClick(Sender: TObject);
begin
  FEditorFrame.DoSelectAll;
end;

procedure TMainForm.miEditFindClick(Sender: TObject);
begin
  FEditorFrame.ShowFindBar(False);
end;

procedure TMainForm.miEditReplaceClick(Sender: TObject);
begin
  FEditorFrame.ShowFindBar(True);
end;

procedure TMainForm.miRunExecuteClick(Sender: TObject);
var
  Opts: TPythonRunOptions;
  ScriptPath, WorkDir, ErrMsg, CodeStr: string;
begin
  if IsExecutionBusy or (not FEditorFrame.HasActiveTab) then
    Exit;
  if not EnsurePythonReady then
    Exit;

  if ConfigMgr.Config.AutoSaveBeforeRun then
    FEditorFrame.SaveActiveBeforeRun;

  FEditorFrame.ClearTraceHighlight;
  WaitAndFreePythonRunner;
  CleanupTempRunScript;

  ScriptPath := FEditorFrame.GetActiveFilePath;
  if (ScriptPath = '') or (not FileExists(ScriptPath)) or FEditorFrame.IsActiveTabLesson then
  begin
    CodeStr := FEditorFrame.GetActiveCode;
    FTempRunScriptPath := IncludeTrailingPathDelimiter(GetTempDir(False)) +
      'pytrainer_run_' + Copy(TGradingContract.GenerateRunTokenHex, 1, 12) + '.py';
    if not TGradingContract.WriteTextUtf8NoBom(FTempRunScriptPath, CodeStr, ErrMsg) then
    begin
      MessageDlg(ErrMsg, mtError, [mbOK], 0);
      FTempRunScriptPath := '';
      Exit;
    end;
    ScriptPath := FTempRunScriptPath;
    if DirectoryExists(FNavFrame.ProjectFolder) then
      WorkDir := FNavFrame.ProjectFolder
    else
      WorkDir := ExtractFileDir(ScriptPath);
  end
  else
    WorkDir := ExtractFileDir(ScriptPath);

  EnsureOutputPanelVisible;
  FOutputFrame.ActiveTabIndex := 0;
  FOutputFrame.ClearConsole;
  FOutputFrame.SetConsoleStatus(Tr('output.running', 'Menjalankan skrip Python...'), CLR_ACCENT_BLUE);
  FOutputFrame.SetStdinEnabled(True);
  FOutputFrame.AppendConsoleSystemLine(
    Format('>>> %s "%s"', [ExtractFileName(FActivePython.ExePath), ExtractFileName(ScriptPath)])
  );

  InitDefaultPythonRunOptions(Opts);
  Opts.PythonExePath := FActivePython.ExePath;
  Opts.ScriptPath := ScriptPath;
  Opts.WorkingDir := WorkDir;
  Opts.EnforceUtf8 := ConfigMgr.Config.Python.EnforceUtf8;
  Opts.UnbufferedIO := ConfigMgr.Config.Python.UnbufferedIO;
  Opts.MaxCaptureBytes := SizeInt(ConfigMgr.Config.Python.ConsoleMaxBufferKB) * 1024;
  Opts.MemoryLimitMB := ConfigMgr.Config.Grading.JobMemoryLimitMB;
  Opts.MaxActiveProcesses := ConfigMgr.Config.Grading.MaxActiveProcesses;

  SetStatusMessage(Tr('output.running', 'Menjalankan skrip Python...'));
  AudioMgr.PlaySfx(sfxRun);

  FPythonRunner := TPythonRunnerThread.Create(
    Opts, @HandlePythonOutput, @HandlePythonFinished, True
  );
  UpdateActionStates;
end;

procedure TMainForm.miRunVerifyClick(Sender: TObject);
var
  Lesson: TLessonInfo;
  CurrId, HarnessPath: string;
  TestCases: TTestCaseDefArray;
  Opts: TGradingRunOptions;
begin
  if IsExecutionBusy then
    Exit;

  if not FEditorFrame.GetActiveLesson(Lesson, CurrId) then
  begin
    MessageDlg(
      Tr('main.verify_requires_lesson',
        'Buka unit latihan dari panel Kurikulum terlebih dahulu untuk menjalankan verifikasi otomatis.'),
      mtInformation, [mbOK], 0
    );
    Exit;
  end;

  if not EnsurePythonReady then
    Exit;

  HarnessPath := ResolveHarnessScriptPath;
  if not FileExists(HarnessPath) then
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg(
      TrFmt('error.harness_missing', [HarnessPath],
        'Skrip test harness tidak ditemukan: ' + HarnessPath),
      mtError, [mbOK], 0
    );
    Exit;
  end;

  if ConfigMgr.Config.AutoSaveBeforeRun then
    FEditorFrame.SaveActiveBeforeRun;

  FEditorFrame.ClearTraceHighlight;
  TestCases := CurriculumRepo.GetTestCasesByLesson(Lesson.LessonId);

  EnsureOutputPanelVisible;
  WaitAndFreeGradingRunner;
  FOutputFrame.BeginGradingSession(Length(TestCases));

  InitDefaultGradingRunOptions(Opts);
  Opts.CurriculumId := CurrId;
  Opts.LessonId := Lesson.LessonId;
  Opts.UserCode := FEditorFrame.GetActiveCode;
  Opts.TestCases := TestCases;
  Opts.LessonDefaultTimeoutMs := Lesson.DefaultTimeoutMs;
  Opts.UnlockSolutionAfterAttempts := Lesson.UnlockSolutionAfterAttempts;
  Opts.PythonExePath := FActivePython.ExePath;
  Opts.HarnessScriptPath := HarnessPath;
  Opts.JobMemoryLimitMB := ConfigMgr.Config.Grading.JobMemoryLimitMB;
  Opts.MaxActiveProcesses := ConfigMgr.Config.Grading.MaxActiveProcesses;
  Opts.MaxRetainedAttempts := ConfigMgr.Config.Grading.MaxRetainedAttempts;
  Opts.PersistToDatabase := True;

  if Opts.LessonDefaultTimeoutMs <= 0 then
    Opts.LessonDefaultTimeoutMs := ConfigMgr.Config.Grading.DefaultTimeoutMs;

  SetStatusMessage(Tr('output.grading_running_preflight', 'Menjalankan verifikasi otomatis...'));
  AudioMgr.PlaySfx(sfxRun);

  FGradingRunner := TGradingRunnerThread.Create(
    Opts,
    @HandleGradingProgress,
    @HandleGradingStepResult,
    @HandleGradingCompleted,
    True
  );
  UpdateActionStates;
end;

procedure TMainForm.miRunTraceClick(Sender: TObject);
var
  HarnessPath: string;
  Opts: TTraceRunOptions;
begin
  if IsExecutionBusy or (not FEditorFrame.HasActiveTab) then
    Exit;
  if not EnsurePythonReady then
    Exit;

  HarnessPath := ResolveHarnessScriptPath;
  if not FileExists(HarnessPath) then
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg(
      TrFmt('error.harness_missing', [HarnessPath],
        'Skrip test harness tidak ditemukan: ' + HarnessPath),
      mtError, [mbOK], 0
    );
    Exit;
  end;

  if ConfigMgr.Config.AutoSaveBeforeRun then
    FEditorFrame.SaveActiveBeforeRun;

  FEditorFrame.ClearTraceHighlight;
  EnsureOutputPanelVisible;
  WaitAndFreeTraceRunner;
  FOutputFrame.BeginTraceSession(Tr('trace.recording', 'Merekam langkah eksekusi...'));

  InitDefaultTraceRunOptions(Opts);
  Opts.PythonExePath := FActivePython.ExePath;
  Opts.HarnessScriptPath := HarnessPath;
  Opts.UserCode := FEditorFrame.GetActiveCode;
  Opts.StdinLines := FOutputFrame.GetTraceStdinLines;
  Opts.MaxSteps := DEFAULT_TRACE_MAX_STEPS;
  Opts.TimeoutMs := ConfigMgr.Config.Grading.DefaultTimeoutMs;
  if Opts.TimeoutMs < DEFAULT_TRACE_TIMEOUT_MS then
    Opts.TimeoutMs := DEFAULT_TRACE_TIMEOUT_MS;
  Opts.JobMemoryLimitMB := ConfigMgr.Config.Grading.JobMemoryLimitMB;
  Opts.MaxActiveProcesses := ConfigMgr.Config.Grading.MaxActiveProcesses;
  Opts.MaxCaptureBytes := ConfigMgr.Config.Grading.MaxCaptureBytes;
  Opts.TempWorkspacePrefix := ConfigMgr.Config.Grading.TempWorkspacePrefix;

  SetStatusMessage(Tr('trace.recording', 'Merekam langkah eksekusi...'));
  AudioMgr.PlaySfx(sfxRun);

  FTraceRunner := TTraceRunnerThread.Create(
    Opts,
    @HandleTraceProgress,
    @HandleTraceCompleted,
    True
  );
  UpdateActionStates;
end;

procedure TMainForm.miRunStopClick(Sender: TObject);
begin
  if (FPythonRunner <> nil) and FPythonRunner.IsRunning then
  begin
    FPythonRunner.RequestStop;
    SetStatusMessage(Tr('status.stopping', 'Menghentikan proses...'));
  end;
  if (FGradingRunner <> nil) and FGradingRunner.IsRunning then
  begin
    FGradingRunner.RequestCancel;
    SetStatusMessage(Tr('status.stopping', 'Menghentikan evaluasi...'));
  end;
  if (FTraceRunner <> nil) and FTraceRunner.IsRunning then
  begin
    FTraceRunner.RequestCancel;
    SetStatusMessage(Tr('status.stopping', 'Menghentikan trace...'));
  end;
end;

procedure TMainForm.miRunClearConsoleClick(Sender: TObject);
begin
  FOutputFrame.ClearConsole;
end;

procedure TMainForm.btnTbPrevLessonClick(Sender: TObject);
begin
  OpenAdjacentLesson(False);
end;

procedure TMainForm.btnTbNextLessonClick(Sender: TObject);
begin
  OpenAdjacentLesson(True);
end;

procedure TMainForm.miViewNavPanelClick(Sender: TObject);
begin
  if Sender <> miViewNavPanel then
    miViewNavPanel.Checked := not miViewNavPanel.Checked;
  pnlLeft.Visible := miViewNavPanel.Checked;
  splLeft.Visible := miViewNavPanel.Checked;
end;

procedure TMainForm.miViewOutputPanelClick(Sender: TObject);
begin
  if Sender <> miViewOutputPanel then
    miViewOutputPanel.Checked := not miViewOutputPanel.Checked;
  pnlBottom.Visible := miViewOutputPanel.Checked;
  splBottom.Visible := miViewOutputPanel.Checked;
end;

procedure TMainForm.miViewAiPanelClick(Sender: TObject);
begin
  if Sender <> miViewAiPanel then
    miViewAiPanel.Checked := not miViewAiPanel.Checked;
  pnlRight.Visible := miViewAiPanel.Checked;
  splRight.Visible := miViewAiPanel.Checked;
end;

procedure TMainForm.miViewInstructionClick(Sender: TObject);
begin
  FEditorFrame.SetInstructionPanelVisible(miViewInstruction.Checked);
end;

procedure TMainForm.miAiExplainClick(Sender: TObject);
begin
  TriggerAiAction(aakExplain);
end;

procedure TMainForm.miAiFixErrorClick(Sender: TObject);
begin
  TriggerAiAction(aakFixError);
end;

procedure TMainForm.miAiHintFailedClick(Sender: TObject);
begin
  TriggerAiAction(aakHintFailed);
end;

procedure TMainForm.miAiExplainTraceClick(Sender: TObject);
begin
  TriggerAiAction(aakExplainTraceStep);
end;

procedure TMainForm.miAiVariationClick(Sender: TObject);
begin
  TriggerAiAction(aakVariation);
end;

procedure TMainForm.miAiRefactorClick(Sender: TObject);
begin
  TriggerAiAction(aakRefactor);
end;

procedure TMainForm.miAiGenCurriculumClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  OpenCurriculumEditorDialog(True);
end;

procedure TMainForm.miAiSettingsClick(Sender: TObject);
begin
  OpenSettingsDialog(3);
end;

procedure TMainForm.miToolsCurriculumEditorClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  OpenCurriculumEditorDialog(False);
end;

procedure TMainForm.miToolsDetectPythonClick(Sender: TObject);
begin
  DetectAndApplyPython(True);
end;

procedure TMainForm.miToolsSettingsClick(Sender: TObject);
begin
  OpenSettingsDialog(0);
end;

procedure TMainForm.miHelpAboutClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  MessageDlg(
    Format('%s v%s (%s)%s%sIDE pembelajaran Python 64-bit native Windows dengan Auto-Grading terisolasi (Windows Job Object), Time-Travel Execution Tracer, SQLite3 WAL, BASS Audio, dan Tutor AI multi-provider.',
      [APP_NAME, APP_VERSION, APP_PLATFORM_TAG, LineEnding, LineEnding]),
    mtInformation, [mbOK], 0
  );
end;

procedure TMainForm.tmrAutoSaveTimer(Sender: TObject);
begin
  { Simpan otomatis draf latihan yang sedang aktif secara senyap agar progres aman }
  if (FEditorFrame <> nil) and FEditorFrame.IsActiveTabLesson then
    FEditorFrame.SaveActiveTab(False);
end;

end.
