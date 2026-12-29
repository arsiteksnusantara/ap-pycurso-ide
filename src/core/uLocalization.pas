unit uLocalization;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Generics.Collections,
  uAppConsts;

type
  TStringDict = specialize TDictionary<string, string>;

  { Pengelola lokalisasi bilingual (ID/EN) berbasis JSON yang di-flatten
    ke kamus hash O(1) dengan dukungan fallback otomatis dan notifikasi UI. }
  TLocalizationManager = class
  private
    FBaseDir: string;
    FLanguageCode: string;
    FLanguageName: string;
    FLastError: string;
    FIsLoaded: Boolean;
    FActiveMap: TStringDict;
    FFallbackMap: TStringDict;
    FListeners: array of TNotifyEvent;

    function ResolveLangFilePath(const ALangCode: string): string;
    function LoadJsonIntoDict(const AFilePath: string; ADict: TStringDict;
      out ALangCode, ALangName: string): Boolean;
    procedure EnsureFallbackLoaded(const AExcludeLangCode: string);
  public
    constructor Create;
    destructor Destroy; override;

    { Tetapkan direktori dasar aplikasi (biasanya direktori file .exe). }
    procedure Initialize(const ABaseDir: string);

    { Muat bahasa berdasarkan kode ('id' / 'en') dari folder asset\config\. }
    function LoadLanguage(const ALangCode: string; ANotify: Boolean = True): Boolean;

    { Muat langsung dari path berkas JSON bahasa tertentu. }
    function LoadFromFile(const AFilePath: string; ANotify: Boolean = True): Boolean;

    { Ambil teks terjemahan berdasarkan key bertitik (contoh: 'menu.file_new'). }
    function GetText(const AKey: string; const ADefault: string = ''): string;

    { Ambil dan format teks terjemahan dengan proteksi terhadap error format. }
    function GetTextFmt(const AKey: string; const AArgs: array of const;
      const ADefault: string = ''): string;

    function HasKey(const AKey: string): Boolean;
    function GetAvailableLanguages: TStringArray;

    { Mekanisme langganan pembaruan UI saat bahasa diganti saat runtime. }
    procedure Subscribe(AHandler: TNotifyEvent);
    procedure Unsubscribe(AHandler: TNotifyEvent);
    procedure NotifyListeners;

    property BaseDir: string read FBaseDir;
    property LanguageCode: string read FLanguageCode;
    property LanguageName: string read FLanguageName;
    property LastError: string read FLastError;
    property IsLoaded: Boolean read FIsLoaded;
  end;

{ Akses singleton global & fungsi singkat untuk keterbacaan kode UI. }
function Loc: TLocalizationManager;
function Tr(const AKey: string; const ADefault: string = ''): string; inline;
function TrFmt(const AKey: string; const AArgs: array of const;
  const ADefault: string = ''): string;

implementation

uses
  fpjson,
  jsonparser;

var
  GLocalizationManager: TLocalizationManager = nil;

function ReadFileUtf8NoBom(const AFilePath: string): RawByteString;
var
  FS: TFileStream;
  Len: Int64;
  Raw: RawByteString;
begin
  Result := '';
  FS := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyNone);
  try
    Len := FS.Size;
    if Len <= 0 then
      Exit;
    SetLength(Raw, Len);
    FS.ReadBuffer(Raw[1], Len);
  finally
    FS.Free;
  end;

  { Hilangkan UTF-8 BOM jika ada }
  if (Length(Raw) >= 3) and (Byte(Raw[1]) = $EF) and
     (Byte(Raw[2]) = $BB) and (Byte(Raw[3]) = $BF) then
    Delete(Raw, 1, 3);

  SetCodePage(Raw, CP_UTF8, False);
  Result := Raw;
end;

procedure FlattenJsonObject(AObj: TJSONObject; const APrefix: string;
  ADict: TStringDict);
var
  I: Integer;
  KeyName, FullKey: string;
  Item: TJSONData;
begin
  for I := 0 to AObj.Count - 1 do
  begin
    KeyName := AObj.Names[I];
    Item := AObj.Items[I];
    if APrefix <> '' then
      FullKey := APrefix + '.' + KeyName
    else
      FullKey := KeyName;

    case Item.JSONType of
      jtObject:
        FlattenJsonObject(TJSONObject(Item), FullKey, ADict);
      jtString, jtNumber, jtBoolean:
        ADict.AddOrSetValue(FullKey, Item.AsString);
    end;
  end;
end;

function SameNotifyEvent(const A, B: TNotifyEvent): Boolean; inline;
begin
  Result := (TMethod(A).Code = TMethod(B).Code) and
            (TMethod(A).Data = TMethod(B).Data);
end;

{ TLocalizationManager }

constructor TLocalizationManager.Create;
begin
  inherited Create;
  FBaseDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  FLanguageCode := DEFAULT_LANGUAGE_CODE;
  FLanguageName := 'Bahasa Indonesia';
  FLastError := '';
  FIsLoaded := False;
  FActiveMap := TStringDict.Create(256);
  FFallbackMap := TStringDict.Create(256);
  FListeners := nil;
end;

destructor TLocalizationManager.Destroy;
begin
  FListeners := nil;
  FreeAndNil(FFallbackMap);
  FreeAndNil(FActiveMap);
  inherited Destroy;
end;

procedure TLocalizationManager.Initialize(const ABaseDir: string);
begin
  if Trim(ABaseDir) <> '' then
    FBaseDir := IncludeTrailingPathDelimiter(ExpandFileName(ABaseDir))
  else
    FBaseDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
end;

function TLocalizationManager.ResolveLangFilePath(const ALangCode: string): string;
var
  Code: string;
begin
  Code := LowerCase(Trim(ALangCode));
  if Code = 'id' then
    Result := FBaseDir + REL_FILE_LANG_ID
  else if Code = 'en' then
    Result := FBaseDir + REL_FILE_LANG_EN
  else
    Result := FBaseDir + REL_DIR_CONFIG + 'lang_' + Code + '.json';
end;

function TLocalizationManager.LoadJsonIntoDict(const AFilePath: string;
  ADict: TStringDict; out ALangCode, ALangName: string): Boolean;
var
  Content: RawByteString;
  RootData: TJSONData;
  RootObj, MetaObj: TJSONObject;
begin
  Result := False;
  ALangCode := '';
  ALangName := '';

  if not FileExists(AFilePath) then
  begin
    FLastError := 'Language file not found: ' + AFilePath;
    Exit;
  end;

  try
    Content := ReadFileUtf8NoBom(AFilePath);
    RootData := GetJSON(Content, True);
    if RootData = nil then
    begin
      FLastError := 'Invalid empty JSON in: ' + AFilePath;
      Exit;
    end;

    try
      if RootData.JSONType <> jtObject then
      begin
        FLastError := 'Root JSON must be an object: ' + AFilePath;
        Exit;
      end;

      RootObj := TJSONObject(RootData);
      ADict.Clear;
      FlattenJsonObject(RootObj, '', ADict);

      MetaObj := RootObj.Find('meta', jtObject) as TJSONObject;
      if MetaObj <> nil then
      begin
        ALangCode := MetaObj.Get('language_code', '');
        ALangName := MetaObj.Get('language_name', '');
      end;

      FLastError := '';
      Result := True;
    finally
      RootData.Free;
    end;
  except
    on E: Exception do
    begin
      FLastError := E.Message;
      Result := False;
    end;
  end;
end;

procedure TLocalizationManager.EnsureFallbackLoaded(const AExcludeLangCode: string);
var
  FallbackCode, FallbackPath, DummyCode, DummyName: string;
begin
  if FFallbackMap.Count > 0 then
    Exit;

  if SameText(AExcludeLangCode, FALLBACK_LANGUAGE_CODE) then
    FallbackCode := DEFAULT_LANGUAGE_CODE
  else
    FallbackCode := FALLBACK_LANGUAGE_CODE;

  FallbackPath := ResolveLangFilePath(FallbackCode);
  if FileExists(FallbackPath) then
    LoadJsonIntoDict(FallbackPath, FFallbackMap, DummyCode, DummyName);
end;

function TLocalizationManager.LoadLanguage(const ALangCode: string;
  ANotify: Boolean): Boolean;
var
  Code, FilePath: string;
begin
  Code := LowerCase(Trim(ALangCode));
  if Code = '' then
    Code := DEFAULT_LANGUAGE_CODE;

  FilePath := ResolveLangFilePath(Code);
  Result := LoadFromFile(FilePath, False);

  { Jika bahasa pilihan gagal dimuat, coba bahasa fallback }
  if (not Result) and (Code <> FALLBACK_LANGUAGE_CODE) then
  begin
    Code := FALLBACK_LANGUAGE_CODE;
    FilePath := ResolveLangFilePath(Code);
    Result := LoadFromFile(FilePath, False);
  end;

  if Result then
  begin
    if FLanguageCode = '' then
      FLanguageCode := Code;
    EnsureFallbackLoaded(FLanguageCode);
    if ANotify then
      NotifyListeners;
  end;
end;

function TLocalizationManager.LoadFromFile(const AFilePath: string;
  ANotify: Boolean): Boolean;
var
  LoadedCode, LoadedName: string;
  TempDict: TStringDict;
begin
  TempDict := TStringDict.Create(256);
  try
    Result := LoadJsonIntoDict(AFilePath, TempDict, LoadedCode, LoadedName);
    if Result then
    begin
      FreeAndNil(FActiveMap);
      FActiveMap := TempDict;
      TempDict := nil;

      if LoadedCode <> '' then
        FLanguageCode := LowerCase(LoadedCode);
      if LoadedName <> '' then
        FLanguageName := LoadedName;
      FIsLoaded := True;

      if ANotify then
        NotifyListeners;
    end;
  finally
    TempDict.Free;
  end;
end;

function TLocalizationManager.GetText(const AKey: string;
  const ADefault: string): string;
begin
  if FActiveMap.TryGetValue(AKey, Result) then
    Exit;
  if FFallbackMap.TryGetValue(AKey, Result) then
    Exit;
  if ADefault <> '' then
    Result := ADefault
  else
    Result := AKey;
end;

function TLocalizationManager.GetTextFmt(const AKey: string;
  const AArgs: array of const; const ADefault: string): string;
var
  FmtStr: string;
begin
  FmtStr := GetText(AKey, ADefault);
  try
    Result := Format(FmtStr, AArgs);
  except
    on EConvertError do
      Result := FmtStr;
  end;
end;

function TLocalizationManager.HasKey(const AKey: string): Boolean;
begin
  Result := FActiveMap.ContainsKey(AKey) or FFallbackMap.ContainsKey(AKey);
end;

function TLocalizationManager.GetAvailableLanguages: TStringArray;
var
  SR: TSearchRec;
  SearchPath, NameOnly, Code: string;
  Count: Integer;
begin
  Result := nil;
  Count := 0;
  SearchPath := FBaseDir + REL_DIR_CONFIG + 'lang_*.json';
  if FindFirst(SearchPath, faAnyFile and not faDirectory, SR) = 0 then
  try
    repeat
      NameOnly := ChangeFileExt(SR.Name, '');
      if Pos('lang_', LowerCase(NameOnly)) = 1 then
      begin
        Code := LowerCase(Copy(NameOnly, 6, Length(NameOnly) - 5));
        if Code <> '' then
        begin
          SetLength(Result, Count + 1);
          Result[Count] := Code;
          Inc(Count);
        end;
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

procedure TLocalizationManager.Subscribe(AHandler: TNotifyEvent);
var
  I, Len: Integer;
begin
  if not Assigned(AHandler) then
    Exit;
  for I := 0 to High(FListeners) do
    if SameNotifyEvent(FListeners[I], AHandler) then
      Exit;

  Len := Length(FListeners);
  SetLength(FListeners, Len + 1);
  FListeners[Len] := AHandler;
end;

procedure TLocalizationManager.Unsubscribe(AHandler: TNotifyEvent);
var
  I, LastIdx: Integer;
begin
  if not Assigned(AHandler) then
    Exit;
  LastIdx := High(FListeners);
  for I := 0 to LastIdx do
    if SameNotifyEvent(FListeners[I], AHandler) then
    begin
      if I < LastIdx then
        FListeners[I] := FListeners[LastIdx];
      SetLength(FListeners, LastIdx);
      Exit;
    end;
end;

procedure TLocalizationManager.NotifyListeners;
var
  Snapshot: array of TNotifyEvent;
  I: Integer;
begin
  if Length(FListeners) = 0 then
    Exit;

  { Salin snapshot agar aman jika listener mengubah daftar langganan saat event berjalan }
  Snapshot := Copy(FListeners, 0, Length(FListeners));
  for I := 0 to High(Snapshot) do
    if Assigned(Snapshot[I]) then
      Snapshot[I](Self);
end;

function Loc: TLocalizationManager;
begin
  if GLocalizationManager = nil then
    GLocalizationManager := TLocalizationManager.Create;
  Result := GLocalizationManager;
end;

function Tr(const AKey: string; const ADefault: string): string;
begin
  Result := Loc.GetText(AKey, ADefault);
end;

function TrFmt(const AKey: string; const AArgs: array of const;
  const ADefault: string): string;
begin
  Result := Loc.GetTextFmt(AKey, AArgs, ADefault);
end;

finalization
  FreeAndNil(GLocalizationManager);

end.

