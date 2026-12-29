unit uWinHttpClient;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  SysUtils,
  uAppConsts;

type
  TWinHttpHeader = record
    Name: string;
    Value: string;
  end;
  TWinHttpHeaderArray = array of TWinHttpHeader;

  TWinHttpStreamChunkEvent = procedure(const AChunk: RawByteString;
    var AAbort: Boolean) of object;
  TWinHttpStreamLineEvent = procedure(const ALine: string;
    var AAbort: Boolean) of object;

  TWinHttpRequest = record
    Method: string;
    Url: string;
    Headers: TWinHttpHeaderArray;
    BodyUtf8: UTF8String;
    ContentType: string;
    ConnectTimeoutMs: Integer;
    ReceiveTimeoutMs: Integer;
    MaxResponseBytes: SizeInt;
  end;

  TWinHttpResponse = record
    Success: Boolean;
    StatusCode: Integer;
    ContentType: string;
    Body: string;
    Cancelled: Boolean;
    LastWinError: DWORD;
    ErrorMessage: string;
    DurationMs: Int64;
  end;

  { Klien HTTP/HTTPS native Windows berbasis winhttp.dll (Win64) tanpa dependensi OpenSSL.
    Mendukung TLS 1.2/1.3 sistem, proksi Windows otomatis, streaming SSE/NDJSON,
    serta pembatalan lintas-thread seketika. }
  TWinHttpClient = class
  private
    FLock: TRTLCriticalSection;
    FUserAgent: string;
    FCancelled: Boolean;
    FActiveSession: Pointer;
    FActiveConnect: Pointer;
    FActiveRequest: Pointer;

    function IsCancelled: Boolean; inline;
    procedure CloseHandlesLocked;
    function ExecuteInternal(const AReq: TWinHttpRequest;
      AOnChunk: TWinHttpStreamChunkEvent;
      AOnLine: TWinHttpStreamLineEvent): TWinHttpResponse;
  public
    constructor Create(const AUserAgent: string = USER_AGENT_HTTP);
    destructor Destroy; override;

    function Execute(const AReq: TWinHttpRequest): TWinHttpResponse;
    function ExecuteStreamRaw(const AReq: TWinHttpRequest;
      AOnChunk: TWinHttpStreamChunkEvent): TWinHttpResponse;
    function ExecuteStreamLines(const AReq: TWinHttpRequest;
      AOnLine: TWinHttpStreamLineEvent): TWinHttpResponse;

    function Get(const AUrl: string;
      const AHeaders: TWinHttpHeaderArray = nil;
      AConnectTimeoutMs: Integer = DEFAULT_AI_CONNECT_MS;
      AReceiveTimeoutMs: Integer = DEFAULT_AI_RECEIVE_MS): TWinHttpResponse;

    function PostJson(const AUrl, AJsonBody: string;
      const AHeaders: TWinHttpHeaderArray = nil;
      AConnectTimeoutMs: Integer = DEFAULT_AI_CONNECT_MS;
      AReceiveTimeoutMs: Integer = DEFAULT_AI_RECEIVE_MS): TWinHttpResponse;

    { Membatalkan permintaan yang sedang berjalan secara thread-safe. }
    procedure Cancel;
    procedure ResetCancel;

    property UserAgent: string read FUserAgent write FUserAgent;
    property Cancelled: Boolean read IsCancelled;
  end;

procedure InitWinHttpRequest(out AReq: TWinHttpRequest);
procedure AddWinHttpHeader(var AHeaders: TWinHttpHeaderArray;
  const AName, AValue: string);
function FormatWinHttpError(AWinErr: DWORD): string;

implementation

const
  WINHTTP_DLL = 'winhttp.dll';

  WINHTTP_ACCESS_TYPE_DEFAULT_PROXY   = 0;
  WINHTTP_ACCESS_TYPE_NO_PROXY        = 1;
  WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY = 4;

  WINHTTP_FLAG_SECURE                 = $00800000;

  WINHTTP_ADDREQ_FLAG_ADD             = $20000000;
  WINHTTP_ADDREQ_FLAG_REPLACE         = $80000000;

  WINHTTP_QUERY_CONTENT_TYPE          = 1;
  WINHTTP_QUERY_STATUS_CODE           = 19;
  WINHTTP_QUERY_FLAG_NUMBER           = $20000000;

  INTERNET_SCHEME_HTTP                = 1;
  INTERNET_SCHEME_HTTPS               = 2;

  ERROR_WINHTTP_TIMEOUT               = 12002;
  ERROR_WINHTTP_NAME_NOT_RESOLVED     = 12007;
  ERROR_WINHTTP_OPERATION_CANCELLED   = 12017;
  ERROR_WINHTTP_CANNOT_CONNECT        = 12029;
  ERROR_WINHTTP_CONNECTION_ERROR      = 12030;
  ERROR_WINHTTP_SECURE_FAILURE        = 12175;

  DEFAULT_MAX_RESPONSE_BYTES          = 4 * 1024 * 1024; { 4 MB }
  HTTP_READ_BUFFER_SIZE               = 8192;

type
  HINTERNET = Pointer;
  INTERNET_PORT = Word;

{$PUSH}
{$PACKRECORDS C}
  TWinHttpUrlComponentsW = record
    dwStructSize: DWORD;
    lpszScheme: PWideChar;
    dwSchemeLength: DWORD;
    nScheme: LongInt;
    lpszHostName: PWideChar;
    dwHostNameLength: DWORD;
    nPort: INTERNET_PORT;
    lpszUserName: PWideChar;
    dwUserNameLength: DWORD;
    lpszPassword: PWideChar;
    dwPasswordLength: DWORD;
    lpszUrlPath: PWideChar;
    dwUrlPathLength: DWORD;
    lpszExtraInfo: PWideChar;
    dwExtraInfoLength: DWORD;
  end;
  PWinHttpUrlComponentsW = ^TWinHttpUrlComponentsW;
{$POP}

function WinHttpOpen(pszAgentW: PWideChar; dwAccessType: DWORD;
  pszProxyW, pszProxyBypassW: PWideChar; dwFlags: DWORD): HINTERNET; stdcall;
  external WINHTTP_DLL name 'WinHttpOpen';

function WinHttpConnect(hSession: HINTERNET; pswzServerName: PWideChar;
  nServerPort: INTERNET_PORT; dwReserved: DWORD): HINTERNET; stdcall;
  external WINHTTP_DLL name 'WinHttpConnect';

function WinHttpOpenRequest(hConnect: HINTERNET; pwszVerb, pwszObjectName,
  pwszVersion, pwszReferrer: PWideChar; ppwszAcceptTypes: PPWideChar;
  dwFlags: DWORD): HINTERNET; stdcall;
  external WINHTTP_DLL name 'WinHttpOpenRequest';

function WinHttpAddRequestHeaders(hRequest: HINTERNET; lpszHeaders: PWideChar;
  dwHeadersLength, dwModifiers: DWORD): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpAddRequestHeaders';

function WinHttpSetTimeouts(hInternet: HINTERNET; nResolveTimeout,
  nConnectTimeout, nSendTimeout, nReceiveTimeout: LongInt): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpSetTimeouts';

function WinHttpSendRequest(hRequest: HINTERNET; lpszHeaders: PWideChar;
  dwHeadersLength: DWORD; lpOptional: Pointer;
  dwOptionalLength, dwTotalLength: DWORD; dwContext: PtrUInt): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpSendRequest';

function WinHttpReceiveResponse(hRequest: HINTERNET;
  lpReserved: Pointer): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpReceiveResponse';

function WinHttpQueryHeaders(hRequest: HINTERNET; dwInfoLevel: DWORD;
  pwszName: PWideChar; lpBuffer: Pointer; var lpdwBufferLength: DWORD;
  lpdwIndex: PDWORD): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpQueryHeaders';

function WinHttpReadData(hRequest: HINTERNET; lpBuffer: Pointer;
  dwNumberOfBytesToRead: DWORD; out lpdwNumberOfBytesRead: DWORD): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpReadData';

function WinHttpCloseHandle(hInternet: HINTERNET): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpCloseHandle';

function WinHttpCrackUrl(pwszUrl: PWideChar; dwUrlLength, dwFlags: DWORD;
  lpUrlComponents: PWinHttpUrlComponentsW): BOOL; stdcall;
  external WINHTTP_DLL name 'WinHttpCrackUrl';

function BytesToUtf8String(AData: PByte; ALen: SizeInt): string;
var
  Raw: RawByteString;
begin
  Result := '';
  if (AData = nil) or (ALen <= 0) then
    Exit;
  SetLength(Raw, ALen);
  Move(AData^, Raw[1], ALen);
  SetCodePage(Raw, CP_UTF8, False);
  Result := string(Raw);
end;

function HasHeaderName(const AHeaders: TWinHttpHeaderArray;
  const AName: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(AHeaders) do
    if SameText(Trim(AHeaders[I].Name), AName) then
      Exit(True);
  Result := False;
end;

procedure InitWinHttpRequest(out AReq: TWinHttpRequest);
begin
  AReq := Default(TWinHttpRequest);
  AReq.Method := 'GET';
  AReq.ContentType := 'application/json; charset=utf-8';
  AReq.ConnectTimeoutMs := DEFAULT_AI_CONNECT_MS;
  AReq.ReceiveTimeoutMs := DEFAULT_AI_RECEIVE_MS;
  AReq.MaxResponseBytes := DEFAULT_MAX_RESPONSE_BYTES;
end;

procedure AddWinHttpHeader(var AHeaders: TWinHttpHeaderArray;
  const AName, AValue: string);
var
  Len: Integer;
begin
  if Trim(AName) = '' then
    Exit;
  Len := Length(AHeaders);
  SetLength(AHeaders, Len + 1);
  AHeaders[Len].Name := Trim(AName);
  AHeaders[Len].Value := Trim(AValue);
end;

function FormatWinHttpError(AWinErr: DWORD): string;
begin
  case AWinErr of
    ERROR_WINHTTP_TIMEOUT:
      Result := 'HTTP request timed out (12002).';
    ERROR_WINHTTP_NAME_NOT_RESOLVED:
      Result := 'Server hostname could not be resolved (12007).';
    ERROR_WINHTTP_OPERATION_CANCELLED:
      Result := 'HTTP operation was cancelled (12017).';
    ERROR_WINHTTP_CANNOT_CONNECT:
      Result := 'Unable to connect to the server (12029).';
    ERROR_WINHTTP_CONNECTION_ERROR:
      Result := 'Connection to server was reset or interrupted (12030).';
    ERROR_WINHTTP_SECURE_FAILURE:
      Result := 'TLS/SSL certificate or handshake error (12175).';
  else
    Result := Format('WinHTTP error %d: %s', [AWinErr, SysErrorMessage(AWinErr)]);
  end;
end;

{ TWinHttpClient }

constructor TWinHttpClient.Create(const AUserAgent: string);
begin
  inherited Create;
  InitializeCriticalSection(FLock);
  if Trim(AUserAgent) <> '' then
    FUserAgent := AUserAgent
  else
    FUserAgent := USER_AGENT_HTTP;
  FCancelled := False;
  FActiveSession := nil;
  FActiveConnect := nil;
  FActiveRequest := nil;
end;

destructor TWinHttpClient.Destroy;
begin
  Cancel;
  EnterCriticalSection(FLock);
  try
    CloseHandlesLocked;
  finally
    LeaveCriticalSection(FLock);
  end;
  DeleteCriticalSection(FLock);
  inherited Destroy;
end;

function TWinHttpClient.IsCancelled: Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FCancelled;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TWinHttpClient.CloseHandlesLocked;
begin
  if FActiveRequest <> nil then
  begin
    WinHttpCloseHandle(FActiveRequest);
    FActiveRequest := nil;
  end;
  if FActiveConnect <> nil then
  begin
    WinHttpCloseHandle(FActiveConnect);
    FActiveConnect := nil;
  end;
  if FActiveSession <> nil then
  begin
    WinHttpCloseHandle(FActiveSession);
    FActiveSession := nil;
  end;
end;

procedure TWinHttpClient.Cancel;
begin
  EnterCriticalSection(FLock);
  try
    FCancelled := True;
    { Tutup handle request aktif agar panggilan WinHTTP sinkron segera terbangun }
    if FActiveRequest <> nil then
    begin
      WinHttpCloseHandle(FActiveRequest);
      FActiveRequest := nil;
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TWinHttpClient.ResetCancel;
begin
  EnterCriticalSection(FLock);
  try
    FCancelled := False;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TWinHttpClient.ExecuteInternal(const AReq: TWinHttpRequest;
  AOnChunk: TWinHttpStreamChunkEvent;
  AOnLine: TWinHttpStreamLineEvent): TWinHttpResponse;
var
  StartTick: QWord;
  UrlW, AgentW, HostW, PathW, VerbW, HeaderLineW: UnicodeString;
  UrlComp: TWinHttpUrlComponentsW;
  HSession, HConnect, HRequest: HINTERNET;
  ReqFlags, StatusCodeVal, BufLen, BytesRead, WinErr, BodyLen: DWORD;
  ConnectMs, ReceiveMs, I: Integer;
  ContentTypeBuf: array[0..255] of WideChar;
  ReadBuf: array[0..HTTP_READ_BUFFER_SIZE - 1] of Byte;
  UseStream, AbortStream: Boolean;
  MaxBytes, AccumLen, NewCap, CopyLen: SizeInt;
  AccumBytes: TBytes;
  ChunkStr: RawByteString;
  LineAccum: RawByteString;
  LinePos, LineLen: SizeInt;
  LineText: RawByteString;
  BodyPtr: Pointer;

  procedure FailWithWinError(AForceErr: DWORD = 0);
  begin
    if AForceErr <> 0 then
      WinErr := AForceErr
    else
      WinErr := GetLastError;

    if IsCancelled or (WinErr = ERROR_WINHTTP_OPERATION_CANCELLED) then
    begin
      Result.Cancelled := True;
      Result.LastWinError := ERROR_WINHTTP_OPERATION_CANCELLED;
      Result.ErrorMessage := FormatWinHttpError(ERROR_WINHTTP_OPERATION_CANCELLED);
    end
    else
    begin
      Result.LastWinError := WinErr;
      Result.ErrorMessage := FormatWinHttpError(WinErr);
    end;
  end;

  procedure AppendAccumBytes(AData: PByte; ALen: SizeInt);
  var
    Remaining: SizeInt;
  begin
    if (ALen <= 0) or (MaxBytes <= 0) then
      Exit;
    Remaining := MaxBytes - AccumLen;
    if Remaining <= 0 then
      Exit;
    if ALen <= Remaining then
      CopyLen := ALen
    else
      CopyLen := Remaining;

    if AccumLen + CopyLen > Length(AccumBytes) then
    begin
      NewCap := Length(AccumBytes);
      if NewCap = 0 then
        NewCap := 8192;
      while NewCap < AccumLen + CopyLen do
        NewCap := NewCap * 2;
      if NewCap > MaxBytes then
        NewCap := MaxBytes;
      SetLength(AccumBytes, NewCap);
    end;

    Move(AData^, AccumBytes[AccumLen], CopyLen);
    Inc(AccumLen, CopyLen);
  end;

begin
  Result := Default(TWinHttpResponse);
  StartTick := GetTickCount64;
  AccumBytes := nil;
  AccumLen := 0;
  LineAccum := '';

  EnterCriticalSection(FLock);
  try
    CloseHandlesLocked;
    FCancelled := False;
  finally
    LeaveCriticalSection(FLock);
  end;

  if Trim(AReq.Url) = '' then
  begin
    Result.ErrorMessage := 'Request URL is empty.';
    Exit;
  end;

  MaxBytes := AReq.MaxResponseBytes;
  if MaxBytes <= 0 then
    MaxBytes := DEFAULT_MAX_RESPONSE_BYTES;

  ConnectMs := AReq.ConnectTimeoutMs;
  if ConnectMs <= 0 then
    ConnectMs := DEFAULT_AI_CONNECT_MS;
  ReceiveMs := AReq.ReceiveTimeoutMs;
  if ReceiveMs <= 0 then
    ReceiveMs := DEFAULT_AI_RECEIVE_MS;

  { 1. Urai URL menggunakan WinHttpCrackUrl tanpa alokasi buffer berlebih }
  UrlW := UnicodeString(Trim(AReq.Url));
  FillChar(UrlComp, SizeOf(UrlComp), 0);
  UrlComp.dwStructSize := SizeOf(UrlComp);
  UrlComp.dwSchemeLength := 1;
  UrlComp.dwHostNameLength := 1;
  UrlComp.dwUrlPathLength := 1;
  UrlComp.dwExtraInfoLength := 1;

  if not WinHttpCrackUrl(PWideChar(UrlW), DWORD(Length(UrlW)), 0, @UrlComp) then
  begin
    FailWithWinError;
    Result.DurationMs := Int64(GetTickCount64 - StartTick);
    Exit;
  end;

  if (UrlComp.lpszHostName = nil) or (UrlComp.dwHostNameLength = 0) or
     ((UrlComp.nScheme <> INTERNET_SCHEME_HTTP) and (UrlComp.nScheme <> INTERNET_SCHEME_HTTPS)) then
  begin
    Result.ErrorMessage := 'Unsupported or invalid URL: ' + AReq.Url;
    Result.DurationMs := Int64(GetTickCount64 - StartTick);
    Exit;
  end;

  SetString(HostW, UrlComp.lpszHostName, UrlComp.dwHostNameLength);
  if (UrlComp.lpszUrlPath <> nil) and (UrlComp.dwUrlPathLength > 0) then
    SetString(PathW, UrlComp.lpszUrlPath, UrlComp.dwUrlPathLength)
  else
    PathW := '/';

  if (UrlComp.lpszExtraInfo <> nil) and (UrlComp.dwExtraInfoLength > 0) then
    PathW := PathW + Copy(UnicodeString(UrlComp.lpszExtraInfo), 1, UrlComp.dwExtraInfoLength);

  if Trim(AReq.Method) <> '' then
    VerbW := UnicodeString(UpperCase(Trim(AReq.Method)))
  else
    VerbW := 'GET';

  ReqFlags := 0;
  if UrlComp.nScheme = INTERNET_SCHEME_HTTPS then
    ReqFlags := WINHTTP_FLAG_SECURE;

  try
    { 2. Buka sesi WinHTTP dengan deteksi proksi sistem otomatis }
    AgentW := UnicodeString(FUserAgent);
    HSession := WinHttpOpen(PWideChar(AgentW), WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY,
      nil, nil, 0);
    if HSession = nil then
      HSession := WinHttpOpen(PWideChar(AgentW), WINHTTP_ACCESS_TYPE_DEFAULT_PROXY,
        nil, nil, 0);

    if HSession = nil then
    begin
      FailWithWinError;
      Exit;
    end;

    EnterCriticalSection(FLock);
    try
      FActiveSession := HSession;
    finally
      LeaveCriticalSection(FLock);
    end;

    WinHttpSetTimeouts(HSession, ConnectMs, ConnectMs, ConnectMs, ReceiveMs);

    { 3. Koneksi & buka handle request }
    HConnect := WinHttpConnect(HSession, PWideChar(HostW), UrlComp.nPort, 0);
    if HConnect = nil then
    begin
      FailWithWinError;
      Exit;
    end;

    EnterCriticalSection(FLock);
    try
      FActiveConnect := HConnect;
    finally
      LeaveCriticalSection(FLock);
    end;

    HRequest := WinHttpOpenRequest(HConnect, PWideChar(VerbW), PWideChar(PathW),
      nil, nil, nil, ReqFlags);
    if HRequest = nil then
    begin
      FailWithWinError;
      Exit;
    end;

    EnterCriticalSection(FLock);
    try
      if FCancelled then
      begin
        WinHttpCloseHandle(HRequest);
        Result.Cancelled := True;
        Result.LastWinError := ERROR_WINHTTP_OPERATION_CANCELLED;
        Result.ErrorMessage := FormatWinHttpError(ERROR_WINHTTP_OPERATION_CANCELLED);
        Exit;
      end;
      FActiveRequest := HRequest;
    finally
      LeaveCriticalSection(FLock);
    end;

    { 4. Pasang header HTTP kustom + Content-Type default bila body tidak kosong }
    if (Length(AReq.BodyUtf8) > 0) and (Trim(AReq.ContentType) <> '') and
       (not HasHeaderName(AReq.Headers, 'Content-Type')) then
    begin
      HeaderLineW := UnicodeString('Content-Type: ' + Trim(AReq.ContentType) + #13#10);
      WinHttpAddRequestHeaders(HRequest, PWideChar(HeaderLineW),
        DWORD(Length(HeaderLineW)), WINHTTP_ADDREQ_FLAG_ADD or WINHTTP_ADDREQ_FLAG_REPLACE);
    end;

    for I := 0 to High(AReq.Headers) do
    begin
      if Trim(AReq.Headers[I].Name) = '' then
        Continue;
      HeaderLineW := UnicodeString(AReq.Headers[I].Name + ': ' + AReq.Headers[I].Value + #13#10);
      WinHttpAddRequestHeaders(HRequest, PWideChar(HeaderLineW),
        DWORD(Length(HeaderLineW)), WINHTTP_ADDREQ_FLAG_ADD or WINHTTP_ADDREQ_FLAG_REPLACE);
    end;

    { 5. Kirim permintaan & terima header respons }
    BodyLen := DWORD(Length(AReq.BodyUtf8));
    if BodyLen > 0 then
      BodyPtr := Pointer(AReq.BodyUtf8)
    else
      BodyPtr := nil;

    if not WinHttpSendRequest(HRequest, nil, 0, BodyPtr, BodyLen, BodyLen, 0) then
    begin
      FailWithWinError;
      Exit;
    end;

    if not WinHttpReceiveResponse(HRequest, nil) then
    begin
      FailWithWinError;
      Exit;
    end;

    { 6. Baca HTTP Status Code dan Content-Type }
    StatusCodeVal := 0;
    BufLen := SizeOf(StatusCodeVal);
    if WinHttpQueryHeaders(HRequest,
      WINHTTP_QUERY_STATUS_CODE or WINHTTP_QUERY_FLAG_NUMBER,
      nil, @StatusCodeVal, BufLen, nil) then
      Result.StatusCode := Integer(StatusCodeVal);

    BufLen := SizeOf(ContentTypeBuf);
    FillChar(ContentTypeBuf[0], SizeOf(ContentTypeBuf), 0);
    if WinHttpQueryHeaders(HRequest, WINHTTP_QUERY_CONTENT_TYPE,
      nil, @ContentTypeBuf[0], BufLen, nil) then
      Result.ContentType := Trim(UTF8Encode(UnicodeString(PWideChar(@ContentTypeBuf[0]))));

    { Gunakan streaming hanya untuk respons 2xx; respons error tetap dikumpulkan ke Body }
    UseStream := (Result.StatusCode >= 200) and (Result.StatusCode < 300) and
                 (Assigned(AOnChunk) or Assigned(AOnLine));
    AbortStream := False;

    { 7. Loop pembacaan data respons hingga EOF atau dibatalkan }
    while not IsCancelled do
    begin
      BytesRead := 0;
      if not WinHttpReadData(HRequest, @ReadBuf[0], SizeOf(ReadBuf), BytesRead) then
      begin
        FailWithWinError;
        Exit;
      end;

      if BytesRead = 0 then
        Break;

      if UseStream then
      begin
        if Assigned(AOnChunk) then
        begin
          SetString(ChunkStr, PAnsiChar(@ReadBuf[0]), BytesRead);
          AOnChunk(ChunkStr, AbortStream);
        end
        else if Assigned(AOnLine) then
        begin
          SetString(ChunkStr, PAnsiChar(@ReadBuf[0]), BytesRead);
          LineAccum := LineAccum + ChunkStr;

          while not AbortStream do
          begin
            LinePos := Pos(#10, LineAccum);
            if LinePos <= 0 then
              Break;

            LineLen := LinePos - 1;
            if (LineLen > 0) and (LineAccum[LineLen] = #13) then
              Dec(LineLen);

            if LineLen > 0 then
            begin
              LineText := Copy(LineAccum, 1, LineLen);
              SetCodePage(LineText, CP_UTF8, False);
            end
            else
              LineText := '';

            Delete(LineAccum, 1, LinePos);
            AOnLine(string(LineText), AbortStream);
          end;
        end;

        if AbortStream then
        begin
          Cancel;
          Result.Cancelled := True;
          Break;
        end;
      end
      else
        AppendAccumBytes(@ReadBuf[0], SizeInt(BytesRead));
    end;

    { Keluarkan sisa baris terakhir pada mode line-streaming jika tidak diakhiri LF }
    if UseStream and Assigned(AOnLine) and (not AbortStream) and
       (not IsCancelled) and (Length(LineAccum) > 0) then
    begin
      LineLen := Length(LineAccum);
      if LineAccum[LineLen] = #13 then
        Dec(LineLen);
      if LineLen > 0 then
      begin
        LineText := Copy(LineAccum, 1, LineLen);
        SetCodePage(LineText, CP_UTF8, False);
        AOnLine(string(LineText), AbortStream);
      end;
    end;

    if (not UseStream) and (AccumLen > 0) then
      Result.Body := BytesToUtf8String(@AccumBytes[0], AccumLen);

    if IsCancelled then
    begin
      Result.Cancelled := True;
      Result.Success := False;
    end
    else
      Result.Success := True;
  finally
    EnterCriticalSection(FLock);
    try
      CloseHandlesLocked;
    finally
      LeaveCriticalSection(FLock);
    end;
    Result.DurationMs := Int64(GetTickCount64 - StartTick);
  end;
end;

function TWinHttpClient.Execute(const AReq: TWinHttpRequest): TWinHttpResponse;
begin
  Result := ExecuteInternal(AReq, nil, nil);
end;

function TWinHttpClient.ExecuteStreamRaw(const AReq: TWinHttpRequest;
  AOnChunk: TWinHttpStreamChunkEvent): TWinHttpResponse;
begin
  Result := ExecuteInternal(AReq, AOnChunk, nil);
end;

function TWinHttpClient.ExecuteStreamLines(const AReq: TWinHttpRequest;
  AOnLine: TWinHttpStreamLineEvent): TWinHttpResponse;
begin
  Result := ExecuteInternal(AReq, nil, AOnLine);
end;

function TWinHttpClient.Get(const AUrl: string;
  const AHeaders: TWinHttpHeaderArray; AConnectTimeoutMs,
  AReceiveTimeoutMs: Integer): TWinHttpResponse;
var
  Req: TWinHttpRequest;
begin
  InitWinHttpRequest(Req);
  Req.Method := 'GET';
  Req.Url := AUrl;
  Req.Headers := AHeaders;
  Req.ContentType := '';
  Req.ConnectTimeoutMs := AConnectTimeoutMs;
  Req.ReceiveTimeoutMs := AReceiveTimeoutMs;
  Result := Execute(Req);
end;

function TWinHttpClient.PostJson(const AUrl, AJsonBody: string;
  const AHeaders: TWinHttpHeaderArray; AConnectTimeoutMs,
  AReceiveTimeoutMs: Integer): TWinHttpResponse;
var
  Req: TWinHttpRequest;
begin
  InitWinHttpRequest(Req);
  Req.Method := 'POST';
  Req.Url := AUrl;
  Req.Headers := AHeaders;
  Req.BodyUtf8 := UTF8String(AJsonBody);
  Req.ContentType := 'application/json; charset=utf-8';
  Req.ConnectTimeoutMs := AConnectTimeoutMs;
  Req.ReceiveTimeoutMs := AReceiveTimeoutMs;
  Result := Execute(Req);
end;

end.

