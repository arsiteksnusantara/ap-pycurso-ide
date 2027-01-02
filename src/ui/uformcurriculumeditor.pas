unit uFormCurriculumEditor;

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
  uAppTypes,
  uAiWorkerThread;

type
  TFormCurriculumEditor = class(TForm)
    btnAddChapter: TButton;
    btnAddLesson: TButton;
    btnAddTc: TButton;
    btnAiApply: TButton;
    btnAiGenerate: TButton;
    btnAiStop: TButton;
    btnClose: TButton;
    btnDeleteCurr: TButton;
    btnDeleteNode: TButton;
    btnDeleteTc: TButton;
    btnDupCurr: TButton;
    btnExportJson: TButton;
    btnGenTestsAi: TButton;
    btnGotoAiGen: TButton;
    btnImportJson: TButton;
    btnNewCurr: TButton;
    btnNodeDown: TButton;
    btnNodeUp: TButton;
    btnSave: TButton;
    btnTcDown: TButton;
    btnTcTemplate: TButton;
    btnTcUp: TButton;
    btnTcValidateJson: TButton;
    btnValidate: TButton;
    bvlTop1: TBevel;
    cbAiDifficulty: TComboBox;
    cbAiLang: TComboBox;
    cbAiProfile: TComboBox;
    cbAiScope: TComboBox;
    cbChapPrereq: TComboBox;
    cbCurrPolicy: TComboBox;
    cbCurricula: TComboBox;
    cbLesType: TComboBox;
    cbTcType: TComboBox;
    chkAiHidden: TCheckBox;
    chkAiHints: TCheckBox;
    chkLesRequired: TCheckBox;
    chkTcHidden: TCheckBox;
    chkTcRequired: TCheckBox;
    dlgOpenJson: TOpenDialog;
    dlgSaveJson: TSaveDialog;
    edtAiTopic: TEdit;
    edtChapId: TEdit;
    edtChapTitle: TEdit;
    edtCurrAuthor: TEdit;
    edtCurrId: TEdit;
    edtCurrTitle: TEdit;
    edtCurrVersion: TEdit;
    edtLesId: TEdit;
    edtLesTitle: TEdit;
    edtTcFailHint: TEdit;
    edtTcTitle: TEdit;
    fseChapMinRatio: TFloatSpinEdit;
    gbAiConfig: TGroupBox;
    gbChapterMeta: TGroupBox;
    gbCurrMeta: TGroupBox;
    lblAiChapters: TLabel;
    lblAiDifficulty: TLabel;
    lblAiGenStatus: TLabel;
    lblAiLang: TLabel;
    lblAiLessons: TLabel;
    lblAiNotes: TLabel;
    lblAiPreview: TLabel;
    lblAiProfile: TLabel;
    lblAiScope: TLabel;
    lblAiTopic: TLabel;
    lblChapId: TLabel;
    lblChapMinRatio: TLabel;
    lblChapPrereq: TLabel;
    lblChapSummary: TLabel;
    lblChapTitle: TLabel;
    lblCurrAuthor: TLabel;
    lblCurrDesc: TLabel;
    lblCurrId: TLabel;
    lblCurrPolicy: TLabel;
    lblCurrStats: TLabel;
    lblCurrTitle: TLabel;
    lblCurrVersion: TLabel;
    lblHint1: TLabel;
    lblHint2: TLabel;
    lblHint3: TLabel;
    lblLesId: TLabel;
    lblLesInstr: TLabel;
    lblLesTimeout: TLabel;
    lblLesTitle: TLabel;
    lblLesType: TLabel;
    lblLesUnlock: TLabel;
    lblSelectCurr: TLabel;
    lblSolutionCode: TLabel;
    lblStarterCode: TLabel;
    lblStatus: TLabel;
    lblTcConfig: TLabel;
    lblTcFailHint: TLabel;
    lblTcTimeout: TLabel;
    lblTcTitle: TLabel;
    lblTcType: TLabel;
    lblTcWeight: TLabel;
    lblTreeTitle: TLabel;
    lvTestCases: TListView;
    memAiNotes: TMemo;
    memAiPreview: TMemo;
    memChapSummary: TMemo;
    memCurrDesc: TMemo;
    memHint1: TMemo;
    memHint2: TMemo;
    memHint3: TMemo;
    memLesInstr: TMemo;
    memSolutionCode: TMemo;
    memStarterCode: TMemo;
    memTcConfigJson: TMemo;
    pcEditor: TPageControl;
    pcLesson: TPageControl;
    pnlBody: TPanel;
    pnlFooter: TPanel;
    pnlLeftTree: TPanel;
    pnlLessonTop: TPanel;
    pnlSolutionHost: TPanel;
    pnlStarterHost: TPanel;
    pnlTcDetail: TPanel;
    pnlTcTop: TPanel;
    pnlTopBar: TPanel;
    pnlTreeHeader: TPanel;
    seAiChapters: TSpinEdit;
    seAiLessons: TSpinEdit;
    seLesTimeout: TSpinEdit;
    seLesUnlockAfter: TSpinEdit;
    seTcTimeout: TSpinEdit;
    seTcWeight: TSpinEdit;
    splLessonCode: TSplitter;
    splMain: TSplitter;
    tsAiGenerator: TTabSheet;
    tsChapter: TTabSheet;
    tsCurriculum: TTabSheet;
    tsLesson: TTabSheet;
    tsLessonCode: TTabSheet;
    tsLessonHints: TTabSheet;
    tsLessonInfo: TTabSheet;
    tsLessonTests: TTabSheet;
    tvStructure: TTreeView;

    procedure btnAddChapterClick(Sender: TObject);
    procedure btnAddLessonClick(Sender: TObject);
    procedure btnAddTcClick(Sender: TObject);
    procedure btnAiApplyClick(Sender: TObject);
    procedure btnAiGenerateClick(Sender: TObject);
    procedure btnAiStopClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure btnDeleteCurrClick(Sender: TObject);
    procedure btnDeleteNodeClick(Sender: TObject);
    procedure btnDeleteTcClick(Sender: TObject);
    procedure btnDupCurrClick(Sender: TObject);
    procedure btnExportJsonClick(Sender: TObject);
    procedure btnGenTestsAiClick(Sender: TObject);
    procedure btnGotoAiGenClick(Sender: TObject);
    procedure btnImportJsonClick(Sender: TObject);
    procedure btnNewCurrClick(Sender: TObject);
    procedure btnNodeDownClick(Sender: TObject);
    procedure btnNodeUpClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnTcDownClick(Sender: TObject);
    procedure btnTcTemplateClick(Sender: TObject);
    procedure btnTcUpClick(Sender: TObject);
    procedure btnTcValidateJsonClick(Sender: TObject);
    procedure btnValidateClick(Sender: TObject);
    procedure cbAiScopeChange(Sender: TObject);
    procedure cbCurriculaChange(Sender: TObject);
    procedure cbTcTypeChange(Sender: TObject);
    procedure ChapterFieldChanged(Sender: TObject);
    procedure CurrFieldChanged(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure LessonFieldChanged(Sender: TObject);
    procedure LessonHintsChanged(Sender: TObject);
    procedure lvTestCasesSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure TestCaseFieldChanged(Sender: TObject);
    procedure tvStructureSelectionChanged(Sender: TObject);
  private
    type
      TStructNodeKind = (snkRoot, snkChapter, snkLesson);
      TStructNodeRef = record
        Kind: TStructNodeKind;
        ChapterIdx: Integer;
        LessonIdx: Integer;
      end;
  private
    FCurricula: TCurriculumInfoArray;
    FBundle: TCurriculumBundle;
    FNodeRefs: array of TStructNodeRef;
    FPrereqChapterIds: array of string;

    FSelChapterIdx: Integer;
    FSelLessonIdx: Integer;
    FSelTestIdx: Integer;
    FLastComboIdx: Integer;
    FModified: Boolean;
    FHasSavedChanges: Boolean;
    FLoadingUI: Boolean;

    FAiProfiles: TAiProfileArray;
    FAiWorker: TAiWorkerThread;
    FAiRawOutput: string;
    FAiGenScope: TCurriculumGenScope;

    procedure PopulateStaticCombos;
    procedure ReloadAiProfilesCombo;
    procedure ApplyLocalization;

    procedure ReloadCurriculaCatalog(const ASelectCurriculumId: string);
    procedure LoadBundleIntoEditor(const ACurriculumId: string);
    procedure CreateNewEmptyBundle;

    function AddNodeRef(AKind: TStructNodeKind; AChIdx, ALesIdx: Integer): Pointer;
    function TryGetNodeRef(ANode: TTreeNode; out ARef: TStructNodeRef): Boolean; inline;
    procedure RebuildStructureTree(ASelKind: TStructNodeKind;
      ASelChIdx: Integer = -1; ASelLesIdx: Integer = -1);
    procedure SelectTreeNode(AKind: TStructNodeKind;
      AChIdx: Integer = -1; ALesIdx: Integer = -1);

    procedure DisplayCurriculumMeta;
    procedure DisplayChapterDetails(AChIdx: Integer);
    procedure DisplayLessonDetails(AChIdx, ALesIdx: Integer);
    procedure RefreshTestCaseList(ASelectIdx: Integer);
    procedure DisplayTestCaseDetails(ATcIdx: Integer);
    procedure UpdateCurriculumStatsLabel;
    procedure UpdateEditorButtons;

    procedure SaveCurriculumMetaFromUi;
    procedure SaveChapterFromUi;
    procedure SaveLessonFromUi;
    procedure SaveLessonHintsFromUi;
    procedure SaveTestCaseFromUi;
    procedure FlushActiveEditorsToBundle;

    procedure MarkModified;
    procedure SetStatus(const AText: string; AColor: TColor = clGrayText);
    function ConfirmDiscardChanges: Boolean;

    function GetIsAiBusy: Boolean; inline;
    procedure SetAiBusyState(ABusy: Boolean);
    procedure WaitAndFreeAiWorker;
    procedure HandleAiChunk(const AChunk: string);
    procedure HandleAiCompleted(const AFullText: string; ACancelled: Boolean);
    procedure HandleAiError(AHttpStatus: Integer; const AErrorMessage: string);
  public
    { Membuka dialog Editor Kurikulum; mengembalikan True bila ada perubahan disimpan ke DB. }
    function ExecuteDialog(const AInitialCurriculumId: string = '';
      AOpenAiTab: Boolean = False): Boolean;

    property HasSavedChanges: Boolean read FHasSavedChanges;
    property SelectedCurriculumId: string read FBundle.Info.CurriculumId;
  end;

var
  FormCurriculumEditor: TFormCurriculumEditor;

implementation

{$R *.lfm}

uses
  fpjson,
  jsonparser,
  uLocalization,
  uConfigManager,
  uAudioManager,
  uCurriculumRepo,
  uAiContextBuilder,
  uCurriculumAiParser;

function NormalizeMemoText(const AStr: string): string;
begin
  Result := StringReplace(AStr, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

function WriteTextUtf8NoBom(const AFilePath, AText: string): Boolean;
var
  DirPath: string;
  Utf8Data: UTF8String;
  FS: TFileStream;
begin
  Result := False;
  try
    DirPath := ExtractFileDir(AFilePath);
    if (DirPath <> '') and (not DirectoryExists(DirPath)) then
      ForceDirectories(DirPath);

    Utf8Data := UTF8String(AText);
    FS := TFileStream.Create(AFilePath, fmCreate or fmShareDenyWrite);
    try
      if Length(Utf8Data) > 0 then
        FS.WriteBuffer(Utf8Data[1], Length(Utf8Data));
    finally
      FS.Free;
    end;
    Result := True;
  except
    Result := False;
  end;
end;

{ TFormCurriculumEditor }

procedure TFormCurriculumEditor.FormCreate(Sender: TObject);
begin
  Width := DEFAULT_CURR_EDITOR_W;
  Height := DEFAULT_CURR_EDITOR_H;
  Constraints.MinWidth := MIN_CURR_EDITOR_W;
  Constraints.MinHeight := MIN_CURR_EDITOR_H;

  FCurricula := nil;
  FBundle := Default(TCurriculumBundle);
  FNodeRefs := nil;
  FPrereqChapterIds := nil;
  FSelChapterIdx := -1;
  FSelLessonIdx := -1;
  FSelTestIdx := -1;
  FLastComboIdx := -1;
  FModified := False;
  FHasSavedChanges := False;
  FLoadingUI := False;
  FAiProfiles := nil;
  FAiWorker := nil;
  FAiRawOutput := '';
  FAiGenScope := cgsFullCurriculum;

  PopulateStaticCombos;
  ReloadAiProfilesCombo;
  ApplyLocalization;
  SetAiBusyState(False);

  WindowState:=wsMaximized;
end;

procedure TFormCurriculumEditor.FormDestroy(Sender: TObject);
begin
  WaitAndFreeAiWorker;
  FCurricula := nil;
  FNodeRefs := nil;
  FPrereqChapterIds := nil;
  FAiProfiles := nil;
end;

procedure TFormCurriculumEditor.FormCloseQuery(Sender: TObject;
  var CanClose: Boolean);
begin
  CanClose := False;

  if GetIsAiBusy then
  begin
    if MessageDlg(
      Tr('curr_editor.confirm_close_ai_busy',
        'Proses generasi kurikulum AI masih berjalan. Hentikan dan tutup editor?'),
      mtConfirmation, [mbYes, mbNo], 0
    ) <> mrYes then
      Exit;
    WaitAndFreeAiWorker;
  end;

  if not ConfirmDiscardChanges then
    Exit;

  CanClose := True;
end;

procedure TFormCurriculumEditor.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = Ord('S')) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    btnSaveClick(Sender);
  end
  else if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    if GetIsAiBusy then
      btnAiStopClick(Sender)
    else
      Close;
  end;
end;

procedure TFormCurriculumEditor.PopulateStaticCombos;
begin
  cbCurrPolicy.Items.BeginUpdate;
  try
    cbCurrPolicy.Items.Clear;
    cbCurrPolicy.Items.Add(Tr('settings.policy_free', 'Bebas (Semua Bab Terbuka)'));
    cbCurrPolicy.Items.Add(Tr('settings.policy_prerequisite', 'Berjenjang (Prasyarat Bab)'));
  finally
    cbCurrPolicy.Items.EndUpdate;
  end;

  cbLesType.Items.BeginUpdate;
  try
    cbLesType.Items.Clear;
    cbLesType.Items.Add('reading');
    cbLesType.Items.Add('exercise');
    cbLesType.Items.Add('challenge');
  finally
    cbLesType.Items.EndUpdate;
  end;

  cbTcType.Items.BeginUpdate;
  try
    cbTcType.Items.Clear;
    cbTcType.Items.Add(TEST_TYPE_OUTPUT_MATCH);
    cbTcType.Items.Add(TEST_TYPE_IO_SIM);
    cbTcType.Items.Add(TEST_TYPE_UNIT_TEST);
    cbTcType.Items.Add(TEST_TYPE_AST_CHECK);
  finally
    cbTcType.Items.EndUpdate;
  end;

  cbAiScope.Items.BeginUpdate;
  try
    cbAiScope.Items.Clear;
    cbAiScope.Items.Add(Tr('curr_editor.scope_full', 'Kurikulum Lengkap'));
    cbAiScope.Items.Add(Tr('curr_editor.scope_chapter', 'Tambah 1 Bab Baru'));
    cbAiScope.Items.Add(Tr('curr_editor.scope_lesson', 'Tambah 1 Latihan Baru'));
    cbAiScope.Items.Add(Tr('curr_editor.scope_tests', 'Kasus Uji Latihan Aktif'));
    cbAiScope.ItemIndex := 0;
  finally
    cbAiScope.Items.EndUpdate;
  end;

  cbAiLang.Items.BeginUpdate;
  try
    cbAiLang.Items.Clear;
    cbAiLang.Items.Add('Bahasa Indonesia (id)');
    cbAiLang.Items.Add('English (en)');
    if SameText(ConfigMgr.Config.Language, 'en') then
      cbAiLang.ItemIndex := 1
    else
      cbAiLang.ItemIndex := 0;
  finally
    cbAiLang.Items.EndUpdate;
  end;

  cbAiDifficulty.Items.BeginUpdate;
  try
    cbAiDifficulty.Items.Clear;
    cbAiDifficulty.Items.Add(Tr('curr_editor.level_beginner', 'Pemula (Beginner)'));
    cbAiDifficulty.Items.Add(Tr('curr_editor.level_intermediate', 'Menengah (Intermediate)'));
    cbAiDifficulty.Items.Add(Tr('curr_editor.level_advanced', 'Mahir (Advanced)'));
    cbAiDifficulty.ItemIndex := 0;
  finally
    cbAiDifficulty.Items.EndUpdate;
  end;
end;

procedure TFormCurriculumEditor.ReloadAiProfilesCombo;
var
  I, ActiveIdx: Integer;
  ActiveId, LabelStr: string;
begin
  FAiProfiles := ConfigMgr.AiProfiles;
  ActiveId := ConfigMgr.Config.AI.ActiveProfileId;
  ActiveIdx := -1;

  cbAiProfile.Items.BeginUpdate;
  try
    cbAiProfile.Items.Clear;
    for I := 0 to High(FAiProfiles) do
    begin
      LabelStr := FAiProfiles[I].DisplayName;
      if Trim(LabelStr) = '' then
        LabelStr := FAiProfiles[I].ProfileId;
      cbAiProfile.Items.Add(LabelStr);
      if SameText(FAiProfiles[I].ProfileId, ActiveId) then
        ActiveIdx := I;
    end;
  finally
    cbAiProfile.Items.EndUpdate;
  end;

  if (ActiveIdx < 0) and (cbAiProfile.Items.Count > 0) then
    ActiveIdx := 0;
  cbAiProfile.ItemIndex := ActiveIdx;
end;

procedure TFormCurriculumEditor.ApplyLocalization;
begin
  Caption := Tr('curr_editor.title', 'Editor Kurikulum (Manual & Generator AI)');

  lblSelectCurr.Caption := Tr('curr_editor.select_curr', 'Kurikulum:');
  btnNewCurr.Caption := Tr('curr_editor.new_curr', '+ Baru');
  btnDupCurr.Caption := Tr('curr_editor.dup_curr', 'Duplikat');
  btnDeleteCurr.Caption := Tr('common.delete', 'Hapus');
  btnImportJson.Caption := Tr('curr_editor.import_json', 'Impor JSON...');
  btnExportJson.Caption := Tr('curr_editor.export_json', 'Ekspor JSON...');
  btnGotoAiGen.Caption := Tr('curr_editor.goto_ai', #$E2#$98#$85' Generator AI...');

  lblTreeTitle.Caption := Tr('curr_editor.tree_title', 'Struktur Bab & Latihan');
  btnAddChapter.Caption := Tr('curr_editor.add_chapter', '+ Bab');
  btnAddLesson.Caption := Tr('curr_editor.add_lesson', '+ Latihan');
  btnDeleteNode.Caption := Tr('common.delete', 'Hapus');

  tsCurriculum.Caption := Tr('curr_editor.tab_meta', 'Metadata Kurikulum');
  tsChapter.Caption := Tr('curr_editor.tab_chapter', 'Detail Bab');
  tsLesson.Caption := Tr('curr_editor.tab_lesson', 'Detail Latihan');
  tsAiGenerator.Caption := Tr('curr_editor.tab_ai', 'Generator AI');

  tsLessonInfo.Caption := Tr('curr_editor.tab_lesson_info', 'Info & Instruksi');
  tsLessonCode.Caption := Tr('curr_editor.tab_lesson_code', 'Kode Awal & Solusi');
  tsLessonHints.Caption := Tr('curr_editor.tab_lesson_hints', 'Petunjuk (1-3)');
  tsLessonTests.Caption := Tr('curr_editor.tab_lesson_tests', 'Kasus Uji');

  btnValidate.Caption := Tr('curr_editor.validate_btn', 'Validasi Draf');
  btnSave.Caption := Tr('curr_editor.save_db_btn', 'Simpan ke Database');
  btnClose.Caption := Tr('common.close', 'Tutup');

  dlgOpenJson.Filter := CURR_EXPORT_FILE_FILTER;
  dlgSaveJson.Filter := CURR_EXPORT_FILE_FILTER;
end;

function TFormCurriculumEditor.AddNodeRef(AKind: TStructNodeKind;
  AChIdx, ALesIdx: Integer): Pointer;
var
  Idx: Integer;
begin
  Idx := Length(FNodeRefs);
  SetLength(FNodeRefs, Idx + 1);
  FNodeRefs[Idx].Kind := AKind;
  FNodeRefs[Idx].ChapterIdx := AChIdx;
  FNodeRefs[Idx].LessonIdx := ALesIdx;
  Result := Pointer(PtrInt(Idx + 1));
end;

function TFormCurriculumEditor.TryGetNodeRef(ANode: TTreeNode;
  out ARef: TStructNodeRef): Boolean;
var
  Idx: PtrInt;
begin
  Result := False;
  ARef := Default(TStructNodeRef);
  if (ANode = nil) or (ANode.Data = nil) then
    Exit;

  Idx := PtrInt(ANode.Data) - 1;
  if (Idx >= 0) and (Idx <= High(FNodeRefs)) then
  begin
    ARef := FNodeRefs[Idx];
    Result := True;
  end;
end;

procedure TFormCurriculumEditor.ReloadCurriculaCatalog(
  const ASelectCurriculumId: string);
var
  I, SelIdx: Integer;
  TargetId: string;
begin
  FCurricula := CurriculumRepo.GetAllCurricula;
  TargetId := Trim(ASelectCurriculumId);
  if TargetId = '' then
    TargetId := Trim(FBundle.Info.CurriculumId);

  FLoadingUI := True;
  try
    cbCurricula.Items.BeginUpdate;
    try
      cbCurricula.Items.Clear;
      SelIdx := -1;
      for I := 0 to High(FCurricula) do
      begin
        cbCurricula.Items.Add(Format('%s [%s]',
          [FCurricula[I].Title, FCurricula[I].CurriculumId]));
        if (TargetId <> '') and SameText(FCurricula[I].CurriculumId, TargetId) then
          SelIdx := I;
      end;
    finally
      cbCurricula.Items.EndUpdate;
    end;

    if (SelIdx < 0) and (Length(FCurricula) > 0) then
      SelIdx := 0;

    cbCurricula.ItemIndex := SelIdx;
    FLastComboIdx := SelIdx;
  finally
    FLoadingUI := False;
  end;

  if (cbCurricula.ItemIndex >= 0) and (cbCurricula.ItemIndex <= High(FCurricula)) then
    LoadBundleIntoEditor(FCurricula[cbCurricula.ItemIndex].CurriculumId)
  else
    CreateNewEmptyBundle;
end;

procedure TFormCurriculumEditor.LoadBundleIntoEditor(const ACurriculumId: string);
begin
  if not CurriculumRepo.LoadCurriculumBundle(ACurriculumId, FBundle) then
  begin
    CreateNewEmptyBundle;
    SetStatus(CurriculumRepo.LastError, CLR_FAIL_BADGE);
    Exit;
  end;

  FModified := False;
  FSelChapterIdx := -1;
  FSelLessonIdx := -1;
  FSelTestIdx := -1;

  RebuildStructureTree(snkRoot);
  DisplayCurriculumMeta;
  pcEditor.ActivePage := tsCurriculum;
  SetStatus(Tr('curr_editor.loaded_ok', 'Kurikulum dimuat.'), CLR_TEXT_MUTED);
end;

procedure TFormCurriculumEditor.CreateNewEmptyBundle;
var
  NewId: string;
begin
  FBundle := Default(TCurriculumBundle);
  NewId := CurriculumRepo.GenerateUniqueCurriculumId('kurikulum_baru');
  InitDefaultCurriculumInfo(FBundle.Info, NewId);
  FBundle.Info.Title := Tr('curr_editor.default_curr_title', 'Kurikulum Python Baru');
  FBundle.Info.Author := 'Instruktur';

  SetLength(FBundle.Chapters, 1);
  InitDefaultChapterDraft(FBundle.Chapters[0], NewId, 1);
  FBundle.Chapters[0].Info.ChapterId := NewId + '_' + CURR_ID_PREFIX_CHAPTER + '1';
  FBundle.Chapters[0].Info.Title := Tr('curr_editor.default_chapter_title', 'Bab 1: Pengenalan');

  SetLength(FBundle.Chapters[0].Lessons, 1);
  InitDefaultLessonDraft(FBundle.Chapters[0].Lessons[0], FBundle.Chapters[0].Info.ChapterId, 1);
  FBundle.Chapters[0].Lessons[0].Info.LessonId := NewId + '_' + CURR_ID_PREFIX_LESSON + '1_1';
  FBundle.Chapters[0].Lessons[0].Info.Title := Tr('curr_editor.default_lesson_title', 'Latihan 1: Halo Dunia');
  FBundle.Chapters[0].Lessons[0].Info.InstructionMd := 'Tulis program Python yang mencetak `Halo Python`.';
  FBundle.Chapters[0].Lessons[0].Info.StarterCode := '# Tulis kode Anda di sini' + LineEnding;
  FBundle.Chapters[0].Lessons[0].Info.SolutionCode := 'print("Halo Python")' + LineEnding;

  SetLength(FBundle.Chapters[0].Lessons[0].TestCases, 1);
  InitDefaultTestCaseDef(FBundle.Chapters[0].Lessons[0].TestCases[0],
    FBundle.Chapters[0].Lessons[0].Info.LessonId, 1);
  FBundle.Chapters[0].Lessons[0].TestCases[0].TestCaseId :=
    FBundle.Chapters[0].Lessons[0].Info.LessonId + '_' + CURR_ID_PREFIX_TEST + '1';
  FBundle.Chapters[0].Lessons[0].TestCases[0].Title := 'Output Halo Python';
  FBundle.Chapters[0].Lessons[0].TestCases[0].ConfigJson :=
    '{"expected_stdout": "Halo Python", "strip_trailing_whitespace": true}';

  FModified := True;
  FSelChapterIdx := -1;
  FSelLessonIdx := -1;
  FSelTestIdx := -1;

  FLoadingUI := True;
  try
    cbCurricula.ItemIndex := -1;
    FLastComboIdx := -1;
  finally
    FLoadingUI := False;
  end;

  RebuildStructureTree(snkRoot);
  DisplayCurriculumMeta;
  pcEditor.ActivePage := tsCurriculum;
  SetStatus(Tr('curr_editor.new_draft_ready', 'Draf kurikulum baru siap disunting.'), CLR_ACCENT_BLUE);
end;

procedure TFormCurriculumEditor.RebuildStructureTree(ASelKind: TStructNodeKind;
  ASelChIdx: Integer; ASelLesIdx: Integer);
var
  RootNode, ChNode, LesNode, TargetNode: TTreeNode;
  I, J: Integer;
  RootTitle, ChTitle, LesTitle: string;
begin
  FLoadingUI := True;
  try
    TargetNode := nil;
    tvStructure.Items.BeginUpdate;
    try
      tvStructure.Items.Clear;
      FNodeRefs := nil;

      RootTitle := Trim(FBundle.Info.Title);
      if RootTitle = '' then
        RootTitle := '(Tanpa Judul)';
      RootNode := tvStructure.Items.AddObject(nil, RootTitle, AddNodeRef(snkRoot, -1, -1));
      if ASelKind = snkRoot then
        TargetNode := RootNode;

      for I := 0 to High(FBundle.Chapters) do
      begin
        ChTitle := Trim(FBundle.Chapters[I].Info.Title);
        if ChTitle = '' then
          ChTitle := Format('Bab %d', [I + 1]);
        ChNode := tvStructure.Items.AddChildObject(
          RootNode,
          Format('%d. %s', [I + 1, ChTitle]),
          AddNodeRef(snkChapter, I, -1)
        );
        if (ASelKind = snkChapter) and (ASelChIdx = I) then
          TargetNode := ChNode;

        for J := 0 to High(FBundle.Chapters[I].Lessons) do
        begin
          LesTitle := Trim(FBundle.Chapters[I].Lessons[J].Info.Title);
          if LesTitle = '' then
            LesTitle := Format('Latihan %d', [J + 1]);
          LesNode := tvStructure.Items.AddChildObject(
            ChNode,
            Format('%d.%d %s', [I + 1, J + 1, LesTitle]),
            AddNodeRef(snkLesson, I, J)
          );
          if (ASelKind = snkLesson) and (ASelChIdx = I) and (ASelLesIdx = J) then
            TargetNode := LesNode;
        end;

        ChNode.Expanded := True;
      end;

      RootNode.Expanded := True;
      if TargetNode = nil then
        TargetNode := RootNode;

      tvStructure.Selected := TargetNode;
      TargetNode.MakeVisible;
    finally
      tvStructure.Items.EndUpdate;
    end;
  finally
    FLoadingUI := False;
  end;

  UpdateCurriculumStatsLabel;
  UpdateEditorButtons;
end;

procedure TFormCurriculumEditor.SelectTreeNode(AKind: TStructNodeKind;
  AChIdx: Integer; ALesIdx: Integer);
var
  Node: TTreeNode;
  Ref: TStructNodeRef;
begin
  Node := tvStructure.Items.GetFirstNode;
  while Node <> nil do
  begin
    if TryGetNodeRef(Node, Ref) and (Ref.Kind = AKind) and
       (Ref.ChapterIdx = AChIdx) and (Ref.LessonIdx = ALesIdx) then
    begin
      tvStructure.Selected := Node;
      Node.MakeVisible;
      Exit;
    end;
    Node := Node.GetNext;
  end;
end;

procedure TFormCurriculumEditor.UpdateCurriculumStatsLabel;
var
  ChCount, LesCount, TcCount, I, J: Integer;
begin
  ChCount := Length(FBundle.Chapters);
  LesCount := 0;
  TcCount := 0;
  for I := 0 to High(FBundle.Chapters) do
  begin
    Inc(LesCount, Length(FBundle.Chapters[I].Lessons));
    for J := 0 to High(FBundle.Chapters[I].Lessons) do
      Inc(TcCount, Length(FBundle.Chapters[I].Lessons[J].TestCases));
  end;

  lblCurrStats.Caption := Format('Ringkasan: %d bab, %d latihan, %d kasus uji.',
    [ChCount, LesCount, TcCount]);
end;

procedure TFormCurriculumEditor.UpdateEditorButtons;
var
  HasCh, HasLes, HasTc, Busy: Boolean;
begin
  Busy := GetIsAiBusy;
  HasCh := (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters));
  HasLes := HasCh and (FSelLessonIdx >= 0) and
            (FSelLessonIdx <= High(FBundle.Chapters[FSelChapterIdx].Lessons));
  HasTc := HasLes and (FSelTestIdx >= 0) and
           (FSelTestIdx <= High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases));

  btnAddLesson.Enabled := HasCh and (not Busy);
  btnDeleteNode.Enabled := (HasCh or HasLes) and (not Busy);
  btnNodeUp.Enabled := (HasCh or HasLes) and (not Busy);
  btnNodeDown.Enabled := (HasCh or HasLes) and (not Busy);

  btnAddTc.Enabled := HasLes and (not Busy);
  btnDeleteTc.Enabled := HasTc and (not Busy);
  btnTcUp.Enabled := HasTc and (FSelTestIdx > 0) and (not Busy);
  btnTcDown.Enabled := HasTc and
    (FSelTestIdx < High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases)) and
    (not Busy);
  btnGenTestsAi.Enabled := HasLes and (not Busy);

  btnDeleteCurr.Enabled := (cbCurricula.ItemIndex >= 0) and (Length(FCurricula) > 1) and (not Busy);
  btnDupCurr.Enabled := (cbCurricula.ItemIndex >= 0) and (not Busy);
  btnSave.Enabled := not Busy;
  btnValidate.Enabled := not Busy;
end;

procedure TFormCurriculumEditor.DisplayCurriculumMeta;
begin
  FLoadingUI := True;
  try
    edtCurrId.Text := FBundle.Info.CurriculumId;
    edtCurrVersion.Text := FBundle.Info.Version;
    edtCurrTitle.Text := FBundle.Info.Title;
    edtCurrAuthor.Text := FBundle.Info.Author;
    if FBundle.Info.AccessPolicy = apPrerequisite then
      cbCurrPolicy.ItemIndex := 1
    else
      cbCurrPolicy.ItemIndex := 0;
    memCurrDesc.Text := FBundle.Info.Description;
  finally
    FLoadingUI := False;
  end;
  UpdateCurriculumStatsLabel;
end;

procedure TFormCurriculumEditor.DisplayChapterDetails(AChIdx: Integer);
var
  I, SelPrereqIdx: Integer;
  Ch: TChapterInfo;
begin
  if (AChIdx < 0) or (AChIdx > High(FBundle.Chapters)) then
    Exit;

  FLoadingUI := True;
  try
    Ch := FBundle.Chapters[AChIdx].Info;
    edtChapId.Text := Ch.ChapterId;
    edtChapTitle.Text := Ch.Title;
    fseChapMinRatio.Value := Ch.MinPassRatio;
    memChapSummary.Text := Ch.Summary;

    cbChapPrereq.Items.BeginUpdate;
    try
      cbChapPrereq.Items.Clear;
      SetLength(FPrereqChapterIds, Length(FBundle.Chapters));
      cbChapPrereq.Items.Add(Tr('curr_editor.no_prereq', '(Tidak ada prasyarat)'));
      FPrereqChapterIds[0] := '';

      SelPrereqIdx := 0;
      for I := 0 to High(FBundle.Chapters) do
      begin
        if I = AChIdx then
          Continue;
        if cbChapPrereq.Items.Count >= Length(FPrereqChapterIds) then
          SetLength(FPrereqChapterIds, cbChapPrereq.Items.Count + 1);
        FPrereqChapterIds[cbChapPrereq.Items.Count] := FBundle.Chapters[I].Info.ChapterId;
        cbChapPrereq.Items.Add(Format('%d. %s', [I + 1, FBundle.Chapters[I].Info.Title]));
        if SameText(FBundle.Chapters[I].Info.ChapterId, Ch.PrerequisiteChapterId) then
          SelPrereqIdx := cbChapPrereq.Items.Count - 1;
      end;
      SetLength(FPrereqChapterIds, cbChapPrereq.Items.Count);
      cbChapPrereq.ItemIndex := SelPrereqIdx;
    finally
      cbChapPrereq.Items.EndUpdate;
    end;
  finally
    FLoadingUI := False;
  end;
end;

procedure TFormCurriculumEditor.DisplayLessonDetails(AChIdx, ALesIdx: Integer);
var
  Les: TLessonDraft;
  I: Integer;
begin
  if (AChIdx < 0) or (AChIdx > High(FBundle.Chapters)) or
     (ALesIdx < 0) or (ALesIdx > High(FBundle.Chapters[AChIdx].Lessons)) then
    Exit;

  FLoadingUI := True;
  try
    Les := FBundle.Chapters[AChIdx].Lessons[ALesIdx];
    edtLesId.Text := Les.Info.LessonId;
    edtLesTitle.Text := Les.Info.Title;
    case Les.Info.LessonType of
      ltReading:   cbLesType.ItemIndex := 0;
      ltChallenge: cbLesType.ItemIndex := 2;
    else
      cbLesType.ItemIndex := 1;
    end;
    chkLesRequired.Checked := Les.Info.IsRequired;
    seLesTimeout.Value := Les.Info.DefaultTimeoutMs;
    seLesUnlockAfter.Value := Les.Info.UnlockSolutionAfterAttempts;

    memLesInstr.Text := Les.Info.InstructionMd;
    memStarterCode.Text := Les.Info.StarterCode;
    memSolutionCode.Text := Les.Info.SolutionCode;

    memHint1.Clear;
    memHint2.Clear;
    memHint3.Clear;
    for I := 0 to High(Les.Hints) do
    begin
      case Les.Hints[I].HintLevel of
        1: memHint1.Text := Les.Hints[I].HintText;
        2: memHint2.Text := Les.Hints[I].HintText;
        3: memHint3.Text := Les.Hints[I].HintText;
      end;
    end;
  finally
    FLoadingUI := False;
  end;

  RefreshTestCaseList(0);
end;

procedure TFormCurriculumEditor.RefreshTestCaseList(ASelectIdx: Integer);
var
  I, TargetIdx: Integer;
  Item: TListItem;
  TC: TTestCaseDef;
begin
  FLoadingUI := True;
  try
    lvTestCases.Items.BeginUpdate;
    try
      lvTestCases.Items.Clear;
      if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) or
         (FSelLessonIdx < 0) or (FSelLessonIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
      begin
        FSelTestIdx := -1;
        DisplayTestCaseDetails(-1);
        Exit;
      end;

      for I := 0 to High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases) do
      begin
        TC := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[I];
        Item := lvTestCases.Items.Add;
        Item.Caption := IntToStr(I + 1);
        Item.SubItems.Add(TC.Title);
        Item.SubItems.Add(TestTypeToStr(TC.TestType));
        if TC.IsHidden then Item.SubItems.Add('Ya') else Item.SubItems.Add('Tidak');
        if TC.IsRequired then Item.SubItems.Add('Ya') else Item.SubItems.Add('Tidak');
        Item.SubItems.Add(IntToStr(TC.Weight));
      end;
    finally
      lvTestCases.Items.EndUpdate;
    end;

    if lvTestCases.Items.Count = 0 then
    begin
      FSelTestIdx := -1;
      DisplayTestCaseDetails(-1);
      Exit;
    end;

    TargetIdx := ASelectIdx;
    if (TargetIdx < 0) or (TargetIdx >= lvTestCases.Items.Count) then
      TargetIdx := 0;

    FSelTestIdx := TargetIdx;
    lvTestCases.ItemIndex := TargetIdx;
    DisplayTestCaseDetails(TargetIdx);
  finally
    FLoadingUI := False;
  end;

  UpdateEditorButtons;
end;

procedure TFormCurriculumEditor.DisplayTestCaseDetails(ATcIdx: Integer);
var
  HasItem: Boolean;
  TC: TTestCaseDef;
begin
  FLoadingUI := True;
  try
    HasItem := (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters)) and
               (FSelLessonIdx >= 0) and (FSelLessonIdx <= High(FBundle.Chapters[FSelChapterIdx].Lessons)) and
               (ATcIdx >= 0) and (ATcIdx <= High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases));

    edtTcTitle.Enabled := HasItem;
    cbTcType.Enabled := HasItem;
    btnTcTemplate.Enabled := HasItem;
    seTcWeight.Enabled := HasItem;
    seTcTimeout.Enabled := HasItem;
    chkTcHidden.Enabled := HasItem;
    chkTcRequired.Enabled := HasItem;
    edtTcFailHint.Enabled := HasItem;
    btnTcValidateJson.Enabled := HasItem;
    memTcConfigJson.Enabled := HasItem;

    if not HasItem then
    begin
      edtTcTitle.Text := '';
      cbTcType.ItemIndex := -1;
      seTcWeight.Value := DEFAULT_CURR_TEST_WEIGHT;
      seTcTimeout.Value := 0;
      chkTcHidden.Checked := False;
      chkTcRequired.Checked := True;
      edtTcFailHint.Text := '';
      memTcConfigJson.Clear;
      Exit;
    end;

    TC := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[ATcIdx];
    edtTcTitle.Text := TC.Title;
    case TC.TestType of
      ttIoSim:    cbTcType.ItemIndex := 1;
      ttUnitTest: cbTcType.ItemIndex := 2;
      ttAstCheck: cbTcType.ItemIndex := 3;
    else
      cbTcType.ItemIndex := 0;
    end;
    seTcWeight.Value := TC.Weight;
    seTcTimeout.Value := TC.TimeoutMs;
    chkTcHidden.Checked := TC.IsHidden;
    chkTcRequired.Checked := TC.IsRequired;
    edtTcFailHint.Text := TC.FailureHint;
    memTcConfigJson.Text := TC.ConfigJson;
  finally
    FLoadingUI := False;
  end;
end;

procedure TFormCurriculumEditor.SaveCurriculumMetaFromUi;
var
  RootNode: TTreeNode;
begin
  if FLoadingUI then
    Exit;

  FBundle.Info.CurriculumId := Trim(edtCurrId.Text);
  FBundle.Info.Version := Trim(edtCurrVersion.Text);
  FBundle.Info.Title := Trim(edtCurrTitle.Text);
  FBundle.Info.Author := Trim(edtCurrAuthor.Text);
  if cbCurrPolicy.ItemIndex = 1 then
    FBundle.Info.AccessPolicy := apPrerequisite
  else
    FBundle.Info.AccessPolicy := apFree;
  FBundle.Info.Description := NormalizeMemoText(memCurrDesc.Text);

  RootNode := tvStructure.Items.GetFirstNode;
  if RootNode <> nil then
  begin
    if FBundle.Info.Title <> '' then
      RootNode.Text := FBundle.Info.Title
    else
      RootNode.Text := '(Tanpa Judul)';
  end;

  MarkModified;
end;

procedure TFormCurriculumEditor.SaveChapterFromUi;
var
  PrereqIdx: Integer;
begin
  if FLoadingUI then
    Exit;
  if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) then
    Exit;

  FBundle.Chapters[FSelChapterIdx].Info.ChapterId := Trim(edtChapId.Text);
  FBundle.Chapters[FSelChapterIdx].Info.Title := Trim(edtChapTitle.Text);
  FBundle.Chapters[FSelChapterIdx].Info.MinPassRatio := fseChapMinRatio.Value;
  FBundle.Chapters[FSelChapterIdx].Info.Summary := NormalizeMemoText(memChapSummary.Text);

  PrereqIdx := cbChapPrereq.ItemIndex;
  if (PrereqIdx >= 0) and (PrereqIdx <= High(FPrereqChapterIds)) then
    FBundle.Chapters[FSelChapterIdx].Info.PrerequisiteChapterId := FPrereqChapterIds[PrereqIdx]
  else
    FBundle.Chapters[FSelChapterIdx].Info.PrerequisiteChapterId := '';

  if (tvStructure.Selected <> nil) and (FSelLessonIdx < 0) then
    tvStructure.Selected.Text := Format('%d. %s',
      [FSelChapterIdx + 1, FBundle.Chapters[FSelChapterIdx].Info.Title]);

  MarkModified;
end;

procedure TFormCurriculumEditor.SaveLessonFromUi;
begin
  if FLoadingUI then
    Exit;
  if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) or
     (FSelLessonIdx < 0) or (FSelLessonIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
    Exit;

  with FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info do
  begin
    LessonId := Trim(edtLesId.Text);
    Title := Trim(edtLesTitle.Text);
    case cbLesType.ItemIndex of
      0: LessonType := ltReading;
      2: LessonType := ltChallenge;
    else
      LessonType := ltExercise;
    end;
    IsRequired := chkLesRequired.Checked;
    DefaultTimeoutMs := seLesTimeout.Value;
    UnlockSolutionAfterAttempts := seLesUnlockAfter.Value;
    InstructionMd := NormalizeMemoText(memLesInstr.Text);
    StarterCode := NormalizeMemoText(memStarterCode.Text);
    SolutionCode := NormalizeMemoText(memSolutionCode.Text);
  end;

  if tvStructure.Selected <> nil then
    tvStructure.Selected.Text := Format('%d.%d %s', [
      FSelChapterIdx + 1,
      FSelLessonIdx + 1,
      FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.Title
    ]);

  MarkModified;
end;

procedure TFormCurriculumEditor.SaveLessonHintsFromUi;
var
  Hints: TLessonHintArray;
  Count: Integer;
  LesId, T1, T2, T3: string;

  procedure AddHint(ALevel: Integer; const AText: string);
  begin
    if Trim(AText) = '' then
      Exit;
    SetLength(Hints, Count + 1);
    Hints[Count].HintId := Format('%s_%s%d', [LesId, CURR_ID_PREFIX_HINT, ALevel]);
    Hints[Count].LessonId := LesId;
    Hints[Count].HintLevel := ALevel;
    Hints[Count].HintText := NormalizeMemoText(AText);
    Inc(Count);
  end;

begin
  if FLoadingUI then
    Exit;
  if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) or
     (FSelLessonIdx < 0) or (FSelLessonIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
    Exit;

  LesId := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.LessonId;
  Hints := nil;
  Count := 0;
  T1 := Trim(memHint1.Text);
  T2 := Trim(memHint2.Text);
  T3 := Trim(memHint3.Text);

  AddHint(1, T1);
  AddHint(2, T2);
  AddHint(3, T3);

  FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Hints := Hints;
  MarkModified;
end;

procedure TFormCurriculumEditor.SaveTestCaseFromUi;
var
  Item: TListItem;
begin
  if FLoadingUI then
    Exit;
  if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) or
     (FSelLessonIdx < 0) or (FSelLessonIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons)) or
     (FSelTestIdx < 0) or (FSelTestIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases)) then
    Exit;

  with FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx] do
  begin
    Title := Trim(edtTcTitle.Text);
    case cbTcType.ItemIndex of
      1: TestType := ttIoSim;
      2: TestType := ttUnitTest;
      3: TestType := ttAstCheck;
    else
      TestType := ttOutputMatch;
    end;
    Weight := seTcWeight.Value;
    TimeoutMs := seTcTimeout.Value;
    IsHidden := chkTcHidden.Checked;
    IsRequired := chkTcRequired.Checked;
    FailureHint := Trim(edtTcFailHint.Text);
    ConfigJson := Trim(NormalizeMemoText(memTcConfigJson.Text));
  end;

  if (FSelTestIdx >= 0) and (FSelTestIdx < lvTestCases.Items.Count) then
  begin
    Item := lvTestCases.Items[FSelTestIdx];
    with FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx] do
    begin
      if Item.SubItems.Count >= 5 then
      begin
        Item.SubItems[0] := Title;
        Item.SubItems[1] := TestTypeToStr(TestType);
        if IsHidden then Item.SubItems[2] := 'Ya' else Item.SubItems[2] := 'Tidak';
        if IsRequired then Item.SubItems[3] := 'Ya' else Item.SubItems[3] := 'Tidak';
        Item.SubItems[4] := IntToStr(Weight);
      end;
    end;
  end;

  MarkModified;
end;

procedure TFormCurriculumEditor.FlushActiveEditorsToBundle;
begin
  if pcEditor.ActivePage = tsCurriculum then
    SaveCurriculumMetaFromUi
  else if pcEditor.ActivePage = tsChapter then
    SaveChapterFromUi
  else if pcEditor.ActivePage = tsLesson then
  begin
    SaveLessonFromUi;
    SaveLessonHintsFromUi;
    SaveTestCaseFromUi;
  end;
end;

procedure TFormCurriculumEditor.MarkModified;
begin
  if not FModified then
  begin
    FModified := True;
    SetStatus(Tr('curr_editor.unsaved_changes', 'Ada perubahan belum disimpan.'), CLR_WARN_BADGE);
  end;
end;

procedure TFormCurriculumEditor.SetStatus(const AText: string; AColor: TColor);
begin
  lblStatus.Font.Color := AColor;
  lblStatus.Caption := AText;
end;

function TFormCurriculumEditor.ConfirmDiscardChanges: Boolean;
begin
  if not FModified then
    Exit(True);

  Result := MessageDlg(
    Tr('curr_editor.confirm_discard',
      'Ada perubahan kurikulum yang belum disimpan. Abaikan perubahan tersebut?'),
    mtConfirmation, [mbYes, mbNo], 0
  ) = mrYes;
end;

procedure TFormCurriculumEditor.CurrFieldChanged(Sender: TObject);
begin
  SaveCurriculumMetaFromUi;
end;

procedure TFormCurriculumEditor.ChapterFieldChanged(Sender: TObject);
begin
  SaveChapterFromUi;
end;

procedure TFormCurriculumEditor.LessonFieldChanged(Sender: TObject);
begin
  SaveLessonFromUi;
end;

procedure TFormCurriculumEditor.LessonHintsChanged(Sender: TObject);
begin
  SaveLessonHintsFromUi;
end;

procedure TFormCurriculumEditor.TestCaseFieldChanged(Sender: TObject);
begin
  SaveTestCaseFromUi;
end;

procedure TFormCurriculumEditor.cbTcTypeChange(Sender: TObject);
var
  CurText: string;
begin
  if FLoadingUI then
    Exit;
  SaveTestCaseFromUi;
  CurText := Trim(memTcConfigJson.Text);
  if (CurText = '') or (CurText = '{}') then
    btnTcTemplateClick(Sender);
end;

procedure TFormCurriculumEditor.tvStructureSelectionChanged(Sender: TObject);
var
  Ref: TStructNodeRef;
begin
  if FLoadingUI then
    Exit;

  FlushActiveEditorsToBundle;

  if not TryGetNodeRef(tvStructure.Selected, Ref) then
    Exit;

  case Ref.Kind of
    snkRoot:
      begin
        FSelChapterIdx := -1;
        FSelLessonIdx := -1;
        FSelTestIdx := -1;
        DisplayCurriculumMeta;
        if pcEditor.ActivePage <> tsAiGenerator then
          pcEditor.ActivePage := tsCurriculum;
      end;

    snkChapter:
      begin
        FSelChapterIdx := Ref.ChapterIdx;
        FSelLessonIdx := -1;
        FSelTestIdx := -1;
        DisplayChapterDetails(FSelChapterIdx);
        if pcEditor.ActivePage <> tsAiGenerator then
          pcEditor.ActivePage := tsChapter;
      end;

    snkLesson:
      begin
        FSelChapterIdx := Ref.ChapterIdx;
        FSelLessonIdx := Ref.LessonIdx;
        FSelTestIdx := -1;
        DisplayLessonDetails(FSelChapterIdx, FSelLessonIdx);
        if pcEditor.ActivePage <> tsAiGenerator then
          pcEditor.ActivePage := tsLesson;
      end;
  end;

  UpdateEditorButtons;
end;

procedure TFormCurriculumEditor.cbCurriculaChange(Sender: TObject);
var
  Idx: Integer;
begin
  if FLoadingUI then
    Exit;

  Idx := cbCurricula.ItemIndex;
  if (Idx < 0) or (Idx > High(FCurricula)) or (Idx = FLastComboIdx) then
    Exit;

  if not ConfirmDiscardChanges then
  begin
    FLoadingUI := True;
    try
      cbCurricula.ItemIndex := FLastComboIdx;
    finally
      FLoadingUI := False;
    end;
    Exit;
  end;

  FLastComboIdx := Idx;
  LoadBundleIntoEditor(FCurricula[Idx].CurriculumId);
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormCurriculumEditor.btnNewCurrClick(Sender: TObject);
begin
  if not ConfirmDiscardChanges then
    Exit;
  AudioMgr.PlaySfx(sfxClick);
  CreateNewEmptyBundle;
  if edtCurrTitle.CanFocus then
  begin
    edtCurrTitle.SetFocus;
    edtCurrTitle.SelectAll;
  end;
end;

procedure TFormCurriculumEditor.btnDupCurrClick(Sender: TObject);
var
  SrcId, NewTitle, NewId: string;
begin
  if (cbCurricula.ItemIndex < 0) or (cbCurricula.ItemIndex > High(FCurricula)) then
    Exit;
  if not ConfirmDiscardChanges then
    Exit;

  SrcId := FCurricula[cbCurricula.ItemIndex].CurriculumId;
  NewTitle := FCurricula[cbCurricula.ItemIndex].Title + ' (Copy)';
  if not InputQuery(
    Tr('curr_editor.dup_title', 'Duplikat Kurikulum'),
    Tr('curr_editor.dup_prompt', 'Judul kurikulum baru:'),
    NewTitle
  ) then
    Exit;

  if not CurriculumRepo.DuplicateCurriculum(SrcId, NewTitle, NewId) then
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg(CurriculumRepo.LastError, mtError, [mbOK], 0);
    Exit;
  end;

  FHasSavedChanges := True;
  AudioMgr.PlaySfx(sfxPass);
  ReloadCurriculaCatalog(NewId);
  SetStatus(Tr('curr_editor.dup_ok', 'Kurikulum berhasil diduplikasi.'), CLR_PASS_BADGE);
end;

procedure TFormCurriculumEditor.btnDeleteCurrClick(Sender: TObject);
var
  TargetId, TargetTitle: string;
begin
  if (cbCurricula.ItemIndex < 0) or (cbCurricula.ItemIndex > High(FCurricula)) or
     (Length(FCurricula) <= 1) then
    Exit;

  TargetId := FCurricula[cbCurricula.ItemIndex].CurriculumId;
  TargetTitle := FCurricula[cbCurricula.ItemIndex].Title;

  if MessageDlg(
    Format('Hapus permanen kurikulum "%s" (%s) beserta seluruh progres belajarnya?',
      [TargetTitle, TargetId]),
    mtConfirmation, [mbYes, mbNo], 0
  ) <> mrYes then
    Exit;

  if not CurriculumRepo.DeleteCurriculum(TargetId, True) then
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg(CurriculumRepo.LastError, mtError, [mbOK], 0);
    Exit;
  end;

  FModified := False;
  FHasSavedChanges := True;
  AudioMgr.PlaySfx(sfxClick);
  ReloadCurriculaCatalog('');
  SetStatus(Tr('curr_editor.delete_ok', 'Kurikulum dihapus.'), CLR_PASS_BADGE);
end;

procedure TFormCurriculumEditor.btnImportJsonClick(Sender: TObject);
var
  ImportedId: string;
  Mode: TCurriculumImportMode;
begin
  if not ConfirmDiscardChanges then
    Exit;
  if not dlgOpenJson.Execute then
    Exit;

  Mode := cimMerge;
  if MessageDlg(
    Tr('curr_editor.import_mode_prompt',
      'Jika ID kurikulum sudah ada di database, buat sebagai kurikulum baru (Yes) atau timpa kurikulum lama (No)?'),
    mtConfirmation, [mbYes, mbNo], 0
  ) = mrNo then
    Mode := cimReplace;

  if not CurriculumRepo.ImportCurriculumFromFile(dlgOpenJson.FileName, Mode, ImportedId) then
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg(CurriculumRepo.LastError, mtError, [mbOK], 0);
    Exit;
  end;

  FHasSavedChanges := True;
  AudioMgr.PlaySfx(sfxPass);
  ReloadCurriculaCatalog(ImportedId);
  SetStatus(Tr('curr_editor.import_ok', 'Kurikulum berhasil diimpor dari JSON.'), CLR_PASS_BADGE);
end;

procedure TFormCurriculumEditor.btnExportJsonClick(Sender: TObject);
var
  JsonStr: string;
begin
  FlushActiveEditorsToBundle;
  CurriculumRepo.NormalizeCurriculumBundle(FBundle);

  dlgSaveJson.FileName := FBundle.Info.CurriculumId + DEFAULT_CURR_FILE_EXT;
  if not dlgSaveJson.Execute then
    Exit;

  JsonStr := TCurriculumRepo.ExportBundleToJson(FBundle);
  if WriteTextUtf8NoBom(dlgSaveJson.FileName, JsonStr) then
  begin
    AudioMgr.PlaySfx(sfxPass);
    SetStatus(Tr('curr_editor.export_ok', 'Kurikulum diekspor ke JSON.'), CLR_PASS_BADGE);
  end
  else
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg('Gagal menulis berkas JSON.', mtError, [mbOK], 0);
  end;
end;

procedure TFormCurriculumEditor.btnGotoAiGenClick(Sender: TObject);
begin
  FlushActiveEditorsToBundle;
  pcEditor.ActivePage := tsAiGenerator;
  cbAiScopeChange(Sender);
  if edtAiTopic.CanFocus then
    edtAiTopic.SetFocus;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormCurriculumEditor.btnAddChapterClick(Sender: TObject);
var
  Len: Integer;
  NewCh: TChapterDraft;
begin
  FlushActiveEditorsToBundle;
  Len := Length(FBundle.Chapters);
  if Len >= MAX_CURR_CHAPTER_COUNT then
  begin
    MessageDlg(Format('Batas maksimum bab tercapai (%d).', [MAX_CURR_CHAPTER_COUNT]),
      mtWarning, [mbOK], 0);
    Exit;
  end;

  InitDefaultChapterDraft(NewCh, FBundle.Info.CurriculumId, Len + 1);
  NewCh.Info.ChapterId := Format('%s_%s%d',
    [FBundle.Info.CurriculumId, CURR_ID_PREFIX_CHAPTER, Len + 1]);
  NewCh.Info.Title := Format('Bab %d', [Len + 1]);

  SetLength(FBundle.Chapters, Len + 1);
  FBundle.Chapters[Len] := NewCh;

  FSelChapterIdx := Len;
  FSelLessonIdx := -1;
  FSelTestIdx := -1;

  MarkModified;
  RebuildStructureTree(snkChapter, Len, -1);
  DisplayChapterDetails(Len);
  pcEditor.ActivePage := tsChapter;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormCurriculumEditor.btnAddLessonClick(Sender: TObject);
var
  ChIdx, Len: Integer;
  NewLes: TLessonDraft;
begin
  FlushActiveEditorsToBundle;
  ChIdx := FSelChapterIdx;
  if (ChIdx < 0) or (ChIdx > High(FBundle.Chapters)) then
  begin
    if Length(FBundle.Chapters) = 0 then
      btnAddChapterClick(Sender);
    ChIdx := High(FBundle.Chapters);
  end;
  if ChIdx < 0 then
    Exit;

  Len := Length(FBundle.Chapters[ChIdx].Lessons);
  if Len >= MAX_CURR_LESSONS_PER_CH then
  begin
    MessageDlg(Format('Batas maksimum latihan per bab tercapai (%d).', [MAX_CURR_LESSONS_PER_CH]),
      mtWarning, [mbOK], 0);
    Exit;
  end;

  InitDefaultLessonDraft(NewLes, FBundle.Chapters[ChIdx].Info.ChapterId, Len + 1);
  NewLes.Info.LessonId := Format('%s_%s%d_%d',
    [FBundle.Info.CurriculumId, CURR_ID_PREFIX_LESSON, ChIdx + 1, Len + 1]);
  NewLes.Info.Title := Format('Latihan %d.%d', [ChIdx + 1, Len + 1]);
  NewLes.Info.InstructionMd := 'Tulis instruksi latihan di sini.';
  NewLes.Info.StarterCode := '# Tulis kode Anda di sini' + LineEnding;

  SetLength(FBundle.Chapters[ChIdx].Lessons, Len + 1);
  FBundle.Chapters[ChIdx].Lessons[Len] := NewLes;

  FSelChapterIdx := ChIdx;
  FSelLessonIdx := Len;
  FSelTestIdx := -1;

  MarkModified;
  RebuildStructureTree(snkLesson, ChIdx, Len);
  DisplayLessonDetails(ChIdx, Len);
  pcEditor.ActivePage := tsLesson;
  pcLesson.ActivePage := tsLessonInfo;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormCurriculumEditor.btnNodeUpClick(Sender: TObject);
var
  TmpCh: TChapterDraft;
  TmpLes: TLessonDraft;
begin
  FlushActiveEditorsToBundle;

  if (FSelChapterIdx >= 0) and (FSelLessonIdx >= 0) then
  begin
    if FSelLessonIdx > 0 then
    begin
      TmpLes := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx];
      FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx] :=
        FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx - 1];
      FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx - 1] := TmpLes;
      Dec(FSelLessonIdx);
      MarkModified;
      RebuildStructureTree(snkLesson, FSelChapterIdx, FSelLessonIdx);
      DisplayLessonDetails(FSelChapterIdx, FSelLessonIdx);
    end;
  end
  else if FSelChapterIdx > 0 then
  begin
    TmpCh := FBundle.Chapters[FSelChapterIdx];
    FBundle.Chapters[FSelChapterIdx] := FBundle.Chapters[FSelChapterIdx - 1];
    FBundle.Chapters[FSelChapterIdx - 1] := TmpCh;
    Dec(FSelChapterIdx);
    MarkModified;
    RebuildStructureTree(snkChapter, FSelChapterIdx, -1);
    DisplayChapterDetails(FSelChapterIdx);
  end;
end;

procedure TFormCurriculumEditor.btnNodeDownClick(Sender: TObject);
var
  TmpCh: TChapterDraft;
  TmpLes: TLessonDraft;
begin
  FlushActiveEditorsToBundle;

  if (FSelChapterIdx >= 0) and (FSelLessonIdx >= 0) then
  begin
    if FSelLessonIdx < High(FBundle.Chapters[FSelChapterIdx].Lessons) then
    begin
      TmpLes := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx];
      FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx] :=
        FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx + 1];
      FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx + 1] := TmpLes;
      Inc(FSelLessonIdx);
      MarkModified;
      RebuildStructureTree(snkLesson, FSelChapterIdx, FSelLessonIdx);
      DisplayLessonDetails(FSelChapterIdx, FSelLessonIdx);
    end;
  end
  else if (FSelChapterIdx >= 0) and (FSelChapterIdx < High(FBundle.Chapters)) then
  begin
    TmpCh := FBundle.Chapters[FSelChapterIdx];
    FBundle.Chapters[FSelChapterIdx] := FBundle.Chapters[FSelChapterIdx + 1];
    FBundle.Chapters[FSelChapterIdx + 1] := TmpCh;
    Inc(FSelChapterIdx);
    MarkModified;
    RebuildStructureTree(snkChapter, FSelChapterIdx, -1);
    DisplayChapterDetails(FSelChapterIdx);
  end;
end;

procedure TFormCurriculumEditor.btnDeleteNodeClick(Sender: TObject);
var
  I, LastIdx: Integer;
begin
  if (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters)) and
     (FSelLessonIdx >= 0) and (FSelLessonIdx <= High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
  begin
    if MessageDlg(
      Format('Hapus latihan "%s"?',
        [FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.Title]),
      mtConfirmation, [mbYes, mbNo], 0
    ) <> mrYes then
      Exit;

    LastIdx := High(FBundle.Chapters[FSelChapterIdx].Lessons);
    for I := FSelLessonIdx to LastIdx - 1 do
      FBundle.Chapters[FSelChapterIdx].Lessons[I] :=
        FBundle.Chapters[FSelChapterIdx].Lessons[I + 1];
    SetLength(FBundle.Chapters[FSelChapterIdx].Lessons, LastIdx);

    FSelLessonIdx := -1;
    FSelTestIdx := -1;
    MarkModified;
    RebuildStructureTree(snkChapter, FSelChapterIdx, -1);
    DisplayChapterDetails(FSelChapterIdx);
    pcEditor.ActivePage := tsChapter;
    AudioMgr.PlaySfx(sfxClick);
  end
  else if (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters)) then
  begin
    if MessageDlg(
      Format('Hapus bab "%s" beserta seluruh latihannya?',
        [FBundle.Chapters[FSelChapterIdx].Info.Title]),
      mtConfirmation, [mbYes, mbNo], 0
    ) <> mrYes then
      Exit;

    LastIdx := High(FBundle.Chapters);
    for I := FSelChapterIdx to LastIdx - 1 do
      FBundle.Chapters[I] := FBundle.Chapters[I + 1];
    SetLength(FBundle.Chapters, LastIdx);

    FSelChapterIdx := -1;
    FSelLessonIdx := -1;
    FSelTestIdx := -1;
    MarkModified;
    RebuildStructureTree(snkRoot);
    DisplayCurriculumMeta;
    pcEditor.ActivePage := tsCurriculum;
    AudioMgr.PlaySfx(sfxClick);
  end;
end;

procedure TFormCurriculumEditor.lvTestCasesSelectItem(Sender: TObject;
  Item: TListItem; Selected: Boolean);
begin
  if FLoadingUI or (not Selected) or (Item = nil) then
    Exit;
  SaveTestCaseFromUi;
  FSelTestIdx := Item.Index;
  DisplayTestCaseDetails(FSelTestIdx);
  UpdateEditorButtons;
end;

procedure TFormCurriculumEditor.btnAddTcClick(Sender: TObject);
var
  Len: Integer;
  NewTc: TTestCaseDef;
  LesId: string;
begin
  if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) or
     (FSelLessonIdx < 0) or (FSelLessonIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
    Exit;

  SaveTestCaseFromUi;
  Len := Length(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases);
  if Len >= MAX_CURR_TESTS_PER_LESSON then
  begin
    MessageDlg(Format('Batas maksimum kasus uji tercapai (%d).', [MAX_CURR_TESTS_PER_LESSON]),
      mtWarning, [mbOK], 0);
    Exit;
  end;

  LesId := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.LessonId;
  InitDefaultTestCaseDef(NewTc, LesId, Len + 1);
  NewTc.TestCaseId := Format('%s_%s%d', [LesId, CURR_ID_PREFIX_TEST, Len + 1]);
  NewTc.Title := Format('Kasus Uji %d', [Len + 1]);

  SetLength(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases, Len + 1);
  FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[Len] := NewTc;

  MarkModified;
  RefreshTestCaseList(Len);
  UpdateCurriculumStatsLabel;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormCurriculumEditor.btnDeleteTcClick(Sender: TObject);
var
  I, LastIdx, NextIdx: Integer;
begin
  if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) or
     (FSelLessonIdx < 0) or (FSelLessonIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons)) or
     (FSelTestIdx < 0) or (FSelTestIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases)) then
    Exit;

  LastIdx := High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases);
  for I := FSelTestIdx to LastIdx - 1 do
    FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[I] :=
      FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[I + 1];
  SetLength(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases, LastIdx);

  NextIdx := FSelTestIdx;
  if NextIdx >= LastIdx then
    NextIdx := LastIdx - 1;

  MarkModified;
  RefreshTestCaseList(NextIdx);
  UpdateCurriculumStatsLabel;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormCurriculumEditor.btnTcUpClick(Sender: TObject);
var
  Tmp: TTestCaseDef;
begin
  if (FSelChapterIdx < 0) or (FSelLessonIdx < 0) or (FSelTestIdx <= 0) then
    Exit;
  SaveTestCaseFromUi;
  Tmp := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx];
  FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx] :=
    FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx - 1];
  FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx - 1] := Tmp;
  MarkModified;
  RefreshTestCaseList(FSelTestIdx - 1);
end;

procedure TFormCurriculumEditor.btnTcDownClick(Sender: TObject);
var
  Tmp: TTestCaseDef;
begin
  if (FSelChapterIdx < 0) or (FSelLessonIdx < 0) or (FSelTestIdx < 0) then
    Exit;
  if FSelTestIdx >= High(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases) then
    Exit;
  SaveTestCaseFromUi;
  Tmp := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx];
  FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx] :=
    FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx + 1];
  FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[FSelTestIdx + 1] := Tmp;
  MarkModified;
  RefreshTestCaseList(FSelTestIdx + 1);
end;

procedure TFormCurriculumEditor.btnTcTemplateClick(Sender: TObject);
var
  TType: TTestType;
begin
  case cbTcType.ItemIndex of
    1: TType := ttIoSim;
    2: TType := ttUnitTest;
    3: TType := ttAstCheck;
  else
    TType := ttOutputMatch;
  end;
  memTcConfigJson.Text := TCurriculumAiParser.BuildDefaultTestConfigJson(TType);
  SaveTestCaseFromUi;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFormCurriculumEditor.btnTcValidateJsonClick(Sender: TObject);
var
  Parsed: TJSONData;
begin
  try
    Parsed := GetJSON(UTF8String(Trim(memTcConfigJson.Text)), True);
    if Parsed <> nil then
    begin
      memTcConfigJson.Text := Parsed.FormatJSON([], 2);
      Parsed.Free;
      SaveTestCaseFromUi;
      AudioMgr.PlaySfx(sfxPass);
      SetStatus('JSON kasus uji valid.', CLR_PASS_BADGE);
    end;
  except
    on E: Exception do
    begin
      AudioMgr.PlaySfx(sfxFail);
      MessageDlg('JSON tidak valid: ' + E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TFormCurriculumEditor.btnGenTestsAiClick(Sender: TObject);
begin
  if (FSelChapterIdx < 0) or (FSelLessonIdx < 0) then
    Exit;
  FlushActiveEditorsToBundle;

  cbAiScope.ItemIndex := 3; { cgsLessonTests }
  cbAiScopeChange(Sender);
  edtAiTopic.Text := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.Title;
  pcEditor.ActivePage := tsAiGenerator;
  AudioMgr.PlaySfx(sfxClick);
end;

{ ======================== GENERATOR KURIKULUM AI ======================== }

function TFormCurriculumEditor.GetIsAiBusy: Boolean;
begin
  Result := (FAiWorker <> nil) and FAiWorker.IsRunning;
end;

procedure TFormCurriculumEditor.SetAiBusyState(ABusy: Boolean);
begin
  cbCurricula.Enabled := not ABusy;
  btnNewCurr.Enabled := not ABusy;
  btnImportJson.Enabled := not ABusy;
  btnExportJson.Enabled := not ABusy;
  btnAddChapter.Enabled := not ABusy;

  cbAiProfile.Enabled := not ABusy;
  cbAiScope.Enabled := not ABusy;
  cbAiLang.Enabled := not ABusy;
  cbAiDifficulty.Enabled := not ABusy;
  seAiChapters.Enabled := (not ABusy) and (cbAiScope.ItemIndex = 0);
  seAiLessons.Enabled := (not ABusy) and (cbAiScope.ItemIndex in [0, 1]);
  chkAiHints.Enabled := (not ABusy) and (cbAiScope.ItemIndex <> 3);
  chkAiHidden.Enabled := not ABusy;
  edtAiTopic.Enabled := not ABusy;
  memAiNotes.Enabled := not ABusy;

  btnAiGenerate.Enabled := not ABusy;
  btnAiStop.Enabled := ABusy;
  btnAiApply.Enabled := (not ABusy) and (Trim(memAiPreview.Text) <> '');

  UpdateEditorButtons;
end;

procedure TFormCurriculumEditor.WaitAndFreeAiWorker;
begin
  if FAiWorker <> nil then
  begin
    FAiWorker.RequestCancel;
    FAiWorker.Terminate;
    FAiWorker.WaitFor;
    FreeAndNil(FAiWorker);
  end;
end;

procedure TFormCurriculumEditor.cbAiScopeChange(Sender: TObject);
begin
  seAiChapters.Enabled := (not GetIsAiBusy) and (cbAiScope.ItemIndex = 0);
  seAiLessons.Enabled := (not GetIsAiBusy) and (cbAiScope.ItemIndex in [0, 1]);
  chkAiHints.Enabled := (not GetIsAiBusy) and (cbAiScope.ItemIndex <> 3);
end;

procedure TFormCurriculumEditor.btnAiGenerateClick(Sender: TObject);
var
  ProfIdx: Integer;
  Prof: TAiProfile;
  Req: TAiCurriculumGenRequest;
  Messages: TAiChatMessageArray;
begin
  if GetIsAiBusy then
    Exit;

  ProfIdx := cbAiProfile.ItemIndex;
  if (ProfIdx < 0) or (ProfIdx > High(FAiProfiles)) then
  begin
    MessageDlg('Belum ada profil AI yang dikonfigurasi. Atur profil AI melalui menu Pengaturan.',
      mtWarning, [mbOK], 0);
    Exit;
  end;

  FlushActiveEditorsToBundle;

  if (cbAiScope.ItemIndex = 3) and
     ((FSelChapterIdx < 0) or (FSelLessonIdx < 0)) then
  begin
    MessageDlg('Pilih unit latihan di pohon kiri terlebih dahulu untuk membuat kasus uji dengan AI.',
      mtInformation, [mbOK], 0);
    Exit;
  end;

  if (cbAiScope.ItemIndex <> 3) and (Trim(edtAiTopic.Text) = '') then
  begin
    MessageDlg('Masukkan topik utama kurikulum/materi terlebih dahulu.', mtWarning, [mbOK], 0);
    if edtAiTopic.CanFocus then
      edtAiTopic.SetFocus;
    Exit;
  end;

  InitDefaultAiCurrGenRequest(Req, ConfigMgr.Config.Language);
  case cbAiScope.ItemIndex of
    1: Req.Scope := cgsSingleChapter;
    2: Req.Scope := cgsSingleLesson;
    3: Req.Scope := cgsLessonTests;
  else
    Req.Scope := cgsFullCurriculum;
  end;
  FAiGenScope := Req.Scope;

  case cbAiDifficulty.ItemIndex of
    1: Req.Difficulty := cdIntermediate;
    2: Req.Difficulty := cdAdvanced;
  else
    Req.Difficulty := cdBeginner;
  end;

  if cbAiLang.ItemIndex = 1 then
    Req.LanguageCode := 'en'
  else
    Req.LanguageCode := 'id';

  Req.Topic := Trim(edtAiTopic.Text);
  Req.AdditionalNotes := NormalizeMemoText(memAiNotes.Text);
  Req.ChapterCount := seAiChapters.Value;
  Req.LessonsPerChapter := seAiLessons.Value;
  Req.IncludeHints := chkAiHints.Checked;
  Req.IncludeHiddenTests := chkAiHidden.Checked;
  Req.TargetCurriculumTitle := FBundle.Info.Title;

  if (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters)) then
    Req.TargetChapterTitle := FBundle.Chapters[FSelChapterIdx].Info.Title;

  if (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters)) and
     (FSelLessonIdx >= 0) and (FSelLessonIdx <= High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
  begin
    Req.TargetLessonTitle := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.Title;
    Req.TargetLessonInstruction := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.InstructionMd;
    Req.TargetLessonSolution := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.SolutionCode;
  end;

  Prof := FAiProfiles[ProfIdx];
  if Prof.MaxTokens < DEFAULT_AI_CURR_MAX_TOKENS then
    Prof.MaxTokens := DEFAULT_AI_CURR_MAX_TOKENS;
  if Prof.ReceiveTimeoutMs < DEFAULT_AI_CURR_RECEIVE_MS then
    Prof.ReceiveTimeoutMs := DEFAULT_AI_CURR_RECEIVE_MS;
  Prof.Temperature := DEFAULT_AI_CURR_TEMPERATURE;

  Messages := TAiContextBuilder.BuildCurriculumGenMessages(Req);

  WaitAndFreeAiWorker;
  FAiRawOutput := '';
  memAiPreview.Clear;

  lblAiGenStatus.Font.Color := CLR_CURR_AI_BADGE;
  lblAiGenStatus.Caption := 'Menghasilkan struktur kurikulum JSON dari AI...';
  SetStatus('Menghubungi AI (' + Prof.DisplayName + ')...', CLR_CURR_AI_BADGE);
  SetAiBusyState(True);
  AudioMgr.PlaySfx(sfxRun);

  FAiWorker := TAiWorkerThread.Create(
    Prof,
    Messages,
    @HandleAiChunk,
    @HandleAiCompleted,
    @HandleAiError,
    DEFAULT_UI_QUEUE_THROTTLE_MS,
    True
  );
end;

procedure TFormCurriculumEditor.btnAiStopClick(Sender: TObject);
begin
  if FAiWorker <> nil then
  begin
    FAiWorker.RequestCancel;
    lblAiGenStatus.Font.Color := CLR_WARN_BADGE;
    lblAiGenStatus.Caption := 'Menghentikan permintaan AI...';
  end;
end;

procedure TFormCurriculumEditor.HandleAiChunk(const AChunk: string);
begin
  if AChunk = '' then
    Exit;
  FAiRawOutput := FAiRawOutput + AChunk;
  memAiPreview.SelStart := Length(memAiPreview.Text);
  memAiPreview.SelLength := 0;
  memAiPreview.SelText := AChunk;
  lblAiGenStatus.Caption := Format('Menerima JSON (%d byte)...', [Length(FAiRawOutput)]);
end;

procedure TFormCurriculumEditor.HandleAiCompleted(const AFullText: string;
  ACancelled: Boolean);
var
  FinalText: string;
  ParseCheck: TAiCurriculumParseResult;
begin
  FinalText := AFullText;
  if FinalText = '' then
    FinalText := FAiRawOutput;
  FAiRawOutput := FinalText;

  if ACancelled then
  begin
    lblAiGenStatus.Font.Color := CLR_TEXT_MUTED;
    lblAiGenStatus.Caption := 'Generasi dibatalkan pengguna.';
    SetStatus('Generasi AI dibatalkan.', CLR_TEXT_MUTED);
  end
  else
  begin
    ParseCheck := TCurriculumAiParser.ParseResponse(FinalText, FAiGenScope, FBundle.Info.CurriculumId);
    if ParseCheck.Success then
    begin
      if ParseCheck.RawJson <> '' then
        memAiPreview.Text := ParseCheck.RawJson;
      lblAiGenStatus.Font.Color := CLR_PASS_BADGE;
      lblAiGenStatus.Caption := 'JSON valid! Klik "Terapkan ke Draf Editor".';
      SetStatus('Generasi kurikulum AI selesai dan valid.', CLR_PASS_BADGE);
      AudioMgr.PlaySfx(sfxPass);
    end
    else
    begin
      lblAiGenStatus.Font.Color := CLR_WARN_BADGE;
      lblAiGenStatus.Caption := 'Perlu perbaikan JSON: ' + ParseCheck.ErrorMessage;
      SetStatus('Output AI perlu diperbaiki sebelum diterapkan.', CLR_WARN_BADGE);
      AudioMgr.PlaySfx(sfxFail);
    end;
  end;

  WaitAndFreeAiWorker;
  SetAiBusyState(False);
end;

procedure TFormCurriculumEditor.HandleAiError(AHttpStatus: Integer;
  const AErrorMessage: string);
begin
  lblAiGenStatus.Font.Color := CLR_FAIL_BADGE;
  if AHttpStatus > 0 then
    lblAiGenStatus.Caption := Format('HTTP %d: %s', [AHttpStatus, AErrorMessage])
  else
    lblAiGenStatus.Caption := AErrorMessage;
  SetStatus('Gagal menghubungi AI: ' + AErrorMessage, CLR_FAIL_BADGE);
  AudioMgr.PlaySfx(sfxFail);

  WaitAndFreeAiWorker;
  SetAiBusyState(False);
end;

procedure TFormCurriculumEditor.btnAiApplyClick(Sender: TObject);
var
  Scope: TCurriculumGenScope;
  ParentId, NewCurrId: string;
  Parsed: TAiCurriculumParseResult;
  ChIdx, LesIdx, OldLen, I: Integer;
  ReplaceExisting: Boolean;
begin
  if Trim(memAiPreview.Text) = '' then
    Exit;

  case cbAiScope.ItemIndex of
    1: Scope := cgsSingleChapter;
    2: Scope := cgsSingleLesson;
    3: Scope := cgsLessonTests;
  else
    Scope := cgsFullCurriculum;
  end;

  case Scope of
    cgsFullCurriculum:
      ParentId := '';
    cgsSingleChapter:
      ParentId := FBundle.Info.CurriculumId;
    cgsSingleLesson:
      if (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters)) then
        ParentId := FBundle.Chapters[FSelChapterIdx].Info.ChapterId
      else
        ParentId := '';
    cgsLessonTests:
      if (FSelChapterIdx >= 0) and (FSelChapterIdx <= High(FBundle.Chapters)) and
         (FSelLessonIdx >= 0) and (FSelLessonIdx <= High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
        ParentId := FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].Info.LessonId
      else
        ParentId := '';
  end;

  Parsed := TCurriculumAiParser.ParseResponse(memAiPreview.Text, Scope, ParentId);
  if not Parsed.Success then
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg('Gagal menerapkan output AI: ' + Parsed.ErrorMessage, mtError, [mbOK], 0);
    Exit;
  end;

  case Scope of
    cgsFullCurriculum:
      begin
        if FModified and (not ConfirmDiscardChanges) then
          Exit;
        NewCurrId := CurriculumRepo.GenerateUniqueCurriculumId(Parsed.Curriculum.Info.Title);
        FBundle := Parsed.Curriculum;
        TCurriculumRepo.ReKeyBundleIds(FBundle, NewCurrId);
        CurriculumRepo.NormalizeCurriculumBundle(FBundle);

        FLoadingUI := True;
        try
          cbCurricula.ItemIndex := -1;
          FLastComboIdx := -1;
        finally
          FLoadingUI := False;
        end;

        FSelChapterIdx := -1;
        FSelLessonIdx := -1;
        FSelTestIdx := -1;
        FModified := True;
        RebuildStructureTree(snkRoot);
        DisplayCurriculumMeta;
        pcEditor.ActivePage := tsCurriculum;
      end;

    cgsSingleChapter:
      begin
        ChIdx := Length(FBundle.Chapters);
        SetLength(FBundle.Chapters, ChIdx + 1);
        FBundle.Chapters[ChIdx] := Parsed.Chapter;
        FBundle.Chapters[ChIdx].Info.ChapterId := '';
        for I := 0 to High(FBundle.Chapters[ChIdx].Lessons) do
          FBundle.Chapters[ChIdx].Lessons[I].Info.LessonId := '';
        CurriculumRepo.NormalizeCurriculumBundle(FBundle);

        FSelChapterIdx := ChIdx;
        FSelLessonIdx := -1;
        FSelTestIdx := -1;
        MarkModified;
        RebuildStructureTree(snkChapter, ChIdx, -1);
        DisplayChapterDetails(ChIdx);
        pcEditor.ActivePage := tsChapter;
      end;

    cgsSingleLesson:
      begin
        if Length(FBundle.Chapters) = 0 then
          btnAddChapterClick(Sender);
        ChIdx := FSelChapterIdx;
        if (ChIdx < 0) or (ChIdx > High(FBundle.Chapters)) then
          ChIdx := High(FBundle.Chapters);

        LesIdx := Length(FBundle.Chapters[ChIdx].Lessons);
        SetLength(FBundle.Chapters[ChIdx].Lessons, LesIdx + 1);
        FBundle.Chapters[ChIdx].Lessons[LesIdx] := Parsed.Lesson;
        FBundle.Chapters[ChIdx].Lessons[LesIdx].Info.LessonId := '';
        CurriculumRepo.NormalizeCurriculumBundle(FBundle);

        FSelChapterIdx := ChIdx;
        FSelLessonIdx := LesIdx;
        FSelTestIdx := -1;
        MarkModified;
        RebuildStructureTree(snkLesson, ChIdx, LesIdx);
        DisplayLessonDetails(ChIdx, LesIdx);
        pcEditor.ActivePage := tsLesson;
        pcLesson.ActivePage := tsLessonInfo;
      end;

    cgsLessonTests:
      begin
        if (FSelChapterIdx < 0) or (FSelChapterIdx > High(FBundle.Chapters)) or
           (FSelLessonIdx < 0) or (FSelLessonIdx > High(FBundle.Chapters[FSelChapterIdx].Lessons)) then
        begin
          MessageDlg('Pilih unit latihan terlebih dahulu.', mtWarning, [mbOK], 0);
          Exit;
        end;

        ReplaceExisting := False;
        if Length(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases) > 0 then
          ReplaceExisting := MessageDlg(
            'Timpa kasus uji yang sudah ada (Yes) atau tambahkan di belakangnya (No)?',
            mtConfirmation, [mbYes, mbNo], 0
          ) = mrYes;

        if ReplaceExisting then
          FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases := Parsed.TestCases
        else
        begin
          OldLen := Length(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases);
          SetLength(FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases,
            OldLen + Length(Parsed.TestCases));
          for I := 0 to High(Parsed.TestCases) do
          begin
            FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[OldLen + I] :=
              Parsed.TestCases[I];
            FBundle.Chapters[FSelChapterIdx].Lessons[FSelLessonIdx].TestCases[OldLen + I].TestCaseId := '';
          end;
        end;

        CurriculumRepo.NormalizeCurriculumBundle(FBundle);
        MarkModified;
        DisplayLessonDetails(FSelChapterIdx, FSelLessonIdx);
        pcEditor.ActivePage := tsLesson;
        pcLesson.ActivePage := tsLessonTests;
      end;
  end;

  AudioMgr.PlaySfx(sfxPass);
  SetStatus('Hasil AI diterapkan ke draf. Klik "Simpan ke Database" untuk menyimpan permanen.', CLR_PASS_BADGE);
end;

{ ======================== VALIDASI & SIMPAN ======================== }

procedure TFormCurriculumEditor.btnValidateClick(Sender: TObject);
var
  ValRes: TCurriculumValidationResult;
begin
  FlushActiveEditorsToBundle;
  CurriculumRepo.NormalizeCurriculumBundle(FBundle);
  ValRes := CurriculumRepo.ValidateCurriculumBundle(FBundle);

  if not ValRes.IsValid then
  begin
    AudioMgr.PlaySfx(sfxFail);
    SetStatus('Validasi gagal: ' + ValRes.ErrorMessage, CLR_FAIL_BADGE);
    MessageDlg(ValRes.ErrorMessage, mtError, [mbOK], 0);
    Exit;
  end;

  AudioMgr.PlaySfx(sfxPass);
  if ValRes.WarningMessage <> '' then
  begin
    SetStatus('Draf valid dengan catatan.', CLR_WARN_BADGE);
    MessageDlg('Draf kurikulum valid dengan catatan:' + LineEnding + ValRes.WarningMessage,
      mtWarning, [mbOK], 0);
  end
  else
  begin
    SetStatus('Draf kurikulum valid dan siap disimpan.', CLR_PASS_BADGE);
    MessageDlg('Validasi berhasil! Seluruh struktur bab, latihan, dan JSON kasus uji valid.',
      mtInformation, [mbOK], 0);
  end;
end;

procedure TFormCurriculumEditor.btnSaveClick(Sender: TObject);
var
  SavedId: string;
begin
  FlushActiveEditorsToBundle;
  CurriculumRepo.NormalizeCurriculumBundle(FBundle);

  if not CurriculumRepo.SaveCurriculumBundle(FBundle, True) then
  begin
    AudioMgr.PlaySfx(sfxFail);
    SetStatus('Gagal menyimpan: ' + CurriculumRepo.LastError, CLR_FAIL_BADGE);
    MessageDlg('Gagal menyimpan kurikulum ke database:' + LineEnding + CurriculumRepo.LastError,
      mtError, [mbOK], 0);
    Exit;
  end;

  SavedId := FBundle.Info.CurriculumId;
  FModified := False;
  FHasSavedChanges := True;
  AudioMgr.PlaySfx(sfxPass);

  ReloadCurriculaCatalog(SavedId);
  SetStatus(Format('Kurikulum "%s" berhasil disimpan ke database.', [FBundle.Info.Title]),
    CLR_PASS_BADGE);
end;

procedure TFormCurriculumEditor.btnCloseClick(Sender: TObject);
begin
  Close;
end;

function TFormCurriculumEditor.ExecuteDialog(
  const AInitialCurriculumId: string; AOpenAiTab: Boolean): Boolean;
begin
  FHasSavedChanges := False;
  FModified := False;

  ReloadAiProfilesCombo;
  ApplyLocalization;
  ReloadCurriculaCatalog(AInitialCurriculumId);

  if AOpenAiTab then
    pcEditor.ActivePage := tsAiGenerator;

  ShowModal;
  Result := FHasSavedChanges;
end;

end.
