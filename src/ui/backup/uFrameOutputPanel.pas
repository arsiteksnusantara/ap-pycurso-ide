unit uFrameOutputPanel;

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
  Clipbrd,
  LCLType,
  uAppConsts,
  uAppTypes;

type
  TSendStdinEvent = procedure(Sender: TObject; const ALine: string) of object;
  TJumpToErrorLineEvent = procedure(Sender: TObject; const AFilePath: string;
    ALineNumber: Integer) of object;

  TFrameOutputPanel = class(TFrame)
    btnAskAiOnFail: TButton;
    btnClearConsole: TButton;
    btnCopyConsole: TButton;
    btnLoadAttemptCode: TButton;
    btnRefreshHistory: TButton;
    btnSendEof: TButton;
    btnSendStdin: TButton;
    edtStdin: TEdit;
    lblConsoleStatus: TLabel;
    lblGradingScore: TLabel;
    lblGradingSummary: TLabel;
    lblHistoryInfo: TLabel;
    lblStdin: TLabel;
    lblTestDetailHeader: TLabel;
    lvHistory: TListView;
    lvTests: TListView;
    memConsole: TMemo;
    memTestDetail: TMemo;
    pbGrading: TProgressBar;
    pcOutput: TPageControl;
    pnlConsoleBar: TPanel;
    pnlGradingHeader: TPanel;
    pnlHistoryBar: TPanel;
    pnlStdinBar: TPanel;
    pnlTestDetail: TPanel;
    splTestDetail: TSplitter;
    tsConsole: TTabSheet;
    tsGrading: TTabSheet;
    tsHistory: TTabSheet;

    procedure btnAskAiOnFailClick(Sender: TObject);
    procedure btnClearConsoleClick(Sender: TObject);
    procedure btnCopyConsoleClick(Sender: TObject);
    procedure btnLoadAttemptCodeClick(Sender: TObject);
    procedure btnRefreshHistoryClick(Sender: TObject);
    procedure btnSendEofClick(Sender: TObject);
    procedure btnSendStdinClick(Sender: TObject);
    procedure edtStdinKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lvHistoryDblClick(Sender: TObject);
    procedure lvHistorySelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure lvTestsCustomDrawItem(Sender: TCustomListView; Item: TListItem;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure lvTestsSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure memConsoleDblClick(Sender: TObject);
    procedure pcOutputChange(Sender: TObject);
  private
    FActiveLessonId: string;
    FLastConsoleError: string;
    FConsoleMaxChars: SizeInt;
    FConsoleCharCount: SizeInt;
    FConsoleTruncatedNotified: Boolean;

    FCurrentResults: TTestCaseResultArray;
    FLatestAttempt: TSubmissionAttempt;
    FHasLatestAttempt: Boolean;
    FHistoryAttempts: TSubmissionAttemptArray;

    FOnSendStdin: TSendStdinEvent;
    FOnSendEof: TNotifyEvent;
    FOnAskAiOnFail: TNotifyEvent;
    FOnJumpToErrorLine: TJumpToErrorLineEvent;
    FOnOutputTabChanged: TNotifyEvent;

    function GetActiveTabIndex: Integer;
    procedure SetActiveTabIndex(AValue: Integer);

    procedure AppendConsoleRaw(const AText: string);
    procedure SyncTestListRow(AIndex: Integer; const ARes: TTestCaseResult);
    procedure DisplayTestDetail(AIndex: Integer);
    procedure LoadSelectedHistoryAttempt;

    class function FormatTestStatusLabel(AStatus: TTestResultStatus): string;
    class function FormatAttemptStatusLabel(AStatus: TAttemptStatus): string;
    class function ParsePythonTracebackLine(const ALine: string;
      out AFilePath: string; out ALineNum: Integer): Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure InitializePanel;
    procedure ApplyLocalization;
    procedure ApplyConsoleBufferLimitKB(AMaxKB: Integer);

    { Tab Konsol }
    procedure ClearConsole;
    procedure AppendConsoleChunk(const AChunk: string; AIsStdErr: Boolean);
    procedure AppendConsoleSystemLine(const AText: string);
    procedure SetConsoleStatus(const AText: string; AColor: TColor = clGrayText);
    procedure SetStdinEnabled(AEnabled: Boolean);
    procedure FocusStdinInput;

    { Tab Hasil Uji (Auto-Grading) }
    procedure BeginGradingSession(ATotalTests: Integer);
    procedure UpdateGradingProgress(AStepIndex, ATotalSteps: Integer;
      const AStatusText: string);
    procedure AddOrUpdateTestResult(const AResult: TTestCaseResult);
    procedure ShowAttemptResult(const AAttempt: TSubmissionAttempt;
      ASwitchToTab: Boolean = True);
    procedure ClearGradingView;

    { Tab Riwayat }
    procedure LoadHistoryForLesson(const ALessonId: string);
    procedure ClearHistoryView;

    property ActiveTabIndex: Integer read GetActiveTabIndex write SetActiveTabIndex;
    property ActiveLessonId: string read FActiveLessonId;
    property LastConsoleError: string read FLastConsoleError;
    property LatestAttempt: TSubmissionAttempt read FLatestAttempt;
    property HasLatestAttempt: Boolean read FHasLatestAttempt;

    property OnSendStdin: TSendStdinEvent read FOnSendStdin write FOnSendStdin;
    property OnSendEof: TNotifyEvent read FOnSendEof write FOnSendEof;
    property OnAskAiOnFail: TNotifyEvent read FOnAskAiOnFail write FOnAskAiOnFail;
    property OnJumpToErrorLine: TJumpToErrorLineEvent read FOnJumpToErrorLine write FOnJumpToErrorLine;
    property OnOutputTabChanged: TNotifyEvent read FOnOutputTabChanged write FOnOutputTabChanged;
  end;

implementation

{$R *.lfm}

uses
  uLocalization,
  uConfigManager,
  uProgressRepo,
  uAudioManager;

const
  MAX_STORED_ERROR_CHARS = 8192;

function NormalizeNewLinesForMemo(const AStr: string): string;
var
  I, Len, OutPos: SizeInt;
  C: Char;
begin
  Len := Length(AStr);
  if Len = 0 then
    Exit('');

  { Alokasi konservatif maksimum 2x untuk mengonversi LF tunggal menjadi CRLF Windows }
  SetLength(Result, Len * 2);
  OutPos := 0;
  I := 1;
  while I <= Len do
  begin
    C := AStr[I];
    if C = #13 then
    begin
      Inc(OutPos);
      Result[OutPos] := #13;
      Inc(OutPos);
      Result[OutPos] := #10;
      if (I < Len) and (AStr[I + 1] = #10) then
        Inc(I);
    end
    else if C = #10 then
    begin
      Inc(OutPos);
      Result[OutPos] := #13;
      Inc(OutPos);
      Result[OutPos] := #10;
    end
    else
    begin
      Inc(OutPos);
      Result[OutPos] := C;
    end;
    Inc(I);
  end;
  SetLength(Result, OutPos);
end;

function ClipSingleLineNote(const AText: string; AMaxLen: Integer = 120): string;
var
  S: string;
begin
  S := StringReplace(Trim(AText), #13#10, ' ', [rfReplaceAll]);
  S := StringReplace(S, #10, ' ', [rfReplaceAll]);
  S := StringReplace(S, #13, ' ', [rfReplaceAll]);
  if Length(S) > AMaxLen then
    Result := Copy(S, 1, AMaxLen - 3) + '...'
  else
    Result := S;
end;

{ TFrameOutputPanel }

constructor TFrameOutputPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FActiveLessonId := '';
  FLastConsoleError := '';
  FConsoleMaxChars := SizeInt(DEFAULT_CONSOLE_MAX_KB) * 1024;
  FConsoleCharCount := 0;
  FConsoleTruncatedNotified := False;
  FCurrentResults := nil;
  FLatestAttempt := Default(TSubmissionAttempt);
  FHasLatestAttempt := False;
  FHistoryAttempts := nil;
end;

destructor TFrameOutputPanel.Destroy;
begin
  FCurrentResults := nil;
  FHistoryAttempts := nil;
  inherited Destroy;
end;

procedure TFrameOutputPanel.InitializePanel;
begin
  ApplyConsoleBufferLimitKB(ConfigMgr.Config.Python.ConsoleMaxBufferKB);
  ApplyLocalization;
  SetActiveTabIndex(ConfigMgr.Config.Layout.OutputActiveTab);
  SetStdinEnabled(False);
end;

procedure TFrameOutputPanel.ApplyConsoleBufferLimitKB(AMaxKB: Integer);
begin
  if AMaxKB < 32 then
    AMaxKB := 32
  else if AMaxKB > 8192 then
    AMaxKB := 8192;
  FConsoleMaxChars := SizeInt(AMaxKB) * 1024;
end;

procedure TFrameOutputPanel.ApplyLocalization;
begin
  tsConsole.Caption := Tr('output.tab_console', 'Konsol');
  tsGrading.Caption := Tr('output.tab_grading', 'Hasil Uji');
  tsHistory.Caption := Tr('output.tab_history', 'Riwayat');

  btnCopyConsole.Caption := Tr('common.copy', 'Salin');
  btnClearConsole.Caption := Tr('output.clear', 'Bersihkan');
  lblStdin.Caption := Tr('output.stdin_label', 'Input (stdin):');
  edtStdin.TextHint := Tr('output.stdin_placeholder', 'Ketik masukan untuk input() lalu tekan Enter...');
  btnSendStdin.Caption := Tr('output.stdin_send', 'Kirim');
  btnSendEof.Hint := Tr('output.stdin_eof_hint', 'Tutup aliran stdin (EOF)');

  btnAskAiOnFail.Caption := Tr('output.ask_ai_hint', 'Minta Hint AI');
  lblTestDetailHeader.Caption := Tr('output.test_detail_header', 'Detail Kasus Uji:');

  if lvTests.Columns.Count >= 6 then
  begin
    lvTests.Columns[0].Caption := '#';
    lvTests.Columns[1].Caption := Tr('output.col_test_case', 'Kasus Uji');
    lvTests.Columns[2].Caption := Tr('output.col_type', 'Tipe');
    lvTests.Columns[3].Caption := Tr('output.col_status', 'Status');
    lvTests.Columns[4].Caption := Tr('output.col_time', 'Waktu');
    lvTests.Columns[5].Caption := Tr('output.col_note', 'Catatan');
  end;

  lblHistoryInfo.Caption := Tr('output.history_info', 'Riwayat percobaan verifikasi untuk latihan aktif');
  btnLoadAttemptCode.Caption := Tr('output.history_view_detail', 'Lihat Detail Uji');
  btnRefreshHistory.Caption := Tr('common.refresh', 'Segarkan');

  if lvHistory.Columns.Count >= 6 then
  begin
    lvHistory.Columns[0].Caption := Tr('output.col_timestamp', 'Waktu (UTC)');
    lvHistory.Columns[1].Caption := Tr('output.col_status', 'Status');
    lvHistory.Columns[2].Caption := Tr('output.col_passed', 'Lulus');
    lvHistory.Columns[3].Caption := Tr('output.col_score', 'Skor');
    lvHistory.Columns[4].Caption := Tr('output.col_duration', 'Durasi');
    lvHistory.Columns[5].Caption := Tr('output.col_summary', 'Ringkasan');
  end;

  if not FHasLatestAttempt then
  begin
    lblGradingSummary.Caption := Tr('output.grading_idle', 'Belum ada evaluasi yang dijalankan.');
    lblGradingScore.Caption := Tr('output.score_empty', 'Skor: -');
  end;
end;

class function TFrameOutputPanel.FormatTestStatusLabel(
  AStatus: TTestResultStatus): string;
begin
  case AStatus of
    trsPassed:  Result := Tr('status.passed', 'LULUS');
    trsFailed:  Result := Tr('status.failed', 'GAGAL');
    trsError:   Result := Tr('status.error', 'ERROR');
    trsTimeout: Result := Tr('status.timeout', 'TIMEOUT');
    trsSkipped: Result := Tr('status.skipped', 'DILEWATI');
  else
    Result := TestResultStatusToStr(AStatus);
  end;
end;

class function TFrameOutputPanel.FormatAttemptStatusLabel(
  AStatus: TAttemptStatus): string;
begin
  case AStatus of
    asPassed:       Result := Tr('status.passed', 'LULUS');
    asFailed:       Result := Tr('status.failed', 'GAGAL');
    asSyntaxError:  Result := Tr('status.syntax_error', 'SYNTAX ERR');
    asRuntimeError: Result := Tr('status.runtime_error', 'RUNTIME ERR');
    asTimeout:      Result := Tr('status.timeout', 'TIMEOUT');
    asCancelled:    Result := Tr('status.cancelled', 'DIBATALKAN');
  else
    Result := AttemptStatusToStr(AStatus);
  end;
end;

class function TFrameOutputPanel.ParsePythonTracebackLine(const ALine: string;
  out AFilePath: string; out ALineNum: Integer): Boolean;
var
  PFile, PQuoteEnd, PLineTag, NumStart, NumEnd: SizeInt;
  NumStr: string;
begin
  Result := False;
  AFilePath := '';
  ALineNum := 0;

  PFile := Pos('File "', ALine);
  if PFile <= 0 then
    Exit;

  PQuoteEnd := Pos('"', ALine, PFile + 6);
  if PQuoteEnd <= PFile + 6 then
    Exit;

  AFilePath := Copy(ALine, PFile + 6, PQuoteEnd - (PFile + 6));

  PLineTag := Pos(', line ', ALine, PQuoteEnd + 1);
  if PLineTag <= 0 then
    Exit;

  NumStart := PLineTag + 7;
  NumEnd := NumStart;
  while (NumEnd <= Length(ALine)) and (ALine[NumEnd] in ['0'..'9']) do
    Inc(NumEnd);

  if NumEnd <= NumStart then
    Exit;

  NumStr := Copy(ALine, NumStart, NumEnd - NumStart);
  Result := TryStrToInt(NumStr, ALineNum) and (ALineNum > 0);
end;

procedure TFrameOutputPanel.ClearConsole;
begin
  memConsole.Lines.BeginUpdate;
  try
    memConsole.Clear;
  finally
    memConsole.Lines.EndUpdate;
  end;
  FConsoleCharCount := 0;
  FConsoleTruncatedNotified := False;
  FLastConsoleError := '';
end;

procedure TFrameOutputPanel.AppendConsoleRaw(const AText: string);
var
  Normalized, Notice: string;
  Remaining: SizeInt;
  OldLen: Integer;
begin
  if AText = '' then
    Exit;

  if FConsoleCharCount >= FConsoleMaxChars then
  begin
    if not FConsoleTruncatedNotified then
    begin
      FConsoleTruncatedNotified := True;
      Notice := LineEnding + Tr('output.console_truncated',
        '[Output konsol dipotong karena melebihi batas buffer.]') + LineEnding;
      OldLen := Length(memConsole.Text);
      memConsole.SelStart := OldLen;
      memConsole.SelLength := 0;
      memConsole.SelText := Notice;
    end;
    Exit;
  end;

  Normalized := NormalizeNewLinesForMemo(AText);
  Remaining := FConsoleMaxChars - FConsoleCharCount;
  if Length(Normalized) > Remaining then
  begin
    Normalized := Copy(Normalized, 1, Remaining);
    FConsoleCharCount := FConsoleMaxChars;
  end
  else
    Inc(FConsoleCharCount, Length(Normalized));

  OldLen := Length(memConsole.Text);
  memConsole.SelStart := OldLen;
  memConsole.SelLength := 0;
  memConsole.SelText := Normalized;

  if (FConsoleCharCount >= FConsoleMaxChars) and (not FConsoleTruncatedNotified) then
  begin
    FConsoleTruncatedNotified := True;
    Notice := LineEnding + Tr('output.console_truncated',
      '[Output konsol dipotong karena melebihi batas buffer.]') + LineEnding;
    memConsole.SelStart := Length(memConsole.Text);
    memConsole.SelLength := 0;
    memConsole.SelText := Notice;
  end;
end;

procedure TFrameOutputPanel.AppendConsoleChunk(const AChunk: string;
  AIsStdErr: Boolean);
var
  RemErr: SizeInt;
begin
  if AChunk = '' then
    Exit;

  if AIsStdErr then
  begin
    RemErr := MAX_STORED_ERROR_CHARS - Length(FLastConsoleError);
    if RemErr > 0 then
    begin
      if Length(AChunk) <= RemErr then
        FLastConsoleError := FLastConsoleError + AChunk
      else
        FLastConsoleError := FLastConsoleError + Copy(AChunk, 1, RemErr);
    end;
  end;

  AppendConsoleRaw(AChunk);
end;

procedure TFrameOutputPanel.AppendConsoleSystemLine(const AText: string);
begin
  if AText = '' then
    Exit;
  AppendConsoleRaw(AText + #10);
end;

procedure TFrameOutputPanel.SetConsoleStatus(const AText: string; AColor: TColor);
begin
  lblConsoleStatus.Font.Color := AColor;
  lblConsoleStatus.Caption := AText;
end;

procedure TFrameOutputPanel.SetStdinEnabled(AEnabled: Boolean);
begin
  edtStdin.Enabled := AEnabled;
  btnSendStdin.Enabled := AEnabled;
  btnSendEof.Enabled := AEnabled;
  if not AEnabled then
    edtStdin.Clear;
end;

procedure TFrameOutputPanel.FocusStdinInput;
begin
  pcOutput.ActivePage := tsConsole;
  if edtStdin.Enabled and edtStdin.CanFocus then
    edtStdin.SetFocus;
end;

procedure TFrameOutputPanel.BeginGradingSession(ATotalTests: Integer);
begin
  FCurrentResults := nil;
  FHasLatestAttempt := False;
  FLatestAttempt := Default(TSubmissionAttempt);

  lvTests.Items.BeginUpdate;
  try
    lvTests.Items.Clear;
  finally
    lvTests.Items.EndUpdate;
  end;
  memTestDetail.Clear;

  pbGrading.Position := 0;
  if ATotalTests > 0 then
    pbGrading.Max := ATotalTests
  else
    pbGrading.Max := 100;

  lblGradingSummary.Font.Color := CLR_ACCENT_BLUE;
  lblGradingSummary.Caption := Tr('output.grading_running_preflight',
    'Pre-Flight: memeriksa sintaks dan struktur AST...');
  lblGradingScore.Font.Color := CLR_TEXT_MUTED;
  lblGradingScore.Caption := Tr('output.score_running', 'Menilai...');
  btnAskAiOnFail.Enabled := False;

  pcOutput.ActivePage := tsGrading;
end;

procedure TFrameOutputPanel.UpdateGradingProgress(AStepIndex,
  ATotalSteps: Integer; const AStatusText: string);
begin
  if ATotalSteps > 0 then
  begin
    pbGrading.Max := ATotalSteps;
    if AStepIndex <= ATotalSteps then
      pbGrading.Position := AStepIndex
    else
      pbGrading.Position := ATotalSteps;
  end;
  lblGradingSummary.Font.Color := CLR_ACCENT_BLUE;
  lblGradingSummary.Caption := AStatusText;
end;

procedure TFrameOutputPanel.SyncTestListRow(AIndex: Integer;
  const ARes: TTestCaseResult);
var
  Item: TListItem;
  NoteText: string;
begin
  while lvTests.Items.Count <= AIndex do
    lvTests.Items.Add;

  Item := lvTests.Items[AIndex];
  Item.Caption := IntToStr(AIndex + 1);
  Item.Data := Pointer(PtrInt(AIndex));

  if ARes.IsHidden and (ARes.Status <> trsPassed) then
    NoteText := ClipSingleLineNote(ARes.DiffMessage)
  else if ARes.Status = trsPassed then
    NoteText := 'OK'
  else
    NoteText := ClipSingleLineNote(ARes.DiffMessage);

  Item.SubItems.Clear;
  if ARes.IsHidden then
    Item.SubItems.Add(ARes.TestTitle + ' [Hidden]')
  else
    Item.SubItems.Add(ARes.TestTitle);
  Item.SubItems.Add(TestTypeToStr(ARes.TestType));
  Item.SubItems.Add(FormatTestStatusLabel(ARes.Status));
  Item.SubItems.Add(Format('%d ms', [ARes.DurationMs]));
  Item.SubItems.Add(NoteText);
end;

procedure TFrameOutputPanel.AddOrUpdateTestResult(const AResult: TTestCaseResult);
var
  I, TargetIdx: Integer;
begin
  TargetIdx := -1;
  for I := 0 to High(FCurrentResults) do
    if SameText(FCurrentResults[I].TestCaseId, AResult.TestCaseId) then
    begin
      TargetIdx := I;
      Break;
    end;

  if TargetIdx < 0 then
  begin
    TargetIdx := Length(FCurrentResults);
    SetLength(FCurrentResults, TargetIdx + 1);
  end;

  FCurrentResults[TargetIdx] := AResult;
  SyncTestListRow(TargetIdx, AResult);
end;

procedure TFrameOutputPanel.ShowAttemptResult(
  const AAttempt: TSubmissionAttempt; ASwitchToTab: Boolean);
var
  I, FirstFailIdx: Integer;
begin
  FLatestAttempt := AAttempt;
  FHasLatestAttempt := True;

  if Length(AAttempt.Results) > 0 then
    FCurrentResults := Copy(AAttempt.Results, 0, Length(AAttempt.Results))
  else
    FCurrentResults := nil;

  FirstFailIdx := -1;
  lvTests.Items.BeginUpdate;
  try
    lvTests.Items.Clear;
    for I := 0 to High(FCurrentResults) do
    begin
      SyncTestListRow(I, FCurrentResults[I]);
      if (FirstFailIdx < 0) and (FCurrentResults[I].Status <> trsPassed) then
        FirstFailIdx := I;
    end;
  finally
    lvTests.Items.EndUpdate;
  end;

  pbGrading.Max := 100;
  pbGrading.Position := AAttempt.Score;

  case AAttempt.OverallStatus of
    asPassed:
      begin
        lblGradingSummary.Font.Color := CLR_PASS_BADGE;
        lblGradingScore.Font.Color := CLR_PASS_BADGE;
      end;
    asCancelled:
      begin
        lblGradingSummary.Font.Color := CLR_TEXT_MUTED;
        lblGradingScore.Font.Color := CLR_TEXT_MUTED;
      end;
  else
    begin
      lblGradingSummary.Font.Color := CLR_FAIL_BADGE;
      lblGradingScore.Font.Color := CLR_FAIL_BADGE;
    end;
  end;

  if Trim(AAttempt.SummaryMessage) <> '' then
    lblGradingSummary.Caption := Format('[%s] %s (%d ms)', [
      FormatAttemptStatusLabel(AAttempt.OverallStatus),
      AAttempt.SummaryMessage,
      AAttempt.ExecutionMs
    ])
  else
    lblGradingSummary.Caption := Format('[%s] %d/%d (%d ms)', [
      FormatAttemptStatusLabel(AAttempt.OverallStatus),
      AAttempt.PassedTests,
      AAttempt.TotalTests,
      AAttempt.ExecutionMs
    ]);

  lblGradingScore.Caption := Format('%s: %d/100', [Tr('output.col_score', 'Skor'), AAttempt.Score]);
  btnAskAiOnFail.Enabled := AAttempt.OverallStatus in [asFailed, asSyntaxError, asRuntimeError, asTimeout];

  if (FirstFailIdx >= 0) and (FirstFailIdx < lvTests.Items.Count) then
  begin
    lvTests.ItemIndex := FirstFailIdx;
    DisplayTestDetail(FirstFailIdx);
  end
  else if lvTests.Items.Count > 0 then
  begin
    lvTests.ItemIndex := 0;
    DisplayTestDetail(0);
  end
  else
    memTestDetail.Clear;

  if ASwitchToTab then
    pcOutput.ActivePage := tsGrading;
end;

procedure TFrameOutputPanel.ClearGradingView;
begin
  FCurrentResults := nil;
  FHasLatestAttempt := False;
  FLatestAttempt := Default(TSubmissionAttempt);

  lvTests.Items.Clear;
  memTestDetail.Clear;
  pbGrading.Position := 0;
  lblGradingSummary.Font.Color := CLR_TEXT_PRIMARY;
  lblGradingSummary.Caption := Tr('output.grading_idle', 'Belum ada evaluasi yang dijalankan.');
  lblGradingScore.Font.Color := CLR_TEXT_PRIMARY;
  lblGradingScore.Caption := Tr('output.score_empty', 'Skor: -');
  btnAskAiOnFail.Enabled := False;
end;

procedure TFrameOutputPanel.DisplayTestDetail(AIndex: Integer);
var
  Res: TTestCaseResult;
  Lines: TStringList;
begin
  memTestDetail.Lines.BeginUpdate;
  try
    memTestDetail.Clear;
    if (AIndex < 0) or (AIndex > High(FCurrentResults)) then
      Exit;

    Res := FCurrentResults[AIndex];
    Lines := TStringList.Create;
    try
      Lines.Add(Format('%s | %s | %s | %d ms', [
        Res.TestTitle,
        TestTypeToStr(Res.TestType),
        FormatTestStatusLabel(Res.Status),
        Res.DurationMs
      ]));

      if Res.IsHidden then
      begin
        { Proteksi tegas UI: jangan pernah menampilkan expected/actual/traceback hidden test }
        Lines.Add(Tr('output.hidden_test_notice',
          '[Kasus Uji Tersembunyi] Detail input, output ekspektasi, dan traceback tidak ditampilkan.'));
        if Trim(Res.DiffMessage) <> '' then
          Lines.Add(Tr('output.detail_hint', 'Petunjuk: ') + Res.DiffMessage);
      end
      else
      begin
        if Trim(Res.DiffMessage) <> '' then
          Lines.Add(Tr('output.detail_summary', 'Ringkasan: ') + Res.DiffMessage);
        if Trim(Res.ExpectedSnapshot) <> '' then
          Lines.Add(Tr('output.detail_expected', 'Ekspektasi: ') + Res.ExpectedSnapshot);
        if Trim(Res.ActualOutput) <> '' then
          Lines.Add(Tr('output.detail_actual', 'Aktual: ') + Res.ActualOutput);
        if Res.OutputTruncated then
          Lines.Add(Tr('output.detail_truncated', '[Catatan: output dipotong karena melebihi batas buffer.]'));
        if Trim(Res.ErrorTraceback) <> '' then
        begin
          Lines.Add('--- Traceback ---');
          Lines.Add(Res.ErrorTraceback);
        end;
      end;

      memTestDetail.Lines.Assign(Lines);
    finally
      Lines.Free;
    end;
  finally
    memTestDetail.Lines.EndUpdate;
  end;
end;

procedure TFrameOutputPanel.LoadHistoryForLesson(const ALessonId: string);
var
  I: Integer;
  Item: TListItem;
  Att: TSubmissionAttempt;
begin
  FActiveLessonId := Trim(ALessonId);
  FHistoryAttempts := nil;
  btnLoadAttemptCode.Enabled := False;

  lvHistory.Items.BeginUpdate;
  try
    lvHistory.Items.Clear;
    if FActiveLessonId = '' then
      Exit;

    FHistoryAttempts := ProgressRepo.GetAttemptsHistory(
      FActiveLessonId,
      ConfigMgr.Config.Grading.MaxRetainedAttempts
    );

    for I := 0 to High(FHistoryAttempts) do
    begin
      Att := FHistoryAttempts[I];
      Item := lvHistory.Items.Add;
      Item.Caption := Att.CreatedAt;
      Item.Data := Pointer(PtrInt(I));
      Item.SubItems.Add(FormatAttemptStatusLabel(Att.OverallStatus));
      Item.SubItems.Add(Format('%d/%d', [Att.PassedTests, Att.TotalTests]));
      Item.SubItems.Add(IntToStr(Att.Score));
      Item.SubItems.Add(Format('%d ms', [Att.ExecutionMs]));
      Item.SubItems.Add(ClipSingleLineNote(Att.SummaryMessage, 100));
    end;
  finally
    lvHistory.Items.EndUpdate;
  end;
end;

procedure TFrameOutputPanel.ClearHistoryView;
begin
  FActiveLessonId := '';
  FHistoryAttempts := nil;
  lvHistory.Items.Clear;
  btnLoadAttemptCode.Enabled := False;
end;

procedure TFrameOutputPanel.LoadSelectedHistoryAttempt;
var
  Idx: PtrInt;
  FullAttempt: TSubmissionAttempt;
begin
  if lvHistory.Selected = nil then
    Exit;

  Idx := PtrInt(lvHistory.Selected.Data);
  if (Idx < 0) or (Idx > High(FHistoryAttempts)) then
    Exit;

  if ProgressRepo.GetAttemptById(FHistoryAttempts[Idx].AttemptId, FullAttempt, True) then
  begin
    AudioMgr.PlaySfx(sfxClick);
    ShowAttemptResult(FullAttempt, True);
  end;
end;

procedure TFrameOutputPanel.btnCopyConsoleClick(Sender: TObject);
begin
  if memConsole.Text <> '' then
  begin
    Clipboard.AsText := memConsole.Text;
    AudioMgr.PlaySfx(sfxClick);
  end;
end;

procedure TFrameOutputPanel.btnClearConsoleClick(Sender: TObject);
begin
  ClearConsole;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFrameOutputPanel.btnSendStdinClick(Sender: TObject);
var
  LineText: string;
begin
  if not edtStdin.Enabled then
    Exit;

  LineText := edtStdin.Text;
  edtStdin.Clear;
  AppendConsoleRaw(LineText + #10);

  if Assigned(FOnSendStdin) then
    FOnSendStdin(Self, LineText);

  if edtStdin.CanFocus then
    edtStdin.SetFocus;
end;

procedure TFrameOutputPanel.btnSendEofClick(Sender: TObject);
begin
  if not btnSendEof.Enabled then
    Exit;
  AppendConsoleSystemLine('[EOF]');
  if Assigned(FOnSendEof) then
    FOnSendEof(Self);
end;

procedure TFrameOutputPanel.edtStdinKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    btnSendStdinClick(Sender);
  end
  else if (Key = Ord('Z')) and (ssCtrl in Shift) then
  begin
    Key := 0;
    btnSendEofClick(Sender);
  end;
end;

procedure TFrameOutputPanel.memConsoleDblClick(Sender: TObject);
var
  LineIdx: Integer;
  LineText, FilePath: string;
  LineNum: Integer;
begin
  if not Assigned(FOnJumpToErrorLine) then
    Exit;

  LineIdx := memConsole.CaretPos.Y;
  if (LineIdx < 0) or (LineIdx >= memConsole.Lines.Count) then
    Exit;

  LineText := memConsole.Lines[LineIdx];
  if ParsePythonTracebackLine(LineText, FilePath, LineNum) then
  begin
    AudioMgr.PlaySfx(sfxClick);
    FOnJumpToErrorLine(Self, FilePath, LineNum);
  end;
end;

procedure TFrameOutputPanel.lvTestsCustomDrawItem(Sender: TCustomListView;
  Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  Idx: PtrInt;
begin
  DefaultDraw := True;
  if (Item = nil) or (cdsSelected in State) then
    Exit;

  Idx := PtrInt(Item.Data);
  if (Idx < 0) or (Idx > High(FCurrentResults)) then
    Exit;

  case FCurrentResults[Idx].Status of
    trsPassed:
      Sender.Canvas.Font.Color := CLR_PASS_BADGE;
    trsFailed, trsError:
      Sender.Canvas.Font.Color := CLR_FAIL_BADGE;
    trsTimeout:
      Sender.Canvas.Font.Color := CLR_WARN_BADGE;
    trsSkipped:
      Sender.Canvas.Font.Color := CLR_TEXT_MUTED;
  else
    Sender.Canvas.Font.Color := CLR_TEXT_PRIMARY;
  end;
end;

procedure TFrameOutputPanel.lvTestsSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  if Selected and (Item <> nil) then
    DisplayTestDetail(Integer(PtrInt(Item.Data)));
end;

procedure TFrameOutputPanel.btnAskAiOnFailClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnAskAiOnFail) then
    FOnAskAiOnFail(Self);
end;

procedure TFrameOutputPanel.lvHistorySelectItem(Sender: TObject;
  Item: TListItem; Selected: Boolean);
begin
  btnLoadAttemptCode.Enabled := Selected and (Item <> nil);
end;

procedure TFrameOutputPanel.lvHistoryDblClick(Sender: TObject);
begin
  LoadSelectedHistoryAttempt;
end;

procedure TFrameOutputPanel.btnLoadAttemptCodeClick(Sender: TObject);
begin
  LoadSelectedHistoryAttempt;
end;

procedure TFrameOutputPanel.btnRefreshHistoryClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  LoadHistoryForLesson(FActiveLessonId);
end;

procedure TFrameOutputPanel.pcOutputChange(Sender: TObject);
begin
  if Assigned(FOnOutputTabChanged) then
    FOnOutputTabChanged(Self);
end;

function TFrameOutputPanel.GetActiveTabIndex: Integer;
begin
  Result := pcOutput.ActivePageIndex;
end;

procedure TFrameOutputPanel.SetActiveTabIndex(AValue: Integer);
begin
  if (AValue >= 0) and (AValue < pcOutput.PageCount) then
    pcOutput.ActivePageIndex := AValue;
end;

end.

