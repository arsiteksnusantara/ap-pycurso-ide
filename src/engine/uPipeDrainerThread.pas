unit uPipeDrainerThread;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  Classes,
  SysUtils,
  uAppConsts;

type
  { Callback opsional yang dipanggil dari drainer thread setiap ada potongan teks UTF-8 valid.
    Caller bertanggung jawab melakukan batching/TThread.Queue bila memperbarui UI LCL. }
  TPipeChunkEvent = procedure(const AChunk: string; AIsStdErr: Boolean) of object;

  { Thread penguras pipa anonim Windows (stdout / stderr) secara kontinu untuk mencegah
    pipe deadlock (buffer pipa Windows ~4 KB) sambil menerapkan batas keras memori (hard cap).
    Saat batas tercapai, sisa byte tetap dikuras dan dibuang sampai EOF agar proses anak
    tidak pernah menggantung, sambil menandai OutputTruncated = True. }
  TPipeDrainerThread = class(TThread)
  private
    FPipeHandle: THandle;
    FOwnsHandle: Boolean;
    FIsStdErr: Boolean;
    FMaxCaptureBytes: SizeInt;
    FStoreInBuffer: Boolean;
    FOnChunk: TPipeChunkEvent;

    FLock: TRTLCriticalSection;
    FBuffer: TBytes;
    FBufferLen: SizeInt;
    FTotalBytesRead: QWord;
    FOutputTruncated: Boolean;
    FLastWinError: DWORD;

    { Sisa byte urutan UTF-8 multi-byte yang terpotong di batas pembacaan pipa (maks 3 byte) }
    FPendingUtf8: array[0..3] of Byte;
    FPendingLen: Integer;

    procedure AppendToBufferLocked(AData: PByte; ALen: SizeInt);
    procedure EmitStreamChunk(AData: PByte; ALen: SizeInt);
    procedure FlushPendingUtf8;
    procedure ClosePipeHandleSafe;

    function GetOutputTruncated: Boolean;
    function GetTotalBytesRead: QWord;
    function GetCapturedText: string;
  protected
    procedure Execute; override;
  public
    constructor Create(APipeHandle: THandle;
      AMaxCaptureBytes: SizeInt = DEFAULT_MAX_CAPTURE_BYTES;
      AIsStdErr: Boolean = False;
      AOwnsHandle: Boolean = True;
      AOnChunk: TPipeChunkEvent = nil;
      AStoreInBuffer: Boolean = True);
    destructor Destroy; override;

    { Menunggu pengurasan selesai sampai batas waktu; jika lewat, batalkan ReadFile yang memblok. }
    function WaitForDrain(ATimeoutMs: Cardinal = DEFAULT_PIPE_DRAIN_WAIT_MS): Boolean;

    { Membatalkan operasi ReadFile sinkron pada thread ini menggunakan CancelSynchronousIo Win64. }
    procedure CancelRead;

    { Mengembalikan salinan mentah byte yang tertangkap (hingga batas FMaxCaptureBytes). }
    function GetCapturedBytes: TBytes;

    property CapturedText: string read GetCapturedText;
    property OutputTruncated: Boolean read GetOutputTruncated;
    property TotalBytesRead: QWord read GetTotalBytesRead;
    property IsStdErr: Boolean read FIsStdErr;
    property LastWinError: DWORD read FLastWinError;
  end;

implementation

function CancelSynchronousIo(hThread: THandle): BOOL; stdcall;
  external 'kernel32.dll' name 'CancelSynchronousIo';

{ Menghitung jumlah byte UTF-8 tak lengkap di ujung buffer (0..3 byte) dalam waktu O(1). }
function CountTrailingIncompleteUtf8(AData: PByte; ALen: SizeInt): Integer;
var
  I, MinIdx, Expected, Have: SizeInt;
  Lead: Byte;
begin
  Result := 0;
  if (AData = nil) or (ALen <= 0) then
    Exit;

  if AData[ALen - 1] < $80 then
    Exit(0);

  I := ALen - 1;
  MinIdx := ALen - 4;
  if MinIdx < 0 then
    MinIdx := 0;

  while (I > MinIdx) and ((AData[I] and $C0) = $80) do
    Dec(I);

  Lead := AData[I];
  if (Lead and $C0) = $80 then
    Exit(0);

  if (Lead and $E0) = $C0 then
    Expected := 2
  else if (Lead and $F0) = $E0 then
    Expected := 3
  else if (Lead and $F8) = $F0 then
    Expected := 4
  else
    Exit(0);

  Have := ALen - I;
  if Have < Expected then
    Result := Integer(Have);
end;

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

{ TPipeDrainerThread }

constructor TPipeDrainerThread.Create(APipeHandle: THandle;
  AMaxCaptureBytes: SizeInt; AIsStdErr: Boolean; AOwnsHandle: Boolean;
  AOnChunk: TPipeChunkEvent; AStoreInBuffer: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate := False;

  InitializeCriticalSection(FLock);
  FPipeHandle := APipeHandle;
  FOwnsHandle := AOwnsHandle;
  FIsStdErr := AIsStdErr;
  if AMaxCaptureBytes < 0 then
    FMaxCaptureBytes := DEFAULT_MAX_CAPTURE_BYTES
  else
    FMaxCaptureBytes := AMaxCaptureBytes;
  FStoreInBuffer := AStoreInBuffer;
  FOnChunk := AOnChunk;

  FBuffer := nil;
  FBufferLen := 0;
  FTotalBytesRead := 0;
  FOutputTruncated := False;
  FLastWinError := ERROR_SUCCESS;
  FPendingLen := 0;

  Start;
end;

destructor TPipeDrainerThread.Destroy;
begin
  if not Finished then
  begin
    Terminate;
    CancelRead;
  end;
  inherited Destroy;
  ClosePipeHandleSafe;
  FBuffer := nil;
  DeleteCriticalSection(FLock);
end;

procedure TPipeDrainerThread.ClosePipeHandleSafe;
var
  H: THandle;
begin
  EnterCriticalSection(FLock);
  try
    H := FPipeHandle;
    if FOwnsHandle and (H <> 0) and (H <> INVALID_HANDLE_VALUE) then
    begin
      FPipeHandle := INVALID_HANDLE_VALUE;
      CloseHandle(H);
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TPipeDrainerThread.AppendToBufferLocked(AData: PByte; ALen: SizeInt);
var
  Remaining, CopyLen, NewCap: SizeInt;
begin
  if (not FStoreInBuffer) or (FMaxCaptureBytes <= 0) or (ALen <= 0) then
    Exit;

  Remaining := FMaxCaptureBytes - FBufferLen;
  if Remaining <= 0 then
  begin
    FOutputTruncated := True;
    Exit;
  end;

  if ALen <= Remaining then
    CopyLen := ALen
  else
  begin
    CopyLen := Remaining;
    FOutputTruncated := True;
  end;

  if FBufferLen + CopyLen > Length(FBuffer) then
  begin
    NewCap := Length(FBuffer);
    if NewCap = 0 then
      NewCap := 4096;
    while NewCap < FBufferLen + CopyLen do
      NewCap := NewCap * 2;
    if NewCap > FMaxCaptureBytes then
      NewCap := FMaxCaptureBytes;
    SetLength(FBuffer, NewCap);
  end;

  Move(AData^, FBuffer[FBufferLen], CopyLen);
  Inc(FBufferLen, CopyLen);
end;

procedure TPipeDrainerThread.EmitStreamChunk(AData: PByte; ALen: SizeInt);
var
  Combined: array[0..DEFAULT_PIPE_READ_CHUNK + 3] of Byte;
  TotalLen, TailLen, EmitLen: SizeInt;
  TextChunk: string;
begin
  if (not Assigned(FOnChunk)) or (ALen <= 0) then
    Exit;

  TotalLen := FPendingLen + ALen;
  if FPendingLen > 0 then
    Move(FPendingUtf8[0], Combined[0], FPendingLen);
  Move(AData^, Combined[FPendingLen], ALen);
  FPendingLen := 0;

  TailLen := CountTrailingIncompleteUtf8(@Combined[0], TotalLen);
  EmitLen := TotalLen - TailLen;

  if TailLen > 0 then
  begin
    Move(Combined[EmitLen], FPendingUtf8[0], TailLen);
    FPendingLen := Integer(TailLen);
  end;

  if EmitLen > 0 then
  begin
    TextChunk := BytesToUtf8String(@Combined[0], EmitLen);
    if TextChunk <> '' then
      FOnChunk(TextChunk, FIsStdErr);
  end;
end;

procedure TPipeDrainerThread.FlushPendingUtf8;
var
  TextChunk: string;
begin
  if Assigned(FOnChunk) and (FPendingLen > 0) then
  begin
    TextChunk := BytesToUtf8String(@FPendingUtf8[0], FPendingLen);
    FPendingLen := 0;
    if TextChunk <> '' then
      FOnChunk(TextChunk, FIsStdErr);
  end;
end;

procedure TPipeDrainerThread.Execute;
var
  ReadBuf: array[0..DEFAULT_PIPE_READ_CHUNK - 1] of Byte;
  BytesRead, ErrCode: DWORD;
  PipeH: THandle;
  EmitBytes: SizeInt;
  PrevTotal: QWord;
begin
  PipeH := FPipeHandle;
  if (PipeH = 0) or (PipeH = INVALID_HANDLE_VALUE) then
    Exit;

  try
    while not Terminated do
    begin
      BytesRead := 0;
      if not ReadFile(PipeH, ReadBuf[0], SizeOf(ReadBuf), BytesRead, nil) then
      begin
        ErrCode := GetLastError;
        { ERROR_BROKEN_PIPE / ERROR_OPERATION_ABORTED menandakan EOF normal atau pembatalan }
        if (ErrCode <> ERROR_BROKEN_PIPE) and (ErrCode <> ERROR_OPERATION_ABORTED) then
          FLastWinError := ErrCode;
        Break;
      end;

      if BytesRead = 0 then
        Break;

      EnterCriticalSection(FLock);
      try
        PrevTotal := FTotalBytesRead;
        Inc(FTotalBytesRead, QWord(BytesRead));

        if FStoreInBuffer then
          AppendToBufferLocked(@ReadBuf[0], SizeInt(BytesRead))
        else if (FMaxCaptureBytes > 0) and (FTotalBytesRead > QWord(FMaxCaptureBytes)) then
          FOutputTruncated := True;
      finally
        LeaveCriticalSection(FLock);
      end;

      { Kirim potongan streaming hanya selama masih dalam batas buffer keras }
      if Assigned(FOnChunk) then
      begin
        if FMaxCaptureBytes <= 0 then
          EmitStreamChunk(@ReadBuf[0], SizeInt(BytesRead))
        else if PrevTotal < QWord(FMaxCaptureBytes) then
        begin
          EmitBytes := SizeInt(QWord(FMaxCaptureBytes) - PrevTotal);
          if EmitBytes > SizeInt(BytesRead) then
            EmitBytes := SizeInt(BytesRead);
          EmitStreamChunk(@ReadBuf[0], EmitBytes);
        end;
      end;
    end;

    FlushPendingUtf8;
  finally
    ClosePipeHandleSafe;
  end;
end;

function TPipeDrainerThread.WaitForDrain(ATimeoutMs: Cardinal): Boolean;
var
  WaitRes: DWORD;
begin
  if Finished then
    Exit(True);

  WaitRes := WaitForSingleObject(Handle, ATimeoutMs);
  if WaitRes = WAIT_OBJECT_0 then
    Exit(True);

  { Jika ada proses anak bandel yang masih menahan handle tulis, batalkan I/O secara paksa }
  Terminate;
  CancelRead;
  Result := WaitForSingleObject(Handle, 250) = WAIT_OBJECT_0;
end;

procedure TPipeDrainerThread.CancelRead;
begin
  if (not Finished) and (Handle <> 0) then
    CancelSynchronousIo(Handle);
end;

function TPipeDrainerThread.GetOutputTruncated: Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FOutputTruncated;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TPipeDrainerThread.GetTotalBytesRead: QWord;
begin
  EnterCriticalSection(FLock);
  try
    Result := FTotalBytesRead;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TPipeDrainerThread.GetCapturedBytes: TBytes;
begin
  Result := nil;
  EnterCriticalSection(FLock);
  try
    if FBufferLen > 0 then
    begin
      SetLength(Result, FBufferLen);
      Move(FBuffer[0], Result[0], FBufferLen);
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TPipeDrainerThread.GetCapturedText: string;
var
  ValidLen, TailLen: SizeInt;
begin
  Result := '';
  EnterCriticalSection(FLock);
  try
    if FBufferLen <= 0 then
      Exit;

    ValidLen := FBufferLen;
    { Jika terpotong di batas FMaxCaptureBytes, pangkas sisa byte UTF-8 tak lengkap }
    if FOutputTruncated then
    begin
      TailLen := CountTrailingIncompleteUtf8(@FBuffer[0], ValidLen);
      Dec(ValidLen, TailLen);
    end;

    if ValidLen > 0 then
      Result := BytesToUtf8String(@FBuffer[0], ValidLen);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

end.

