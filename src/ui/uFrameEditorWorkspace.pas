unit uFrameEditorWorkspace;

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
  SynEdit,
  SynEditTypes,
  SynHighlighterPython,
  uAppConsts,
  uAppTypes;

type
  { TabSheet khusus yang menyimpan TSynEdit beserta metadata berkas/latihan secara langsung. }
  TEditorTabSheet = class(TTabSheet)
  public
    Editor: TSynEdit;
    Meta: TEditorTabMeta;
    HasLesson: Boolean;
    CurriculumId: string;
    LessonInfo: TLessonInfo;
    LessonProgress: TLessonProgress;
    TraceHighlightLine: Integer;
    TraceHighlightIsError: Boolean;
    constructor Create(AOwner: TComponent); override;
  end;

  TFrameEditorWorkspace = class(TFrame)
    btnCloseFind: TButton;
    btnFindNext: TButton;
    btnFindPrev: TButton;
    btnHint: TButton;
    btnReplace: TButton;
    btnReplaceAll: TButton;
    btnResetCode: TButton;
    btnToggleInstr: TButton;
    btnViewSolution: TButton;
    chkMatchCase: TCheckBox;
    dlgSavePy: TSaveDialog;
    edtFind: TEdit;
    edtReplace: TEdit;
    lblFind: TLabel;
    lblLessonBadge: TLabel;
    lblLessonTitle: TLabel;
    memInstruction: TMemo;
    miTabClose: TMenuItem;
    miTabCloseAll: TMenuItem;
    miTabCloseOthers: TMenuItem;
    miTabSave: TMenuItem;
    miTabSep1: TMenuItem;
    pcEditors: TPageControl;
    pmEditorTabs: TPopupMenu;
    pnlFindBar: TPanel;
    pnlInstrActions: TPanel;
    pnlInstrHeader: TPanel;
    pnlInstruction: TPanel;
    splInstruction: TSplitter;
    synPython: TSynPythonSyn;

    procedure btnCloseFindClick(Sender: TObject);
    procedure btnFindNextClick(Sender: TObject);
    procedure btnFindPrevClick(Sender: TObject);
    procedure btnHintClick(Sender: TObject);
    procedure btnReplaceAllClick(Sender: TObject);
    procedure btnReplaceClick(Sender: TObject);
    procedure btnResetCodeClick(Sender: TObject);
    procedure btnToggleInstrClick(Sender: TObject);
    procedure btnViewSolutionClick(Sender: TObject);
    procedure edtFindKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtReplaceKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure miTabCloseAllClick(Sender: TObject);
    procedure miTabCloseClick(Sender: TObject);
    procedure miTabCloseOthersClick(Sender: TObject);
    procedure miTabSaveClick(Sender: TObject);
    procedure pcEditorsChange(Sender: TObject);
    procedure pcEditorsCloseTabClicked(Sender: TObject);
    procedure pmEditorTabsPopup(Sender: TObject);
  private
    FEditorCfg: TEditorConfig;
    FUntitledCounter: Integer;
    FShowInstructionPref: Boolean;
    FInstrCollapsed: Boolean;
    FSavedInstrHeight: Integer;

    FOnActiveTabChanged: TNotifyEvent;
    FOnCaretStatusChanged: TNotifyEvent;
    FOnLessonProgressChanged: TNotifyEvent;
    FOnInstructionToggleChanged: TNotifyEvent;

    procedure ConfigureHighlighter;
    function CreateEditorTab(const ACaption: string; AKind: TEditorTabKind): TEditorTabSheet;
    procedure ApplyConfigToSynEdit(AEdit: TSynEdit; const ACfg: TEditorConfig);
    procedure UpdateTabCaption(ATab: TEditorTabSheet);
    procedure UpdateInstructionPanelForActiveTab;
    procedure RenderLessonInstruction(ATab: TEditorTabSheet);

    procedure HandleEditorChange(Sender: TObject);
    procedure HandleEditorStatusChange(Sender: TObject; Changes: TSynStatusChanges);
    procedure HandleEditorKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure HandleEditorSpecialLineColors(Sender: TObject; Line: Integer;
      var Special: Boolean; var FG, BG: TColor);

    function FindTabByFilePath(const AFilePath: string): TEditorTabSheet;
    function FindTabByLessonId(const ALessonId: string; AKind: TEditorTabKind): TEditorTabSheet;
    function GetActiveTabSheet: TEditorTabSheet; inline;
    function GetActiveSynEdit: TSynEdit; inline;
    function PromptSaveIfModified(ATab: TEditorTabSheet): Boolean;
    procedure NotifyActiveTabChanged;
  public
    constructor Create(AOwner: TComponent); override;

    procedure InitializeWorkspace;
    procedure ApplyLocalization;
    procedure ApplyEditorConfig(const ACfg: TEditorConfig);
    procedure SetInstructionPanelVisible(AVisible: Boolean);

    { Operasi Tab, Berkas Bebas, & Unit Latihan }
    function NewUntitledTab(const AInitialCode: string = ''): TEditorTabSheet;
    function OpenFile(const AFilePath: string): Boolean;
    function OpenLesson(const ALessonId: string): Boolean;
    function OpenReadOnlySolution(const ALesson: TLessonInfo): Boolean;

    function SaveTab(ATab: TEditorTabSheet; AForceSaveAs: Boolean = False): Boolean;
    function SaveActiveTab(AForceSaveAs: Boolean = False): Boolean;
    function SaveAllModified: Boolean;
    function SaveActiveBeforeRun: Boolean;

    function CloseTab(ATab: TEditorTabSheet; AConfirmModified: Boolean = True): Boolean;
    function CloseActiveTab(AConfirmModified: Boolean = True): Boolean;
    procedure CloseOtherTabs(AKeepTab: TEditorTabSheet);
    function CloseAllTabs(AConfirmModified: Boolean = True): Boolean;
    function CanCloseAllTabs: Boolean;

    procedure HandleExternalFileRenamed(const AOldPath, ANewPath: string);
    procedure HandleExternalFileDeleted(const AFilePath: string);
    procedure RefreshActiveLessonStatus;
    procedure SyncOpenLessonsWithCurriculum;

    { Penyorotan Baris Time-Travel Execution Tracer }
    procedure HighlightTraceLine(ALineNo: Integer; AIsError: Boolean = False;
      AScrollToLine: Boolean = True);
    procedure ClearTraceHighlight;

    { Aksi Pengeditan & Pencarian }
    procedure DoUndo;
    procedure DoRedo;
    procedure DoCut;
    procedure DoCopy;
    procedure DoPaste;
    procedure DoSelectAll;
    function CanUndo: Boolean;
    function CanRedo: Boolean;
    function HasSelection: Boolean;

    procedure ShowFindBar(AFocusReplace: Boolean = False);
    procedure HideFindBar;
    procedure FindNext(ABackward: Boolean = False);
    procedure ReplaceCurrent;
    procedure ReplaceAll;
    procedure GotoLine(ALine: Integer; ACol: Integer = 1);
    procedure InsertTextAtCaret(const AText: string);
    procedure FocusActiveEditor;

    { Akses Cepat State Editor Aktif }
    function HasActiveTab: Boolean; inline;
    function GetActiveMeta(out AMeta: TEditorTabMeta): Boolean;
    function GetActiveLesson(out ALesson: TLessonInfo; out ACurriculumId: string): Boolean;
    function GetActiveCode: string;
    function GetSelectedCode: string;
    function GetActiveFilePath: string;
    function GetActiveLessonId: string;
    function GetActiveCaretPos(out ALine, ACol: Integer): Boolean;
    function IsActiveTabLesson: Boolean;
    function IsActiveTabReadOnly: Boolean;

    property ActiveTab: TEditorTabSheet read GetActiveTabSheet;
    property ActiveEditor: TSynEdit read GetActiveSynEdit;
    property ShowInstructionPref: Boolean read FShowInstructionPref write SetInstructionPanelVisible;

    property OnActiveTabChanged: TNotifyEvent read FOnActiveTabChanged write FOnActiveTabChanged;
    property OnCaretStatusChanged: TNotifyEvent read FOnCaretStatusChanged write FOnCaretStatusChanged;
    property OnLessonProgressChanged: TNotifyEvent read FOnLessonProgressChanged write FOnLessonProgressChanged;
    property OnInstructionToggleChanged: TNotifyEvent read FOnInstructionToggleChanged write FOnInstructionToggleChanged;
  end;

implementation

{$R *.lfm}

uses
  SynGutterLineNumber,
  SynGutterCodeFolding,
  uLocalization,
  uConfigManager,
  uCurriculumRepo,
  uProgressRepo,
  uAudioManager;

const
  GLYPH_UP   = #$E2#$96#$B2; { ▲ }
  GLYPH_DOWN = #$E2#$96#$BC; { ▼ }
  INSTR_COLLAPSED_H = 32;
  INSTR_DEFAULT_H   = 148;

function ReadTextFileUtf8(const AFilePath: string; out AText: string): Boolean;
var
  FS: TFileStream;
  Raw: RawByteString;
  Len: Int64;
begin
  Result := False;
  AText := '';
  try
    FS := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyNone);
    try
      Len := FS.Size;
      if Len > 0 then
      begin
        SetLength(Raw, Len);
        FS.ReadBuffer(Raw[1], Len);
        if (Length(Raw) >= 3) and (Byte(Raw[1]) = $EF) and
           (Byte(Raw[2]) = $BB) and (Byte(Raw[3]) = $BF) then
          Delete(Raw, 1, 3);
        SetCodePage(Raw, CP_UTF8, False);
        AText := string(Raw);
      end;
    finally
      FS.Free;
    end;
    Result := True;
  except
    Result := False;
  end;
end;

function WriteTextFileUtf8NoBom(const AFilePath, AText: string): Boolean;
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

{ TEditorTabSheet }

constructor TEditorTabSheet.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Editor := nil;
  Meta := Default(TEditorTabMeta);
  HasLesson := False;
  CurriculumId := '';
  LessonInfo := Default(TLessonInfo);
  ClearLessonProgress(LessonProgress);
  TraceHighlightLine := 0;
  TraceHighlightIsError := False;
end;

{ TFrameEditorWorkspace }

constructor TFrameEditorWorkspace.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FUntitledCounter := 0;
  FShowInstructionPref := True;
  FInstrCollapsed := False;
  FSavedInstrHeight := INSTR_DEFAULT_H;
  FEditorCfg := ConfigMgr.Config.Editor;
  ConfigureHighlighter;
end;

procedure TFrameEditorWorkspace.InitializeWorkspace;
begin
  FEditorCfg := ConfigMgr.Config.Editor;
  FShowInstructionPref := ConfigMgr.Config.Layout.ShowInstructionPanel;
  ApplyLocalization;
  ApplyEditorConfig(FEditorCfg);
  UpdateInstructionPanelForActiveTab;
end;

procedure TFrameEditorWorkspace.ConfigureHighlighter;
begin
  { Skema warna terang konservatif (Light Theme) berkejelasan tinggi }
  synPython.CommentAttri.Foreground := $00008000;    { Hijau komentar }
  synPython.CommentAttri.Style := [fsItalic];

  synPython.KeyAttri.Foreground := $00CC3300;        { Biru kata kunci }
  synPython.KeyAttri.Style := [fsBold];

  synPython.NonKeyAttri.Foreground := $00804000;     { Biru tua fungsi bawaan }
  synPython.SystemAttri.Foreground := $00800080;     { Ungu dunder/sistem }

  synPython.StringAttri.Foreground := $001515A3;     { Merah marun string }
  synPython.DocStringAttri.Foreground := $00407040;
  synPython.DocStringAttri.Style := [fsItalic];

  synPython.NumberAttri.Foreground := $00588609;     { Hijau toska angka }
  synPython.FloatAttri.Foreground := $00588609;
  synPython.HexAttri.Foreground := $00588609;
  synPython.OctalAttri.Foreground := $00588609;

  synPython.IdentifierAttri.Foreground := CLR_TEXT_PRIMARY;
  synPython.SymbolAttri.Foreground := $00444444;
  synPython.ErrorAttri.Foreground := CLR_FAIL_BADGE;
end;

procedure TFrameEditorWorkspace.ApplyLocalization;
begin
  btnResetCode.Caption := Tr('editor.reset_code', 'Reset Kode');
  btnViewSolution.Caption := Tr('editor.view_solution', 'Lihat Solusi');
  btnToggleInstr.Hint := Tr('editor.toggle_instruction', 'Tampilkan/Sembunyikan panel instruksi');

  lblFind.Caption := Tr('editor.find_label', 'Cari:');
  edtFind.TextHint := Tr('editor.find_placeholder', 'Teks dicari...');
  edtReplace.TextHint := Tr('editor.replace_placeholder', 'Ganti dengan...');
  btnFindPrev.Hint := Tr('editor.find_prev', 'Temukan sebelumnya');
  btnFindNext.Hint := Tr('editor.find_next', 'Temukan berikutnya');
  btnReplace.Caption := Tr('editor.replace_btn', 'Ganti');
  btnReplaceAll.Caption := Tr('editor.replace_all_btn', 'Semua');
  chkMatchCase.Caption := Tr('editor.match_case', 'Huruf Besar/Kecil');
  btnCloseFind.Hint := Tr('editor.close_find', 'Tutup bilah pencarian (Esc)');

  miTabSave.Caption := Tr('menu.file_save', 'Simpan');
  miTabClose.Caption := Tr('editor.tab_close', 'Tutup Tab');
  miTabCloseOthers.Caption := Tr('editor.tab_close_others', 'Tutup Tab Lainnya');
  miTabCloseAll.Caption := Tr('editor.tab_close_all', 'Tutup Semua Tab');

  UpdateInstructionPanelForActiveTab;
end;

procedure TFrameEditorWorkspace.ApplyConfigToSynEdit(AEdit: TSynEdit;
  const ACfg: TEditorConfig);
var
  Opts: TSynEditorOptions;
  I: Integer;
begin
  if AEdit = nil then
    Exit;

  AEdit.Color := CLR_LIGHT_SURFACE;
  AEdit.Font.Name := ACfg.FontName;
  AEdit.Font.Size := ACfg.FontSize;
  AEdit.Font.Color := CLR_TEXT_PRIMARY;
  AEdit.TabWidth := ACfg.TabWidth;
  AEdit.RightEdge := 88;
  AEdit.RightEdgeColor := CLR_LIGHT_BORDER;
  AEdit.LineHighlightColor.Background := $00FAF5F0;
  AEdit.Gutter.Color := CLR_LIGHT_PANEL_ALT;

  Opts := AEdit.Options;
  if ACfg.IndentWithSpaces then
    Include(Opts, eoTabsToSpaces)
  else
    Exclude(Opts, eoTabsToSpaces);

  if ACfg.AutoIndent then
    Include(Opts, eoAutoIndent)
  else
    Exclude(Opts, eoAutoIndent);

  if ACfg.HighlightBrackets then
    Include(Opts, eoBracketHighlight)
  else
    Exclude(Opts, eoBracketHighlight);

  Include(Opts, eoSmartTabs);
  Include(Opts, eoKeepCaretX);
  Exclude(Opts, eoScrollPastEol);
  AEdit.Options := Opts;

  for I := 0 to AEdit.Gutter.Parts.Count - 1 do
  begin
    if AEdit.Gutter.Parts[I] is TSynGutterLineNumber then
      AEdit.Gutter.Parts[I].Visible := ACfg.ShowLineNumbers
    else if AEdit.Gutter.Parts[I] is TSynGutterCodeFolding then
      AEdit.Gutter.Parts[I].Visible := ACfg.CodeFolding;
  end;
end;

procedure TFrameEditorWorkspace.ApplyEditorConfig(const ACfg: TEditorConfig);
var
  I: Integer;
begin
  FEditorCfg := ACfg;
  for I := 0 to pcEditors.PageCount - 1 do
    if pcEditors.Pages[I] is TEditorTabSheet then
      ApplyConfigToSynEdit(TEditorTabSheet(pcEditors.Pages[I]).Editor, FEditorCfg);
end;

procedure TFrameEditorWorkspace.SetInstructionPanelVisible(AVisible: Boolean);
begin
  FShowInstructionPref := AVisible;
  UpdateInstructionPanelForActiveTab;
end;

function TFrameEditorWorkspace.CreateEditorTab(const ACaption: string;
  AKind: TEditorTabKind): TEditorTabSheet;
var
  Ed: TSynEdit;
begin
  Result := TEditorTabSheet.Create(pcEditors);
  Result.PageControl := pcEditors;
  Result.Meta.TabKind := AKind;
  Result.Meta.DisplayTitle := ACaption;
  Result.Meta.IsModified := False;

  Ed := TSynEdit.Create(Result);
  Ed.Parent := Result;
  Ed.Align := alClient;
  Ed.BorderStyle := bsNone;
  Ed.Highlighter := synPython;
  Ed.ReadOnly := (AKind = etkReadOnlySolution);
  Ed.OnChange := @HandleEditorChange;
  Ed.OnStatusChange := @HandleEditorStatusChange;
  Ed.OnKeyDown := @HandleEditorKeyDown;
  Ed.OnSpecialLineColors := @HandleEditorSpecialLineColors;
  ApplyConfigToSynEdit(Ed, FEditorCfg);

  Result.Editor := Ed;
  UpdateTabCaption(Result);
end;

procedure TFrameEditorWorkspace.UpdateTabCaption(ATab: TEditorTabSheet);
var
  TitleText: string;
begin
  if ATab = nil then
    Exit;

  TitleText := ATab.Meta.DisplayTitle;
  if ATab.Meta.IsModified and (ATab.Meta.TabKind <> etkReadOnlySolution) then
    TitleText := '*' + TitleText;

  if ATab.Caption <> TitleText then
    ATab.Caption := TitleText;
end;

procedure TFrameEditorWorkspace.RenderLessonInstruction(ATab: TEditorTabSheet);
var
  Lines: TStringList;
  Hints: TLessonHintArray;
  I: Integer;
begin
  memInstruction.Lines.BeginUpdate;
  try
    memInstruction.Lines.Clear;
    if (ATab = nil) or (not ATab.HasLesson) then
      Exit;

    Lines := TStringList.Create;
    try
      Lines.Text := ATab.LessonInfo.InstructionMd;

      if ATab.LessonProgress.HintsUsedLevel > 0 then
      begin
        Hints := CurriculumRepo.GetLessonHints(
          ATab.LessonInfo.LessonId,
          ATab.LessonProgress.HintsUsedLevel
        );
        if Length(Hints) > 0 then
        begin
          Lines.Add('');
          Lines.Add('--- ' + Tr('editor.hints_section', 'Petunjuk Terbuka') + ' ---');
          for I := 0 to High(Hints) do
            Lines.Add(Format('[%d] %s', [Hints[I].HintLevel, Hints[I].HintText]));
        end;
      end;

      memInstruction.Lines.Assign(Lines);
    finally
      Lines.Free;
    end;
  finally
    memInstruction.Lines.EndUpdate;
  end;
end;

procedure TFrameEditorWorkspace.UpdateInstructionPanelForActiveTab;
var
  Tab: TEditorTabSheet;
  ShowPanel, SolutionUnlocked: Boolean;
  UsedHints: Integer;
begin
  Tab := GetActiveTabSheet;
  ShowPanel := FShowInstructionPref and (Tab <> nil) and
               Tab.HasLesson and (Tab.Meta.TabKind = etkLesson);

  pnlInstruction.Visible := ShowPanel;
  splInstruction.Visible := ShowPanel and (not FInstrCollapsed);

  if not ShowPanel then
    Exit;

  lblLessonTitle.Caption := Tab.LessonInfo.Title;

  case Tab.LessonProgress.Status of
    lpsPassed:
      begin
        lblLessonBadge.Font.Color := CLR_PASS_BADGE;
        lblLessonBadge.Caption := Format('%s (%d/100)',
          [Tr('status.passed', 'LULUS'), Tab.LessonProgress.BestScore]);
      end;
    lpsFailed:
      begin
        lblLessonBadge.Font.Color := CLR_FAIL_BADGE;
        lblLessonBadge.Caption := Format('%s (%d/100)',
          [Tr('status.failed', 'GAGAL'), Tab.LessonProgress.BestScore]);
      end;
    lpsInProgress:
      begin
        lblLessonBadge.Font.Color := CLR_ACCENT_BLUE;
        lblLessonBadge.Caption := Tr('status.in_progress', 'PROSES');
      end;
  else
    lblLessonBadge.Font.Color := CLR_IDLE_BADGE;
    lblLessonBadge.Caption := Tr('status.not_started', 'BARU');
  end;

  UsedHints := Tab.LessonProgress.HintsUsedLevel;
  btnHint.Caption := Format('%s (%d/3)', [Tr('editor.hint_btn', 'Petunjuk'), UsedHints]);

  SolutionUnlocked := Tab.LessonProgress.IsSolutionUnlocked or
    (Tab.LessonProgress.Status = lpsPassed) or
    (Tab.LessonInfo.UnlockSolutionAfterAttempts <= 0) or
    (Tab.LessonProgress.AttemptsCount >= Tab.LessonInfo.UnlockSolutionAfterAttempts);

  if SolutionUnlocked then
    btnViewSolution.Caption := Tr('editor.view_solution', 'Lihat Solusi')
  else
    btnViewSolution.Caption := Tr('editor.view_solution_locked', 'Solusi (Terkunci)');

  if FInstrCollapsed then
  begin
    memInstruction.Visible := False;
    pnlInstruction.Height := INSTR_COLLAPSED_H;
    btnToggleInstr.Caption := GLYPH_DOWN;
  end
  else
  begin
    memInstruction.Visible := True;
    if FSavedInstrHeight < 80 then
      FSavedInstrHeight := INSTR_DEFAULT_H;
    pnlInstruction.Height := FSavedInstrHeight;
    btnToggleInstr.Caption := GLYPH_UP;
  end;

  RenderLessonInstruction(Tab);
end;

function TFrameEditorWorkspace.FindTabByFilePath(
  const AFilePath: string): TEditorTabSheet;
var
  I: Integer;
  NormPath: string;
  Tab: TEditorTabSheet;
begin
  Result := nil;
  NormPath := ExpandFileName(Trim(AFilePath));
  if NormPath = '' then
    Exit;

  for I := 0 to pcEditors.PageCount - 1 do
    if pcEditors.Pages[I] is TEditorTabSheet then
    begin
      Tab := TEditorTabSheet(pcEditors.Pages[I]);
      if (Tab.Meta.TabKind = etkFreeFile) and
         (Tab.Meta.FilePath <> '') and
         SameText(ExpandFileName(Tab.Meta.FilePath), NormPath) then
        Exit(Tab);
    end;
end;

function TFrameEditorWorkspace.FindTabByLessonId(const ALessonId: string;
  AKind: TEditorTabKind): TEditorTabSheet;
var
  I: Integer;
  Tab: TEditorTabSheet;
begin
  Result := nil;
  if Trim(ALessonId) = '' then
    Exit;

  for I := 0 to pcEditors.PageCount - 1 do
    if pcEditors.Pages[I] is TEditorTabSheet then
    begin
      Tab := TEditorTabSheet(pcEditors.Pages[I]);
      if (Tab.Meta.TabKind = AKind) and
         SameText(Tab.Meta.LessonId, ALessonId) then
        Exit(Tab);
    end;
end;

function TFrameEditorWorkspace.GetActiveTabSheet: TEditorTabSheet;
begin
  if (pcEditors.ActivePage <> nil) and (pcEditors.ActivePage is TEditorTabSheet) then
    Result := TEditorTabSheet(pcEditors.ActivePage)
  else
    Result := nil;
end;

function TFrameEditorWorkspace.GetActiveSynEdit: TSynEdit;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  if Tab <> nil then
    Result := Tab.Editor
  else
    Result := nil;
end;

procedure TFrameEditorWorkspace.NotifyActiveTabChanged;
begin
  UpdateInstructionPanelForActiveTab;
  if Assigned(FOnActiveTabChanged) then
    FOnActiveTabChanged(Self);
  if Assigned(FOnCaretStatusChanged) then
    FOnCaretStatusChanged(Self);
end;

function TFrameEditorWorkspace.NewUntitledTab(
  const AInitialCode: string): TEditorTabSheet;
var
  Title: string;
begin
  Inc(FUntitledCounter);
  Title := Format('untitled_%d.py', [FUntitledCounter]);
  Result := CreateEditorTab(Title, etkFreeFile);
  Result.Editor.Text := AInitialCode;
  Result.Editor.Modified := False;
  Result.Meta.IsModified := False;
  UpdateTabCaption(Result);

  pcEditors.ActivePage := Result;
  NotifyActiveTabChanged;
  FocusActiveEditor;
end;

function TFrameEditorWorkspace.OpenFile(const AFilePath: string): Boolean;
var
  FullPath, FileText: string;
  Tab: TEditorTabSheet;
begin
  Result := False;
  FullPath := Trim(AFilePath);
  if FullPath = '' then
    Exit;
  FullPath := ExpandFileName(FullPath);
  if not FileExists(FullPath) then
    Exit;

  Tab := FindTabByFilePath(FullPath);
  if Tab <> nil then
  begin
    pcEditors.ActivePage := Tab;
    NotifyActiveTabChanged;
    FocusActiveEditor;
    Exit(True);
  end;

  if not ReadTextFileUtf8(FullPath, FileText) then
  begin
    MessageDlg(
      TrFmt('error.open_file_failed', [FullPath], 'Gagal membuka berkas: ' + FullPath),
      mtError, [mbOK], 0
    );
    Exit(False);
  end;

  Tab := CreateEditorTab(ExtractFileName(FullPath), etkFreeFile);
  Tab.Meta.FilePath := FullPath;
  Tab.Editor.Lines.BeginUpdate;
  try
    Tab.Editor.Text := FileText;
  finally
    Tab.Editor.Lines.EndUpdate;
  end;
  Tab.Editor.Modified := False;
  Tab.Meta.IsModified := False;
  UpdateTabCaption(Tab);

  pcEditors.ActivePage := Tab;
  NotifyActiveTabChanged;
  FocusActiveEditor;
  Result := True;
end;

function TFrameEditorWorkspace.OpenLesson(const ALessonId: string): Boolean;
var
  Tab: TEditorTabSheet;
  Lesson: TLessonInfo;
  Prog: TLessonProgress;
  CurrId, InitialCode: string;
  HasProg: Boolean;
begin
  Result := False;
  if Trim(ALessonId) = '' then
    Exit;

  Tab := FindTabByLessonId(ALessonId, etkLesson);
  if Tab <> nil then
  begin
    pcEditors.ActivePage := Tab;
    RefreshActiveLessonStatus;
    NotifyActiveTabChanged;
    FocusActiveEditor;
    Exit(True);
  end;

  if not CurriculumRepo.GetLessonById(ALessonId, Lesson) then
    Exit(False);

  CurrId := CurriculumRepo.GetLessonCurriculumId(ALessonId);
  if CurrId = '' then
    CurrId := ConfigMgr.Config.ActiveCurriculumId;

  ProgressRepo.MarkLessonOpened(ALessonId, CurrId, Lesson.StarterCode);
  HasProg := ProgressRepo.GetLessonProgress(ALessonId, Prog);

  if HasProg and (Trim(Prog.CurrentCode) <> '') then
    InitialCode := Prog.CurrentCode
  else
    InitialCode := Lesson.StarterCode;

  Tab := CreateEditorTab(Lesson.Title, etkLesson);
  Tab.HasLesson := True;
  Tab.CurriculumId := CurrId;
  Tab.LessonInfo := Lesson;
  Tab.LessonProgress := Prog;
  Tab.Meta.LessonId := Lesson.LessonId;
  Tab.Meta.ChapterId := Lesson.ChapterId;
  Tab.Meta.LastAttemptId := Prog.LastAttemptId;

  Tab.Editor.Lines.BeginUpdate;
  try
    Tab.Editor.Text := InitialCode;
  finally
    Tab.Editor.Lines.EndUpdate;
  end;
  Tab.Editor.Modified := False;
  Tab.Meta.IsModified := False;
  UpdateTabCaption(Tab);

  pcEditors.ActivePage := Tab;
  NotifyActiveTabChanged;
  FocusActiveEditor;
  Result := True;
end;

function TFrameEditorWorkspace.OpenReadOnlySolution(
  const ALesson: TLessonInfo): Boolean;
var
  Tab: TEditorTabSheet;
begin
  Result := False;
  if Trim(ALesson.LessonId) = '' then
    Exit;

  Tab := FindTabByLessonId(ALesson.LessonId, etkReadOnlySolution);
  if Tab <> nil then
  begin
    pcEditors.ActivePage := Tab;
    NotifyActiveTabChanged;
    Exit(True);
  end;

  Tab := CreateEditorTab(
    Tr('editor.solution_prefix', '[Solusi] ') + ALesson.Title,
    etkReadOnlySolution
  );
  Tab.HasLesson := True;
  Tab.LessonInfo := ALesson;
  Tab.Meta.LessonId := ALesson.LessonId;
  Tab.Meta.ChapterId := ALesson.ChapterId;

  Tab.Editor.Lines.BeginUpdate;
  try
    Tab.Editor.Text := ALesson.SolutionCode;
  finally
    Tab.Editor.Lines.EndUpdate;
  end;
  Tab.Editor.Modified := False;
  Tab.Meta.IsModified := False;
  UpdateTabCaption(Tab);

  pcEditors.ActivePage := Tab;
  NotifyActiveTabChanged;
  Result := True;
end;

function TFrameEditorWorkspace.SaveTab(ATab: TEditorTabSheet;
  AForceSaveAs: Boolean): Boolean;
var
  TargetPath: string;
begin
  Result := False;
  if ATab = nil then
    Exit;

  case ATab.Meta.TabKind of
    etkReadOnlySolution:
      Exit(True);

    etkLesson:
      begin
        if not AForceSaveAs then
        begin
          Result := ProgressRepo.SaveDraftCode(
            ATab.Meta.LessonId, ATab.CurriculumId, ATab.Editor.Text
          );
          if Result then
          begin
            ATab.LessonProgress.CurrentCode := ATab.Editor.Text;
            ATab.Editor.Modified := False;
            ATab.Meta.IsModified := False;
            UpdateTabCaption(ATab);
          end;
          Exit;
        end;
        { Save As dari latihan mengekspor salinan ke berkas .py biasa }
        dlgSavePy.FileName := ATab.Meta.LessonId + DEFAULT_PYTHON_FILE_EXT;
        if dlgSavePy.Execute then
          Result := WriteTextFileUtf8NoBom(dlgSavePy.FileName, ATab.Editor.Text);
      end;

    etkFreeFile:
      begin
        TargetPath := ATab.Meta.FilePath;
        if AForceSaveAs or (Trim(TargetPath) = '') then
        begin
          if TargetPath <> '' then
          begin
            dlgSavePy.InitialDir := ExtractFileDir(TargetPath);
            dlgSavePy.FileName := ExtractFileName(TargetPath);
          end
          else
          begin
            if DirectoryExists(ConfigMgr.Config.LastProjectFolder) then
              dlgSavePy.InitialDir := ConfigMgr.Config.LastProjectFolder;
            dlgSavePy.FileName := ATab.Meta.DisplayTitle;
          end;

          if not dlgSavePy.Execute then
            Exit(False);
          TargetPath := dlgSavePy.FileName;
        end;

        if not WriteTextFileUtf8NoBom(TargetPath, ATab.Editor.Text) then
        begin
          MessageDlg(
            TrFmt('error.save_file_failed', [TargetPath], 'Gagal menyimpan berkas: ' + TargetPath),
            mtError, [mbOK], 0
          );
          Exit(False);
        end;

        ATab.Meta.FilePath := ExpandFileName(TargetPath);
        ATab.Meta.DisplayTitle := ExtractFileName(ATab.Meta.FilePath);
        ATab.Editor.Modified := False;
        ATab.Meta.IsModified := False;
        UpdateTabCaption(ATab);
        NotifyActiveTabChanged;
        Result := True;
      end;
  end;
end;

function TFrameEditorWorkspace.SaveActiveTab(AForceSaveAs: Boolean): Boolean;
begin
  Result := SaveTab(GetActiveTabSheet, AForceSaveAs);
end;

function TFrameEditorWorkspace.SaveAllModified: Boolean;
var
  I: Integer;
  Tab: TEditorTabSheet;
begin
  Result := True;
  for I := 0 to pcEditors.PageCount - 1 do
    if pcEditors.Pages[I] is TEditorTabSheet then
    begin
      Tab := TEditorTabSheet(pcEditors.Pages[I]);
      if Tab.Meta.IsModified and (Tab.Meta.TabKind <> etkReadOnlySolution) then
        if not SaveTab(Tab, False) then
          Result := False;
    end;
end;

function TFrameEditorWorkspace.SaveActiveBeforeRun: Boolean;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  if Tab = nil then
    Exit(False);

  if Tab.Meta.TabKind = etkLesson then
    Result := SaveTab(Tab, False)
  else if (Tab.Meta.TabKind = etkFreeFile) and (Tab.Meta.FilePath <> '') and Tab.Meta.IsModified then
    Result := SaveTab(Tab, False)
  else
    Result := True;
end;

function TFrameEditorWorkspace.PromptSaveIfModified(ATab: TEditorTabSheet): Boolean;
var
  Resp: TModalResult;
begin
  Result := True;
  if (ATab = nil) or (not ATab.Meta.IsModified) or (ATab.Meta.TabKind = etkReadOnlySolution) then
    Exit;

  { Draf latihan otomatis disimpan ke progress.db tanpa mengganggu alur belajar }
  if ATab.Meta.TabKind = etkLesson then
  begin
    SaveTab(ATab, False);
    Exit(True);
  end;

  pcEditors.ActivePage := ATab;
  Resp := MessageDlg(
    TrFmt('editor.confirm_save_close', [ATab.Meta.DisplayTitle],
      Format('Simpan perubahan pada "%s" sebelum menutup tab?', [ATab.Meta.DisplayTitle])),
    mtConfirmation, [mbYes, mbNo, mbCancel], 0
  );
  case Resp of
    mrYes:    Result := SaveTab(ATab, False);
    mrNo:     Result := True;
  else
    Result := False;
  end;
end;

function TFrameEditorWorkspace.CloseTab(ATab: TEditorTabSheet;
  AConfirmModified: Boolean): Boolean;
begin
  Result := False;
  if ATab = nil then
    Exit;

  if AConfirmModified and (not PromptSaveIfModified(ATab)) then
    Exit(False);

  ATab.Free;
  NotifyActiveTabChanged;
  Result := True;
end;

function TFrameEditorWorkspace.CloseActiveTab(AConfirmModified: Boolean): Boolean;
begin
  Result := CloseTab(GetActiveTabSheet, AConfirmModified);
end;

procedure TFrameEditorWorkspace.CloseOtherTabs(AKeepTab: TEditorTabSheet);
var
  I: Integer;
  Tab: TEditorTabSheet;
begin
  for I := pcEditors.PageCount - 1 downto 0 do
    if pcEditors.Pages[I] is TEditorTabSheet then
    begin
      Tab := TEditorTabSheet(pcEditors.Pages[I]);
      if Tab <> AKeepTab then
        if not CloseTab(Tab, True) then
          Exit;
    end;
end;

function TFrameEditorWorkspace.CloseAllTabs(AConfirmModified: Boolean): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := pcEditors.PageCount - 1 downto 0 do
    if pcEditors.Pages[I] is TEditorTabSheet then
      if not CloseTab(TEditorTabSheet(pcEditors.Pages[I]), AConfirmModified) then
        Exit(False);
end;

function TFrameEditorWorkspace.CanCloseAllTabs: Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 0 to pcEditors.PageCount - 1 do
    if pcEditors.Pages[I] is TEditorTabSheet then
      if not PromptSaveIfModified(TEditorTabSheet(pcEditors.Pages[I])) then
        Exit(False);
end;

procedure TFrameEditorWorkspace.HandleExternalFileRenamed(
  const AOldPath, ANewPath: string);
var
  Tab: TEditorTabSheet;
begin
  Tab := FindTabByFilePath(AOldPath);
  if Tab <> nil then
  begin
    Tab.Meta.FilePath := ExpandFileName(ANewPath);
    Tab.Meta.DisplayTitle := ExtractFileName(Tab.Meta.FilePath);
    UpdateTabCaption(Tab);
    if Tab = GetActiveTabSheet then
      NotifyActiveTabChanged;
  end;
end;

procedure TFrameEditorWorkspace.HandleExternalFileDeleted(
  const AFilePath: string);
var
  Tab: TEditorTabSheet;
begin
  Tab := FindTabByFilePath(AFilePath);
  if Tab <> nil then
  begin
    Tab.Meta.FilePath := '';
    Tab.Meta.IsModified := True;
    UpdateTabCaption(Tab);
  end;
end;

procedure TFrameEditorWorkspace.RefreshActiveLessonStatus;
var
  Tab: TEditorTabSheet;
  Prog: TLessonProgress;
begin
  Tab := GetActiveTabSheet;
  if (Tab = nil) or (not Tab.HasLesson) or (Tab.Meta.TabKind <> etkLesson) then
    Exit;

  if ProgressRepo.GetLessonProgress(Tab.Meta.LessonId, Prog) then
  begin
    Tab.LessonProgress := Prog;
    Tab.Meta.LastAttemptId := Prog.LastAttemptId;
  end;
  UpdateInstructionPanelForActiveTab;
end;

procedure TFrameEditorWorkspace.SyncOpenLessonsWithCurriculum;
var
  I: Integer;
  Tab: TEditorTabSheet;
  UpdatedLesson: TLessonInfo;
  Prog: TLessonProgress;
  CurrId: string;
begin
  for I := pcEditors.PageCount - 1 downto 0 do
  begin
    if not (pcEditors.Pages[I] is TEditorTabSheet) then
      Continue;

    Tab := TEditorTabSheet(pcEditors.Pages[I]);
    if not (Tab.Meta.TabKind in [etkLesson, etkReadOnlySolution]) then
      Continue;

    if not CurriculumRepo.GetLessonById(Tab.Meta.LessonId, UpdatedLesson) then
    begin
      Tab.Free;
      Continue;
    end;

    CurrId := CurriculumRepo.GetLessonCurriculumId(UpdatedLesson.LessonId);
    Tab.LessonInfo := UpdatedLesson;
    Tab.CurriculumId := CurrId;
    Tab.Meta.ChapterId := UpdatedLesson.ChapterId;

    if Tab.Meta.TabKind = etkReadOnlySolution then
    begin
      Tab.Meta.DisplayTitle := Tr('editor.solution_prefix', '[Solusi] ') + UpdatedLesson.Title;
      Tab.Editor.Lines.BeginUpdate;
      try
        Tab.Editor.Text := UpdatedLesson.SolutionCode;
      finally
        Tab.Editor.Lines.EndUpdate;
      end;
      Tab.Editor.Modified := False;
      Tab.Meta.IsModified := False;
    end
    else
    begin
      Tab.Meta.DisplayTitle := UpdatedLesson.Title;
      if ProgressRepo.GetLessonProgress(UpdatedLesson.LessonId, Prog) then
      begin
        Tab.LessonProgress := Prog;
        Tab.Meta.LastAttemptId := Prog.LastAttemptId;
      end;
    end;

    UpdateTabCaption(Tab);
  end;

  NotifyActiveTabChanged;
end;

procedure TFrameEditorWorkspace.HighlightTraceLine(ALineNo: Integer;
  AIsError: Boolean; AScrollToLine: Boolean);
var
  Tab: TEditorTabSheet;
  TargetLine: Integer;
begin
  Tab := GetActiveTabSheet;
  if (Tab = nil) or (Tab.Editor = nil) then
    Exit;

  if ALineNo <= 0 then
  begin
    ClearTraceHighlight;
    Exit;
  end;

  TargetLine := ALineNo;
  if (Tab.Editor.Lines.Count > 0) and (TargetLine > Tab.Editor.Lines.Count) then
    TargetLine := Tab.Editor.Lines.Count;

  Tab.TraceHighlightLine := TargetLine;
  Tab.TraceHighlightIsError := AIsError;

  if AScrollToLine then
  begin
    Tab.Editor.CaretY := TargetLine;
    Tab.Editor.CaretX := 1;
    if (TargetLine < Tab.Editor.TopLine) or
       (TargetLine >= Tab.Editor.TopLine + Tab.Editor.LinesInWindow) then
    begin
      if TargetLine > 5 then
        Tab.Editor.TopLine := TargetLine - 5
      else
        Tab.Editor.TopLine := 1;
    end;
  end;

  Tab.Editor.Invalidate;
end;

procedure TFrameEditorWorkspace.ClearTraceHighlight;
var
  I: Integer;
  Tab: TEditorTabSheet;
begin
  for I := 0 to pcEditors.PageCount - 1 do
    if pcEditors.Pages[I] is TEditorTabSheet then
    begin
      Tab := TEditorTabSheet(pcEditors.Pages[I]);
      if Tab.TraceHighlightLine > 0 then
      begin
        Tab.TraceHighlightLine := 0;
        Tab.TraceHighlightIsError := False;
        if Tab.Editor <> nil then
          Tab.Editor.Invalidate;
      end;
    end;
end;

procedure TFrameEditorWorkspace.HandleEditorChange(Sender: TObject);
var
  Tab: TEditorTabSheet;
begin
  if not (Sender is TSynEdit) then
    Exit;
  if TSynEdit(Sender).Parent is TEditorTabSheet then
  begin
    Tab := TEditorTabSheet(TSynEdit(Sender).Parent);
    if Tab.Meta.TabKind <> etkReadOnlySolution then
    begin
      Tab.Meta.IsModified := True;
      UpdateTabCaption(Tab);
    end;
  end;
end;

procedure TFrameEditorWorkspace.HandleEditorStatusChange(Sender: TObject;
  Changes: TSynStatusChanges);
begin
  if ([scCaretX, scCaretY, scSelection, scModified] * Changes) <> [] then
    if Assigned(FOnCaretStatusChanged) then
      FOnCaretStatusChanged(Self);
end;

procedure TFrameEditorWorkspace.HandleEditorKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) and pnlFindBar.Visible then
  begin
    Key := 0;
    HideFindBar;
  end;
end;

procedure TFrameEditorWorkspace.HandleEditorSpecialLineColors(Sender: TObject;
  Line: Integer; var Special: Boolean; var FG, BG: TColor);
var
  Tab: TEditorTabSheet;
begin
  if not (Sender is TSynEdit) then
    Exit;
  if not (TSynEdit(Sender).Parent is TEditorTabSheet) then
    Exit;

  Tab := TEditorTabSheet(TSynEdit(Sender).Parent);
  if (Tab.TraceHighlightLine > 0) and (Line = Tab.TraceHighlightLine) then
  begin
    Special := True;
    if Tab.TraceHighlightIsError then
    begin
      BG := CLR_FAIL_BG;
      FG := CLR_FAIL_BADGE;
    end
    else
    begin
      BG := CLR_TRACE_LINE_BG;
      FG := CLR_TEXT_PRIMARY;
    end;
  end;
end;

procedure TFrameEditorWorkspace.pcEditorsChange(Sender: TObject);
begin
  NotifyActiveTabChanged;
end;

procedure TFrameEditorWorkspace.pcEditorsCloseTabClicked(Sender: TObject);
begin
  if Sender is TEditorTabSheet then
    CloseTab(TEditorTabSheet(Sender), True);
end;

procedure TFrameEditorWorkspace.pmEditorTabsPopup(Sender: TObject);
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  miTabSave.Enabled := (Tab <> nil) and (Tab.Meta.TabKind <> etkReadOnlySolution);
  miTabClose.Enabled := Tab <> nil;
  miTabCloseOthers.Enabled := pcEditors.PageCount > 1;
  miTabCloseAll.Enabled := pcEditors.PageCount > 0;
end;

procedure TFrameEditorWorkspace.miTabSaveClick(Sender: TObject);
begin
  SaveActiveTab(False);
end;

procedure TFrameEditorWorkspace.miTabCloseClick(Sender: TObject);
begin
  CloseActiveTab(True);
end;

procedure TFrameEditorWorkspace.miTabCloseOthersClick(Sender: TObject);
begin
  CloseOtherTabs(GetActiveTabSheet);
end;

procedure TFrameEditorWorkspace.miTabCloseAllClick(Sender: TObject);
begin
  CloseAllTabs(True);
end;

procedure TFrameEditorWorkspace.btnToggleInstrClick(Sender: TObject);
begin
  if not FInstrCollapsed then
    FSavedInstrHeight := pnlInstruction.Height;
  FInstrCollapsed := not FInstrCollapsed;
  UpdateInstructionPanelForActiveTab;
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnInstructionToggleChanged) then
    FOnInstructionToggleChanged(Self);
end;

procedure TFrameEditorWorkspace.btnHintClick(Sender: TObject);
var
  Tab: TEditorTabSheet;
  NextLevel: Integer;
  HintRec: TLessonHint;
begin
  Tab := GetActiveTabSheet;
  if (Tab = nil) or (not Tab.HasLesson) or (Tab.Meta.TabKind <> etkLesson) then
    Exit;

  AudioMgr.PlaySfx(sfxClick);

  NextLevel := Tab.LessonProgress.HintsUsedLevel + 1;
  if NextLevel > 3 then
  begin
    FInstrCollapsed := False;
    UpdateInstructionPanelForActiveTab;
    memInstruction.SelStart := Length(memInstruction.Text);
    MessageDlg(
      Tr('editor.all_hints_unlocked',
        'Seluruh 3 level petunjuk untuk latihan ini sudah ditampilkan pada panel instruksi.'),
      mtInformation, [mbOK], 0
    );
    Exit;
  end;

  if not CurriculumRepo.GetLessonHintByLevel(Tab.Meta.LessonId, NextLevel, HintRec) then
  begin
    MessageDlg(
      Tr('editor.no_more_hints', 'Tidak ada petunjuk tambahan untuk latihan ini.'),
      mtInformation, [mbOK], 0
    );
    Exit;
  end;

  ProgressRepo.UpdateHintsUsedLevel(Tab.Meta.LessonId, Tab.CurriculumId, NextLevel);
  Tab.LessonProgress.HintsUsedLevel := NextLevel;
  FInstrCollapsed := False;
  UpdateInstructionPanelForActiveTab;
  memInstruction.SelStart := Length(memInstruction.Text);

  if Assigned(FOnLessonProgressChanged) then
    FOnLessonProgressChanged(Self);
end;

procedure TFrameEditorWorkspace.btnResetCodeClick(Sender: TObject);
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  if (Tab = nil) or (not Tab.HasLesson) or (Tab.Meta.TabKind <> etkLesson) then
    Exit;

  if MessageDlg(
    Tr('editor.confirm_reset_code',
      'Kembalikan kode di editor ke kode awal latihan? Perubahan saat ini akan ditimpa.'),
    mtConfirmation, [mbYes, mbNo], 0
  ) <> mrYes then
    Exit;

  Tab.Editor.Lines.BeginUpdate;
  try
    Tab.Editor.Text := Tab.LessonInfo.StarterCode;
  finally
    Tab.Editor.Lines.EndUpdate;
  end;
  Tab.Editor.Modified := False;
  Tab.Meta.IsModified := False;
  ProgressRepo.ResetLessonCode(Tab.Meta.LessonId, Tab.CurriculumId, Tab.LessonInfo.StarterCode);
  UpdateTabCaption(Tab);
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFrameEditorWorkspace.btnViewSolutionClick(Sender: TObject);
var
  Tab: TEditorTabSheet;
  Unlocked: Boolean;
  Remaining: Integer;
begin
  Tab := GetActiveTabSheet;
  if (Tab = nil) or (not Tab.HasLesson) or (Tab.Meta.TabKind <> etkLesson) then
    Exit;

  Unlocked := Tab.LessonProgress.IsSolutionUnlocked or
    (Tab.LessonProgress.Status = lpsPassed) or
    (Tab.LessonInfo.UnlockSolutionAfterAttempts <= 0) or
    (Tab.LessonProgress.AttemptsCount >= Tab.LessonInfo.UnlockSolutionAfterAttempts);

  if not Unlocked then
  begin
    Remaining := Tab.LessonInfo.UnlockSolutionAfterAttempts - Tab.LessonProgress.AttemptsCount;
    if Remaining < 1 then
      Remaining := 1;
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg(
      TrFmt('editor.solution_locked_msg', [Remaining],
        Format('Solusi referensi akan terbuka setelah %d percobaan verifikasi lagi atau setelah latihan lulus.',
          [Remaining])),
      mtInformation, [mbOK], 0
    );
    Exit;
  end;

  AudioMgr.PlaySfx(sfxClick);
  OpenReadOnlySolution(Tab.LessonInfo);
end;

procedure TFrameEditorWorkspace.ShowFindBar(AFocusReplace: Boolean);
var
  Ed: TSynEdit;
  Sel: string;
begin
  pnlFindBar.Visible := True;
  Ed := GetActiveSynEdit;
  if Ed <> nil then
  begin
    Sel := Trim(Ed.SelText);
    if (Sel <> '') and (Pos(#10, Sel) = 0) and (Pos(#13, Sel) = 0) then
      edtFind.Text := Sel;
  end;

  if AFocusReplace and edtReplace.CanFocus then
  begin
    edtReplace.SetFocus;
    edtReplace.SelectAll;
  end
  else if edtFind.CanFocus then
  begin
    edtFind.SetFocus;
    edtFind.SelectAll;
  end;
end;

procedure TFrameEditorWorkspace.HideFindBar;
begin
  pnlFindBar.Visible := False;
  FocusActiveEditor;
end;

procedure TFrameEditorWorkspace.FindNext(ABackward: Boolean);
var
  Ed: TSynEdit;
  Opts: TSynSearchOptions;
  Needle: string;
begin
  Ed := GetActiveSynEdit;
  Needle := edtFind.Text;
  if (Ed = nil) or (Needle = '') then
    Exit;

  Opts := [];
  if chkMatchCase.Checked then
    Include(Opts, ssoMatchCase);
  if ABackward then
    Include(Opts, ssoBackwards);

  if Ed.SearchReplace(Needle, '', Opts) = 0 then
  begin
    { Bungkus pencarian dari awal/akhir dokumen jika tidak ditemukan }
    Include(Opts, ssoEntireScope);
    if Ed.SearchReplace(Needle, '', Opts) = 0 then
      AudioMgr.PlaySfx(sfxFail);
  end;
end;

procedure TFrameEditorWorkspace.ReplaceCurrent;
var
  Ed: TSynEdit;
  Opts: TSynSearchOptions;
  Needle: string;
begin
  Ed := GetActiveSynEdit;
  Needle := edtFind.Text;
  if (Ed = nil) or Ed.ReadOnly or (Needle = '') then
    Exit;

  Opts := [ssoReplace];
  if chkMatchCase.Checked then
    Include(Opts, ssoMatchCase);

  if Ed.SearchReplace(Needle, edtReplace.Text, Opts) = 0 then
    AudioMgr.PlaySfx(sfxFail);
end;

procedure TFrameEditorWorkspace.ReplaceAll;
var
  Ed: TSynEdit;
  Opts: TSynSearchOptions;
  Needle: string;
  Count: Integer;
begin
  Ed := GetActiveSynEdit;
  Needle := edtFind.Text;
  if (Ed = nil) or Ed.ReadOnly or (Needle = '') then
    Exit;

  Opts := [ssoReplace, ssoReplaceAll, ssoEntireScope];
  if chkMatchCase.Checked then
    Include(Opts, ssoMatchCase);

  Count := Ed.SearchReplace(Needle, edtReplace.Text, Opts);
  if Count > 0 then
    AudioMgr.PlaySfx(sfxClick)
  else
    AudioMgr.PlaySfx(sfxFail);
end;

procedure TFrameEditorWorkspace.btnFindNextClick(Sender: TObject);
begin
  FindNext(False);
end;

procedure TFrameEditorWorkspace.btnFindPrevClick(Sender: TObject);
begin
  FindNext(True);
end;

procedure TFrameEditorWorkspace.btnReplaceClick(Sender: TObject);
begin
  ReplaceCurrent;
end;

procedure TFrameEditorWorkspace.btnReplaceAllClick(Sender: TObject);
begin
  ReplaceAll;
end;

procedure TFrameEditorWorkspace.btnCloseFindClick(Sender: TObject);
begin
  HideFindBar;
end;

procedure TFrameEditorWorkspace.edtFindKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    FindNext(ssShift in Shift);
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    HideFindBar;
  end;
end;

procedure TFrameEditorWorkspace.edtReplaceKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    ReplaceCurrent;
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    HideFindBar;
  end;
end;

procedure TFrameEditorWorkspace.DoUndo;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if (Ed <> nil) and (not Ed.ReadOnly) then
    Ed.Undo;
end;

procedure TFrameEditorWorkspace.DoRedo;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if (Ed <> nil) and (not Ed.ReadOnly) then
    Ed.Redo;
end;

procedure TFrameEditorWorkspace.DoCut;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if (Ed <> nil) and (not Ed.ReadOnly) then
    Ed.CutToClipboard;
end;

procedure TFrameEditorWorkspace.DoCopy;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if Ed <> nil then
    Ed.CopyToClipboard;
end;

procedure TFrameEditorWorkspace.DoPaste;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if (Ed <> nil) and (not Ed.ReadOnly) then
    Ed.PasteFromClipboard;
end;

procedure TFrameEditorWorkspace.DoSelectAll;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if Ed <> nil then
    Ed.SelectAll;
end;

function TFrameEditorWorkspace.CanUndo: Boolean;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  Result := (Ed <> nil) and (not Ed.ReadOnly) and Ed.CanUndo;
end;

function TFrameEditorWorkspace.CanRedo: Boolean;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  Result := (Ed <> nil) and (not Ed.ReadOnly) and Ed.CanRedo;
end;

function TFrameEditorWorkspace.HasSelection: Boolean;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  Result := (Ed <> nil) and Ed.SelAvail;
end;

procedure TFrameEditorWorkspace.GotoLine(ALine: Integer; ACol: Integer);
var
  Ed: TSynEdit;
  TargetLine, TargetCol: Integer;
begin
  Ed := GetActiveSynEdit;
  if Ed = nil then
    Exit;

  TargetLine := ALine;
  if TargetLine < 1 then
    TargetLine := 1
  else if (Ed.Lines.Count > 0) and (TargetLine > Ed.Lines.Count) then
    TargetLine := Ed.Lines.Count;

  TargetCol := ACol;
  if TargetCol < 1 then
    TargetCol := 1;

  Ed.CaretY := TargetLine;
  Ed.CaretX := TargetCol;
  if TargetLine > 5 then
    Ed.TopLine := TargetLine - 5
  else
    Ed.TopLine := 1;
  FocusActiveEditor;
end;

procedure TFrameEditorWorkspace.InsertTextAtCaret(const AText: string);
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if (Ed <> nil) and (not Ed.ReadOnly) and (AText <> '') then
    Ed.InsertTextAtCaret(AText);
end;

procedure TFrameEditorWorkspace.FocusActiveEditor;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if (Ed <> nil) and Ed.CanFocus then
    Ed.SetFocus;
end;

function TFrameEditorWorkspace.HasActiveTab: Boolean;
begin
  Result := GetActiveTabSheet <> nil;
end;

function TFrameEditorWorkspace.GetActiveMeta(out AMeta: TEditorTabMeta): Boolean;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  if Tab <> nil then
  begin
    AMeta := Tab.Meta;
    Result := True;
  end
  else
  begin
    AMeta := Default(TEditorTabMeta);
    Result := False;
  end;
end;

function TFrameEditorWorkspace.GetActiveLesson(out ALesson: TLessonInfo;
  out ACurriculumId: string): Boolean;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  if (Tab <> nil) and Tab.HasLesson and (Tab.Meta.TabKind = etkLesson) then
  begin
    ALesson := Tab.LessonInfo;
    ACurriculumId := Tab.CurriculumId;
    Result := True;
  end
  else
  begin
    ALesson := Default(TLessonInfo);
    ACurriculumId := '';
    Result := False;
  end;
end;

function TFrameEditorWorkspace.GetActiveCode: string;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if Ed <> nil then
    Result := Ed.Text
  else
    Result := '';
end;

function TFrameEditorWorkspace.GetSelectedCode: string;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if Ed <> nil then
    Result := Ed.SelText
  else
    Result := '';
end;

function TFrameEditorWorkspace.GetActiveFilePath: string;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  if Tab <> nil then
    Result := Tab.Meta.FilePath
  else
    Result := '';
end;

function TFrameEditorWorkspace.GetActiveLessonId: string;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  if (Tab <> nil) and (Tab.Meta.TabKind = etkLesson) then
    Result := Tab.Meta.LessonId
  else
    Result := '';
end;

function TFrameEditorWorkspace.GetActiveCaretPos(out ALine,
  ACol: Integer): Boolean;
var
  Ed: TSynEdit;
begin
  Ed := GetActiveSynEdit;
  if Ed <> nil then
  begin
    ALine := Ed.CaretY;
    ACol := Ed.CaretX;
    Result := True;
  end
  else
  begin
    ALine := 1;
    ACol := 1;
    Result := False;
  end;
end;

function TFrameEditorWorkspace.IsActiveTabLesson: Boolean;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  Result := (Tab <> nil) and (Tab.Meta.TabKind = etkLesson);
end;

function TFrameEditorWorkspace.IsActiveTabReadOnly: Boolean;
var
  Tab: TEditorTabSheet;
begin
  Tab := GetActiveTabSheet;
  Result := (Tab <> nil) and (Tab.Meta.TabKind = etkReadOnlySolution);
end;

end.
