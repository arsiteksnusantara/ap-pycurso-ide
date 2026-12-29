unit uCryptoDPAPI;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts;

{ Mengenkripsi teks UTF-8 menggunakan Windows DPAPI (cakupan akun pengguna aktif)
  lalu mengembalikan hasilnya sebagai string Base64 satu baris. }
function TryEncryptStringDPAPI(const APlainText: string; out ACipherBase64: string;
  const AEntropy: string = DPAPI_ENTROPY_SIGNATURE): Boolean;

{ Mendekripsi string Base64 hasil DPAPI kembali menjadi teks UTF-8. }
function TryDecryptStringDPAPI(const ACipherBase64: string; out APlainText: string;
  const AEntropy: string = DPAPI_ENTROPY_SIGNATURE): Boolean;

{ Pembungkus praktis: mengembalikan string kosong jika enkripsi/dekripsi gagal. }
function EncryptStringDPAPI(const APlainText: string;
  const AEntropy: string = DPAPI_ENTROPY_SIGNATURE): string;
function DecryptStringDPAPI(const ACipherBase64: string;
  const AEntropy: string = DPAPI_ENTROPY_SIGNATURE): string;

{ Menimpa buffer memori sensitif sebelum dilepas. }
procedure SecureWipeBytes(var ABytes: TBytes);
procedure SecureWipeMemory(APtr: Pointer; ALen: SizeInt);

implementation

uses
  Windows,
  Classes,
  Base64;

const
  CRYPTPROTECT_UI_FORBIDDEN = $00000001;

type
  TDATA_BLOB = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PDATA_BLOB = ^TDATA_BLOB;

function CryptProtectData(
  pDataIn: PDATA_BLOB;
  szDataDescr: PWideChar;
  pOptionalEntropy: PDATA_BLOB;
  pvReserved: Pointer;
  pPromptStruct: Pointer;
  dwFlags: DWORD;
  pDataOut: PDATA_BLOB
): BOOL; stdcall; external 'crypt32.dll' name 'CryptProtectData';

function CryptUnprotectData(
  pDataIn: PDATA_BLOB;
  ppszDataDescr: PPWideChar;
  pOptionalEntropy: PDATA_BLOB;
  pvReserved: Pointer;
  pPromptStruct: Pointer;
  dwFlags: DWORD;
  pDataOut: PDATA_BLOB
): BOOL; stdcall; external 'crypt32.dll' name 'CryptUnprotectData';

procedure SecureWipeMemory(APtr: Pointer; ALen: SizeInt);
begin
  if (APtr <> nil) and (ALen > 0) then
  begin
    FillByte(APtr^, ALen, 0);
    { Cegah optimasi kompiler menghapus penimpaan memori sensitif }
    ReadWriteBarrier;
  end;
end;

procedure SecureWipeBytes(var ABytes: TBytes);
begin
  if Length(ABytes) > 0 then
  begin
    SecureWipeMemory(@ABytes[0], Length(ABytes));
    SetLength(ABytes, 0);
  end;
end;

function BytesToBase64(AData: PByte; ALen: SizeInt): string;
var
  OutStream: TStringStream;
  EncStream: TBase64EncodingStream;
begin
  Result := '';
  if (AData = nil) or (ALen <= 0) then
    Exit;

  OutStream := TStringStream.Create('');
  try
    EncStream := TBase64EncodingStream.Create(OutStream);
    try
      EncStream.WriteBuffer(AData^, ALen);
    finally
      EncStream.Free;
    end;
    Result := OutStream.DataString;
  finally
    OutStream.Free;
  end;
end;

function Base64ToBytes(const ABase64: string; out ABytes: TBytes): Boolean;
var
  InStream: TStringStream;
  DecStream: TBase64DecodingStream;
  OutStream: TMemoryStream;
  Buf: array[0..4095] of Byte;
  ReadLen: LongInt;
begin
  Result := False;
  ABytes := nil;
  if ABase64 = '' then
    Exit(True);

  try
    InStream := TStringStream.Create(ABase64);
    try
      DecStream := TBase64DecodingStream.Create(InStream, bdmMIME);
      try
        OutStream := TMemoryStream.Create;
        try
          repeat
            ReadLen := DecStream.Read(Buf, SizeOf(Buf));
            if ReadLen > 0 then
              OutStream.WriteBuffer(Buf, ReadLen);
          until ReadLen = 0;

          SetLength(ABytes, OutStream.Size);
          if OutStream.Size > 0 then
            Move(OutStream.Memory^, ABytes[0], OutStream.Size);
          Result := True;
        finally
          OutStream.Free;
        end;
      finally
        DecStream.Free;
      end;
    finally
      InStream.Free;
    end;
  except
    on EBase64DecodingException do
    begin
      SecureWipeBytes(ABytes);
      Result := False;
    end;
  end;
end;

function TryEncryptStringDPAPI(const APlainText: string; out ACipherBase64: string;
  const AEntropy: string): Boolean;
var
  Utf8Plain: UTF8String;
  Utf8Entropy: UTF8String;
  BlobIn, BlobEntropy, BlobOut: TDATA_BLOB;
  PEntropy: PDATA_BLOB;
begin
  ACipherBase64 := '';
  if APlainText = '' then
    Exit(True);

  Result := False;
  Utf8Plain := UTF8String(APlainText);
  Utf8Entropy := UTF8String(AEntropy);

  BlobIn.cbData := DWORD(Length(Utf8Plain));
  BlobIn.pbData := PByte(Pointer(Utf8Plain));

  if Length(Utf8Entropy) > 0 then
  begin
    BlobEntropy.cbData := DWORD(Length(Utf8Entropy));
    BlobEntropy.pbData := PByte(Pointer(Utf8Entropy));
    PEntropy := @BlobEntropy;
  end
  else
    PEntropy := nil;

  BlobOut.cbData := 0;
  BlobOut.pbData := nil;

  try
    if CryptProtectData(@BlobIn, nil, PEntropy, nil, nil,
      CRYPTPROTECT_UI_FORBIDDEN, @BlobOut) then
    begin
      try
        if (BlobOut.pbData <> nil) and (BlobOut.cbData > 0) then
        begin
          ACipherBase64 := BytesToBase64(BlobOut.pbData, SizeInt(BlobOut.cbData));
          Result := ACipherBase64 <> '';
        end;
      finally
        if BlobOut.pbData <> nil then
          LocalFree(HLOCAL(BlobOut.pbData));
      end;
    end;
  finally
    if Length(Utf8Plain) > 0 then
    begin
      UniqueString(Utf8Plain);
      SecureWipeMemory(Pointer(Utf8Plain), Length(Utf8Plain));
    end;
  end;
end;

function TryDecryptStringDPAPI(const ACipherBase64: string; out APlainText: string;
  const AEntropy: string): Boolean;
var
  CipherBytes: TBytes;
  Utf8Entropy: UTF8String;
  Utf8Out: RawByteString;
  BlobIn, BlobEntropy, BlobOut: TDATA_BLOB;
  PEntropy: PDATA_BLOB;
begin
  APlainText := '';
  if Trim(ACipherBase64) = '' then
    Exit(True);

  Result := False;
  if (not Base64ToBytes(Trim(ACipherBase64), CipherBytes)) or (Length(CipherBytes) = 0) then
    Exit(False);

  Utf8Entropy := UTF8String(AEntropy);
  BlobIn.cbData := DWORD(Length(CipherBytes));
  BlobIn.pbData := @CipherBytes[0];

  if Length(Utf8Entropy) > 0 then
  begin
    BlobEntropy.cbData := DWORD(Length(Utf8Entropy));
    BlobEntropy.pbData := PByte(Pointer(Utf8Entropy));
    PEntropy := @BlobEntropy;
  end
  else
    PEntropy := nil;

  BlobOut.cbData := 0;
  BlobOut.pbData := nil;

  try
    if CryptUnprotectData(@BlobIn, nil, PEntropy, nil, nil,
      CRYPTPROTECT_UI_FORBIDDEN, @BlobOut) then
    begin
      try
        if (BlobOut.pbData <> nil) and (BlobOut.cbData > 0) then
        begin
          SetLength(Utf8Out, BlobOut.cbData);
          Move(BlobOut.pbData^, Utf8Out[1], BlobOut.cbData);
          SetCodePage(Utf8Out, CP_UTF8, False);
          APlainText := string(Utf8Out);
          Result := True;
        end
        else
          Result := True;
      finally
        if BlobOut.pbData <> nil then
        begin
          SecureWipeMemory(BlobOut.pbData, SizeInt(BlobOut.cbData));
          LocalFree(HLOCAL(BlobOut.pbData));
        end;
      end;
    end;
  finally
    SecureWipeBytes(CipherBytes);
  end;
end;

function EncryptStringDPAPI(const APlainText: string; const AEntropy: string): string;
begin
  if not TryEncryptStringDPAPI(APlainText, Result, AEntropy) then
    Result := '';
end;

function DecryptStringDPAPI(const ACipherBase64: string; const AEntropy: string): string;
begin
  if not TryDecryptStringDPAPI(ACipherBase64, Result, AEntropy) then
    Result := '';
end;

end.

