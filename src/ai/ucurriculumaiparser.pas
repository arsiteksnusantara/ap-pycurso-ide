unit uCurriculumAiParser;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts,
  uAppTypes;

type
  { Parser respons JSON dari LLM untuk fitur Generator Kurikulum AI.
    Tahan terhadap blok <think>, pagar markdown ```json, serta variasi minor
    format tipe data yang umum dihasilkan model lokal maupun cloud. }
  TCurriculumAiParser = class
  public
    { Menghapus blok penalaran <think>...</think> jika model menyertakannya. }
    class function StripThinkingBlocks(const ARawText: string): string;

    { Mengekstrak blok JSON pertama yang seimbang ({...} atau [...]) dari teks mentah AI. }
    class function ExtractJsonPayload(const ARawText: string;
      out AJsonText: string): Boolean;

    { Mengembalikan template config_json valid sesuai jenis kasus uji. }
    class function BuildDefaultTestConfigJson(AType: TTestType): string;

    { Mengurai respons mentah AI sesuai cakupan (Full / Chapter / Lesson / TestCases). }
    class function ParseResponse(const ARawText: string;
      AScope: TCurriculumGenScope;
      const AParentId: string = ''): TAiCurriculumParseResult;
  end;

implementation

uses
  fpjson,
  jsonparser;

function ClampInt(AValue, AMin, AMax: Integer): Integer; inline;
begin
  if AValue < AMin then
    Result := AMin
  else if AValue > AMax then
    Result := AMax
  else
    Result := AValue;
end;

function ClampDouble(AValue, AMin, AMax: Double): Double; inline;
begin
  if AValue < AMin then
    Result := AMin
  else if AValue > AMax then
    Result := AMax
  else
    Result := AValue;
end;

function MakeSlug(const ARaw, APrefix: string;
  AMaxLen: Integer = MAX_CURR_ID_LENGTH): string;
var
  Src: string;
  I: Integer;
  C: Char;
  LastUnderscore: Boolean;
begin
  Src := LowerCase(Trim(ARaw));
  Result := '';
  LastUnderscore := False;

  for I := 1 to Length(Src) do
  begin
    C := Src[I];
    if C in ['a'..'z', '0'..'9'] then
    begin
      Result := Result + C;
      LastUnderscore := False;
    end
    else if (C in ['_', '-', ' ']) and (not LastUnderscore) and (Length(Result) > 0) then
    begin
      Result := Result + '_';
      LastUnderscore := True;
    end;
  end;

  while (Length(Result) > 0) and (Result[Length(Result)] = '_') do
    Delete(Result, Length(Result), 1);

  if Result = '' then
    Result := APrefix + 'item'
  else if (APrefix <> '') and (Pos(APrefix, Result) <> 1) then
    Result := APrefix + Result;

  if (AMaxLen > 0) and (Length(Result) > AMaxLen) then
  begin
    SetLength(Result, AMaxLen);
    while (Length(Result) > 0) and (Result[Length(Result)] = '_') do
      Delete(Result, Length(Result), 1);
  end;
end;

function GetJsonStr(AObj: TJSONObject; const AKey: string;
  const ADefault: string = ''): string;
var
  Node: TJSONData;
begin
  Result := ADefault;
  if AObj = nil then
    Exit;
  Node := AObj.Find(AKey);
  if (Node = nil) or (Node.JSONType = jtNull) then
    Exit;
  if Node.JSONType = jtString then
    Result := Node.AsString
  else if Node.JSONType in [jtNumber, jtBoolean] then
    Result := Node.AsString;
end;

function GetJsonInt(AObj: TJSONObject; const AKey: string;
  ADefault: Integer = 0): Integer;
var
  Node: TJSONData;
begin
  Result := ADefault;
  if AObj = nil then
    Exit;
  Node := AObj.Find(AKey);
  if (Node = nil) or (Node.JSONType = jtNull) then
    Exit;
  if Node.JSONType = jtNumber then
    Result := Node.AsInteger
  else if Node.JSONType = jtString then
    TryStrToInt(Trim(Node.AsString), Result);
end;

function GetJsonFloat(AObj: TJSONObject; const AKey: string;
  ADefault: Double = 0.0): Double;
var
  Node: TJSONData;
  FS: TFormatSettings;
begin
  Result := ADefault;
  if AObj = nil then
    Exit;
  Node := AObj.Find(AKey);
  if (Node = nil) or (Node.JSONType = jtNull) then
    Exit;
  if Node.JSONType = jtNumber then
    Result := Node.AsFloat
  else if Node.JSONType = jtString then
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    TryStrToFloat(Trim(Node.AsString), Result, FS);
  end;
end;

function GetJsonBool(AObj: TJSONObject; const AKey: string;
  ADefault: Boolean = False): Boolean;
var
  Node: TJSONData;
  S: string;
begin
  Result := ADefault;
  if AObj = nil then
    Exit;
  Node := AObj.Find(AKey);
  if (Node = nil) or (Node.JSONType = jtNull) then
    Exit;
  case Node.JSONType of
    jtBoolean:
      Result := Node.AsBoolean;
    jtNumber:
      Result := Node.AsInteger <> 0;
    jtString:
      begin
        S := LowerCase(Trim(Node.AsString));
        if (S = 'true') or (S = '1') or (S = 'yes') then
          Result := True
        else if (S = 'false') or (S = '0') or (S = 'no') then
          Result := False;
      end;
  end;
end;

function IsValidJsonObjectOrArray(const AStr: string): Boolean;
var
  Parsed: TJSONData;
begin
  Result := False;
  if Trim(AStr) = '' then
    Exit;
  try
    Parsed := GetJSON(UTF8String(AStr), True);
    if Parsed <> nil then
    begin
      Result := Parsed.JSONType in [jtObject, jtArray];
      Parsed.Free;
    end;
  except
    Result := False;
  end;
end;

function FindBalancedJsonSpan(const AStr: string; AStartPos: SizeInt;
  out AEndPos: SizeInt): Boolean;
var
  OpenCh, CloseCh, C: Char;
  I, Depth, Len: SizeInt;
  InStr, Escaped: Boolean;
begin
  Result := False;
  AEndPos := 0;
  Len := Length(AStr);
  if (AStartPos < 1) or (AStartPos > Len) then
    Exit;

  OpenCh := AStr[AStartPos];
  if OpenCh = '{' then
    CloseCh := '}'
  else if OpenCh = '[' then
    CloseCh := ']'
  else
    Exit;

  Depth := 0;
  InStr := False;
  Escaped := False;

  for I := AStartPos to Len do
  begin
    C := AStr[I];
    if InStr then
    begin
      if Escaped then
        Escaped := False
      else if C = '\' then
        Escaped := True
      else if C = '"' then
        InStr := False;
    end
    else
    begin
      if C = '"' then
        InStr := True
      else if C = OpenCh then
        Inc(Depth)
      else if C = CloseCh then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          AEndPos := I;
          Exit(True);
        end;
      end;
    end;
  end;
end;

function ParseTestCasesArray(AArr: TJSONArray;
  const ALessonId: string): TTestCaseDefArray;
var
  I, OutIdx, LimitCount: Integer;
  TcObj: TJSONObject;
  CfgNode: TJSONData;
  TC: TTestCaseDef;
  CfgStr: string;
begin
  Result := nil;
  if (AArr = nil) or (AArr.Count = 0) then
    Exit;

  LimitCount := AArr.Count;
  if LimitCount > MAX_CURR_TESTS_PER_LESSON then
    LimitCount := MAX_CURR_TESTS_PER_LESSON;

  SetLength(Result, LimitCount);
  OutIdx := 0;

  for I := 0 to LimitCount - 1 do
  begin
    if AArr.Items[I].JSONType <> jtObject then
      Continue;
    TcObj := TJSONObject(AArr.Items[I]);

    InitDefaultTestCaseDef(TC, ALessonId, OutIdx + 1);
    TC.TestCaseId := Trim(GetJsonStr(TcObj, 'test_case_id', ''));
    if TC.TestCaseId = '' then
      TC.TestCaseId := Format('%s_%s%d', [ALessonId, CURR_ID_PREFIX_TEST, OutIdx + 1]);

    TC.Title := Trim(GetJsonStr(TcObj, 'title', ''));
    if TC.Title = '' then
      TC.Title := Format('Test Case %d', [OutIdx + 1]);

    TC.TestType := StrToTestType(GetJsonStr(TcObj, 'test_type', TEST_TYPE_OUTPUT_MATCH));
    TC.IsHidden := GetJsonBool(TcObj, 'is_hidden', False);
    TC.IsRequired := GetJsonBool(TcObj, 'is_required', True);
    TC.Weight := ClampInt(GetJsonInt(TcObj, 'weight', DEFAULT_CURR_TEST_WEIGHT),
      0, MAX_CURR_TEST_WEIGHT);

    TC.TimeoutMs := GetJsonInt(TcObj, 'timeout_ms', 0);
    if TC.TimeoutMs > 0 then
      TC.TimeoutMs := ClampInt(TC.TimeoutMs, MIN_TEST_TIMEOUT_MS, MAX_TEST_TIMEOUT_MS)
    else
      TC.TimeoutMs := 0;

    TC.FailureHint := Trim(GetJsonStr(TcObj, 'failure_hint', ''));

    CfgNode := TcObj.Find('config_json');
    if CfgNode = nil then
      CfgNode := TcObj.Find('config');

    CfgStr := '';
    if CfgNode <> nil then
    begin
      if CfgNode.JSONType = jtString then
        CfgStr := Trim(CfgNode.AsString)
      else if CfgNode.JSONType in [jtObject, jtArray] then
        CfgStr := CfgNode.AsJSON;
    end;

    if IsValidJsonObjectOrArray(CfgStr) then
      TC.ConfigJson := CfgStr
    else
      TC.ConfigJson := TCurriculumAiParser.BuildDefaultTestConfigJson(TC.TestType);

    Result[OutIdx] := TC;
    Inc(OutIdx);
  end;

  SetLength(Result, OutIdx);
end;

function ParseHintsArray(AArr: TJSONArray;
  const ALessonId: string): TLessonHintArray;
var
  I, OutIdx, Lvl: Integer;
  HObj: TJSONObject;
  HText, HId: string;
  SeenLevels: array[1..3] of Boolean;
begin
  Result := nil;
  if (AArr = nil) or (AArr.Count = 0) then
    Exit;

  FillChar(SeenLevels, SizeOf(SeenLevels), 0);
  SetLength(Result, MAX_CURR_HINTS_PER_LESSON);
  OutIdx := 0;

  for I := 0 to AArr.Count - 1 do
  begin
    if OutIdx >= MAX_CURR_HINTS_PER_LESSON then
      Break;

    HText := '';
    HId := '';
    Lvl := OutIdx + 1;

    if AArr.Items[I].JSONType = jtObject then
    begin
      HObj := TJSONObject(AArr.Items[I]);
      HId := Trim(GetJsonStr(HObj, 'hint_id', ''));
      Lvl := ClampInt(GetJsonInt(HObj, 'hint_level', OutIdx + 1), 1, 3);
      HText := Trim(GetJsonStr(HObj, 'hint_text', ''));
      if HText = '' then
        HText := Trim(GetJsonStr(HObj, 'text', ''));
    end
    else if AArr.Items[I].JSONType = jtString then
      HText := Trim(AArr.Items[I].AsString);

    if (HText = '') or SeenLevels[Lvl] then
      Continue;

    SeenLevels[Lvl] := True;
    if HId = '' then
      HId := Format('%s_%s%d', [ALessonId, CURR_ID_PREFIX_HINT, Lvl]);

    Result[OutIdx].HintId := HId;
    Result[OutIdx].LessonId := ALessonId;
    Result[OutIdx].HintLevel := Lvl;
    Result[OutIdx].HintText := HText;
    Inc(OutIdx);
  end;

  SetLength(Result, OutIdx);
end;

function ParseLessonObject(ALesObj: TJSONObject; const AChapterId: string;
  AOrderIndex: Integer): TLessonDraft;
var
  LesId: string;
  HintsNode, TestsNode: TJSONData;
begin
  InitDefaultLessonDraft(Result, AChapterId, AOrderIndex);
  if ALesObj = nil then
    Exit;

  Result.Info.Title := Trim(GetJsonStr(ALesObj, 'title', ''));
  if Result.Info.Title = '' then
    Result.Info.Title := Format('Latihan %d', [AOrderIndex]);
  if Length(Result.Info.Title) > MAX_CURR_TITLE_LENGTH then
    Result.Info.Title := Copy(Result.Info.Title, 1, MAX_CURR_TITLE_LENGTH);

  LesId := Trim(GetJsonStr(ALesObj, 'lesson_id', ''));
  if LesId = '' then
  begin
    if AChapterId <> '' then
      LesId := Format('%s_%s%d', [AChapterId, CURR_ID_PREFIX_LESSON, AOrderIndex])
    else
      LesId := MakeSlug(Result.Info.Title, CURR_ID_PREFIX_LESSON, MAX_CURR_ID_LENGTH);
  end;
  if Length(LesId) > MAX_CURR_ID_LENGTH then
    LesId := Copy(LesId, 1, MAX_CURR_ID_LENGTH);

  Result.Info.LessonId := LesId;
  Result.Info.ChapterId := AChapterId;
  Result.Info.OrderIndex := GetJsonInt(ALesObj, 'order_index', AOrderIndex);
  Result.Info.LessonType := StrToLessonType(GetJsonStr(ALesObj, 'lesson_type', LESSON_TYPE_EXERCISE));
  Result.Info.InstructionMd := GetJsonStr(ALesObj, 'instruction_md', '');
  if Result.Info.InstructionMd = '' then
    Result.Info.InstructionMd := GetJsonStr(ALesObj, 'instruction', '');
  Result.Info.StarterCode := GetJsonStr(ALesObj, 'starter_code', '');
  Result.Info.SolutionCode := GetJsonStr(ALesObj, 'solution_code', '');
  Result.Info.DefaultTimeoutMs := ClampInt(
    GetJsonInt(ALesObj, 'default_timeout_ms', DEFAULT_TEST_TIMEOUT_MS),
    MIN_TEST_TIMEOUT_MS, MAX_TEST_TIMEOUT_MS
  );
  Result.Info.IsRequired := GetJsonBool(ALesObj, 'is_required', True);
  Result.Info.UnlockSolutionAfterAttempts :=
    GetJsonInt(ALesObj, 'unlock_solution_after_attempts', DEFAULT_CURR_UNLOCK_AFTER);
  if Result.Info.UnlockSolutionAfterAttempts < 0 then
    Result.Info.UnlockSolutionAfterAttempts := 0;

  HintsNode := ALesObj.Find('hints');
  if (HintsNode <> nil) and (HintsNode.JSONType = jtArray) then
    Result.Hints := ParseHintsArray(TJSONArray(HintsNode), LesId);

  TestsNode := ALesObj.Find('test_cases');
  if TestsNode = nil then
    TestsNode := ALesObj.Find('tests');
  if (TestsNode <> nil) and (TestsNode.JSONType = jtArray) then
    Result.TestCases := ParseTestCasesArray(TJSONArray(TestsNode), LesId);
end;

function ParseChapterObject(AChObj: TJSONObject; const ACurriculumId: string;
  AOrderIndex: Integer): TChapterDraft;
var
  ChId: string;
  Ratio: Double;
  LesNode: TJSONData;
  LesArr: TJSONArray;
  I, OutIdx, LimitCount: Integer;
begin
  InitDefaultChapterDraft(Result, ACurriculumId, AOrderIndex);
  if AChObj = nil then
    Exit;

  Result.Info.Title := Trim(GetJsonStr(AChObj, 'title', ''));
  if Result.Info.Title = '' then
    Result.Info.Title := Format('Bab %d', [AOrderIndex]);
  if Length(Result.Info.Title) > MAX_CURR_TITLE_LENGTH then
    Result.Info.Title := Copy(Result.Info.Title, 1, MAX_CURR_TITLE_LENGTH);

  ChId := Trim(GetJsonStr(AChObj, 'chapter_id', ''));
  if ChId = '' then
  begin
    if ACurriculumId <> '' then
      ChId := Format('%s_%s%d', [ACurriculumId, CURR_ID_PREFIX_CHAPTER, AOrderIndex])
    else
      ChId := MakeSlug(Result.Info.Title, CURR_ID_PREFIX_CHAPTER, MAX_CURR_ID_LENGTH);
  end;
  if Length(ChId) > MAX_CURR_ID_LENGTH then
    ChId := Copy(ChId, 1, MAX_CURR_ID_LENGTH);

  Result.Info.ChapterId := ChId;
  Result.Info.CurriculumId := ACurriculumId;
  Result.Info.OrderIndex := GetJsonInt(AChObj, 'order_index', AOrderIndex);
  Result.Info.Summary := Trim(GetJsonStr(AChObj, 'summary', ''));
  Result.Info.PrerequisiteChapterId := Trim(GetJsonStr(AChObj, 'prerequisite_chapter_id', ''));

  Ratio := GetJsonFloat(AChObj, 'min_pass_ratio', DEFAULT_CURR_MIN_PASS_RATIO);
  if (Ratio > 1.0) and (Ratio <= 100.0) then
    Ratio := Ratio / 100.0;
  Result.Info.MinPassRatio := ClampDouble(Ratio, 0.0, 1.0);

  LesNode := AChObj.Find('lessons');
  if (LesNode <> nil) and (LesNode.JSONType = jtArray) then
  begin
    LesArr := TJSONArray(LesNode);
    LimitCount := LesArr.Count;
    if LimitCount > MAX_CURR_LESSONS_PER_CH then
      LimitCount := MAX_CURR_LESSONS_PER_CH;

    SetLength(Result.Lessons, LimitCount);
    OutIdx := 0;
    for I := 0 to LimitCount - 1 do
    begin
      if LesArr.Items[I].JSONType <> jtObject then
        Continue;
      Result.Lessons[OutIdx] := ParseLessonObject(
        TJSONObject(LesArr.Items[I]), ChId, OutIdx + 1
      );
      Inc(OutIdx);
    end;
    SetLength(Result.Lessons, OutIdx);
  end;
end;

function ParseCurriculumObject(ACurrObj: TJSONObject;
  const APreferredId: string): TCurriculumBundle;
var
  CurrId: string;
  ChNode: TJSONData;
  ChArr: TJSONArray;
  I, OutIdx, LimitCount: Integer;
begin
  Result := Default(TCurriculumBundle);
  if ACurrObj = nil then
    Exit;

  InitDefaultCurriculumInfo(Result.Info, '');
  Result.Info.Title := Trim(GetJsonStr(ACurrObj, 'title', ''));
  if Result.Info.Title = '' then
    Result.Info.Title := 'Kurikulum Python AI';
  if Length(Result.Info.Title) > MAX_CURR_TITLE_LENGTH then
    Result.Info.Title := Copy(Result.Info.Title, 1, MAX_CURR_TITLE_LENGTH);

  CurrId := Trim(APreferredId);
  if CurrId = '' then
    CurrId := Trim(GetJsonStr(ACurrObj, 'curriculum_id', ''));
  if CurrId = '' then
    CurrId := MakeSlug(Result.Info.Title, CURR_ID_PREFIX_CUSTOM, MAX_CURR_ID_LENGTH)
  else
    CurrId := MakeSlug(CurrId, '', MAX_CURR_ID_LENGTH);

  Result.Info.CurriculumId := CurrId;
  Result.Info.Description := Trim(GetJsonStr(ACurrObj, 'description', ''));
  Result.Info.Version := Trim(GetJsonStr(ACurrObj, 'version', DEFAULT_CURR_VERSION));
  if Result.Info.Version = '' then
    Result.Info.Version := DEFAULT_CURR_VERSION;
  Result.Info.Author := Trim(GetJsonStr(ACurrObj, 'author', 'AI Curriculum Generator'));
  Result.Info.AccessPolicy := StrToAccessPolicy(GetJsonStr(ACurrObj, 'access_policy', ACCESS_FREE));

  ChNode := ACurrObj.Find('chapters');
  if (ChNode <> nil) and (ChNode.JSONType = jtArray) then
  begin
    ChArr := TJSONArray(ChNode);
    LimitCount := ChArr.Count;
    if LimitCount > MAX_CURR_CHAPTER_COUNT then
      LimitCount := MAX_CURR_CHAPTER_COUNT;

    SetLength(Result.Chapters, LimitCount);
    OutIdx := 0;
    for I := 0 to LimitCount - 1 do
    begin
      if ChArr.Items[I].JSONType <> jtObject then
        Continue;
      Result.Chapters[OutIdx] := ParseChapterObject(
        TJSONObject(ChArr.Items[I]), CurrId, OutIdx + 1
      );
      Inc(OutIdx);
    end;
    SetLength(Result.Chapters, OutIdx);
  end;
end;

{ TCurriculumAiParser }

class function TCurriculumAiParser.StripThinkingBlocks(
  const ARawText: string): string;
var
  LowerTxt: string;
  StartPos, EndPos: SizeInt;
begin
  Result := ARawText;
  while True do
  begin
    LowerTxt := LowerCase(Result);
    StartPos := Pos('<think>', LowerTxt);
    if StartPos <= 0 then
      Break;
    EndPos := Pos('</think>', LowerTxt, StartPos + 7);
    if EndPos > 0 then
      Delete(Result, StartPos, (EndPos + 8) - StartPos)
    else
    begin
      Delete(Result, StartPos, Length(Result) - StartPos + 1);
      Break;
    end;
  end;
  Result := Trim(Result);
end;

class function TCurriculumAiParser.ExtractJsonPayload(const ARawText: string;
  out AJsonText: string): Boolean;
var
  CleanText, Inner: string;
  FenceStart, LineEnd, FenceEnd, ObjPos, ArrPos, FirstPos, EndPos: SizeInt;
begin
  Result := False;
  AJsonText := '';

  CleanText := StripThinkingBlocks(ARawText);
  if CleanText = '' then
    Exit;

  { 1. Coba ekstrak dari blok pagar markdown ```json ... ``` atau ``` ... ``` }
  FenceStart := Pos('```', CleanText);
  while FenceStart > 0 do
  begin
    LineEnd := Pos(#10, CleanText, FenceStart + 3);
    if LineEnd <= 0 then
      Break;
    FenceEnd := Pos('```', CleanText, LineEnd + 1);
    if FenceEnd <= 0 then
      Break;

    Inner := Trim(Copy(CleanText, LineEnd + 1, FenceEnd - LineEnd - 1));
    if (Length(Inner) > 0) and (Inner[1] in ['{', '[']) then
    begin
      if FindBalancedJsonSpan(Inner, 1, EndPos) then
      begin
        AJsonText := Copy(Inner, 1, EndPos);
        Exit(True);
      end;
    end;

    FenceStart := Pos('```', CleanText, FenceEnd + 3);
  end;

  { 2. Cari rentang JSON seimbang pertama ({...} atau [...]) langsung pada teks }
  ObjPos := Pos('{', CleanText);
  ArrPos := Pos('[', CleanText);

  if (ObjPos > 0) and ((ArrPos <= 0) or (ObjPos < ArrPos)) then
    FirstPos := ObjPos
  else
    FirstPos := ArrPos;

  if (FirstPos > 0) and FindBalancedJsonSpan(CleanText, FirstPos, EndPos) then
  begin
    AJsonText := Copy(CleanText, FirstPos, EndPos - FirstPos + 1);
    Result := True;
  end;
end;

class function TCurriculumAiParser.BuildDefaultTestConfigJson(
  AType: TTestType): string;
begin
  case AType of
    ttIoSim:
      Result := '{"stdin_lines": [], "expected_stdout": "", "strip_trailing_whitespace": true}';
    ttUnitTest:
      Result := '{"function_name": "solve", "cases": [{"args": [], "expected": null}]}';
    ttAstCheck:
      Result := '{"required_nodes": [], "forbidden_nodes": []}';
  else
    Result := '{"expected_stdout": "", "strip_trailing_whitespace": true}';
  end;
end;

class function TCurriculumAiParser.ParseResponse(const ARawText: string;
  AScope: TCurriculumGenScope;
  const AParentId: string): TAiCurriculumParseResult;
var
  JsonStr: string;
  Parsed, Node, SubNode: TJSONData;
  RootObj, TargetObj: TJSONObject;
  Arr: TJSONArray;
begin
  Result := Default(TAiCurriculumParseResult);
  Result.Scope := AScope;

  if Length(ARawText) > MAX_CURR_AI_JSON_BYTES then
  begin
    Result.ErrorMessage := Format('Respons AI melebihi batas aman (%d KB).',
      [MAX_CURR_AI_JSON_BYTES div 1024]);
    Exit;
  end;

  if not ExtractJsonPayload(ARawText, JsonStr) then
  begin
    Result.ErrorMessage := 'Tidak ditemukan blok JSON valid pada respons AI.';
    Exit;
  end;

  Result.RawJson := JsonStr;

  try
    Parsed := GetJSON(UTF8String(JsonStr), True);
    if Parsed = nil then
    begin
      Result.ErrorMessage := 'Parser JSON mengembalikan hasil kosong.';
      Exit;
    end;

    try
      case AScope of
        cgsFullCurriculum:
          begin
            if Parsed.JSONType <> jtObject then
            begin
              Result.ErrorMessage := 'Root JSON kurikulum harus berupa objek.';
              Exit;
            end;
            RootObj := TJSONObject(Parsed);
            Node := RootObj.Find('curriculum');
            if (Node <> nil) and (Node.JSONType = jtObject) then
              TargetObj := TJSONObject(Node)
            else
              TargetObj := RootObj;

            Result.Curriculum := ParseCurriculumObject(TargetObj, AParentId);
            if Length(Result.Curriculum.Chapters) = 0 then
            begin
              Result.ErrorMessage := 'JSON kurikulum tidak memuat daftar bab (chapters).';
              Exit;
            end;
            Result.Success := True;
          end;

        cgsSingleChapter:
          begin
            if Parsed.JSONType <> jtObject then
            begin
              Result.ErrorMessage := 'Root JSON bab harus berupa objek.';
              Exit;
            end;
            RootObj := TJSONObject(Parsed);
            TargetObj := nil;

            Node := RootObj.Find('chapter');
            if (Node <> nil) and (Node.JSONType = jtObject) then
              TargetObj := TJSONObject(Node)
            else
            begin
              { Fallback jika AI mengembalikan struktur curriculum/chapters }
              Node := RootObj.Find('curriculum');
              if (Node <> nil) and (Node.JSONType = jtObject) then
                SubNode := TJSONObject(Node).Find('chapters')
              else
                SubNode := RootObj.Find('chapters');

              if (SubNode <> nil) and (SubNode.JSONType = jtArray) and
                 (TJSONArray(SubNode).Count > 0) and
                 (TJSONArray(SubNode).Items[0].JSONType = jtObject) then
                TargetObj := TJSONObject(TJSONArray(SubNode).Items[0])
              else
                TargetObj := RootObj;
            end;

            Result.Chapter := ParseChapterObject(TargetObj, AParentId, 1);
            if Length(Result.Chapter.Lessons) = 0 then
            begin
              Result.ErrorMessage := 'JSON bab tidak memuat daftar latihan (lessons).';
              Exit;
            end;
            Result.Success := True;
          end;

        cgsSingleLesson:
          begin
            if Parsed.JSONType <> jtObject then
            begin
              Result.ErrorMessage := 'Root JSON latihan harus berupa objek.';
              Exit;
            end;
            RootObj := TJSONObject(Parsed);
            TargetObj := nil;

            Node := RootObj.Find('lesson');
            if (Node <> nil) and (Node.JSONType = jtObject) then
              TargetObj := TJSONObject(Node)
            else
            begin
              SubNode := RootObj.Find('lessons');
              if (SubNode <> nil) and (SubNode.JSONType = jtArray) and
                 (TJSONArray(SubNode).Count > 0) and
                 (TJSONArray(SubNode).Items[0].JSONType = jtObject) then
                TargetObj := TJSONObject(TJSONArray(SubNode).Items[0])
              else
                TargetObj := RootObj;
            end;

            Result.Lesson := ParseLessonObject(TargetObj, AParentId, 1);
            if Trim(Result.Lesson.Info.Title) = '' then
            begin
              Result.ErrorMessage := 'JSON latihan tidak memuat judul latihan.';
              Exit;
            end;
            Result.Success := True;
          end;

        cgsLessonTests:
          begin
            Arr := nil;
            if Parsed.JSONType = jtArray then
              Arr := TJSONArray(Parsed)
            else if Parsed.JSONType = jtObject then
            begin
              RootObj := TJSONObject(Parsed);
              Node := RootObj.Find('test_cases');
              if Node = nil then
                Node := RootObj.Find('tests');
              if (Node = nil) and (RootObj.Find('lesson') <> nil) and
                 (RootObj.Find('lesson').JSONType = jtObject) then
                Node := TJSONObject(RootObj.Find('lesson')).Find('test_cases');

              if (Node <> nil) and (Node.JSONType = jtArray) then
                Arr := TJSONArray(Node);
            end;

            if Arr = nil then
            begin
              Result.ErrorMessage := 'JSON kasus uji tidak memuat array "test_cases".';
              Exit;
            end;

            Result.TestCases := ParseTestCasesArray(Arr, AParentId);
            if Length(Result.TestCases) = 0 then
            begin
              Result.ErrorMessage := 'Array "test_cases" tidak memuat kasus uji yang valid.';
              Exit;
            end;
            Result.Success := True;
          end;
      end;
    finally
      Parsed.Free;
    end;
  except
    on E: Exception do
    begin
      Result.Success := False;
      Result.ErrorMessage := 'Gagal mengurai JSON respons AI: ' + E.Message;
    end;
  end;
end;

end.
