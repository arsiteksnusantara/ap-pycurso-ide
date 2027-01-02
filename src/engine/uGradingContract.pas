unit uGradingContract;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts,
  uAppTypes;

type
  { Jalur workspace sementara terisolasi untuk satu sesi verifikasi atau trace. }
  TEphemeralWorkspace = record
    RequestId: string;
    RootDir: string;
    SandboxCwd: string;
    SourceFilePath: string;
  end;

  { Laporan terstruktur Tahap 0 (Pre-Flight: kompilasi statis & ast_check). }
  TPreflightReport = record
    SchemaVersion: Integer;
    RunToken: string;
    SyntaxOk: Boolean;
    Status: string;
    DurationMs: Integer;
    SummaryMessage: string;
    Traceback: string;
    Results: TTestCaseResultArray;
  end;

  { Kontrak protokol Host Lazarus <-> Python Test Harness:
    generator token acak 128-bit, workspace sementara, serialisasi paket tugas JSON,
    deserialisasi & validasi laporan JSON (grading & trace), sanitasi hidden test, dan agregasi skor. }
  TGradingContract = class
  public
    { Membangkitkan token acak kriptografis 128-bit (32 karakter heksadesimal). }
    class function GenerateRunTokenHex: string;

    { Membuat folder sementara %TEMP%\<Prefix>\<RequestId>\ beserta sandbox_cwd\ dan user_code.py. }
    class function CreateWorkspace(const AUserCode, APrefix: string;
      out AWorkspace: TEphemeralWorkspace; out AErrorMsg: string): Boolean; overload;
    class function CreateWorkspace(const AUserCode: string;
      out AWorkspace: TEphemeralWorkspace; out AErrorMsg: string): Boolean; overload;

    { Menghapus seluruh isi workspace sementara secara rekursif (termasuk berkas read-only). }
    class function CleanupWorkspace(const AWorkspace: TEphemeralWorkspace): Boolean;

    { Utilitas penulisan berkas teks UTF-8 tanpa BOM & pembentukan path langkah uji. }
    class function WriteTextUtf8NoBom(const AFilePath, AContent: string;
      out AErrorMsg: string): Boolean;
    class function GetStepTaskPath(const AWorkspace: TEphemeralWorkspace;
      AStepIndex: Integer): string; inline;
    class function GetStepReportPath(const AWorkspace: TEphemeralWorkspace;
      AStepIndex: Integer): string; inline;

    { Menyusun baris perintah Python hardened: -I -u -X utf8 -B. }
    class function BuildHarnessCommandLine(const APythonExe, AHarnessScript,
      AMode, ATaskPath, AReportPath: string): string;

    { Serialisasi paket tugas JSON (Host -> Harness). }
    class function BuildPreflightTaskJson(const ARunToken, ASourceFilePath: string;
      AMaxCaptureBytes: Integer; const ATestCases: TTestCaseDefArray): string;
    class function BuildSingleTestTaskJson(const ARunToken, ASourceFilePath: string;
      AMaxCaptureBytes: Integer; const ATestCase: TTestCaseDef): string;
    class function BuildTraceTaskJson(const ARunToken, ASourceFilePath: string;
      AMaxCaptureBytes, AMaxSteps: Integer;
      const AStdinLines: TStringArray): string;

    class function WritePreflightTaskFile(const AFilePath, ARunToken,
      ASourceFilePath: string; AMaxCaptureBytes: Integer;
      const ATestCases: TTestCaseDefArray; out AErrorMsg: string): Boolean;
    class function WriteSingleTestTaskFile(const AFilePath, ARunToken,
      ASourceFilePath: string; AMaxCaptureBytes: Integer;
      const ATestCase: TTestCaseDef; out AErrorMsg: string): Boolean;
    class function WriteTraceTaskFile(const AFilePath, ARunToken,
      ASourceFilePath: string; AMaxCaptureBytes, AMaxSteps: Integer;
      const AStdinLines: TStringArray; out AErrorMsg: string): Boolean;

    { Deserialisasi & validasi keamanan laporan JSON (Harness -> Host). }
    class function ParsePreflightReportFile(const AReportPath,
      AExpectedToken: string; const ATestCases: TTestCaseDefArray;
      out AReport: TPreflightReport; out AErrorMsg: string): Boolean;
    class function ParseSingleTestReportFile(const AReportPath,
      AExpectedToken: string; const ATestCase: TTestCaseDef;
      out AResult: TTestCaseResult; out AErrorMsg: string): Boolean;
    class function ParseTraceReportFile(const AReportPath,
      AExpectedToken: string; out AReport: TTraceReport;
      out AErrorMsg: string): Boolean;

    { Sanitasi final di sisi host & pembuatan hasil sintetis (timeout/crash/skipped/cancelled). }
    class procedure SanitizeTestResult(var AResult: TTestCaseResult;
      const ATestDef: TTestCaseDef);
    class function MakeSyntheticResult(const ATestDef: TTestCaseDef;
      AStatus: TTestResultStatus; ADurationMs: Integer;
      const ADiffMessage: string; const ATraceback: string = '';
      AOutputTruncated: Boolean = False): TTestCaseResult;

    { Agregasi skor tertimbang, status keseluruhan, dan ringkasan percobaan. }
    class function AggregateAttempt(const ALessonId, ASubmittedCode: string;
      const AResults: TTestCaseResultArray; ATotalExecutionMs: Integer;
      ASyntaxError, ACancelled: Boolean;
      const ASyntaxSummary: string = ''): TSubmissionAttempt;
  end;

implementation

uses
  Windows,
  Classes,
  fpjson,
  jsonparser;

const
  BCRYPT_USE_SYSTEM_PREFERRED_RNG = $00000002;
  HEX_CHARS: array[0..15] of AnsiChar = '0123456789abcdef';

function BCryptGenRandom(hAlgorithm: Pointer; pbBuffer: PByte;
  cbBuffer: ULONG; dwFlags: ULONG): LongInt; stdcall;
  external 'bcrypt.dll' name 'BCryptGenRandom';

function CurrentUtcIso8601: string;
var
  ST: TSystemTime;
begin
  GetSystemTime(ST);
  Result := Format('%.4d-%.2d-%.2dT%.2d:%.2d:%.2dZ',
    [ST.wYear, ST.wMonth, ST.wDay, ST.wHour, ST.wMinute, ST.wSecond]);
end;

function BytesToLowerHex(const ABytes: array of Byte): string;
var
  I, Len: Integer;
  B: Byte;
begin
  Len := Length(ABytes);
  SetLength(Result, Len * 2);
  for I := 0 to Len - 1 do
  begin
    B := ABytes[I];
    Result[I * 2 + 1] := Char(HEX_CHARS[B shr 4]);
    Result[I * 2 + 2] := Char(HEX_CHARS[B and $0F]);
  end;
end;

function ConstantTimeEquals(const A, B: string): Boolean;
var
  I, Diff: Integer;
begin
  if Length(A) <> Length(B) then
    Exit(False);
  Diff := 0;
  for I := 1 to Length(A) do
    Diff := Diff or (Ord(A[I]) xor Ord(B[I]));
  Result := Diff = 0;
end;

function GetWindowsTempDir: string;
var
  Buf: array[0..MAX_PATH] of WideChar;
  Len: DWORD;
begin
  Len := GetTempPathW(MAX_PATH, @Buf[0]);
  if (Len > 0) and (Len <= MAX_PATH) then
    Result := IncludeTrailingPathDelimiter(UTF8Encode(UnicodeString(PWideChar(@Buf[0]))))
  else
    Result := IncludeTrailingPathDelimiter(GetTempDir(False));
end;

function RemoveDirectoryRecursiveW(const ADirPath: string): Boolean;
var
  SearchPath, FullEntry: UnicodeString;
  FD: TWin32FindDataW;
  HFind: THandle;
  NameW: UnicodeString;
  Attrs: DWORD;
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
          if not RemoveDirectoryRecursiveW(UTF8Encode(FullEntry)) then
            Result := False;
        end
        else
        begin
          Attrs := FD.dwFileAttributes;
          if (Attrs and (FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_SYSTEM)) <> 0 then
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
  SetFileAttributesW(PWideChar(FullEntry), FILE_ATTRIBUTE_NORMAL);
  if not RemoveDirectoryW(PWideChar(FullEntry)) then
    Result := False;
end;

function ReadFileUtf8NoBom(const AFilePath: string; out AContent: RawByteString;
  out AErrorMsg: string): Boolean;
var
  FS: TFileStream;
  Len: Int64;
begin
  Result := False;
  AContent := '';
  AErrorMsg := '';

  if not FileExists(AFilePath) then
  begin
    AErrorMsg := 'Report file not found: ' + AFilePath;
    Exit;
  end;

  try
    FS := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyNone);
    try
      Len := FS.Size;
      if Len > 0 then
      begin
        SetLength(AContent, Len);
        FS.ReadBuffer(AContent[1], Len);
      end;
    finally
      FS.Free;
    end;

    if (Length(AContent) >= 3) and (Byte(AContent[1]) = $EF) and
       (Byte(AContent[2]) = $BB) and (Byte(AContent[3]) = $BF) then
      Delete(AContent, 1, 3);

    SetCodePage(AContent, CP_UTF8, False);
    Result := True;
  except
    on E: Exception do
    begin
      AErrorMsg := E.Message;
      Result := False;
    end;
  end;
end;

function ParseConfigJsonObject(const AConfigJson: string): TJSONObject;
var
  Parsed: TJSONData;
begin
  if Trim(AConfigJson) = '' then
    Exit(TJSONObject.Create);

  try
    Parsed := GetJSON(UTF8String(AConfigJson), True);
    if (Parsed <> nil) and (Parsed.JSONType = jtObject) then
      Result := TJSONObject(Parsed)
    else
    begin
      Parsed.Free;
      Result := TJSONObject.Create;
    end;
  except
    Result := TJSONObject.Create;
  end;
end;

function CreateTestCaseJsonObj(const ATestCase: TTestCaseDef): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('test_case_id', ATestCase.TestCaseId);
  Result.Add('test_type', TestTypeToStr(ATestCase.TestType));
  Result.Add('is_hidden', ATestCase.IsHidden);
  Result.Add('config', ParseConfigJsonObject(ATestCase.ConfigJson));
end;

function GetJsonNullableString(AObj: TJSONObject; const AKey: string): string;
var
  Item: TJSONData;
begin
  Result := '';
  if AObj = nil then
    Exit;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType <> jtNull) then
    Result := Item.AsString;
end;

function FindTestCaseDefById(const ATestCases: TTestCaseDefArray;
  const ATestCaseId: string; out ADef: TTestCaseDef): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(ATestCases) do
    if SameText(ATestCases[I].TestCaseId, ATestCaseId) then
    begin
      ADef := ATestCases[I];
      Exit(True);
    end;
  ADef := Default(TTestCaseDef);
  Result := False;
end;

procedure PopulateResultFromJsonObj(AObj: TJSONObject;
  const ATestDef: TTestCaseDef; out AResult: TTestCaseResult);
begin
  AResult := Default(TTestCaseResult);
  AResult.TestCaseId := ATestDef.TestCaseId;
  AResult.TestTitle := ATestDef.Title;
  AResult.TestType := ATestDef.TestType;
  AResult.IsHidden := ATestDef.IsHidden;
  AResult.IsRequired := ATestDef.IsRequired;
  AResult.Weight := ATestDef.Weight;

  AResult.Status := StrToTestResultStatus(AObj.Get('status', RES_ERROR));
  AResult.DurationMs := AObj.Get('duration_ms', 0);
  if AResult.DurationMs < 0 then
    AResult.DurationMs := 0;
  AResult.OutputTruncated := AObj.Get('output_truncated', False);
  AResult.ExpectedSnapshot := GetJsonNullableString(AObj, 'expected_display');
  AResult.ActualOutput := GetJsonNullableString(AObj, 'actual_display');
  AResult.DiffMessage := GetJsonNullableString(AObj, 'diff_message');
  AResult.ErrorTraceback := GetJsonNullableString(AObj, 'traceback');

  TGradingContract.SanitizeTestResult(AResult, ATestDef);
end;

procedure MarkChangedTraceVars(var ASteps: TTraceStepArray);
var
  I, J, K: Integer;
  SameScope, FoundPrev: Boolean;
begin
  for I := 0 to High(ASteps) do
  begin
    SameScope := (I > 0) and
      SameText(ASteps[I].FuncName, ASteps[I - 1].FuncName) and
      (Length(ASteps[I].CallStack) = Length(ASteps[I - 1].CallStack));

    for J := 0 to High(ASteps[I].Locals) do
    begin
      if not SameScope then
      begin
        ASteps[I].Locals[J].Changed := True;
        Continue;
      end;

      FoundPrev := False;
      for K := 0 to High(ASteps[I - 1].Locals) do
      begin
        if ASteps[I - 1].Locals[K].Name = ASteps[I].Locals[J].Name then
        begin
          FoundPrev := True;
          ASteps[I].Locals[J].Changed :=
            (ASteps[I - 1].Locals[K].ValueRepr <> ASteps[I].Locals[J].ValueRepr) or
            (ASteps[I - 1].Locals[K].TypeName <> ASteps[I].Locals[J].TypeName);
          Break;
        end;
      end;

      if not FoundPrev then
        ASteps[I].Locals[J].Changed := True;
    end;
  end;
end;

{ TGradingContract }

class function TGradingContract.GenerateRunTokenHex: string;
var
  Buf: array[0..RUN_TOKEN_BYTE_LEN - 1] of Byte;
  G: TGUID;
  Tick: QWord;
begin
  FillChar(Buf[0], SizeOf(Buf), 0);
  if BCryptGenRandom(nil, @Buf[0], SizeOf(Buf), BCRYPT_USE_SYSTEM_PREFERRED_RNG) < 0 then
  begin
    { Fallback deterministik-acak bila CNG RNG gagal }
    if CreateGUID(G) = 0 then
      Move(G, Buf[0], SizeOf(Buf))
    else
    begin
      Tick := GetTickCount64 xor QWord(GetCurrentProcessId);
      Move(Tick, Buf[0], SizeOf(Tick));
      Tick := Tick * QWord(6364136223846793005) + 1;
      Move(Tick, Buf[8], SizeOf(Tick));
    end;
  end;
  Result := BytesToLowerHex(Buf);
end;

class function TGradingContract.WriteTextUtf8NoBom(const AFilePath,
  AContent: string; out AErrorMsg: string): Boolean;
var
  DirPath: string;
  Utf8Data: UTF8String;
  FS: TFileStream;
begin
  Result := False;
  AErrorMsg := '';

  try
    DirPath := ExtractFileDir(AFilePath);
    if (DirPath <> '') and (not DirectoryExists(DirPath)) then
      ForceDirectories(DirPath);

    Utf8Data := UTF8String(AContent);
    FS := TFileStream.Create(AFilePath, fmCreate or fmShareDenyWrite);
    try
      if Length(Utf8Data) > 0 then
        FS.WriteBuffer(Utf8Data[1], Length(Utf8Data));
    finally
      FS.Free;
    end;
    Result := True;
  except
    on E: Exception do
    begin
      AErrorMsg := E.Message;
      Result := False;
    end;
  end;
end;

class function TGradingContract.CreateWorkspace(const AUserCode,
  APrefix: string; out AWorkspace: TEphemeralWorkspace;
  out AErrorMsg: string): Boolean;
var
  BaseTemp, PrefixName, ReqId, RootPath, SandboxPath, CodePath: string;
begin
  Result := False;
  AErrorMsg := '';
  AWorkspace := Default(TEphemeralWorkspace);

  PrefixName := Trim(APrefix);
  if PrefixName = '' then
    PrefixName := DEFAULT_TEMP_WS_PREFIX;

  ReqId := Copy(GenerateRunTokenHex, 1, 16);
  BaseTemp := GetWindowsTempDir + PrefixName + PathDelim;
  RootPath := BaseTemp + ReqId + PathDelim;
  SandboxPath := RootPath + EVAL_SANDBOX_DIR + PathDelim;
  CodePath := RootPath + EVAL_USER_CODE_FILE;

  if not ForceDirectories(SandboxPath) then
  begin
    AErrorMsg := 'Failed to create temporary evaluation workspace: ' + SandboxPath;
    Exit;
  end;

  if not WriteTextUtf8NoBom(CodePath, AUserCode, AErrorMsg) then
  begin
    RemoveDirectoryRecursiveW(RootPath);
    Exit;
  end;

  AWorkspace.RequestId := ReqId;
  AWorkspace.RootDir := RootPath;
  AWorkspace.SandboxCwd := SandboxPath;
  AWorkspace.SourceFilePath := CodePath;
  Result := True;
end;

class function TGradingContract.CreateWorkspace(const AUserCode: string;
  out AWorkspace: TEphemeralWorkspace; out AErrorMsg: string): Boolean;
begin
  Result := CreateWorkspace(AUserCode, DEFAULT_TEMP_WS_PREFIX, AWorkspace, AErrorMsg);
end;

class function TGradingContract.CleanupWorkspace(
  const AWorkspace: TEphemeralWorkspace): Boolean;
begin
  if Trim(AWorkspace.RootDir) = '' then
    Exit(True);
  Result := RemoveDirectoryRecursiveW(AWorkspace.RootDir);
end;

class function TGradingContract.GetStepTaskPath(
  const AWorkspace: TEphemeralWorkspace; AStepIndex: Integer): string;
begin
  Result := AWorkspace.RootDir + Format('task_%.2d.json', [AStepIndex]);
end;

class function TGradingContract.GetStepReportPath(
  const AWorkspace: TEphemeralWorkspace; AStepIndex: Integer): string;
begin
  Result := AWorkspace.RootDir + Format('result_%.2d.json', [AStepIndex]);
end;

class function TGradingContract.BuildHarnessCommandLine(const APythonExe,
  AHarnessScript, AMode, ATaskPath, AReportPath: string): string;
begin
  Result := Format('"%s" %s "%s" --mode %s --task "%s" --report "%s"',
    [APythonExe, PYTHON_HARDENED_FLAGS, AHarnessScript, AMode, ATaskPath, AReportPath]);
end;

class function TGradingContract.BuildPreflightTaskJson(const ARunToken,
  ASourceFilePath: string; AMaxCaptureBytes: Integer;
  const ATestCases: TTestCaseDefArray): string;
var
  RootObj: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
begin
  RootObj := TJSONObject.Create;
  try
    RootObj.Add('schema_version', HARNESS_SCHEMA_VERSION);
    RootObj.Add('run_token', ARunToken);
    RootObj.Add('mode', HARNESS_MODE_PREFLIGHT);
    RootObj.Add('source_file_path', ASourceFilePath);
    if AMaxCaptureBytes > 0 then
      RootObj.Add('max_capture_bytes', AMaxCaptureBytes)
    else
      RootObj.Add('max_capture_bytes', DEFAULT_MAX_CAPTURE_BYTES);

    Arr := TJSONArray.Create;
    for I := 0 to High(ATestCases) do
      Arr.Add(CreateTestCaseJsonObj(ATestCases[I]));
    RootObj.Add('test_cases', Arr);

    Result := RootObj.AsJSON;
  finally
    RootObj.Free;
  end;
end;

class function TGradingContract.BuildSingleTestTaskJson(const ARunToken,
  ASourceFilePath: string; AMaxCaptureBytes: Integer;
  const ATestCase: TTestCaseDef): string;
var
  RootObj: TJSONObject;
begin
  RootObj := TJSONObject.Create;
  try
    RootObj.Add('schema_version', HARNESS_SCHEMA_VERSION);
    RootObj.Add('run_token', ARunToken);
    RootObj.Add('mode', HARNESS_MODE_SINGLE_TEST);
    RootObj.Add('source_file_path', ASourceFilePath);
    if AMaxCaptureBytes > 0 then
      RootObj.Add('max_capture_bytes', AMaxCaptureBytes)
    else
      RootObj.Add('max_capture_bytes', DEFAULT_MAX_CAPTURE_BYTES);

    RootObj.Add('test_case', CreateTestCaseJsonObj(ATestCase));

    Result := RootObj.AsJSON;
  finally
    RootObj.Free;
  end;
end;

class function TGradingContract.BuildTraceTaskJson(const ARunToken,
  ASourceFilePath: string; AMaxCaptureBytes, AMaxSteps: Integer;
  const AStdinLines: TStringArray): string;
var
  RootObj: TJSONObject;
  StdinArr: TJSONArray;
  I, ClampedSteps: Integer;
begin
  ClampedSteps := AMaxSteps;
  if ClampedSteps < MIN_TRACE_MAX_STEPS then
    ClampedSteps := DEFAULT_TRACE_MAX_STEPS
  else if ClampedSteps > MAX_TRACE_MAX_STEPS then
    ClampedSteps := MAX_TRACE_MAX_STEPS;

  RootObj := TJSONObject.Create;
  try
    RootObj.Add('schema_version', HARNESS_SCHEMA_VERSION);
    RootObj.Add('run_token', ARunToken);
    RootObj.Add('mode', HARNESS_MODE_TRACE);
    RootObj.Add('source_file_path', ASourceFilePath);
    if AMaxCaptureBytes > 0 then
      RootObj.Add('max_capture_bytes', AMaxCaptureBytes)
    else
      RootObj.Add('max_capture_bytes', DEFAULT_MAX_CAPTURE_BYTES);
    RootObj.Add('max_steps', ClampedSteps);

    StdinArr := TJSONArray.Create;
    for I := 0 to High(AStdinLines) do
      StdinArr.Add(AStdinLines[I]);
    RootObj.Add('stdin_lines', StdinArr);

    Result := RootObj.AsJSON;
  finally
    RootObj.Free;
  end;
end;

class function TGradingContract.WritePreflightTaskFile(const AFilePath,
  ARunToken, ASourceFilePath: string; AMaxCaptureBytes: Integer;
  const ATestCases: TTestCaseDefArray; out AErrorMsg: string): Boolean;
var
  JsonStr: string;
begin
  JsonStr := BuildPreflightTaskJson(ARunToken, ASourceFilePath, AMaxCaptureBytes, ATestCases);
  Result := WriteTextUtf8NoBom(AFilePath, JsonStr, AErrorMsg);
end;

class function TGradingContract.WriteSingleTestTaskFile(const AFilePath,
  ARunToken, ASourceFilePath: string; AMaxCaptureBytes: Integer;
  const ATestCase: TTestCaseDef; out AErrorMsg: string): Boolean;
var
  JsonStr: string;
begin
  JsonStr := BuildSingleTestTaskJson(ARunToken, ASourceFilePath, AMaxCaptureBytes, ATestCase);
  Result := WriteTextUtf8NoBom(AFilePath, JsonStr, AErrorMsg);
end;

class function TGradingContract.WriteTraceTaskFile(const AFilePath, ARunToken,
  ASourceFilePath: string; AMaxCaptureBytes, AMaxSteps: Integer;
  const AStdinLines: TStringArray; out AErrorMsg: string): Boolean;
var
  JsonStr: string;
begin
  JsonStr := BuildTraceTaskJson(ARunToken, ASourceFilePath, AMaxCaptureBytes,
    AMaxSteps, AStdinLines);
  Result := WriteTextUtf8NoBom(AFilePath, JsonStr, AErrorMsg);
end;

class function TGradingContract.ParsePreflightReportFile(const AReportPath,
  AExpectedToken: string; const ATestCases: TTestCaseDefArray;
  out AReport: TPreflightReport; out AErrorMsg: string): Boolean;
var
  Raw: RawByteString;
  Parsed: TJSONData;
  RootObj, ItemObj: TJSONObject;
  Arr: TJSONArray;
  I, OutIdx: Integer;
  ItemTcId: string;
  Def: TTestCaseDef;
begin
  Result := False;
  AErrorMsg := '';
  AReport := Default(TPreflightReport);

  if not ReadFileUtf8NoBom(AReportPath, Raw, AErrorMsg) then
    Exit;

  try
    Parsed := GetJSON(Raw, True);
    if (Parsed = nil) or (Parsed.JSONType <> jtObject) then
    begin
      Parsed.Free;
      AErrorMsg := 'Invalid JSON root in preflight report.';
      Exit;
    end;

    try
      RootObj := TJSONObject(Parsed);
      AReport.SchemaVersion := RootObj.Get('schema_version', 0);
      if AReport.SchemaVersion <> HARNESS_SCHEMA_VERSION then
      begin
        AErrorMsg := Format('Unsupported harness schema_version: %d', [AReport.SchemaVersion]);
        Exit;
      end;

      AReport.RunToken := RootObj.Get('run_token', '');
      if not ConstantTimeEquals(AReport.RunToken, AExpectedToken) then
      begin
        AErrorMsg := 'Preflight report run_token mismatch.';
        Exit;
      end;

      AReport.Status := RootObj.Get('status', RES_ERROR);
      AReport.SyntaxOk := RootObj.Get('syntax_ok', False);
      AReport.DurationMs := RootObj.Get('duration_ms', 0);
      if AReport.DurationMs < 0 then
        AReport.DurationMs := 0;
      AReport.SummaryMessage := GetJsonNullableString(RootObj, 'summary_message');
      AReport.Traceback := GetJsonNullableString(RootObj, 'traceback');

      Arr := RootObj.Find('results', jtArray) as TJSONArray;
      if (Arr <> nil) and (Arr.Count > 0) then
      begin
        SetLength(AReport.Results, Arr.Count);
        OutIdx := 0;
        for I := 0 to Arr.Count - 1 do
        begin
          if Arr.Items[I].JSONType <> jtObject then
            Continue;
          ItemObj := TJSONObject(Arr.Items[I]);
          ItemTcId := ItemObj.Get('test_case_id', '');
          if not FindTestCaseDefById(ATestCases, ItemTcId, Def) then
          begin
            Def := Default(TTestCaseDef);
            Def.TestCaseId := ItemTcId;
            Def.Title := ItemTcId;
            Def.TestType := ttAstCheck;
            Def.IsRequired := True;
          end;

          PopulateResultFromJsonObj(ItemObj, Def, AReport.Results[OutIdx]);
          Inc(OutIdx);
        end;
        SetLength(AReport.Results, OutIdx);
      end;

      Result := True;
    finally
      Parsed.Free;
    end;
  except
    on E: Exception do
    begin
      AErrorMsg := E.Message;
      Result := False;
    end;
  end;
end;

class function TGradingContract.ParseSingleTestReportFile(const AReportPath,
  AExpectedToken: string; const ATestCase: TTestCaseDef;
  out AResult: TTestCaseResult; out AErrorMsg: string): Boolean;
var
  Raw: RawByteString;
  Parsed: TJSONData;
  RootObj: TJSONObject;
  SchemaVer: Integer;
  ReportToken, ReportTcId: string;
begin
  Result := False;
  AErrorMsg := '';
  AResult := Default(TTestCaseResult);

  if not ReadFileUtf8NoBom(AReportPath, Raw, AErrorMsg) then
    Exit;

  try
    Parsed := GetJSON(Raw, True);
    if (Parsed = nil) or (Parsed.JSONType <> jtObject) then
    begin
      Parsed.Free;
      AErrorMsg := 'Invalid JSON root in single test report.';
      Exit;
    end;

    try
      RootObj := TJSONObject(Parsed);
      SchemaVer := RootObj.Get('schema_version', 0);
      if SchemaVer <> HARNESS_SCHEMA_VERSION then
      begin
        AErrorMsg := Format('Unsupported harness schema_version: %d', [SchemaVer]);
        Exit;
      end;

      ReportToken := RootObj.Get('run_token', '');
      if not ConstantTimeEquals(ReportToken, AExpectedToken) then
      begin
        AErrorMsg := 'Single test report run_token mismatch.';
        Exit;
      end;

      ReportTcId := RootObj.Get('test_case_id', '');
      if (ReportTcId <> '') and (not SameText(ReportTcId, ATestCase.TestCaseId)) then
      begin
        AErrorMsg := Format('Test case ID mismatch: expected %s, got %s',
          [ATestCase.TestCaseId, ReportTcId]);
        Exit;
      end;

      PopulateResultFromJsonObj(RootObj, ATestCase, AResult);
      Result := True;
    finally
      Parsed.Free;
    end;
  except
    on E: Exception do
    begin
      AErrorMsg := E.Message;
      Result := False;
    end;
  end;
end;

class function TGradingContract.ParseTraceReportFile(const AReportPath,
  AExpectedToken: string; out AReport: TTraceReport;
  out AErrorMsg: string): Boolean;
var
  Raw: RawByteString;
  Parsed: TJSONData;
  RootObj, StepObj, VarObj: TJSONObject;
  StepsArr, LocalsArr, StackArr: TJSONArray;
  SchemaVer, I, J, OutStepIdx, OutVarIdx, OutStackIdx: Integer;
  ReportToken: string;
  StepRec: TTraceStep;
begin
  Result := False;
  AErrorMsg := '';
  AReport := Default(TTraceReport);

  if not ReadFileUtf8NoBom(AReportPath, Raw, AErrorMsg) then
    Exit;

  try
    Parsed := GetJSON(Raw, True);
    if (Parsed = nil) or (Parsed.JSONType <> jtObject) then
    begin
      Parsed.Free;
      AErrorMsg := 'Invalid JSON root in trace report.';
      Exit;
    end;

    try
      RootObj := TJSONObject(Parsed);
      SchemaVer := RootObj.Get('schema_version', 0);
      if SchemaVer <> HARNESS_SCHEMA_VERSION then
      begin
        AErrorMsg := Format('Unsupported harness schema_version: %d', [SchemaVer]);
        Exit;
      end;

      ReportToken := RootObj.Get('run_token', '');
      if not ConstantTimeEquals(ReportToken, AExpectedToken) then
      begin
        AErrorMsg := 'Trace report run_token mismatch.';
        Exit;
      end;

      AReport.Status := RootObj.Get('status', TRACE_STATUS_OK);
      AReport.DurationMs := RootObj.Get('duration_ms', Int64(0));
      if AReport.DurationMs < 0 then
        AReport.DurationMs := 0;
      AReport.Truncated := RootObj.Get('truncated', False);
      AReport.MaxSteps := RootObj.Get('max_steps', DEFAULT_TRACE_MAX_STEPS);
      AReport.StdOut := GetJsonNullableString(RootObj, 'stdout');
      AReport.StdErr := GetJsonNullableString(RootObj, 'stderr');
      AReport.ErrorMessage := GetJsonNullableString(RootObj, 'error_message');
      AReport.Traceback := GetJsonNullableString(RootObj, 'traceback');

      StepsArr := RootObj.Find('steps', jtArray) as TJSONArray;
      if (StepsArr <> nil) and (StepsArr.Count > 0) then
      begin
        SetLength(AReport.Steps, StepsArr.Count);
        OutStepIdx := 0;

        for I := 0 to StepsArr.Count - 1 do
        begin
          if StepsArr.Items[I].JSONType <> jtObject then
            Continue;

          StepObj := TJSONObject(StepsArr.Items[I]);
          StepRec := Default(TTraceStep);
          StepRec.Index := StepObj.Get('index', OutStepIdx);
          StepRec.EventKind := StrToTraceEvent(StepObj.Get('event', TRACE_EVT_LINE));
          StepRec.LineNo := StepObj.Get('line', 0);
          StepRec.FuncName := StepObj.Get('func_name', '<module>');
          StepRec.StdOutDelta := GetJsonNullableString(StepObj, 'stdout_delta');
          StepRec.ErrorMessage := GetJsonNullableString(StepObj, 'error');

          LocalsArr := StepObj.Find('locals', jtArray) as TJSONArray;
          if (LocalsArr <> nil) and (LocalsArr.Count > 0) then
          begin
            SetLength(StepRec.Locals, LocalsArr.Count);
            OutVarIdx := 0;
            for J := 0 to LocalsArr.Count - 1 do
            begin
              if LocalsArr.Items[J].JSONType <> jtObject then
                Continue;
              VarObj := TJSONObject(LocalsArr.Items[J]);
              StepRec.Locals[OutVarIdx].Name := VarObj.Get('name', '');
              StepRec.Locals[OutVarIdx].TypeName := VarObj.Get('type', '');
              StepRec.Locals[OutVarIdx].ValueRepr := VarObj.Get('value', '');
              StepRec.Locals[OutVarIdx].Changed := False;
              Inc(OutVarIdx);
            end;
            SetLength(StepRec.Locals, OutVarIdx);
          end;

          StackArr := StepObj.Find('stack', jtArray) as TJSONArray;
          if (StackArr <> nil) and (StackArr.Count > 0) then
          begin
            SetLength(StepRec.CallStack, StackArr.Count);
            OutStackIdx := 0;
            for J := 0 to StackArr.Count - 1 do
            begin
              if StackArr.Items[J].JSONType = jtString then
              begin
                StepRec.CallStack[OutStackIdx] := StackArr.Items[J].AsString;
                Inc(OutStackIdx);
              end;
            end;
            SetLength(StepRec.CallStack, OutStackIdx);
          end;

          AReport.Steps[OutStepIdx] := StepRec;
          Inc(OutStepIdx);
        end;

        SetLength(AReport.Steps, OutStepIdx);
        MarkChangedTraceVars(AReport.Steps);
      end;

      Result := True;
    finally
      Parsed.Free;
    end;
  except
    on E: Exception do
    begin
      AErrorMsg := E.Message;
      Result := False;
    end;
  end;
end;

class procedure TGradingContract.SanitizeTestResult(
  var AResult: TTestCaseResult; const ATestDef: TTestCaseDef);
begin
  AResult.TestCaseId := ATestDef.TestCaseId;
  AResult.TestTitle := ATestDef.Title;
  AResult.TestType := ATestDef.TestType;
  AResult.IsHidden := ATestDef.IsHidden;
  AResult.IsRequired := ATestDef.IsRequired;
  AResult.Weight := ATestDef.Weight;

  { Proteksi berlapis di sisi host untuk hidden test cases }
  if AResult.IsHidden then
  begin
    AResult.ExpectedSnapshot := '';
    AResult.ActualOutput := '';
    AResult.ErrorTraceback := '';
    if (AResult.Status <> trsPassed) and (Trim(ATestDef.FailureHint) <> '') then
      AResult.DiffMessage := ATestDef.FailureHint;
  end
  else if (AResult.Status = trsFailed) and (Trim(AResult.DiffMessage) = '') and
          (Trim(ATestDef.FailureHint) <> '') then
  begin
    AResult.DiffMessage := ATestDef.FailureHint;
  end;
end;

class function TGradingContract.MakeSyntheticResult(
  const ATestDef: TTestCaseDef; AStatus: TTestResultStatus;
  ADurationMs: Integer; const ADiffMessage: string; const ATraceback: string;
  AOutputTruncated: Boolean): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.TestCaseId := ATestDef.TestCaseId;
  Result.TestTitle := ATestDef.Title;
  Result.TestType := ATestDef.TestType;
  Result.IsHidden := ATestDef.IsHidden;
  Result.IsRequired := ATestDef.IsRequired;
  Result.Weight := ATestDef.Weight;
  Result.Status := AStatus;
  if ADurationMs < 0 then
    Result.DurationMs := 0
  else
    Result.DurationMs := ADurationMs;
  Result.OutputTruncated := AOutputTruncated;
  Result.DiffMessage := ADiffMessage;
  Result.ErrorTraceback := ATraceback;

  SanitizeTestResult(Result, ATestDef);
end;

class function TGradingContract.AggregateAttempt(const ALessonId,
  ASubmittedCode: string; const AResults: TTestCaseResultArray;
  ATotalExecutionMs: Integer; ASyntaxError, ACancelled: Boolean;
  const ASyntaxSummary: string): TSubmissionAttempt;
var
  I, TotalWeight, EarnedWeight: Integer;
  AllRequiredPassed, HasTimeout, HasError, HasFailed: Boolean;
begin
  Result := Default(TSubmissionAttempt);
  Result.LessonId := ALessonId;
  Result.SubmittedCode := ASubmittedCode;
  Result.TotalTests := Length(AResults);
  if ATotalExecutionMs < 0 then
    Result.ExecutionMs := 0
  else
    Result.ExecutionMs := ATotalExecutionMs;
  Result.CreatedAt := CurrentUtcIso8601;

  if Length(AResults) > 0 then
    Result.Results := Copy(AResults, 0, Length(AResults));

  TotalWeight := 0;
  EarnedWeight := 0;
  AllRequiredPassed := True;
  HasTimeout := False;
  HasError := False;
  HasFailed := False;

  for I := 0 to High(AResults) do
  begin
    Inc(TotalWeight, AResults[I].Weight);
    if AResults[I].Status = trsPassed then
    begin
      Inc(Result.PassedTests);
      Inc(EarnedWeight, AResults[I].Weight);
    end
    else
    begin
      if AResults[I].IsRequired then
        AllRequiredPassed := False;
      case AResults[I].Status of
        trsTimeout: HasTimeout := True;
        trsError:   HasError := True;
        trsFailed:  HasFailed := True;
      end;
    end;
  end;

  { Hitung skor 0..100 (prioritaskan bobot; fallback rasio jumlah tes jika total bobot 0) }
  if ACancelled or ASyntaxError then
    Result.Score := 0
  else if TotalWeight > 0 then
    Result.Score := Round((EarnedWeight * 100.0) / TotalWeight)
  else if Result.TotalTests > 0 then
    Result.Score := Round((Result.PassedTests * 100.0) / Result.TotalTests)
  else
    Result.Score := 100;

  if Result.Score < 0 then
    Result.Score := 0
  else if Result.Score > 100 then
    Result.Score := 100;

  { Tentukan overall_status berdasarkan hierarki prioritas }
  if ACancelled then
  begin
    Result.OverallStatus := asCancelled;
    Result.SummaryMessage := 'Evaluasi dibatalkan oleh pengguna.';
  end
  else if ASyntaxError then
  begin
    Result.OverallStatus := asSyntaxError;
    if Trim(ASyntaxSummary) <> '' then
      Result.SummaryMessage := ASyntaxSummary
    else
      Result.SummaryMessage := 'Terjadi SyntaxError pada kode Python.';
  end
  else if AllRequiredPassed and (not HasTimeout) and (not HasError) and
          ((Result.TotalTests = 0) or (Result.PassedTests = Result.TotalTests) or AllRequiredPassed) then
  begin
    Result.OverallStatus := asPassed;
    Result.SummaryMessage := Format('%d/%d test cases lulus (Skor: %d/100)',
      [Result.PassedTests, Result.TotalTests, Result.Score]);
  end
  else if HasTimeout and (not HasFailed) and (not HasError) then
  begin
    Result.OverallStatus := asTimeout;
    Result.SummaryMessage := Format('Timeout terjadi (%d/%d test cases lulus)',
      [Result.PassedTests, Result.TotalTests]);
  end
  else if HasError and (not HasFailed) then
  begin
    Result.OverallStatus := asRuntimeError;
    Result.SummaryMessage := Format('Runtime error terjadi (%d/%d test cases lulus)',
      [Result.PassedTests, Result.TotalTests]);
  end
  else
  begin
    Result.OverallStatus := asFailed;
    Result.SummaryMessage := Format('%d/%d test cases lulus (Skor: %d/100)',
      [Result.PassedTests, Result.TotalTests, Result.Score]);
  end;
end;

end.
