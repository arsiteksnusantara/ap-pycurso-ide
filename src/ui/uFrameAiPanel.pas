unit uFrameAiPanel;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Forms,
  Controls,
  Graphics,
  Dialogs,
  StdCtrls,
  ExtCtrls,
  Menus,
  Clipbrd,
  LCLType,
  uAppConsts,
  uAppTypes,
  uAiWorkerThread;

type
  TAiBuildContextEvent = procedure(Sender: TObject; AActionKind: TAiActionKind;
    const AUserPrompt: string; AHintLevel: Integer;
    out APayload: TAiContextPayload) of object;
  TAiInsertCodeEvent = procedure(Sender: TObject; const ACode: string) of object;

  TFrameAiPanel = class(TFrame)
    btnActExplain: TButton;
    btnActFixError: TButton;
    btnActHintFailed: TButton;
    btnActRefactor: TButton;
    btnActVariation: TButton;
    btnAiSettings: TButton;
    btnClearChat: TButton;
    btnCopyLast: TButton;
    btnSendAi: TButton;
    btnStopAi: TButton;
    cbProfile: TComboBox;
    chkTutorMode: TCheckBox;
    lblAiStatus: TLabel;
    lblInputHint: TLabel;
    memChat: TMemo;
    memPrompt: TMemo;
    miChatClear: TMenuItem;
    miChatCopy: TMenuItem;
    miChatCopyLast: TMenuItem;
    miChatInsertCode: TMenuItem;
    miChatSep1: TMenuItem;
    pmChat: TPopupMenu;
    pnlHeader: TPanel;
    pnlInput: TPanel;
    pnlInputFooter: TPanel;
    pnlQuickActions: TPanel;
    splPrompt: TSplitter;

    procedure btnActExplainClick(Sender: TObject);
    procedure btnActFixErrorClick(Sender: TObject);
    procedure btnActHintFailedClick(Sender: TObject);
    procedure btnActRefactorClick(Sender: TObject);
    procedure btnActVariationClick(Sender: TObject);
    procedure btnAiSettingsClick(Sender: TObject);
    procedure btnClearChatClick(Sender: TObject);
    procedure btnCopyLastClick(Sender: TObject);
    procedure btnSendAiClick(Sender: TObject);
    procedure btnStopAiClick(Sender: TObject);
    procedure cbProfileChange(Sender: TObject);
    procedure chkTutorModeChange(Sender: TObject);
    procedure memPromptKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure miChatClearClick(Sender: TObject);
    procedure miChatCopyClick(Sender: TObject);
    procedure miChatCopyLastClick(Sender: TObject);
    procedure miChatInsertCodeClick(Sender: TObject);
    procedure pmChatPopup(Sender: TObject);
  private
    FProfiles: TAiProfileArray;
    FHistory: TAiChatMessageArray;
    FWorker: TAiWorkerThread;
    FLoadingUI: Boolean;
    FCurrentHintLevel: Integer;
    FLastAssistantReply: string;
    FActiveUserDisplay: string;

    FOnBuildContext: TAiBuildContextEvent;
    FOnOpenAiSettings: TNotifyEvent;
    FOnInsertCode: TAiInsertCodeEvent;
    FOnTutorModeChanged: TNotifyEvent;

    function GetIsBusy: Boolean; inline;
    function GetSelectedProfile(out AProfile: TAiProfile): Boolean;
    procedure SetBusyState(ABusy: Boolean);
    procedure SetStatus(const AText: string; AColor: TColor = clGrayText);
    procedure AppendChatRaw(const AText: string);
    procedure AppendHistoryMessage(ARole: TAiChatRole; const AContent: string);
    procedure WaitAndFreeWorker;

    procedure StartAiRequest(AActionKind: TAiActionKind; const AUserPrompt: string);
    procedure HandleAiChunk(const AChunk: string);
    procedure HandleAiCompleted(const AFullText: string; ACancelled: Boolean);
    procedure HandleAiError(AHttpStatus: Integer; const AErrorMessage: string);

    class function ExtractLastCodeBlock(const AText: string): string;
    class function ActionDisplayTitle(AActionKind: TAiActionKind): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure InitializePanel;
    procedure ApplyLocalization;
    procedure ReloadProfiles;

    procedure TriggerQuickAction(AActionKind: TAiActionKind;
      const ACustomPrompt: string = '');
    procedure StopActiveRequest;
    procedure ClearConversation;
    procedure ResetLessonHintLevel;

    property IsBusy: Boolean read GetIsBusy;
    property LastAssistantReply: string read FLastAssistantReply;

    property OnBuildContext: TAiBuildContextEvent read FOnBuildContext write FOnBuildContext;
    property OnOpenAiSettings: TNotifyEvent read FOnOpenAiSettings write FOnOpenAiSettings;
    property OnInsertCode: TAiInsertCodeEvent read FOnInsertCode write FOnInsertCode;
    property OnTutorModeChanged: TNotifyEvent read FOnTutorModeChanged write FOnTutorModeChanged;
  end;

implementation

{$R *.lfm}

uses
  uLocalization,
  uConfigManager,
  uAiContextBuilder,
  uAudioManager;

function NormalizeNewLinesForMemo(const AStr: string): string;
var
  I, Len, OutPos: SizeInt;
  C: Char;
begin
  Len := Length(AStr);
  if Len = 0 then
    Exit('');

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

{ TFrameAiPanel }

constructor TFrameAiPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FProfiles := nil;
  FHistory := nil;
  FWorker := nil;
  FLoadingUI := False;
  FCurrentHintLevel := 1;
  FLastAssistantReply := '';
  FActiveUserDisplay := '';
end;

destructor TFrameAiPanel.Destroy;
begin
  WaitAndFreeWorker;
  FHistory := nil;
  FProfiles := nil;
  inherited Destroy;
end;

procedure TFrameAiPanel.InitializePanel;
begin
  ApplyLocalization;
  ReloadProfiles;
  SetBusyState(False);
end;

procedure TFrameAiPanel.ApplyLocalization;
begin
  btnAiSettings.Hint := Tr('ai.settings_hint', 'Pengaturan Provider AI');
  btnClearChat.Caption := Tr('ai.clear_short', 'Bersih');
  btnClearChat.Hint := Tr('ai.clear_hint', 'Bersihkan riwayat percakapan AI');
  chkTutorMode.Caption := Tr('ai.tutor_mode', 'Mode Tutor');

  btnActExplain.Caption := Tr('ai.act_explain', 'Jelaskan');
  btnActFixError.Caption := Tr('ai.act_fix_error', 'Perbaiki Error');
  btnActHintFailed.Caption := Tr('ai.act_hint_failed', 'Hint Uji Gagal');
  btnActVariation.Caption := Tr('ai.act_variation', 'Variasi Soal');
  btnActRefactor.Caption := Tr('ai.act_refactor', 'Refactor Kode');

  lblInputHint.Caption := Tr('ai.input_hint', 'Ctrl+Enter: Kirim');
  btnCopyLast.Caption := Tr('common.copy', 'Salin');
  btnCopyLast.Hint := Tr('ai.copy_last_hint', 'Salin jawaban AI terakhir');
  btnStopAi.Caption := Tr('common.stop', 'Stop');
  btnSendAi.Caption := Tr('ai.send', 'Kirim');

  miChatCopy.Caption := Tr('ai.ctx_copy_sel', 'Salin Teks Dipilih');
  miChatCopyLast.Caption := Tr('ai.ctx_copy_last', 'Salin Jawaban AI Terakhir');
  miChatInsertCode.Caption := Tr('ai.ctx_insert_code', 'Sisipkan Blok Kode ke Editor');
  miChatClear.Caption := Tr('ai.ctx_clear', 'Bersihkan Percakapan');

  if not GetIsBusy then
    SetStatus(Tr('status.ready', 'Siap'), clGrayText);
end;

procedure TFrameAiPanel.ReloadProfiles;
var
  I, ActiveIdx: Integer;
  ActiveId, ItemLabel: string;
begin
  FLoadingUI := True;
  try
    FProfiles := ConfigMgr.AiProfiles;
    ActiveId := ConfigMgr.Config.AI.ActiveProfileId;
    chkTutorMode.Checked := ConfigMgr.Config.AI.TutorMode;

    cbProfile.Items.BeginUpdate;
    try
      cbProfile.Items.Clear;
      ActiveIdx := -1;
      for I := 0 to High(FProfiles) do
      begin
        ItemLabel := FProfiles[I].DisplayName;
        if Trim(ItemLabel) = '' then
          ItemLabel := FProfiles[I].ProfileId;
        cbProfile.Items.Add(ItemLabel);
        if SameText(FProfiles[I].ProfileId, ActiveId) then
          ActiveIdx := I;
      end;
    finally
      cbProfile.Items.EndUpdate;
    end;

    if (ActiveIdx < 0) and (cbProfile.Items.Count > 0) then
      ActiveIdx := 0;
    cbProfile.ItemIndex := ActiveIdx;
  finally
    FLoadingUI := False;
  end;
end;

function TFrameAiPanel.GetIsBusy: Boolean;
begin
  Result := (FWorker <> nil) and FWorker.IsRunning;
end;

function TFrameAiPanel.GetSelectedProfile(out AProfile: TAiProfile): Boolean;
var
  Idx: Integer;
begin
  Result := False;
  AProfile := Default(TAiProfile);
  Idx := cbProfile.ItemIndex;
  if (Idx >= 0) and (Idx <= High(FProfiles)) then
  begin
    AProfile := FProfiles[Idx];
    Result := True;
  end;
end;

procedure TFrameAiPanel.SetBusyState(ABusy: Boolean);
begin
  cbProfile.Enabled := not ABusy;
  btnAiSettings.Enabled := not ABusy;
  btnActExplain.Enabled := not ABusy;
  btnActFixError.Enabled := not ABusy;
  btnActHintFailed.Enabled := not ABusy;
  btnActVariation.Enabled := not ABusy;
  btnActRefactor.Enabled := not ABusy;
  btnSendAi.Enabled := not ABusy;
  btnStopAi.Enabled := ABusy;
  btnCopyLast.Enabled := (not ABusy) and (Trim(FLastAssistantReply) <> '');
end;

procedure TFrameAiPanel.SetStatus(const AText: string; AColor: TColor);
begin
  lblAiStatus.Font.Color := AColor;
  lblAiStatus.Caption := AText;
end;

procedure TFrameAiPanel.AppendChatRaw(const AText: string);
var
  Norm: string;
begin
  if AText = '' then
    Exit;
  Norm := NormalizeNewLinesForMemo(AText);
  memChat.SelStart := Length(memChat.Text);
  memChat.SelLength := 0;
  memChat.SelText := Norm;
end;

procedure TFrameAiPanel.AppendHistoryMessage(ARole: TAiChatRole;
  const AContent: string);
var
  Len: Integer;
begin
  if Trim(AContent) = '' then
    Exit;
  Len := Length(FHistory);
  SetLength(FHistory, Len + 1);
  FHistory[Len].Role := ARole;
  FHistory[Len].Content := AContent;
end;

procedure TFrameAiPanel.WaitAndFreeWorker;
begin
  if FWorker <> nil then
  begin
    FWorker.RequestCancel;
    FWorker.Terminate;
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
end;

class function TFrameAiPanel.ActionDisplayTitle(AActionKind: TAiActionKind): string;
begin
  case AActionKind of
    aakExplain:          Result := Tr('ai.act_explain', 'Jelaskan Kode');
    aakFixError:         Result := Tr('ai.act_fix_error', 'Perbaiki Error');
    aakHintFailed:       Result := Tr('ai.act_hint_failed', 'Hint Uji Gagal');
    aakVariation:        Result := Tr('ai.act_variation', 'Variasi Soal');
    aakRefactor:         Result := Tr('ai.act_refactor', 'Refactor Kode');
    aakExplainTraceStep: Result := Tr('ai.act_explain_trace', 'Jelaskan Langkah Trace');
  else
    Result := '';
  end;
end;

class function TFrameAiPanel.ExtractLastCodeBlock(const AText: string): string;
var
  OpenPos, ClosePos, SearchFrom, BodyStart: SizeInt;
  LastOpen, LastClose: SizeInt;
begin
  Result := '';
  LastOpen := 0;
  LastClose := 0;
  SearchFrom := 1;

  while SearchFrom <= Length(AText) do
  begin
    OpenPos := Pos('```', AText, SearchFrom);
    if OpenPos <= 0 then
      Break;
    ClosePos := Pos('```', AText, OpenPos + 3);
    if ClosePos <= 0 then
      Break;
    LastOpen := OpenPos;
    LastClose := ClosePos;
    SearchFrom := ClosePos + 3;
  end;

  if (LastOpen <= 0) or (LastClose <= LastOpen + 3) then
    Exit;

  BodyStart := Pos(#10, AText, LastOpen + 3);
  if (BodyStart > 0) and (BodyStart < LastClose) then
    Inc(BodyStart)
  else
    BodyStart := LastOpen + 3;

  Result := Trim(Copy(AText, BodyStart, LastClose - BodyStart));
end;

procedure TFrameAiPanel.StartAiRequest(AActionKind: TAiActionKind;
  const AUserPrompt: string);
var
  Prof: TAiProfile;
  Payload: TAiContextPayload;
  Messages: TAiChatMessageArray;
  HeaderRole, DisplayPrompt: string;
  StepNum: Integer;
begin
  if GetIsBusy then
    Exit;

  if not GetSelectedProfile(Prof) then
  begin
    MessageDlg(
      Tr('ai.no_profile', 'Belum ada profil AI yang tersedia. Silakan konfigurasi di Pengaturan.'),
      mtWarning, [mbOK], 0
    );
    Exit;
  end;

  WaitAndFreeWorker;

  Payload := Default(TAiContextPayload);
  Payload.TraceStepIndex := -1;
  if Assigned(FOnBuildContext) then
    FOnBuildContext(Self, AActionKind, AUserPrompt, FCurrentHintLevel, Payload)
  else
  begin
    Payload.ActionKind := AActionKind;
    Payload.LanguageCode := ConfigMgr.Config.Language;
    Payload.TutorMode := chkTutorMode.Checked;
    Payload.HintLevel := FCurrentHintLevel;
    Payload.UserPrompt := Trim(AUserPrompt);
  end;

  if (AActionKind = aakExplainTraceStep) and (Payload.TraceLineNo <= 0) and
     (Trim(Payload.TraceLocalsSummary) = '') then
  begin
    MessageDlg(
      Tr('ai.no_trace_step',
        'Belum ada langkah eksekusi trace yang aktif. Jalankan Rekam Trace terlebih dahulu.'),
      mtInformation, [mbOK], 0
    );
    Exit;
  end;

  Messages := TAiContextBuilder.BuildConversationMessages(
    Payload, FHistory, DEFAULT_AI_MAX_HISTORY
  );

  DisplayPrompt := Trim(AUserPrompt);
  if DisplayPrompt = '' then
    DisplayPrompt := ActionDisplayTitle(AActionKind);

  if AActionKind = aakHintFailed then
    DisplayPrompt := Format('%s (Level %d/3)', [DisplayPrompt, FCurrentHintLevel])
  else if (AActionKind = aakExplainTraceStep) and (Payload.TraceLineNo > 0) then
  begin
    StepNum := Payload.TraceStepIndex + 1;
    if StepNum < 1 then
      StepNum := 1;
    DisplayPrompt := Format('%s (#%d, Ln %d)', [DisplayPrompt, StepNum, Payload.TraceLineNo]);
  end;
  FActiveUserDisplay := DisplayPrompt;

  if memChat.Text <> '' then
    AppendChatRaw(#10#10);

  AppendChatRaw('[' + Tr('ai.role_user', 'Anda') + '] ' + DisplayPrompt + #10);

  if chkTutorMode.Checked then
    HeaderRole := Tr('ai.role_tutor', 'Tutor AI')
  else
    HeaderRole := Tr('ai.role_assistant', 'Asisten AI');
  AppendChatRaw('[' + HeaderRole + ' - ' + Prof.DisplayName + ']' + #10);

  FLastAssistantReply := '';
  SetBusyState(True);
  SetStatus(Tr('ai.status_thinking', 'Menghubungi AI...'), CLR_ACCENT_BLUE);
  AudioMgr.PlaySfx(sfxClick);

  FWorker := TAiWorkerThread.Create(
    Prof,
    Messages,
    @HandleAiChunk,
    @HandleAiCompleted,
    @HandleAiError,
    DEFAULT_UI_QUEUE_THROTTLE_MS,
    True
  );
end;

procedure TFrameAiPanel.HandleAiChunk(const AChunk: string);
begin
  if AChunk = '' then
    Exit;
  FLastAssistantReply := FLastAssistantReply + AChunk;
  AppendChatRaw(AChunk);
  SetStatus(Tr('ai.status_streaming', 'Menerima jawaban...'), CLR_ACCENT_BLUE);
end;

procedure TFrameAiPanel.HandleAiCompleted(const AFullText: string;
  ACancelled: Boolean);
var
  FinalReply: string;
begin
  FinalReply := AFullText;
  if FinalReply = '' then
    FinalReply := FLastAssistantReply;
  FLastAssistantReply := FinalReply;

  if ACancelled then
  begin
    AppendChatRaw(#10'[' + Tr('ai.cancelled', 'Dihentikan oleh pengguna.') + ']');
    SetStatus(Tr('status.cancelled', 'Dibatalkan'), CLR_TEXT_MUTED);
  end
  else
  begin
    AppendHistoryMessage(acrUser, FActiveUserDisplay);
    if chkTutorMode.Checked then
      AppendHistoryMessage(acrTutor, FinalReply)
    else
      AppendHistoryMessage(acrAssistant, FinalReply);

    SetStatus(Tr('status.ready', 'Siap'), CLR_PASS_BADGE);
    AudioMgr.PlaySfx(sfxNotify);
  end;

  WaitAndFreeWorker;
  SetBusyState(False);
end;

procedure TFrameAiPanel.HandleAiError(AHttpStatus: Integer;
  const AErrorMessage: string);
var
  ErrLine: string;
begin
  if AHttpStatus > 0 then
    ErrLine := Format('[Error HTTP %d] %s', [AHttpStatus, AErrorMessage])
  else
    ErrLine := '[Error] ' + AErrorMessage;

  AppendChatRaw(#10 + ErrLine);
  SetStatus(Tr('status.error', 'Error'), CLR_FAIL_BADGE);
  AudioMgr.PlaySfx(sfxFail);

  WaitAndFreeWorker;
  SetBusyState(False);
end;

procedure TFrameAiPanel.TriggerQuickAction(AActionKind: TAiActionKind;
  const ACustomPrompt: string);
begin
  StartAiRequest(AActionKind, ACustomPrompt);
  if AActionKind = aakHintFailed then
  begin
    Inc(FCurrentHintLevel);
    if FCurrentHintLevel > 3 then
      FCurrentHintLevel := 3;
  end;
end;

procedure TFrameAiPanel.StopActiveRequest;
begin
  if FWorker <> nil then
  begin
    FWorker.RequestCancel;
    SetStatus(Tr('ai.status_stopping', 'Menghentikan...'), CLR_WARN_BADGE);
  end;
end;

procedure TFrameAiPanel.ClearConversation;
begin
  if GetIsBusy then
    StopActiveRequest;
  FHistory := nil;
  FLastAssistantReply := '';
  FCurrentHintLevel := 1;
  memChat.Clear;
  btnCopyLast.Enabled := False;
  SetStatus(Tr('status.ready', 'Siap'), clGrayText);
end;

procedure TFrameAiPanel.ResetLessonHintLevel;
begin
  FCurrentHintLevel := 1;
end;

procedure TFrameAiPanel.cbProfileChange(Sender: TObject);
var
  Idx: Integer;
begin
  if FLoadingUI then
    Exit;
  Idx := cbProfile.ItemIndex;
  if (Idx >= 0) and (Idx <= High(FProfiles)) then
  begin
    ConfigMgr.SetActiveAiProfile(FProfiles[Idx].ProfileId);
    AudioMgr.PlaySfx(sfxClick);
  end;
end;

procedure TFrameAiPanel.btnAiSettingsClick(Sender: TObject);
begin
  AudioMgr.PlaySfx(sfxClick);
  if Assigned(FOnOpenAiSettings) then
    FOnOpenAiSettings(Self);
end;

procedure TFrameAiPanel.btnClearChatClick(Sender: TObject);
begin
  ClearConversation;
  AudioMgr.PlaySfx(sfxClick);
end;

procedure TFrameAiPanel.chkTutorModeChange(Sender: TObject);
var
  Cfg: TAppConfig;
begin
  if FLoadingUI then
    Exit;
  Cfg := ConfigMgr.Config;
  Cfg.AI.TutorMode := chkTutorMode.Checked;
  ConfigMgr.Config := Cfg;
  if Assigned(FOnTutorModeChanged) then
    FOnTutorModeChanged(Self);
end;

procedure TFrameAiPanel.btnActExplainClick(Sender: TObject);
begin
  TriggerQuickAction(aakExplain);
end;

procedure TFrameAiPanel.btnActFixErrorClick(Sender: TObject);
begin
  TriggerQuickAction(aakFixError);
end;

procedure TFrameAiPanel.btnActHintFailedClick(Sender: TObject);
begin
  TriggerQuickAction(aakHintFailed);
end;

procedure TFrameAiPanel.btnActVariationClick(Sender: TObject);
begin
  TriggerQuickAction(aakVariation);
end;

procedure TFrameAiPanel.btnActRefactorClick(Sender: TObject);
begin
  TriggerQuickAction(aakRefactor);
end;

procedure TFrameAiPanel.btnSendAiClick(Sender: TObject);
var
  PromptText: string;
begin
  PromptText := Trim(memPrompt.Text);
  if PromptText = '' then
  begin
    if memPrompt.CanFocus then
      memPrompt.SetFocus;
    Exit;
  end;

  memPrompt.Clear;
  StartAiRequest(aakCustom, PromptText);
end;

procedure TFrameAiPanel.btnStopAiClick(Sender: TObject);
begin
  StopActiveRequest;
end;

procedure TFrameAiPanel.btnCopyLastClick(Sender: TObject);
begin
  if Trim(FLastAssistantReply) <> '' then
  begin
    Clipboard.AsText := FLastAssistantReply;
    AudioMgr.PlaySfx(sfxClick);
  end;
end;

procedure TFrameAiPanel.memPromptKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (ssCtrl in Shift) then
  begin
    Key := 0;
    btnSendAiClick(Sender);
  end
  else if (Key = VK_ESCAPE) and GetIsBusy then
  begin
    Key := 0;
    StopActiveRequest;
  end;
end;

procedure TFrameAiPanel.pmChatPopup(Sender: TObject);
var
  HasLast: Boolean;
begin
  HasLast := Trim(FLastAssistantReply) <> '';
  miChatCopy.Enabled := memChat.SelLength > 0;
  miChatCopyLast.Enabled := HasLast;
  miChatInsertCode.Enabled := Assigned(FOnInsertCode) and HasLast and
    (ExtractLastCodeBlock(FLastAssistantReply) <> '');
  miChatClear.Enabled := memChat.Text <> '';
end;

procedure TFrameAiPanel.miChatCopyClick(Sender: TObject);
begin
  if memChat.SelLength > 0 then
    memChat.CopyToClipboard;
end;

procedure TFrameAiPanel.miChatCopyLastClick(Sender: TObject);
begin
  btnCopyLastClick(Sender);
end;

procedure TFrameAiPanel.miChatInsertCodeClick(Sender: TObject);
var
  CodeSnippet: string;
begin
  if not Assigned(FOnInsertCode) then
    Exit;
  CodeSnippet := ExtractLastCodeBlock(FLastAssistantReply);
  if CodeSnippet <> '' then
  begin
    AudioMgr.PlaySfx(sfxClick);
    FOnInsertCode(Self, CodeSnippet);
  end;
end;

procedure TFrameAiPanel.miChatClearClick(Sender: TObject);
begin
  btnClearChatClick(Sender);
end;

end.
