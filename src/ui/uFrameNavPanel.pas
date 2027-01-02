unit uFrameNavPanel;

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
  uAppTypes;

type
  TLessonSelectEvent = procedure(Sender: TObject; const ALessonId: string) of object;
  TCurriculumChangeEvent = procedure(Sender: TObject; const ACurriculumId: string) of object;
  TFileSelectEvent = procedure(Sender: TObject; const AFilePath: string) of object;
  TFolderChangeEvent = procedure(Sender: TObject; const AFolderPath: string) of object;
  TFileRenameEvent = procedure(Sender: TObject; const AOldPath, ANewPath: string) of object;

  TFrameNavPanel = class(TFrame)
    btnManageCurr: TButton;
    btnNewPyFile: TButton;
    btnOpenFolder: TButton;
    btnRefreshCurr: TButton;
    btnRefreshFiles: TButton;
    cbCurriculum: TComboBox;
    dlgSelectFolder: TSelectDirectoryDialog;
    edtFolderPath: TEdit;
    edtSearchCurr: TEdit;
    lblCurrProgress: TLabel;
    miFileDelete: TMenuItem;
    miFileNew: TMenuItem;
    miFileOpen: TMenuItem;
    miFileRename: TMenuItem;
    miFileReveal: TMenuItem;
    miFileSep1: TMenuItem;
    miFileSep2: TMenuItem;
    pbCurrProgress: TProgressBar;
    pcNav: TPageControl;
    pmFiles: TPopupMenu;
    pnlCurrFooter: TPanel;
    pnlCurrTop: TPanel;
    pnlFilesTop: TPanel;
    tsCurriculum: TTabSheet;
    tsFiles: TTabSheet;
    tvCurriculum: TTreeView;
    tvFiles: TTreeView;

    procedure btnManageCurrClick(Sender: TObject);
    procedure btnNewPyFileClick(Sender: TObject);
    procedure btnOpenFolderClick(Sender: TObject);
    procedure btnRefreshCurrClick(Sender: TObject);
    procedure btnRefreshFilesClick(Sender: TObject);
    procedure cbCurriculumChange(Sender: TObject);
    procedure edtSearchCurrChange(Sender: TObject);
    procedure miFileDeleteClick(Sender: TObject);
    procedure miFileNewClick(Sender: TObject);
    procedure miFileOpenClick(Sender: TObject);
    procedure miFileRenameClick(Sender: TObject);
    procedure miFileRevealClick(Sender: TObject);
    procedure pcNavChange(Sender: TObject);
    procedure pmFilesPopup(Sender: TObject);
    procedure tvCurriculumCustomDrawItem(Sender: TCustomTreeView;
      Node: TTreeNode; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure tvCurriculumDblClick(Sender: TObject);
    procedure tvCurriculumKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure tvFilesDblClick(Sender: TObject);
    procedure tvFilesExpanding(Sender: TObject; Node: TTreeNode;
      var AllowExpansion: Boolean);
    procedure tvFilesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    type
      TNavNodeRef = record
        IsChapter: Boolean;
        ChapterIdx: Integer;
        LessonIdx: Integer;
      end;
      TFileNodeRef = record
        FullPath: string;
        IsDir: Boolean;
        Loaded: Boolean;
      end;
  private
    FCurricula: TCurriculumInfoArray;
    FChapters: TChapterNavItemArray;
    FNavRefs: array of TNavNodeRef;
    FFileRefs: array of TFileNodeRef;

    FActiveCurriculumId: string;
    FActiveLessonId: string;
    FProjectFolder: string;
    FLoadingCurrCombo: Boolean;

    FOnLessonSelected: TLessonSelectEvent;
    FOnCurriculumChanged: TCurriculumChangeEvent;
    FOnManageCurricula: TNotifyEvent;
    FOnFileSelected: TFileSelectEvent;
    FOnFolderChanged: TFolderChangeEvent;
    FOnFileRenamed: TFileRenameEvent;
    FOnFileDeleted: TFileSelectEvent;
    FOnNavTabChanged: TNotifyEvent;

    function AddNavRef(AIsChapter: Boolean; AChapterIdx, ALessonIdx: Integer): Pointer;
    function TryGetNavRef(ANode: TTreeNode; out ARef: TNavNodeRef): Boolean; inline;
    function AddFileRef(const AFullPath: string; AIsDir, ALoaded: Boolean): Pointer;
    function TryGetFileRefIndex(ANode: TTreeNode; out AIndex: Integer): Boolean; inline;

    procedure RenderCurriculumTree(const AKeepLessonId: string);
    procedure UpdateCurriculumProgressBar;
    procedure ActivateSelectedLessonNode;

    procedure PopulateDirectoryNode(AParentNode: TTreeNode; const ADirPath: string);
    function GetTargetDirectoryForNewFile: string;
    procedure CreateNewPythonFileIn(const ADirPath: string);
    procedure ActivateSelectedFileNode;

    function GetActiveTabIndex: Integer;
    procedure SetActiveTabIndex(AValue: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure InitializePanel;
    procedure ApplyLocalization;

    procedure ReloadCurricula(const ASelectCurriculumId: string = '');
    procedure RefreshCurriculumTree(const AKeepLessonId: string = '');
    procedure SelectLessonById(const ALessonId: string);

    procedure LoadProjectFolder(const AFolderPath: string);
    procedure RefreshFileTree;

    property ActiveCurriculumId: string read FActiveCurriculumId;
    property ActiveLessonId: string read FActiveLessonId;
    property ProjectFolder: string read FProjectFolder;
    property ActiveTabIndex: Integer read GetActiveTabIndex write SetActiveTabIndex;

    property OnLessonSelected: TLessonSelectEvent read FOnLessonSelected write FOnLessonSelected;
    property OnCurriculumChanged: TCurriculumChangeEvent read FOnCurriculumChanged write FOnCurriculumChanged;
    property OnManageCurricula: TNotifyEvent read FOnManageCurricula write FOnManageCurricula;
    property OnFileSelected: TFileSelectEvent read FOnFileSelected write FOnFileSelected;
    property OnFolderChanged: TFolderChangeEvent read FOnFolderChanged write FOnFolderChanged;
    property OnFileRenamed: TFileRenameEvent read FOnFileRenamed write FOnFileRenamed;
    property OnFileDeleted: TFileSelectEvent read FOnFileDeleted write FOnFileDeleted;
    property OnNavTabChanged: TNotifyEvent read FOnNavTabChanged write FOnNavTabChanged;
  end;

implementation

{$R *.lfm}

uses
  Windows,
  ShellApi,
  uLocalization,
  uConfigManager,
  uCurriculumRepo,
  uAudioManager;

const
  GLYPH_PASSED      = #$E2#$9C#$93' '; { ✓ }
  GLYPH_FAILED      = #$E2#$9C#$97' '; { ✗ }
  GLYPH_IN_PROGRESS = #$E2#$97#$8F' '; { ● }
  GLYPH_NOT_STARTED = #$E2#$97#$8B' '; { ○ }
  GLYPH_LOCKED      = #$E2#$8A#$98' '; { ⊘ }

function RemoveFolderRecursiveW(const ADirPath: string): Boolean;
var
  SearchPath, FullEntry, NameW: UnicodeString;
  FD: TWin32FindDataW;
  HFind: THandle;
begin
  Result := True;
  if (Trim(ADirPath) = '') or (not DirectoryExists(ADirPath)) then
    Exit(True);

  SearchPath := UnicodeString(IncludeTrailingPathDelimiter(ADirPath) + '*');
  HFind := FindFirstFileW(PWideChar(SearchPath), FD);
  if HFind <> INVALID_HANDLE_VALUE then
  begin
    try
      repeat
        NameW := UnicodeString(PWideChar(@FD.cFileName[0]));
        if (NameW = '.') or (NameW = '..') then
          Continue;

        FullEntry := UnicodeString(IncludeTrailingPathDelimiter(ADirPath)) + NameW;
        if (FD.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
        begin
          if not RemoveFolderRecursiveW(UTF8Encode(FullEntry)) then
            Result := False;
        end
        else
        begin
          if (FD.dwFileAttributes and FILE_ATTRIBUTE_READONLY) <> 0 then
            SetFileAttributesW(PWideChar(FullEntry), FILE_ATTRIBUTE_NORMAL);
          if not DeleteFileW(PWideChar(FullEntry)) then
            Result := False;
        end;
      until not FindNextFileW(HFind, FD);
    finally
      Windows.FindClose(HFind);
    end;
  end;

  FullEntry := UnicodeString(ExcludeTrailingPathDelimiter(ADirPath));
  if not RemoveDirectoryW(PWideChar(FullEntry)) then
    Result := False;
end;

function CompareCaseInsensitive(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := CompareText(List[Index1], List[Index2]);
end;

function FormatLessonLabel(const ALesson: TLessonNavItem): string;
var
  Prefix: string;
begin
  if ALesson.IsLocked then
    Prefix := GLYPH_LOCKED
  else
  begin
    case ALesson.Status of
      lpsPassed:     Prefix := GLYPH_PASSED;
      lpsFailed:     Prefix := GLYPH_FAILED;
      lpsInProgress: Prefix := GLYPH_IN_PROGRESS;
    else
      Prefix := GLYPH_NOT_STARTED;
    end;
  end;
  Result := Prefix + ALesson.Title;
end;

function FormatChapterLabel(const AChapter: TChapterNavItem): string;
var
  Prefix: string;
begin
  if AChapter.IsLocked then
    Prefix := GLYPH_LOCKED
  else
    Prefix := '';

  if AChapter.TotalRequiredLessons > 0 then
    Result := Format('%s%s (%d/%d)', [
      Prefix, AChapter.Title,
      AChapter.PassedRequiredLessons, AChapter.TotalRequiredLessons
    ])
  else
    Result := Prefix + AChapter.Title;
end;

function ShouldSkipDirName(const AName: string): Boolean; inline;
begin
  Result := (AName = '.') or (AName = '..') or
            SameText(AName, '__pycache__') or
            SameText(AName, '.git');
end;

{ TFrameNavPanel }

constructor TFrameNavPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FCurricula := nil;
  FChapters := nil;
  FNavRefs := nil;
  FFileRefs := nil;
  FActiveCurriculumId := '';
  FActiveLessonId := '';
  FProjectFolder := '';
  FLoadingCurrCombo := False;
end;

destructor TFrameNavPanel.Destroy;
begin
  FFileRefs := nil;
  FNavRefs := nil;
  FChapters := nil;
  FCurricula := nil;
  inherited Destroy;
end;

procedure TFrameNavPanel.InitializePanel;
begin
  ApplyLocalization;
  SetActiveTabIndex(ConfigMgr.Config.Layout.NavActiveTab);
  ReloadCurricula(ConfigMgr.Config.ActiveCurriculumId);

  if (Trim(ConfigMgr.Config.LastProjectFolder) <> '') and
     DirectoryExists(ConfigMgr.Config.LastProjectFolder) then
    LoadProjectFolder(ConfigMgr.Config.LastProjectFolder);
end;

procedure TFrameNavPanel.ApplyLocalization;
begin
  tsCurriculum.Caption := Tr('nav.tab_curriculum', 'Kurikulum');
  tsFiles.Caption := Tr('nav.tab_files', 'File');

  btnManageCurr.Hint := Tr('nav.manage_curriculum', 'Kelola / Buat Kurikulum (Manual & AI)');
  btnRefreshCurr.Hint := Tr('nav.refresh_curriculum', 'Muat ulang daftar kurikulum');
  edtSearchCurr.TextHint := Tr('nav.search_placeholder', 'Cari materi atau latihan...');

  btnOpenFolder.Caption := Tr('nav.open_folder', 'Buka Folder...');
  btnNewPyFile.Caption := Tr('nav.new_file', '+ File Baru');
  btnRefreshFiles.Hint := Tr('nav.refresh_files', 'Segarkan daftar berkas');
  edtFolderPath.TextHint := Tr('nav.no_folder', 'Belum ada folder proyek dibuka');
  dlgSelectFolder.Title := Tr('nav.select_folder_title', 'Pilih Folder Proyek Python');

  miFileOpen.Caption := Tr('nav.ctx_open', 'Buka di Editor');
  miFileNew.Caption := Tr('nav.ctx_new_py', 'File Python Baru...');
  miFileRename.Caption := Tr('nav.ctx_rename', 'Ubah Nama...');
  miFileDelete.Caption := Tr('nav.ctx_delete', 'Hapus');
  miFileReveal.Caption := Tr('nav.ctx_reveal', 'Buka di Explorer');

  UpdateCurriculumProgressBar;
end;

function TFrameNavPanel.AddNavRef(AIsChapter: Boolean;
  AChapterIdx, ALessonIdx: Integer): Pointer;
var
  Idx: Integer;
begin
  Idx := Length(FNavRefs);
  SetLength(FNavRefs, Idx + 1);
  FNavRefs[Idx].IsChapter := AIsChapter;
  FNavRefs[Idx].ChapterIdx := AChapterIdx;
  FNavRefs[Idx].LessonIdx := ALessonIdx;
  Result := Pointer(PtrInt(Idx + 1));
end;

function TFrameNavPanel.TryGetNavRef(ANode: TTreeNode;
  out ARef: TNavNodeRef): Boolean;
var
  Idx: PtrInt;
begin
  Result := False;
  ARef := Default(TNavNodeRef);
  if (ANode = nil) or (ANode.Data = nil) then
    Exit;

  Idx := PtrInt(ANode.Data) - 1;
  if (Idx >= 0) and (Idx <= High(FNavRefs)) then
  begin
    ARef := FNavRefs[Idx];
    Result := True;
  end;
end;

function TFrameNavPanel.AddFileRef(const AFullPath: string;
  AIsDir, ALoaded: Boolean): Pointer;
var
  Idx: Integer;
begin
  Idx := Length(FFileRefs);
  SetLength(FFileRefs, Idx + 1);
  FFileRefs[Idx].FullPath := AFullPath;
  FFileRefs[Idx].IsDir := AIsDir;
  FFileRefs[Idx].Loaded := ALoaded;
  Result := Pointer(PtrInt(Idx + 1));
end;

function TFrameNavPanel.TryGetFileRefIndex(ANode: TTreeNode;
  out AIndex: Integer): Boolean;
var
  Idx: PtrInt;
begin
  Result := False;
  AIndex := -1;
  if (ANode = nil) or (ANode.Data = nil) then
    Exit;

  Idx := PtrInt(ANode.Data) - 1;
  if (Idx >= 0) and (Idx <= High(FFileRefs)) then
  begin
    AIndex := Integer(Idx);
    Result := True;
  end;
end;

procedure TFrameNavPanel.ReloadCurricula(const ASelectCurriculumId: string);
var
  I, SelIdx: Integer;
  TargetId: string;
begin
  FCurricula := CurriculumRepo.GetAllCurricula;
  TargetId := Trim(ASelectCurriculumId);
  if TargetId = '' then
    TargetId := FActiveCurriculumId;
  if TargetId = '' then
    TargetId := DEFAULT_CURRICULUM_ID;

  FLoadingCurrCombo := True;
  try
    cbCurriculum.Items.BeginUpdate;
    try
      cbCurriculum.Items.Clear;
      SelIdx := -1;
      for I := 0 to High(FCurricula) do
      begin
        cbCurriculum.Items.Add(FCurricula[I].Title);
        if SameText(FCurricula[I].CurriculumId, TargetId) then
          SelIdx := I;
      end;
    finally
      cbCurriculum.Items.EndUpdate;
    end;

    if (SelIdx < 0) and (Length(FCurricula) > 0) then
      SelIdx := 0;

    if SelIdx >= 0 then
    begin
      cbCurriculum.ItemIndex := SelIdx;
      FActiveCurriculumId := FCurricula[SelIdx].CurriculumId;
    end
    else
    begin
      cbCurriculum.ItemIndex := -1;
      FActiveCurriculumId := '';
    end;
  finally
    FLoadingCurrCombo := False;
  end;

  RefreshCurriculumTree(FActiveLessonId);
end;

procedure TFrameNavPanel.RefreshCurriculumTree(const AKeepLessonId: string);
var
  KeepId: string;
begin
  KeepId := Trim(AKeepLessonId);
  if KeepId = '' then
    KeepId := FActiveLessonId;

  if FActiveCurriculumId <> '' then
    FChapters := CurriculumRepo.GetNavigationTree(
      FActiveCurriculumId,
      ConfigMgr.Config.AccessPolicyOverride
    )
  else
    FChapters := nil;

  RenderCurriculumTree(KeepId);
  UpdateCurriculumProgressBar;
end;

procedure TFrameNavPanel.RenderCurriculumTree(const AKeepLessonId: string);
var
  FilterLower, ChTitleLower, LTitleLower: string;
  ChIdx, LIdx: Integer;
  ChapterMatches, LessonMatches, HasAnyMatch: Boolean;
  ChNode, LNode, SelectNode: TTreeNode;
begin
  FilterLower := LowerCase(Trim(edtSearchCurr.Text));
  SelectNode := nil;

  tvCurriculum.Items.BeginUpdate;
  try
    tvCurriculum.Items.Clear;
    FNavRefs := nil;

    for ChIdx := 0 to High(FChapters) do
    begin
      ChTitleLower := LowerCase(FChapters[ChIdx].Title);
      ChapterMatches := (FilterLower = '') or (Pos(FilterLower, ChTitleLower) > 0);

      HasAnyMatch := ChapterMatches;
      if not HasAnyMatch then
      begin
        for LIdx := 0 to High(FChapters[ChIdx].Lessons) do
        begin
          LTitleLower := LowerCase(FChapters[ChIdx].Lessons[LIdx].Title);
          if Pos(FilterLower, LTitleLower) > 0 then
          begin
            HasAnyMatch := True;
            Break;
          end;
        end;
      end;

      if not HasAnyMatch then
        Continue;

      ChNode := tvCurriculum.Items.AddObject(
        nil,
        FormatChapterLabel(FChapters[ChIdx]),
        AddNavRef(True, ChIdx, -1)
      );

      for LIdx := 0 to High(FChapters[ChIdx].Lessons) do
      begin
        if not ChapterMatches then
        begin
          LTitleLower := LowerCase(FChapters[ChIdx].Lessons[LIdx].Title);
          LessonMatches := Pos(FilterLower, LTitleLower) > 0;
          if not LessonMatches then
            Continue;
        end;

        LNode := tvCurriculum.Items.AddChildObject(
          ChNode,
          FormatLessonLabel(FChapters[ChIdx].Lessons[LIdx]),
          AddNavRef(False, ChIdx, LIdx)
        );

        if (AKeepLessonId <> '') and
           SameText(FChapters[ChIdx].Lessons[LIdx].LessonId, AKeepLessonId) then
          SelectNode := LNode;
      end;

      ChNode.Expanded := True;
    end;

    if SelectNode <> nil then
    begin
      tvCurriculum.Selected := SelectNode;
      SelectNode.MakeVisible;
    end;
  finally
    tvCurriculum.Items.EndUpdate;
  end;
end;

procedure TFrameNavPanel.UpdateCurriculumProgressBar;
var
  TotalReq, PassedReq, Pct: Integer;
begin
  TotalReq := 0;
  PassedReq := 0;
  if FActiveCurriculumId <> '' then
    CurriculumRepo.GetCurriculumProgressStats(FActiveCurriculumId, TotalReq, PassedReq);

  if TotalReq > 0 then
    Pct := Round((PassedReq * 100.0) / TotalReq)
  else
    Pct := 0;

  if Pct < 0 then Pct := 0
  else if Pct > 100 then Pct := 100;

  pbCurrProgress.Position := Pct;
  lblCurrProgress.Caption := TrFmt('nav.progress_fmt', [PassedReq, TotalReq, Pct],
    Format('Progres: %d/%d (%d%%)', [PassedReq, TotalReq, Pct]));
end;

procedure TFrameNavPanel.SelectLessonById(const ALessonId: string);
var
  Node: TTreeNode;
  Ref: TNavNodeRef;
begin
  FActiveLessonId := Trim(ALessonId);
  if FActiveLessonId = '' then
    Exit;

  Node := tvCurriculum.Items.GetFirstNode;
  while Node <> nil do
  begin
    if TryGetNavRef(Node, Ref) and (not Ref.IsChapter) and
       (Ref.ChapterIdx <= High(FChapters)) and
       (Ref.LessonIdx <= High(FChapters[Ref.ChapterIdx].Lessons)) and
       SameText(FChapters[Ref.ChapterIdx].Lessons[Ref.LessonIdx].LessonId, FActiveLessonId) then
    begin
      if Node.Parent <> nil then
        Node.Parent.Expanded := True;
      tvCurriculum.Selected := Node;
      Node.MakeVisible;
      Exit;
    end;
    Node := Node.GetNext;
  end;
end;

procedure TFrameNavPanel.ActivateSelectedLessonNode;
var
  Node: TTreeNode;
  Ref: TNavNodeRef;
  LessonItem: TLessonNavItem;
begin
  Node := tvCurriculum.Selected;
  if not TryGetNavRef(Node, Ref) then
    Exit;

  if Ref.IsChapter then
  begin
    Node.Expanded := not Node.Expanded;
    Exit;
  end;

  if (Ref.ChapterIdx < 0) or (Ref.ChapterIdx > High(FChapters)) or
     (Ref.LessonIdx < 0) or (Ref.LessonIdx > High(FChapters[Ref.ChapterIdx].Lessons)) then
    Exit;

  LessonItem := FChapters[Ref.ChapterIdx].Lessons[Ref.LessonIdx];
  if LessonItem.IsLocked then
  begin
    AudioMgr.PlaySfx(sfxFail);
    MessageDlg(
      Tr('nav.lesson_locked_msg',
        'Bab ini masih terkunci. Selesaikan latihan wajib pada bab prasyarat terlebih dahulu.'),
      mtInformation, [mbOK], 0
    );
    Exit;
  end;

  FActiveLessonId := LessonItem.LessonId;
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnLessonSelected) then
    FOnLessonSelected(Self, LessonItem.LessonId);
end;

procedure TFrameNavPanel.cbCurriculumChange(Sender: TObject);
var
  Idx: Integer;
begin
  if FLoadingCurrCombo then
    Exit;

  Idx := cbCurriculum.ItemIndex;
  if (Idx < 0) or (Idx > High(FCurricula)) then
    Exit;

  FActiveCurriculumId := FCurricula[Idx].CurriculumId;
  FActiveLessonId := '';
  RefreshCurriculumTree('');

  if Assigned(FOnCurriculumChanged) then
    FOnCurriculumChanged(Self, FActiveCurriculumId);
end;

procedure TFrameNavPanel.btnManageCurrClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnManageCurricula) then
    FOnManageCurricula(Self);
end;

procedure TFrameNavPanel.btnRefreshCurrClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  ReloadCurricula(FActiveCurriculumId);
end;

procedure TFrameNavPanel.edtSearchCurrChange(Sender: TObject);
begin
  RenderCurriculumTree(FActiveLessonId);
end;

procedure TFrameNavPanel.tvCurriculumCustomDrawItem(Sender: TCustomTreeView;
  Node: TTreeNode; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  Ref: TNavNodeRef;
  LessonItem: TLessonNavItem;
begin
  DefaultDraw := True;
  if not TryGetNavRef(Node, Ref) then
    Exit;

  if Ref.IsChapter then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    if not (cdsSelected in State) then
    begin
      if (Ref.ChapterIdx <= High(FChapters)) and FChapters[Ref.ChapterIdx].IsLocked then
        Sender.Canvas.Font.Color := CLR_TEXT_MUTED
      else
        Sender.Canvas.Font.Color := CLR_TEXT_PRIMARY;
    end;
  end
  else
  begin
    Sender.Canvas.Font.Style := [];
    if (Ref.ChapterIdx <= High(FChapters)) and
       (Ref.LessonIdx <= High(FChapters[Ref.ChapterIdx].Lessons)) then
    begin
      LessonItem := FChapters[Ref.ChapterIdx].Lessons[Ref.LessonIdx];
      if SameText(LessonItem.LessonId, FActiveLessonId) then
        Sender.Canvas.Font.Style := [fsBold];

      if not (cdsSelected in State) then
      begin
        if LessonItem.IsLocked then
          Sender.Canvas.Font.Color := CLR_TEXT_MUTED
        else
        begin
          case LessonItem.Status of
            lpsPassed:     Sender.Canvas.Font.Color := CLR_PASS_BADGE;
            lpsFailed:     Sender.Canvas.Font.Color := CLR_FAIL_BADGE;
            lpsInProgress: Sender.Canvas.Font.Color := CLR_ACCENT_BLUE;
          else
            Sender.Canvas.Font.Color := CLR_TEXT_PRIMARY;
          end;
        end;
      end;
    end;
  end;
end;

procedure TFrameNavPanel.tvCurriculumDblClick(Sender: TObject);
begin
  ActivateSelectedLessonNode;
end;

procedure TFrameNavPanel.tvCurriculumKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    ActivateSelectedLessonNode;
  end;
end;

procedure TFrameNavPanel.LoadProjectFolder(const AFolderPath: string);
var
  CleanDir: string;
begin
  CleanDir := Trim(AFolderPath);
  if CleanDir = '' then
    Exit;
  CleanDir := ExcludeTrailingPathDelimiter(ExpandFileName(CleanDir));
  if not DirectoryExists(CleanDir) then
    Exit;

  FProjectFolder := CleanDir;
  edtFolderPath.Text := FProjectFolder;
  edtFolderPath.Hint := FProjectFolder;
  RefreshFileTree;

  if Assigned(FOnFolderChanged) then
    FOnFolderChanged(Self, FProjectFolder);
end;

procedure TFrameNavPanel.PopulateDirectoryNode(AParentNode: TTreeNode;
  const ADirPath: string);
var
  SR: TSearchRec;
  Dirs, Files: TStringList;
  BaseDir, EntryPath: string;
  I: Integer;
  ChildNode: TTreeNode;
begin
  BaseDir := IncludeTrailingPathDelimiter(ADirPath);
  Dirs := TStringList.Create;
  Files := TStringList.Create;
  try
    if FindFirst(BaseDir + '*', faAnyFile, SR) = 0 then
    try
      repeat
        if ShouldSkipDirName(SR.Name) then
          Continue;
        if (SR.Attr and faDirectory) <> 0 then
          Dirs.Add(SR.Name)
        else
          Files.Add(SR.Name);
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;

    Dirs.CustomSort(@CompareCaseInsensitive);
    Files.CustomSort(@CompareCaseInsensitive);

    for I := 0 to Dirs.Count - 1 do
    begin
      EntryPath := BaseDir + Dirs[I];
      ChildNode := tvFiles.Items.AddChildObject(
        AParentNode,
        '[' + Dirs[I] + ']',
        AddFileRef(EntryPath, True, False)
      );
      { Dummy child agar ikon expand [+] tampil untuk lazy loading }
      tvFiles.Items.AddChild(ChildNode, '...');
    end;

    for I := 0 to Files.Count - 1 do
    begin
      EntryPath := BaseDir + Files[I];
      tvFiles.Items.AddChildObject(
        AParentNode,
        Files[I],
        AddFileRef(EntryPath, False, True)
      );
    end;
  finally
    Files.Free;
    Dirs.Free;
  end;
end;

procedure TFrameNavPanel.RefreshFileTree;
var
  RootNode: TTreeNode;
  RootLabel: string;
begin
  tvFiles.Items.BeginUpdate;
  try
    tvFiles.Items.Clear;
    FFileRefs := nil;

    if (FProjectFolder = '') or (not DirectoryExists(FProjectFolder)) then
      Exit;

    RootLabel := ExtractFileName(FProjectFolder);
    if RootLabel = '' then
      RootLabel := FProjectFolder;

    RootNode := tvFiles.Items.AddObject(
      nil,
      '[' + RootLabel + ']',
      AddFileRef(FProjectFolder, True, True)
    );
    PopulateDirectoryNode(RootNode, FProjectFolder);
    RootNode.Expanded := True;
  finally
    tvFiles.Items.EndUpdate;
  end;
end;

function TFrameNavPanel.GetTargetDirectoryForNewFile: string;
var
  Idx: Integer;
begin
  Result := FProjectFolder;
  if TryGetFileRefIndex(tvFiles.Selected, Idx) then
  begin
    if FFileRefs[Idx].IsDir then
      Result := FFileRefs[Idx].FullPath
    else
      Result := ExtractFileDir(FFileRefs[Idx].FullPath);
  end;
end;

procedure TFrameNavPanel.CreateNewPythonFileIn(const ADirPath: string);
var
  TargetDir, FileName, FullPath: string;
  FS: TFileStream;
begin
  TargetDir := Trim(ADirPath);
  if (TargetDir = '') or (not DirectoryExists(TargetDir)) then
  begin
    if dlgSelectFolder.Execute then
    begin
      LoadProjectFolder(dlgSelectFolder.FileName);
      TargetDir := FProjectFolder;
    end
    else
      Exit;
  end;

  FileName := 'latihan_baru.py';
  if not InputQuery(
    Tr('nav.new_file_title', 'File Python Baru'),
    Tr('nav.new_file_prompt', 'Masukkan nama berkas (.py):'),
    FileName
  ) then
    Exit;

  FileName := Trim(FileName);
  if FileName = '' then
    Exit;
  if ExtractFileExt(FileName) = '' then
    FileName := FileName + DEFAULT_PYTHON_FILE_EXT;

  FullPath := IncludeTrailingPathDelimiter(TargetDir) + FileName;
  if FileExists(FullPath) then
  begin
    MessageDlg(
      TrFmt('nav.file_exists', [FileName], 'Berkas sudah ada: ' + FileName),
      mtWarning, [mbOK], 0
    );
    Exit;
  end;

  try
    FS := TFileStream.Create(FullPath, fmCreate);
    FS.Free;
  except
    on E: Exception do
    begin
      MessageDlg(E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;

  RefreshFileTree;
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnFileSelected) then
    FOnFileSelected(Self, FullPath);
end;

procedure TFrameNavPanel.ActivateSelectedFileNode;
var
  Idx: Integer;
begin
  if not TryGetFileRefIndex(tvFiles.Selected, Idx) then
    Exit;

  if FFileRefs[Idx].IsDir then
  begin
    tvFiles.Selected.Expanded := not tvFiles.Selected.Expanded;
    Exit;
  end;

  if FileExists(FFileRefs[Idx].FullPath) then
  begin
    AudioMgr.PlaySfx(sfxClick);
    if Assigned(FOnFileSelected) then
      FOnFileSelected(Self, FFileRefs[Idx].FullPath);
  end;
end;

procedure TFrameNavPanel.btnOpenFolderClick(Sender: TObject);
begin
  if (FProjectFolder <> '') and DirectoryExists(FProjectFolder) then
    dlgSelectFolder.InitialDir := FProjectFolder;
  if dlgSelectFolder.Execute then
  begin
    AudioMgr.PlaySfx(sfxClick);
    LoadProjectFolder(dlgSelectFolder.FileName);
  end;
end;

procedure TFrameNavPanel.btnNewPyFileClick(Sender: TObject);
begin
  CreateNewPythonFileIn(GetTargetDirectoryForNewFile);
end;

procedure TFrameNavPanel.btnRefreshFilesClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  RefreshFileTree;
end;

procedure TFrameNavPanel.tvFilesExpanding(Sender: TObject; Node: TTreeNode;
  var AllowExpansion: Boolean);
var
  Idx: Integer;
begin
  AllowExpansion := True;
  if not TryGetFileRefIndex(Node, Idx) then
    Exit;

  if FFileRefs[Idx].IsDir and (not FFileRefs[Idx].Loaded) then
  begin
    tvFiles.Items.BeginUpdate;
    try
      Node.DeleteChildren;
      PopulateDirectoryNode(Node, FFileRefs[Idx].FullPath);
      FFileRefs[Idx].Loaded := True;
    finally
      tvFiles.Items.EndUpdate;
    end;
  end;
end;

procedure TFrameNavPanel.tvFilesDblClick(Sender: TObject);
begin
  ActivateSelectedFileNode;
end;

procedure TFrameNavPanel.tvFilesKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;

  case Key of
    VK_RETURN:
      begin
        Key := 0;
        ActivateSelectedFileNode;
      end;
    VK_F2:
      begin
        Key := 0;
        miFileRenameClick(Sender);
      end;
    VK_DELETE:
      begin
        Key := 0;
        miFileDeleteClick(Sender);
      end;
  end;
end;

procedure TFrameNavPanel.pmFilesPopup(Sender: TObject);
var
  Idx: Integer;
  HasNode, IsRoot: Boolean;
begin
  HasNode := TryGetFileRefIndex(tvFiles.Selected, Idx);
  IsRoot := HasNode and SameText(
    ExcludeTrailingPathDelimiter(FFileRefs[Idx].FullPath),
    ExcludeTrailingPathDelimiter(FProjectFolder)
  );

  miFileOpen.Enabled := HasNode and (not FFileRefs[Idx].IsDir);
  miFileNew.Enabled := (FProjectFolder <> '') and DirectoryExists(FProjectFolder);
  miFileRename.Enabled := HasNode and (not IsRoot);
  miFileDelete.Enabled := HasNode and (not IsRoot);
  miFileReveal.Enabled := HasNode;
end;

procedure TFrameNavPanel.miFileOpenClick(Sender: TObject);
begin
  ActivateSelectedFileNode;
end;

procedure TFrameNavPanel.miFileNewClick(Sender: TObject);
begin
  CreateNewPythonFileIn(GetTargetDirectoryForNewFile);
end;

procedure TFrameNavPanel.miFileRenameClick(Sender: TObject);
var
  Idx: Integer;
  OldPath, ParentDir, NewName, NewPath: string;
begin
  if not TryGetFileRefIndex(tvFiles.Selected, Idx) then
    Exit;

  OldPath := FFileRefs[Idx].FullPath;
  if SameText(ExcludeTrailingPathDelimiter(OldPath),
              ExcludeTrailingPathDelimiter(FProjectFolder)) then
    Exit;

  ParentDir := ExtractFileDir(OldPath);
  NewName := ExtractFileName(OldPath);

  if not InputQuery(
    Tr('nav.rename_title', 'Ubah Nama'),
    Tr('nav.rename_prompt', 'Nama baru:'),
    NewName
  ) then
    Exit;

  NewName := Trim(NewName);
  if (NewName = '') or (NewName = ExtractFileName(OldPath)) then
    Exit;

  NewPath := IncludeTrailingPathDelimiter(ParentDir) + NewName;
  if FileExists(NewPath) or DirectoryExists(NewPath) then
  begin
    MessageDlg(
      TrFmt('nav.file_exists', [NewName], 'Nama tujuan sudah digunakan: ' + NewName),
      mtWarning, [mbOK], 0
    );
    Exit;
  end;

  if not RenameFile(OldPath, NewPath) then
  begin
    MessageDlg(
      Tr('nav.rename_failed', 'Gagal mengubah nama berkas atau folder.'),
      mtError, [mbOK], 0
    );
    Exit;
  end;

  RefreshFileTree;
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnFileRenamed) then
    FOnFileRenamed(Self, OldPath, NewPath);
end;

procedure TFrameNavPanel.miFileDeleteClick(Sender: TObject);
var
  Idx: Integer;
  TargetPath, TargetName: string;
  Deleted: Boolean;
begin
  if not TryGetFileRefIndex(tvFiles.Selected, Idx) then
    Exit;

  TargetPath := FFileRefs[Idx].FullPath;
  if SameText(ExcludeTrailingPathDelimiter(TargetPath),
              ExcludeTrailingPathDelimiter(FProjectFolder)) then
    Exit;

  TargetName := ExtractFileName(TargetPath);
  if MessageDlg(
    TrFmt('nav.confirm_delete', [TargetName],
      Format('Hapus permanen "%s"?', [TargetName])),
    mtConfirmation, [mbYes, mbNo], 0
  ) <> mrYes then
    Exit;

  if FFileRefs[Idx].IsDir then
    Deleted := RemoveFolderRecursiveW(TargetPath)
  else
    Deleted := SysUtils.DeleteFile(TargetPath);

  if not Deleted then
  begin
    MessageDlg(
      Tr('nav.delete_failed', 'Gagal menghapus berkas atau folder yang dipilih.'),
      mtError, [mbOK], 0
    );
    Exit;
  end;

  RefreshFileTree;
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnFileDeleted) then
    FOnFileDeleted(Self, TargetPath);
end;

procedure TFrameNavPanel.miFileRevealClick(Sender: TObject);
var
  Idx: Integer;
  ArgsW: UnicodeString;
begin
  if not TryGetFileRefIndex(tvFiles.Selected, Idx) then
    Exit;

  ArgsW := UnicodeString('/select,"' + FFileRefs[Idx].FullPath + '"');
  ShellExecuteW(0, 'open', 'explorer.exe', PWideChar(ArgsW), nil, SW_SHOWNORMAL);
end;

procedure TFrameNavPanel.pcNavChange(Sender: TObject);
begin
  if Assigned(FOnNavTabChanged) then
    FOnNavTabChanged(Self);
end;

function TFrameNavPanel.GetActiveTabIndex: Integer;
begin
  Result := pcNav.ActivePageIndex;
end;

procedure TFrameNavPanel.SetActiveTabIndex(AValue: Integer);
begin
  if (AValue >= 0) and (AValue < pcNav.PageCount) then
    pcNav.ActivePageIndex := AValue;
end;

end.
