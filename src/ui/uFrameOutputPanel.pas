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
  TTraceStepChangedEvent = procedure(Sender: TObject; ALineNo: Integer;
    AIsError: Boolean) of object;

  TFrameOutputPanel = class(TFrame)
    btnAskAiOnFail: TButton;
    btnAskAiOnTrace: TButton;
    btnClearConsole: TButton;
    btnCopyConsole: TButton;
    btnLoadAttemptCode: TButton;
    btnRefreshHistory: TButton;
    btnRunTrace: TButton;
    btnSendEof: TButton;
    btnSendStdin: TButton;
    btnTraceFirst: TButton;
    btnTraceLast: TButton;
    btnTraceNext: TButton;
    btnTracePrev: TButton;
    edtStdin: TEdit;
    edtTraceStdin: TEdit;
    lbTraceStack: TListBox;
    lblConsoleStatus: TLabel;
    lblGradingScore: TLabel;
    lblGradingSummary: TLabel;
    lblHistoryInfo: TLabel;
    lblStdin: TLabel;
    lblTestDetailHeader: TLabel;
    lblTraceOut: TLabel;
    lblTraceStack: TLabel;
    lblTraceStdin: TLabel;
    lblTraceStep: TLabel;
    lvHistory: TListView;
    lvTests: TListView;
    lvTraceLocals: TListView;
    memConsole: TMemo;
    memTestDetail: TMemo;
    memTraceOut: TMemo;
    pbGrading: TProgressBar;
    pcOutput: TPageControl;
    pnlConsoleBar: TPanel;
    pnlGradingHeader: TPanel;
    pnlHistoryBar: TPanel;
    pnlStdinBar: TPanel;
    pnlTestDetail: TPanel;
    pnlTraceBar: TPanel;
    pnlTraceBody: TPanel;
    pnlTraceOut: TPanel;
    pnlTraceRight: TPanel;
    pnlTraceStack: TPanel;
    pnlTraceStdin: TPanel;
    splTestDetail: TSplitter;
    splTraceRight: TSplitter;
    splTraceStdout: TSplitter;
    tbTraceStep: TTrackBar;
    tsConsole: TTabSheet;
    tsGrading: TTabSheet;
    tsHistory: TTabSheet;
    tsTrace: TTabSheet;

    procedure btnAskAiOnFailClick(Sender: TObject);
    procedure btnAskAiOnTraceClick(Sender: TObject);
    procedure btnClearConsoleClick(Sender: TObject);
    procedure btnCopyConsoleClick(Sender: TObject);
    procedure btnLoadAttemptCodeClick(Sender: TObject);
    procedure btnRefreshHistoryClick(Sender: TObject);
    procedure btnRunTraceClick(Sender: TObject);
    procedure btnSendEofClick(Sender: TObject);
    procedure btnSendStdinClick(Sender: TObject);
    procedure btnTraceFirstClick(Sender: TObject);
    procedure btnTraceLastClick(Sender: TObject);
    procedure btnTraceNextClick(Sender: TObject);
    procedure btnTracePrevClick(Sender: TObject);
    procedure edtStdinKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtTraceStdinKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lbTraceStackDblClick(Sender: TObject);
    procedure lvHistoryDblClick(Sender: TObject);
    procedure lvHistorySelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure lvTestsCustomDrawItem(Sender: TCustomListView; Item: TListItem;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure lvTestsSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure lvTraceLocalsCustomDrawItem(Sender: TCustomListView;
      Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure memConsoleDblClick(Sender: TObject);
    procedure pcOutputChange(Sender: TObject);
    procedure tbTraceStepChange(Sender: TObject);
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

    FTraceReport: TTraceReport;
    FHasTraceReport: Boolean;
    FActiveTraceStepIndex: Integer;
    FTraceCumulativeOut: array of string;
    FUpdatingTraceUI: Boolean;

    FOnSendStdin: TSendStdinEvent;
    FOnSendEof: TNotifyEvent;
    FOnAskAiOnFail: TNotifyEvent;
    FOnJumpToErrorLine: TJumpToErrorLineEvent;
    FOnOutputTabChanged: TNotifyEvent;
    FOnTraceStepChanged: TTraceStepChangedEvent;
    FOnAskAiOnTrace: TNotifyEvent;
    FOnRequestRunTrace: TNotifyEvent;

    function GetActiveTabIndex: Integer;
    procedure SetActiveTabIndex(AValue: Integer);

    procedure AppendConsoleRaw(const AText: string);
    procedure SyncTestListRow(AIndex: Integer; const ARes: TTestCaseResult);
    procedure DisplayTestDetail(AIndex: Integer);
    procedure LoadSelectedHistoryAttempt;

    procedure UpdateTraceNavControls;
    procedure DisplayTraceStep(AStepIndex: Integer; ANotifyEditor: Boolean = True);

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

    { Tab Time-Travel Execution Tracer }
    procedure BeginTraceSession(const AStatusText: string = '');
    procedure UpdateTraceProgress(const AStatusText: string);
    procedure ShowTraceReport(const AReport: TTraceReport; ACancelled: Boolean;
      ASwitchToTab: Boolean = True);
    procedure ClearTraceView(ANotifyEditor: Boolean = True);
    procedure SetTraceBusy(ABusy: Boolean);
    procedure StepTraceBy(ADelta: Integer);
    function GetTraceStdinLines: TStringArray;
    function GetActiveTraceStep(out AStep: TTraceStep;
      out ATotalSteps: Integer): Boolean;

    property ActiveTabIndex: Integer read GetActiveTabIndex write SetActiveTabIndex;
    property ActiveLessonId: string read FActiveLessonId;
    property LastConsoleError: string read FLastConsoleError;
    property LatestAttempt: TSubmissionAttempt read FLatestAttempt;
    property HasLatestAttempt: Boolean read FHasLatestAttempt;
    property HasTraceReport: Boolean read FHasTraceReport;
    property TraceReport: TTraceReport read FTraceReport;
    property ActiveTraceStepIndex: Integer read FActiveTraceStepIndex;

    property OnSendStdin: TSendStdinEvent read FOnSendStdin write FOnSendStdin;
    property OnSendEof: TNotifyEvent read FOnSendEof write FOnSendEof;
    property OnAskAiOnFail: TNotifyEvent read FOnAskAiOnFail write FOnAskAiOnFail;
    property OnJumpToErrorLine: TJumpToErrorLineEvent read FOnJumpToErrorLine write FOnJumpToErrorLine;
    property OnOutputTabChanged: TNotifyEvent read FOnOutputTabChanged write FOnOutputTabChanged;
    property OnTraceStepChanged: TTraceStepChangedEvent read FOnTraceStepChanged write FOnTraceStepChanged;
    property OnAskAiOnTrace: TNotifyEvent read FOnAskAiOnTrace write FOnAskAiOnTrace;
    property OnRequestRunTrace: TNotifyEvent read FOnRequestRunTrace write FOnRequestRunTrace;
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

  FTraceReport := Default(TTraceReport);
  FHasTraceReport := False;
  FActiveTraceStepIndex := -1;
  FTraceCumulativeOut := nil;
  FUpdatingTraceUI := False;
end;

destructor TFrameOutputPanel.Destroy;
begin
  FCurrentResults := nil;
  FHistoryAttempts := nil;
  FTraceCumulativeOut := nil;
  FTraceReport := Default(TTraceReport);
  inherited Destroy;
end;

procedure TFrameOutputPanel.InitializePanel;
begin
  ApplyConsoleBufferLimitKB(ConfigMgr.Config.Python.ConsoleMaxBufferKB);
  ApplyLocalization;
  SetActiveTabIndex(0);
  SetStdinEnabled(False);
  UpdateTraceNavControls;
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
  tsTrace.Caption := Tr('output.tab_trace', 'Trace');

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

  btnTraceFirst.Hint := Tr('trace.first_hint', 'Langkah pertama');
  btnTracePrev.Hint := Tr('trace.prev_hint', 'Langkah sebelumnya');
  btnTraceNext.Hint := Tr('trace.next_hint', 'Langkah berikutnya');
  btnTraceLast.Hint := Tr('trace.last_hint', 'Langkah terakhir');
  btnAskAiOnTrace.Caption := Tr('trace.ask_ai', 'Tanya AI');
  btnAskAiOnTrace.Hint := Tr('trace.ask_ai_hint', 'Minta Tutor AI menjelaskan langkah eksekusi saat ini');
  lblTraceStack.Caption := Tr('trace.call_stack', 'Call Stack:');
  lblTraceOut.Caption := Tr('trace.stdout_label', 'Output s.d. Langkah:');
  lblTraceStdin.Caption := Tr('trace.stdin_label', 'Input Trace:');
  edtTraceStdin.TextHint := Tr('trace.stdin_placeholder',
    'Baris untuk input() dipisah | (contoh: Budi|25) lalu tekan Enter');
  btnRunTrace.Caption := Tr('trace.run_btn', 'Rekam Trace');

  if lvTraceLocals.Columns.Count >= 3 then
  begin
    lvTraceLocals.Columns[0].Caption := Tr('trace.col_var', 'Variabel');
    lvTraceLocals.Columns[1].Caption := Tr('trace.col_type', 'Tipe');
    lvTraceLocals.Columns[2].Caption := Tr('trace.col_value', 'Nilai');
  end;

  if not FHasLatestAttempt then
  begin
    lblGradingSummary.Caption := Tr('output.grading_idle', 'Belum ada evaluasi yang dijalankan.');
    lblGradingScore.Caption := Tr('output.score_empty', 'Skor: -');
  end;

  if not FHasTraceReport then
    lblTraceStep.Caption := Tr('trace.idle', 'Belum ada rekaman trace.');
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

{ ==================== TIME-TRAVEL EXECUTION TRACER ==================== }

procedure TFrameOutputPanel.UpdateTraceNavControls;
var
  TotalSteps: Integer;
  HasSteps: Boolean;
begin
  TotalSteps := Length(FTraceReport.Steps);
  HasSteps := FHasTraceReport and (TotalSteps > 0) and
              (FActiveTraceStepIndex >= 0) and (FActiveTraceStepIndex < TotalSteps);

  btnTraceFirst.Enabled := HasSteps and (FActiveTraceStepIndex > 0);
  btnTracePrev.Enabled := HasSteps and (FActiveTraceStepIndex > 0);
  btnTraceNext.Enabled := HasSteps and (FActiveTraceStepIndex < TotalSteps - 1);
  btnTraceLast.Enabled := HasSteps and (FActiveTraceStepIndex < TotalSteps - 1);
  tbTraceStep.Enabled := HasSteps and (TotalSteps > 1);
  btnAskAiOnTrace.Enabled := HasSteps;
end;

procedure TFrameOutputPanel.DisplayTraceStep(AStepIndex: Integer;
  ANotifyEditor: Boolean);
var
  TotalSteps, I: Integer;
  Step: TTraceStep;
  Item: TListItem;
  OutText: string;
  IsErrStep: Boolean;
begin
  TotalSteps := Length(FTraceReport.Steps);
  if (not FHasTraceReport) or (TotalSteps = 0) then
  begin
    FActiveTraceStepIndex := -1;
    UpdateTraceNavControls;
    Exit;
  end;

  if AStepIndex < 0 then
    AStepIndex := 0
  else if AStepIndex >= TotalSteps then
    AStepIndex := TotalSteps - 1;

  FActiveTraceStepIndex := AStepIndex;
  Step := FTraceReport.Steps[AStepIndex];
  IsErrStep := (Step.EventKind = tekException) or (Trim(Step.ErrorMessage) <> '');

  FUpdatingTraceUI := True;
  try
    tbTraceStep.Min := 0;
    tbTraceStep.Max := TotalSteps - 1;
    tbTraceStep.Position := AStepIndex;
  finally
    FUpdatingTraceUI := False;
  end;

  if IsErrStep then
    lblTraceStep.Font.Color := CLR_FAIL_BADGE
  else if FTraceReport.Truncated and (AStepIndex = TotalSteps - 1) then
    lblTraceStep.Font.Color := CLR_WARN_BADGE
  else
    lblTraceStep.Font.Color := CLR_ACCENT_BLUE;

  lblTraceStep.Caption := Format('#%d/%d | Ln %d (%s)', [
    AStepIndex + 1,
    TotalSteps,
    Step.LineNo,
    TraceEventToStr(Step.EventKind)
  ]);

  { Render tabel variabel lokal }
  lvTraceLocals.Items.BeginUpdate;
  try
    lvTraceLocals.Items.Clear;
    for I := 0 to High(Step.Locals) do
    begin
      Item := lvTraceLocals.Items.Add;
      Item.Caption := Step.Locals[I].Name;
      Item.Data := Pointer(PtrInt(I));
      Item.SubItems.Add(Step.Locals[I].TypeName);
      Item.SubItems.Add(Step.Locals[I].ValueRepr);
    end;
  finally
    lvTraceLocals.Items.EndUpdate;
  end;

  { Render call stack (frame teratas di posisi paling atas agar mudah dibaca) }
  lbTraceStack.Items.BeginUpdate;
  try
    lbTraceStack.Items.Clear;
    for I := High(Step.CallStack) downto 0 do
      lbTraceStack.Items.Add(Step.CallStack[I]);
  finally
    lbTraceStack.Items.EndUpdate;
  end;

  { Render output kumulatif sampai langkah saat ini + info error/truncation jika ada }
  OutText := '';
  if (AStepIndex >= 0) and (AStepIndex <= High(FTraceCumulativeOut)) then
    OutText := FTraceCumulativeOut[AStepIndex];

  if Trim(Step.ErrorMessage) <> '' then
  begin
    if OutText <> '' then
      OutText := OutText + LineEnding;
    OutText := OutText + '[Exception] ' + Step.ErrorMessage;
  end;

  if FTraceReport.Truncated and (AStepIndex = TotalSteps - 1) then
  begin
    if OutText <> '' then
      OutText := OutText + LineEnding;
    OutText := OutText + Format('[Info] Trace dihentikan pada batas %d langkah.',
      [FTraceReport.MaxSteps]);
  end;

  memTraceOut.Text := NormalizeNewLinesForMemo(OutText);
  memTraceOut.SelStart := Length(memTraceOut.Text);

  UpdateTraceNavControls;

  if ANotifyEditor and Assigned(FOnTraceStepChanged) then
    FOnTraceStepChanged(Self, Step.LineNo, IsErrStep);
end;

procedure TFrameOutputPanel.BeginTraceSession(const AStatusText: string);
begin
  FHasTraceReport := False;
  FTraceReport := Default(TTraceReport);
  FTraceCumulativeOut := nil;
  FActiveTraceStepIndex := -1;

  lvTraceLocals.Items.Clear;
  lbTraceStack.Items.Clear;
  memTraceOut.Clear;

  FUpdatingTraceUI := True;
  try
    tbTraceStep.Min := 0;
    tbTraceStep.Max := 0;
    tbTraceStep.Position := 0;
  finally
    FUpdatingTraceUI := False;
  end;

  lblTraceStep.Font.Color := CLR_ACCENT_BLUE;
  if Trim(AStatusText) <> '' then
    lblTraceStep.Caption := AStatusText
  else
    lblTraceStep.Caption := Tr('trace.recording', 'Merekam eksekusi...');

  SetTraceBusy(True);
  UpdateTraceNavControls;
  pcOutput.ActivePage := tsTrace;
end;

procedure TFrameOutputPanel.UpdateTraceProgress(const AStatusText: string);
begin
  lblTraceStep.Font.Color := CLR_ACCENT_BLUE;
  lblTraceStep.Caption := AStatusText;
end;

procedure TFrameOutputPanel.ShowTraceReport(const AReport: TTraceReport;
  ACancelled: Boolean; ASwitchToTab: Boolean);
var
  I, TotalSteps: Integer;
  AccOut, ErrBox: string;
begin
  SetTraceBusy(False);
  FTraceReport := AReport;
  FHasTraceReport := True;
  FActiveTraceStepIndex := -1;

  TotalSteps := Length(FTraceReport.Steps);
  SetLength(FTraceCumulativeOut, TotalSteps);
  AccOut := '';
  for I := 0 to TotalSteps - 1 do
  begin
    if FTraceReport.Steps[I].StdOutDelta <> '' then
      AccOut := AccOut + FTraceReport.Steps[I].StdOutDelta;
    FTraceCumulativeOut[I] := AccOut;
  end;

  if ASwitchToTab then
    pcOutput.ActivePage := tsTrace;

  if ACancelled or SameText(FTraceReport.Status, ATTEMPT_CANCELLED) then
  begin
    FHasTraceReport := False;
    lblTraceStep.Font.Color := CLR_TEXT_MUTED;
    lblTraceStep.Caption := Tr('status.cancelled', 'Dibatalkan');
    memTraceOut.Text := NormalizeNewLinesForMemo(FTraceReport.ErrorMessage);
    UpdateTraceNavControls;
    if Assigned(FOnTraceStepChanged) then
      FOnTraceStepChanged(Self, 0, False);
    Exit;
  end;

  if TotalSteps = 0 then
  begin
    FHasTraceReport := False;
    lvTraceLocals.Items.Clear;
    lbTraceStack.Items.Clear;

    if Trim(FTraceReport.ErrorMessage) <> '' then
    begin
      lblTraceStep.Font.Color := CLR_FAIL_BADGE;
      lblTraceStep.Caption := ClipSingleLineNote(FTraceReport.ErrorMessage, 42);
      ErrBox := FTraceReport.ErrorMessage;
      if Trim(FTraceReport.Traceback) <> '' then
        ErrBox := ErrBox + LineEnding + LineEnding + FTraceReport.Traceback;
      memTraceOut.Text := NormalizeNewLinesForMemo(ErrBox);
    end
    else
    begin
      lblTraceStep.Font.Color := CLR_TEXT_MUTED;
      lblTraceStep.Caption := Tr('trace.no_steps', 'Tidak ada langkah terekam.');
      memTraceOut.Text := NormalizeNewLinesForMemo(FTraceReport.StdOut);
    end;

    UpdateTraceNavControls;
    if Assigned(FOnTraceStepChanged) then
      FOnTraceStepChanged(Self, 0, False);
    Exit;
  end;

  DisplayTraceStep(0, True);
end;

procedure TFrameOutputPanel.ClearTraceView(ANotifyEditor: Boolean);
begin
  FHasTraceReport := False;
  FTraceReport := Default(TTraceReport);
  FTraceCumulativeOut := nil;
  FActiveTraceStepIndex := -1;

  lvTraceLocals.Items.Clear;
  lbTraceStack.Items.Clear;
  memTraceOut.Clear;

  FUpdatingTraceUI := True;
  try
    tbTraceStep.Min := 0;
    tbTraceStep.Max := 0;
    tbTraceStep.Position := 0;
  finally
    FUpdatingTraceUI := False;
  end;

  lblTraceStep.Font.Color := CLR_TEXT_MUTED;
  lblTraceStep.Caption := Tr('trace.idle', 'Belum ada rekaman trace.');
  UpdateTraceNavControls;

  if ANotifyEditor and Assigned(FOnTraceStepChanged) then
    FOnTraceStepChanged(Self, 0, False);
end;

procedure TFrameOutputPanel.SetTraceBusy(ABusy: Boolean);
begin
  btnRunTrace.Enabled := not ABusy;
  edtTraceStdin.Enabled := not ABusy;
end;

procedure TFrameOutputPanel.StepTraceBy(ADelta: Integer);
begin
  if (not FHasTraceReport) or (Length(FTraceReport.Steps) = 0) then
    Exit;
  DisplayTraceStep(FActiveTraceStepIndex + ADelta, True);
end;

function TFrameOutputPanel.GetTraceStdinLines: TStringArray;
var
  Raw: string;
  Parts: TStringList;
  I: Integer;
begin
  Result := nil;
  Raw := edtTraceStdin.Text;
  if Trim(Raw) = '' then
    Exit;

  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    Parts.Delimiter := '|';
    Parts.DelimitedText := Raw;
    SetLength(Result, Parts.Count);
    for I := 0 to Parts.Count - 1 do
      Result[I] := Parts[I];
  finally
    Parts.Free;
  end;
end;

function TFrameOutputPanel.GetActiveTraceStep(out AStep: TTraceStep;
  out ATotalSteps: Integer): Boolean;
begin
  ATotalSteps := Length(FTraceReport.Steps);
  if FHasTraceReport and (FActiveTraceStepIndex >= 0) and
     (FActiveTraceStepIndex < ATotalSteps) then
  begin
    AStep := FTraceReport.Steps[FActiveTraceStepIndex];
    Result := True;
  end
  else
  begin
    AStep := Default(TTraceStep);
    Result := False;
  end;
end;

{ ==================== EVENT HANDLERS ==================== }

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

procedure TFrameOutputPanel.btnTraceFirstClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  DisplayTraceStep(0, True);
end;

procedure TFrameOutputPanel.btnTracePrevClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  DisplayTraceStep(FActiveTraceStepIndex - 1, True);
end;

procedure TFrameOutputPanel.btnTraceNextClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  DisplayTraceStep(FActiveTraceStepIndex + 1, True);
end;

procedure TFrameOutputPanel.btnTraceLastClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  DisplayTraceStep(High(FTraceReport.Steps), True);
end;

procedure TFrameOutputPanel.tbTraceStepChange(Sender: TObject);
begin
  if FUpdatingTraceUI then
    Exit;
  DisplayTraceStep(tbTraceStep.Position, True);
end;

procedure TFrameOutputPanel.btnAskAiOnTraceClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnAskAiOnTrace) then
    FOnAskAiOnTrace(Self);
end;

procedure TFrameOutputPanel.btnRunTraceClick(Sender: TObject);
begin
  if Assigned(FOnRequestRunTrace) then
    FOnRequestRunTrace(Self);
end;

procedure TFrameOutputPanel.edtTraceStdinKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    btnRunTraceClick(Sender);
  end;
end;

procedure TFrameOutputPanel.lbTraceStackDblClick(Sender: TObject);
var
  Idx, ColonPos, LineNum: Integer;
  Entry: string;
begin
  if not Assigned(FOnTraceStepChanged) then
    Exit;
  Idx := lbTraceStack.ItemIndex;
  if (Idx < 0) or (Idx >= lbTraceStack.Items.Count) then
    Exit;

  Entry := lbTraceStack.Items[Idx];
  ColonPos := LastDelimiter(':', Entry);
  if (ColonPos > 0) and TryStrToInt(Copy(Entry, ColonPos + 1, MaxInt), LineNum) and (LineNum > 0) then
  begin
    AudioMgr.PlaySfx(sfxClick);
    FOnTraceStepChanged(Self, LineNum, False);
  end;
end;

procedure TFrameOutputPanel.lvTraceLocalsCustomDrawItem(
  Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  VarIdx: PtrInt;
begin
  DefaultDraw := True;
  if (Item = nil) or (not FHasTraceReport) or
     (FActiveTraceStepIndex < 0) or
     (FActiveTraceStepIndex > High(FTraceReport.Steps)) then
    Exit;

  VarIdx := PtrInt(Item.Data);
  if (VarIdx < 0) or (VarIdx > High(FTraceReport.Steps[FActiveTraceStepIndex].Locals)) then
    Exit;

  if FTraceReport.Steps[FActiveTraceStepIndex].Locals[VarIdx].Changed then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    if not (cdsSelected in State) then
      Sender.Canvas.Font.Color := CLR_TRACE_CHANGED;
  end
  else
  begin
    Sender.Canvas.Font.Style := [];
    if not (cdsSelected in State) then
      Sender.Canvas.Font.Color := CLR_TEXT_PRIMARY;
  end;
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
