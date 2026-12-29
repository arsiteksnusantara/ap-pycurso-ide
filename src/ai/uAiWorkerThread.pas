unit uAiWorkerThread;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  Classes,
  SysUtils,
  uAppConsts,
  uAppTypes,
  uWinHttpClient;

type
  { Worker thread non-blocking untuk inferensi AI (streaming SSE/NDJSON maupun non-streaming)
    mendukung Ollama, LM Studio, Google Gemini, dan OpenAI via WinHTTP native Win64.
    Dilengkapi batching chunk throttled agar antrean pesan LCL tetap responsif dan
    pembatalan seketika tanpa menunggu timeout soket. }
  TAiWorkerThread = class(TThread)
  private
    FProfile: TAiProfile;
    FMessages: TAiChatMessageArray;
    FUiThrottleMs: Cardinal;
    FOnChunk: TAiStreamChunkEvent;
    FOnCompleted: TAiCompletedEvent;
    FOnError: TAiErrorEvent;

    FStateLock: TRTLCriticalSection;
    FQueueLock: TRTLCriticalSection;
    FHttp: TWinHttpClient;

    FIsRunning: Boolean;
    FCancelled: Boolean;
    FFullText: string;
    FHttpStatus: Integer;
    FErrorMessage: string;

    FPendingChunk: string;
    FDispatchQueued: Boolean;
    FLastFlushTick: QWord;

    function GetIsRunning: Boolean;
    function ResolveApiKeyPlain: string;
    procedure ApplyAuthHeaders(var AHeaders: TWinHttpHeaderArray; const AApiKey: string);
    function BuildRequestUrl(AUseStream: Boolean): string;
    function BuildRequestBodyJson(AUseStream: Boolean): string;

    function BuildOllamaPayloadJson(AUseStream: Boolean): string;
    function BuildOpenAiPayloadJson(AUseStream: Boolean): string;
    function BuildGeminiPayloadJson: string;

    function ExtractTextFromOllamaJson(ARoot: TObject; out AIsDone: Boolean): string;
    function ExtractTextFromOpenAiJson(ARoot: TObject; AIsStream: Boolean): string;
    function ExtractTextFromGeminiJson(ARoot: TObject): string;
    function ExtractErrorMessage(const AResp: TWinHttpResponse): string;

    procedure AppendStreamText(const ADelta: string);
    procedure ScheduleChunkFlush(AForce: Boolean);
    procedure HandleStreamLine(const ALine: string; var AAbort: Boolean);

    procedure DispatchQueuedChunks;
    procedure DispatchCompleted;
    procedure DispatchError;
  protected
    procedure Execute; override;
  public
    constructor Create(const AProfile: TAiProfile;
      const AMessages: TAiChatMessageArray;
      AOnChunk: TAiStreamChunkEvent;
      AOnCompleted: TAiCompletedEvent;
      AOnError: TAiErrorEvent;
      AUiThrottleMs: Cardinal = DEFAULT_UI_QUEUE_THROTTLE_MS;
      AStartImmediately: Boolean = True);
    destructor Destroy; override;

    { Membatalkan permintaan HTTP aktif seketika secara thread-safe. }
    procedure RequestCancel;

    { Menguji keterjangkauan endpoint profil AI (health_endpoint) beserta kredensialnya. }
    class function TestProfileConnection(const AProfile: TAiProfile;
      out AHttpStatus: Integer; out AMessage: string;
      out ALatencyMs: Int64): Boolean;

    property IsRunning: Boolean read GetIsRunning;
    property Cancelled: Boolean read FCancelled;
    property FullText: string read FFullText;
    property HttpStatus: Integer read FHttpStatus;
    property ErrorMessage: string read FErrorMessage;
  end;

implementation

uses
  fpjson,
  jsonparser,
  uCryptoDPAPI;

function JoinUrl(const ABaseUrl, AEndpoint: string): string;
var
  B, E: string;
begin
  B := Trim(ABaseUrl);
  E := Trim(AEndpoint);
  while (Length(B) > 0) and (B[Length(B)] = '/') do
    Delete(B, Length(B), 1);
  if E = '' then
    Exit(B);
  if E[1] <> '/' then
    E := '/' + E;
  Result := B + E;
end;

function ChatRoleToOpenAiStr(ARole: TAiChatRole): string; inline;
begin
  case ARole of
    acrSystem:    Result := 'system';
    acrUser:      Result := 'user';
    acrAssistant,
    acrTutor:     Result := 'assistant';
  else
    Result := 'user';
  end;
end;

procedure WipePlainString(var AStr: string);
begin
  if Length(AStr) > 0 then
  begin
    UniqueString(AStr);
    SecureWipeMemory(Pointer(AStr), Length(AStr));
    AStr := '';
  end;
end;

function ExtractJsonErrorText(const ABody: string): string;
var
  Parsed: TJSONData;
  RootObj, ErrObj: TJSONObject;
  ErrItem: TJSONData;
begin
  Result := '';
  if Trim(ABody) = '' then
    Exit;

  try
    Parsed := GetJSON(UTF8String(ABody), True);
    if Parsed = nil then
      Exit;
    try
      if Parsed.JSONType = jtObject then
      begin
        RootObj := TJSONObject(Parsed);
        ErrItem := RootObj.Find('error');
        if ErrItem <> nil then
        begin
          if ErrItem.JSONType = jtObject then
          begin
            ErrObj := TJSONObject(ErrItem);
            Result := Trim(ErrObj.Get('message', ''));
            if Result = '' then
              Result := Trim(ErrObj.Get('status', ''));
          end
          else if ErrItem.JSONType = jtString then
            Result := Trim(ErrItem.AsString);
        end;
        if Result = '' then
          Result := Trim(RootObj.Get('message', ''));
      end;
    finally
      Parsed.Free;
    end;
  except
    Result := '';
  end;
end;

{ TAiWorkerThread }

constructor TAiWorkerThread.Create(const AProfile: TAiProfile;
  const AMessages: TAiChatMessageArray;
  AOnChunk: TAiStreamChunkEvent;
  AOnCompleted: TAiCompletedEvent;
  AOnError: TAiErrorEvent;
  AUiThrottleMs: Cardinal;
  AStartImmediately: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate := False;

  InitializeCriticalSection(FStateLock);
  InitializeCriticalSection(FQueueLock);

  FProfile := AProfile;
  if Length(AMessages) > 0 then
    FMessages := Copy(AMessages, 0, Length(AMessages))
  else
    FMessages := nil;

  if AUiThrottleMs < 16 then
    FUiThrottleMs := DEFAULT_UI_QUEUE_THROTTLE_MS
  else
    FUiThrottleMs := AUiThrottleMs;

  FOnChunk := AOnChunk;
  FOnCompleted := AOnCompleted;
  FOnError := AOnError;

  FHttp := TWinHttpClient.Create(USER_AGENT_HTTP);
  FIsRunning := False;
  FCancelled := False;
  FFullText := '';
  FHttpStatus := 0;
  FErrorMessage := '';

  FPendingChunk := '';
  FDispatchQueued := False;
  FLastFlushTick := 0;

  if AStartImmediately then
    Start;
end;

destructor TAiWorkerThread.Destroy;
begin
  if not Finished then
  begin
    RequestCancel;
    Terminate;
  end;
  inherited Destroy;

  TThread.RemoveQueuedEvents(Self);
  WipePlainString(FProfile.ApiKeyPlain);

  EnterCriticalSection(FStateLock);
  try
    FreeAndNil(FHttp);
  finally
    LeaveCriticalSection(FStateLock);
  end;

  FMessages := nil;
  DeleteCriticalSection(FQueueLock);
  DeleteCriticalSection(FStateLock);
end;

function TAiWorkerThread.GetIsRunning: Boolean;
begin
  EnterCriticalSection(FStateLock);
  try
    Result := FIsRunning;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

function TAiWorkerThread.ResolveApiKeyPlain: string;
begin
  Result := Trim(FProfile.ApiKeyPlain);
  if (Result = '') and (Trim(FProfile.ApiKeyDpapi) <> '') then
    TryDecryptStringDPAPI(FProfile.ApiKeyDpapi, Result);
end;

procedure TAiWorkerThread.ApplyAuthHeaders(var AHeaders: TWinHttpHeaderArray;
  const AApiKey: string);
var
  HeaderName: string;
begin
  if AApiKey = '' then
    Exit;

  case FProfile.AuthType of
    aatBearer:
      begin
        HeaderName := Trim(FProfile.AuthHeader);
        if HeaderName = '' then
          HeaderName := 'Authorization';
        AddWinHttpHeader(AHeaders, HeaderName, 'Bearer ' + AApiKey);
      end;
    aatHeaderKey:
      begin
        HeaderName := Trim(FProfile.AuthHeader);
        if HeaderName = '' then
          HeaderName := 'x-goog-api-key';
        AddWinHttpHeader(AHeaders, HeaderName, AApiKey);
      end;
  end;
end;

function TAiWorkerThread.BuildRequestUrl(AUseStream: Boolean): string;
var
  Endpoint: string;
begin
  if AUseStream and (Trim(FProfile.StreamEndpoint) <> '') then
    Endpoint := FProfile.StreamEndpoint
  else
    Endpoint := FProfile.ChatEndpoint;

  if FProfile.ProviderType = aptGemini then
    Endpoint := StringReplace(Endpoint, '{model}', Trim(FProfile.Model), [rfReplaceAll]);

  Result := JoinUrl(FProfile.BaseUrl, Endpoint);
end;

function TAiWorkerThread.BuildOllamaPayloadJson(AUseStream: Boolean): string;
var
  RootObj, OptObj, MsgObj: TJSONObject;
  MsgArr: TJSONArray;
  I: Integer;
begin
  RootObj := TJSONObject.Create;
  try
    RootObj.Add('model', Trim(FProfile.Model));
    RootObj.Add('stream', AUseStream);

    MsgArr := TJSONArray.Create;
    for I := 0 to High(FMessages) do
    begin
      if Trim(FMessages[I].Content) = '' then
        Continue;
      MsgObj := TJSONObject.Create;
      MsgObj.Add('role', ChatRoleToOpenAiStr(FMessages[I].Role));
      MsgObj.Add('content', FMessages[I].Content);
      MsgArr.Add(MsgObj);
    end;
    RootObj.Add('messages', MsgArr);

    OptObj := TJSONObject.Create;
    OptObj.Add('temperature', FProfile.Temperature);
    if FProfile.MaxTokens > 0 then
      OptObj.Add('num_predict', FProfile.MaxTokens);
    RootObj.Add('options', OptObj);

    Result := RootObj.AsJSON;
  finally
    RootObj.Free;
  end;
end;

function TAiWorkerThread.BuildOpenAiPayloadJson(AUseStream: Boolean): string;
var
  RootObj, MsgObj: TJSONObject;
  MsgArr: TJSONArray;
  I: Integer;
begin
  RootObj := TJSONObject.Create;
  try
    RootObj.Add('model', Trim(FProfile.Model));
    RootObj.Add('stream', AUseStream);
    RootObj.Add('temperature', FProfile.Temperature);
    if FProfile.MaxTokens > 0 then
      RootObj.Add('max_tokens', FProfile.MaxTokens);

    MsgArr := TJSONArray.Create;
    for I := 0 to High(FMessages) do
    begin
      if Trim(FMessages[I].Content) = '' then
        Continue;
      MsgObj := TJSONObject.Create;
      MsgObj.Add('role', ChatRoleToOpenAiStr(FMessages[I].Role));
      MsgObj.Add('content', FMessages[I].Content);
      MsgArr.Add(MsgObj);
    end;
    RootObj.Add('messages', MsgArr);

    Result := RootObj.AsJSON;
  finally
    RootObj.Free;
  end;
end;

function TAiWorkerThread.BuildGeminiPayloadJson: string;
var
  RootObj, SysObj, ContentObj, PartObj, GenCfgObj: TJSONObject;
  SysParts, ContentsArr, PartsArr: TJSONArray;
  SysText, RoleStr: string;
  I: Integer;
begin
  RootObj := TJSONObject.Create;
  try
    SysText := '';
    ContentsArr := TJSONArray.Create;

    for I := 0 to High(FMessages) do
    begin
      if Trim(FMessages[I].Content) = '' then
        Continue;

      if FMessages[I].Role = acrSystem then
      begin
        if SysText <> '' then
          SysText := SysText + #10#10;
        SysText := SysText + FMessages[I].Content;
      end
      else
      begin
        if FMessages[I].Role in [acrAssistant, acrTutor] then
          RoleStr := 'model'
        else
          RoleStr := 'user';

        PartObj := TJSONObject.Create;
        PartObj.Add('text', FMessages[I].Content);

        PartsArr := TJSONArray.Create;
        PartsArr.Add(PartObj);

        ContentObj := TJSONObject.Create;
        ContentObj.Add('role', RoleStr);
        ContentObj.Add('parts', PartsArr);
        ContentsArr.Add(ContentObj);
      end;
    end;

    if SysText <> '' then
    begin
      PartObj := TJSONObject.Create;
      PartObj.Add('text', SysText);
      SysParts := TJSONArray.Create;
      SysParts.Add(PartObj);
      SysObj := TJSONObject.Create;
      SysObj.Add('parts', SysParts);
      RootObj.Add('systemInstruction', SysObj);
    end;

    RootObj.Add('contents', ContentsArr);

    GenCfgObj := TJSONObject.Create;
    GenCfgObj.Add('temperature', FProfile.Temperature);
    if FProfile.MaxTokens > 0 then
      GenCfgObj.Add('maxOutputTokens', FProfile.MaxTokens);
    RootObj.Add('generationConfig', GenCfgObj);

    Result := RootObj.AsJSON;
  finally
    RootObj.Free;
  end;
end;

function TAiWorkerThread.BuildRequestBodyJson(AUseStream: Boolean): string;
begin
  case FProfile.ProviderType of
    aptOllama:
      Result := BuildOllamaPayloadJson(AUseStream);
    aptGemini:
      Result := BuildGeminiPayloadJson;
  else
    Result := BuildOpenAiPayloadJson(AUseStream);
  end;
end;

function TAiWorkerThread.ExtractTextFromOllamaJson(ARoot: TObject;
  out AIsDone: Boolean): string;
var
  RootObj, MsgObj: TJSONObject;
begin
  Result := '';
  AIsDone := False;
  if not (ARoot is TJSONObject) then
    Exit;

  RootObj := TJSONObject(ARoot);
  AIsDone := RootObj.Get('done', False);
  MsgObj := RootObj.Find('message', jtObject) as TJSONObject;
  if MsgObj <> nil then
    Result := MsgObj.Get('content', '')
  else
    Result := RootObj.Get('response', '');
end;

function TAiWorkerThread.ExtractTextFromOpenAiJson(ARoot: TObject;
  AIsStream: Boolean): string;
var
  RootObj, ChoiceObj, SubObj: TJSONObject;
  ChoicesArr: TJSONArray;
  ContentData: TJSONData;
begin
  Result := '';
  if not (ARoot is TJSONObject) then
    Exit;

  RootObj := TJSONObject(ARoot);
  ChoicesArr := RootObj.Find('choices', jtArray) as TJSONArray;
  if (ChoicesArr = nil) or (ChoicesArr.Count = 0) or
     (ChoicesArr.Items[0].JSONType <> jtObject) then
    Exit;

  ChoiceObj := TJSONObject(ChoicesArr.Items[0]);
  if AIsStream then
    SubObj := ChoiceObj.Find('delta', jtObject) as TJSONObject
  else
    SubObj := ChoiceObj.Find('message', jtObject) as TJSONObject;

  if SubObj <> nil then
  begin
    ContentData := SubObj.Find('content');
    if (ContentData <> nil) and (ContentData.JSONType = jtString) then
      Result := ContentData.AsString;
  end;
end;

function TAiWorkerThread.ExtractTextFromGeminiJson(ARoot: TObject): string;
var
  RootObj, CandObj, ContentObj, PartObj: TJSONObject;
  CandArr, PartsArr: TJSONArray;
  I: Integer;
  Txt: string;
begin
  Result := '';
  if not (ARoot is TJSONObject) then
    Exit;

  RootObj := TJSONObject(ARoot);
  CandArr := RootObj.Find('candidates', jtArray) as TJSONArray;
  if (CandArr = nil) or (CandArr.Count = 0) or
     (CandArr.Items[0].JSONType <> jtObject) then
    Exit;

  CandObj := TJSONObject(CandArr.Items[0]);
  ContentObj := CandObj.Find('content', jtObject) as TJSONObject;
  if ContentObj = nil then
    Exit;

  PartsArr := ContentObj.Find('parts', jtArray) as TJSONArray;
  if PartsArr = nil then
    Exit;

  for I := 0 to PartsArr.Count - 1 do
  begin
    if PartsArr.Items[I].JSONType <> jtObject then
      Continue;
    PartObj := TJSONObject(PartsArr.Items[I]);
    Txt := PartObj.Get('text', '');
    if Txt <> '' then
      Result := Result + Txt;
  end;
end;

function TAiWorkerThread.ExtractErrorMessage(
  const AResp: TWinHttpResponse): string;
var
  ParsedMsg: string;
begin
  if AResp.ErrorMessage <> '' then
    Exit(AResp.ErrorMessage);

  ParsedMsg := ExtractJsonErrorText(AResp.Body);
  if ParsedMsg <> '' then
    Result := Format('HTTP %d: %s', [AResp.StatusCode, ParsedMsg])
  else if Trim(AResp.Body) <> '' then
    Result := Format('HTTP %d: %s', [AResp.StatusCode, Copy(Trim(AResp.Body), 1, 512)])
  else
    Result := Format('HTTP %d: Request failed.', [AResp.StatusCode]);
end;

procedure TAiWorkerThread.AppendStreamText(const ADelta: string);
begin
  if ADelta = '' then
    Exit;

  FFullText := FFullText + ADelta;

  if not Assigned(FOnChunk) then
    Exit;

  EnterCriticalSection(FQueueLock);
  try
    FPendingChunk := FPendingChunk + ADelta;
  finally
    LeaveCriticalSection(FQueueLock);
  end;

  ScheduleChunkFlush(False);
end;

procedure TAiWorkerThread.ScheduleChunkFlush(AForce: Boolean);
var
  NeedQueue: Boolean;
  NowTick: QWord;
begin
  if not Assigned(FOnChunk) then
    Exit;

  NeedQueue := False;
  NowTick := GetTickCount64;

  EnterCriticalSection(FQueueLock);
  try
    if (FPendingChunk <> '') and (not FDispatchQueued) then
    begin
      if AForce or (FLastFlushTick = 0) or
         (NowTick - FLastFlushTick >= QWord(FUiThrottleMs)) then
      begin
        FDispatchQueued := True;
        FLastFlushTick := NowTick;
        NeedQueue := True;
      end;
    end;
  finally
    LeaveCriticalSection(FQueueLock);
  end;

  if NeedQueue then
    TThread.Queue(Self, @DispatchQueuedChunks);
end;

procedure TAiWorkerThread.HandleStreamLine(const ALine: string;
  var AAbort: Boolean);
var
  Trimmed, JsonLine, Delta: string;
  Parsed: TJSONData;
  IsDone: Boolean;
begin
  if Terminated or FCancelled then
  begin
    AAbort := True;
    Exit;
  end;

  Trimmed := Trim(ALine);
  if Trimmed = '' then
    Exit;

  if FProfile.ProviderType = aptOllama then
  begin
    { Ollama menggunakan aliran NDJSON satu objek per baris }
    JsonLine := Trimmed;
  end
  else
  begin
    { OpenAI, LM Studio, dan Gemini menggunakan Server-Sent Events (data: ...) }
    if Pos('data:', Trimmed) = 1 then
      JsonLine := Trim(Copy(Trimmed, 6, Length(Trimmed) - 5))
    else if (Trimmed[1] = '{') then
      JsonLine := Trimmed
    else
      Exit;

    if SameText(JsonLine, '[DONE]') then
      Exit;
  end;

  if (JsonLine = '') or (JsonLine[1] <> '{') then
    Exit;

  try
    Parsed := GetJSON(UTF8String(JsonLine), True);
    if Parsed = nil then
      Exit;
    try
      case FProfile.ProviderType of
        aptOllama:
          begin
            Delta := ExtractTextFromOllamaJson(Parsed, IsDone);
            if Delta <> '' then
              AppendStreamText(Delta);
          end;
        aptGemini:
          begin
            Delta := ExtractTextFromGeminiJson(Parsed);
            if Delta <> '' then
              AppendStreamText(Delta);
          end;
      else
        begin
          Delta := ExtractTextFromOpenAiJson(Parsed, True);
          if Delta <> '' then
            AppendStreamText(Delta);
        end;
      end;
    finally
      Parsed.Free;
    end;
  except
    { Abaikan baris SSE/NDJSON parsial yang tidak valid agar stream tetap berlanjut }
  end;
end;

procedure TAiWorkerThread.DispatchQueuedChunks;
var
  ChunkToSend: string;
begin
  ChunkToSend := '';
  EnterCriticalSection(FQueueLock);
  try
    if FPendingChunk <> '' then
    begin
      ChunkToSend := FPendingChunk;
      FPendingChunk := '';
    end;
    FDispatchQueued := False;
  finally
    LeaveCriticalSection(FQueueLock);
  end;

  if (ChunkToSend <> '') and Assigned(FOnChunk) then
    FOnChunk(ChunkToSend);
end;

procedure TAiWorkerThread.DispatchCompleted;
begin
  DispatchQueuedChunks;
  if Assigned(FOnCompleted) then
    FOnCompleted(FFullText, FCancelled);
end;

procedure TAiWorkerThread.DispatchError;
begin
  DispatchQueuedChunks;
  if Assigned(FOnError) then
    FOnError(FHttpStatus, FErrorMessage);
end;

procedure TAiWorkerThread.Execute;
var
  ApiKey: string;
  Req: TWinHttpRequest;
  Resp: TWinHttpResponse;
  UseStream, SuccessFlow, IsDone: Boolean;
  Parsed: TJSONData;
  Extracted: string;
begin
  EnterCriticalSection(FStateLock);
  try
    FIsRunning := True;
    FCancelled := False;
    FFullText := '';
    FHttpStatus := 0;
    FErrorMessage := '';
  finally
    LeaveCriticalSection(FStateLock);
  end;

  SuccessFlow := False;
  ApiKey := '';
  try
    if Trim(FProfile.BaseUrl) = '' then
    begin
      FErrorMessage := 'AI profile Base URL is empty.';
      Exit;
    end;

    if Trim(FProfile.Model) = '' then
    begin
      FErrorMessage := 'AI profile model name is empty.';
      Exit;
    end;

    ApiKey := ResolveApiKeyPlain;
    if FProfile.RequiresApiKey and (ApiKey = '') then
    begin
      FHttpStatus := 401;
      FErrorMessage := 'API key is required for profile: ' + FProfile.DisplayName;
      Exit;
    end;

    UseStream := FProfile.Stream and Assigned(FOnChunk);

    InitWinHttpRequest(Req);
    Req.Method := 'POST';
    Req.Url := BuildRequestUrl(UseStream);
    Req.ContentType := 'application/json; charset=utf-8';
    Req.BodyUtf8 := UTF8String(BuildRequestBodyJson(UseStream));

    if FProfile.ConnectTimeoutMs > 0 then
      Req.ConnectTimeoutMs := FProfile.ConnectTimeoutMs
    else
      Req.ConnectTimeoutMs := DEFAULT_AI_CONNECT_MS;

    if FProfile.ReceiveTimeoutMs > 0 then
      Req.ReceiveTimeoutMs := FProfile.ReceiveTimeoutMs
    else
      Req.ReceiveTimeoutMs := DEFAULT_AI_RECEIVE_MS;

    if UseStream and (FProfile.ProviderType <> aptOllama) then
      AddWinHttpHeader(Req.Headers, 'Accept', 'text/event-stream')
    else
      AddWinHttpHeader(Req.Headers, 'Accept', 'application/json');

    ApplyAuthHeaders(Req.Headers, ApiKey);

    if UseStream then
      Resp := FHttp.ExecuteStreamLines(Req, @HandleStreamLine)
    else
      Resp := FHttp.Execute(Req);

    FHttpStatus := Resp.StatusCode;

    if Resp.Cancelled or Terminated or FCancelled then
    begin
      FCancelled := True;
      SuccessFlow := True;
      Exit;
    end;

    if not Resp.Success then
    begin
      FErrorMessage := ExtractErrorMessage(Resp);
      Exit;
    end;

    if (Resp.StatusCode < 200) or (Resp.StatusCode >= 300) then
    begin
      FErrorMessage := ExtractErrorMessage(Resp);
      Exit;
    end;

    { Jika non-streaming, ekstrak seluruh isi teks dari respons JSON }
    if not UseStream then
    begin
      try
        Parsed := GetJSON(UTF8String(Resp.Body), True);
        if Parsed = nil then
        begin
          FErrorMessage := 'Empty JSON response from AI provider.';
          Exit;
        end;
        try
          case FProfile.ProviderType of
            aptOllama: Extracted := ExtractTextFromOllamaJson(Parsed, IsDone);
            aptGemini: Extracted := ExtractTextFromGeminiJson(Parsed);
          else
            Extracted := ExtractTextFromOpenAiJson(Parsed, False);
          end;
          AppendStreamText(Extracted);
        finally
          Parsed.Free;
        end;
      except
        on E: Exception do
        begin
          FErrorMessage := 'Failed to parse AI JSON response: ' + E.Message;
          Exit;
        end;
      end;
    end;

    SuccessFlow := True;
  finally
    WipePlainString(ApiKey);

    EnterCriticalSection(FStateLock);
    try
      FIsRunning := False;
    finally
      LeaveCriticalSection(FStateLock);
    end;

    ScheduleChunkFlush(True);
    if SuccessFlow then
      TThread.Queue(Self, @DispatchCompleted)
    else
      TThread.Queue(Self, @DispatchError);
  end;
end;

procedure TAiWorkerThread.RequestCancel;
begin
  EnterCriticalSection(FStateLock);
  try
    FCancelled := True;
    if FHttp <> nil then
      FHttp.Cancel;
  finally
    LeaveCriticalSection(FStateLock);
  end;
end;

class function TAiWorkerThread.TestProfileConnection(
  const AProfile: TAiProfile; out AHttpStatus: Integer;
  out AMessage: string; out ALatencyMs: Int64): Boolean;
var
  Client: TWinHttpClient;
  Headers: TWinHttpHeaderArray;
  Resp: TWinHttpResponse;
  Url, Endpoint, ApiKey, HeaderName, ErrDetail: string;
  ConnectMs, ReceiveMs: Integer;
begin
  Result := False;
  AHttpStatus := 0;
  AMessage := '';
  ALatencyMs := 0;

  if Trim(AProfile.BaseUrl) = '' then
  begin
    AMessage := 'Base URL is empty.';
    Exit;
  end;

  ApiKey := Trim(AProfile.ApiKeyPlain);
  if (ApiKey = '') and (Trim(AProfile.ApiKeyDpapi) <> '') then
    TryDecryptStringDPAPI(AProfile.ApiKeyDpapi, ApiKey);

  try
    if AProfile.RequiresApiKey and (ApiKey = '') then
    begin
      AHttpStatus := 401;
      AMessage := 'API key is required.';
      Exit;
    end;

    Endpoint := Trim(AProfile.HealthEndpoint);
    if Endpoint = '' then
    begin
      case AProfile.ProviderType of
        aptOllama: Endpoint := '/api/version';
      else
        Endpoint := '/models';
      end;
    end;
    Url := JoinUrl(AProfile.BaseUrl, Endpoint);

    Headers := nil;
    AddWinHttpHeader(Headers, 'Accept', 'application/json');
    if ApiKey <> '' then
    begin
      case AProfile.AuthType of
        aatBearer:
          begin
            HeaderName := Trim(AProfile.AuthHeader);
            if HeaderName = '' then HeaderName := 'Authorization';
            AddWinHttpHeader(Headers, HeaderName, 'Bearer ' + ApiKey);
          end;
        aatHeaderKey:
          begin
            HeaderName := Trim(AProfile.AuthHeader);
            if HeaderName = '' then HeaderName := 'x-goog-api-key';
            AddWinHttpHeader(Headers, HeaderName, ApiKey);
          end;
      end;
    end;

    ConnectMs := AProfile.ConnectTimeoutMs;
    if (ConnectMs <= 0) or (ConnectMs > 8000) then
      ConnectMs := 5000;
    ReceiveMs := 10000;

    Client := TWinHttpClient.Create(USER_AGENT_HTTP);
    try
      Resp := Client.Get(Url, Headers, ConnectMs, ReceiveMs);
      AHttpStatus := Resp.StatusCode;
      ALatencyMs := Resp.DurationMs;

      if not Resp.Success then
      begin
        AMessage := Resp.ErrorMessage;
        Exit(False);
      end;

      if (Resp.StatusCode >= 200) and (Resp.StatusCode < 300) then
      begin
        AMessage := Format('OK (HTTP %d, %d ms)', [Resp.StatusCode, Resp.DurationMs]);
        Exit(True);
      end;

      ErrDetail := ExtractJsonErrorText(Resp.Body);
      if ErrDetail <> '' then
        AMessage := Format('HTTP %d: %s', [Resp.StatusCode, ErrDetail])
      else
        AMessage := Format('HTTP %d: Connection rejected.', [Resp.StatusCode]);
      Result := False;
    finally
      Client.Free;
    end;
  finally
    WipePlainString(ApiKey);
  end;
end;

end.

