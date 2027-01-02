unit uCurriculumRepo;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts,
  uAppTypes,
  uDatabaseManager;

type
  { Repositori akses baca-tulis untuk kurikulum, bab, unit latihan, petunjuk statis,
    definisi test case, pohon navigasi gabungan lintas-database (ATTACH), serta
    ekspor/impor paket kurikulum JSON. }
  TCurriculumRepo = class
  private
    FDb: TDatabaseManager;
    FLastError: string;
    function GetDb: TDatabaseManager; inline;
    function ResolveEffectivePolicy(const ACurriculumId,
      AAccessPolicyOverride: string): TAppAccessPolicy;
    procedure ApplyPrerequisiteLocks(var AChapters: TChapterNavItemArray;
      APolicy: TAppAccessPolicy);
    function CurriculumIdExistsLocked(const ACurriculumId: string): Boolean;
  public
    constructor Create(ADb: TDatabaseManager = nil);

    { Katalog Kurikulum }
    function GetAllCurricula: TCurriculumInfoArray;
    function GetCurriculumById(const ACurriculumId: string;
      out AInfo: TCurriculumInfo): Boolean;
    function CurriculumExists(const ACurriculumId: string): Boolean;

    { Bab & Unit Latihan }
    function GetChaptersByCurriculum(const ACurriculumId: string): TChapterInfoArray;
    function GetChapterById(const AChapterId: string;
      out AInfo: TChapterInfo): Boolean;
    function GetLessonsByChapter(const AChapterId: string): TLessonInfoArray;
    function GetLessonById(const ALessonId: string;
      out AInfo: TLessonInfo): Boolean;
    function GetLessonCurriculumId(const ALessonId: string): string;
    function GetFirstLessonId(const ACurriculumId: string): string;
    function GetAdjacentLessonId(const ACurriculumId, ACurrentLessonId: string;
      ANext: Boolean): string;

    { Petunjuk Statis & Definisi Kasus Uji }
    function GetLessonHints(const ALessonId: string;
      AMaxLevel: Integer = 3): TLessonHintArray;
    function GetLessonHintByLevel(const ALessonId: string; ALevel: Integer;
      out AHint: TLessonHint): Boolean;
    function GetTestCasesByLesson(const ALessonId: string): TTestCaseDefArray;

    { Query JOIN tunggal lintas-database (curr.* + lesson_progress) untuk Panel Navigasi }
    function GetNavigationTree(const ACurriculumId: string;
      const AAccessPolicyOverride: string = ''): TChapterNavItemArray;

    { Ringkasan progres keseluruhan kurikulum untuk bilah progres Panel Kiri }
    function GetCurriculumProgressStats(const ACurriculumId: string;
      out ATotalRequired, APassedRequired: Integer): Boolean;

    { Editor Kurikulum: Pemuatan, Normalisasi, Validasi, & Penyimpanan Atomik }
    function LoadCurriculumBundle(const ACurriculumId: string;
      out ABundle: TCurriculumBundle): Boolean;
    procedure NormalizeCurriculumBundle(var ABundle: TCurriculumBundle);
    function ValidateCurriculumBundle(
      const ABundle: TCurriculumBundle): TCurriculumValidationResult;
    function SaveCurriculumBundle(const ABundle: TCurriculumBundle;
      ACreateBackup: Boolean = False): Boolean;
    function DeleteCurriculum(const ACurriculumId: string;
      ADeleteProgress: Boolean = True): Boolean;
    function DuplicateCurriculum(const ASourceCurriculumId, ANewTitle: string;
      out ANewCurriculumId: string): Boolean;

    { Utilitas ID & Re-Keying agar tidak bentrok antar-kurikulum }
    class function SanitizeSlugId(const ARaw, APrefix: string;
      AMaxLen: Integer = MAX_CURR_ID_LENGTH): string;
    function GenerateUniqueCurriculumId(const ATitleOrBase: string): string;
    class procedure ReKeyBundleIds(var ABundle: TCurriculumBundle;
      const ANewCurriculumId: string);

    { Ekspor & Impor Paket Kurikulum JSON }
    class function ExportBundleToJson(const ABundle: TCurriculumBundle): string;
    class function ImportBundleFromJson(const AJsonText: string;
      out ABundle: TCurriculumBundle; out AError: string): Boolean;
    function ExportCurriculumToFile(const ACurriculumId,
      AFilePath: string): Boolean;
    function ImportCurriculumFromFile(const AFilePath: string;
      AMode: TCurriculumImportMode; out AImportedCurriculumId: string): Boolean;

    property LastError: string read FLastError;
  end;

{ Akses singleton global repositori kurikulum. }
function CurriculumRepo: TCurriculumRepo;

implementation

uses
  Classes,
  DB,
  SQLDB,
  fpjson,
  jsonparser;

var
  GCurriculumRepo: TCurriculumRepo = nil;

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

function IsValidJsonString(const AStr: string): Boolean;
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
      Result := True;
      Parsed.Free;
    end;
  except
    Result := False;
  end;
end;

function ReadFileUtf8(const AFilePath: string; out AText: string): Boolean;
var
  FS: TFileStream;
  Raw: RawByteString;
  Len: Int64;
begin
  Result := False;
  AText := '';
  try
    FS := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyNone);
    try
      Len := FS.Size;
      if Len > 0 then
      begin
        SetLength(Raw, Len);
        FS.ReadBuffer(Raw[1], Len);
        if (Length(Raw) >= 3) and (Byte(Raw[1]) = $EF) and
           (Byte(Raw[2]) = $BB) and (Byte(Raw[3]) = $BF) then
          Delete(Raw, 1, 3);
        SetCodePage(Raw, CP_UTF8, False);
        AText := string(Raw);
      end;
    finally
      FS.Free;
    end;
    Result := True;
  except
    Result := False;
  end;
end;

function WriteFileUtf8NoBom(const AFilePath, AText: string): Boolean;
var
  DirPath: string;
  Utf8Data: UTF8String;
  FS: TFileStream;
begin
  Result := False;
  try
    DirPath := ExtractFileDir(AFilePath);
    if (DirPath <> '') and (not DirectoryExists(DirPath)) then
      ForceDirectories(DirPath);

    Utf8Data := UTF8String(AText);
    FS := TFileStream.Create(AFilePath, fmCreate or fmShareDenyWrite);
    try
      if Length(Utf8Data) > 0 then
        FS.WriteBuffer(Utf8Data[1], Length(Utf8Data));
    finally
      FS.Free;
    end;
    Result := True;
  except
    Result := False;
  end;
end;

{ TCurriculumRepo }

constructor TCurriculumRepo.Create(ADb: TDatabaseManager);
begin
  inherited Create;
  FDb := ADb;
  FLastError := '';
end;

function TCurriculumRepo.GetDb: TDatabaseManager;
begin
  if FDb <> nil then
    Result := FDb
  else
    Result := DbMgr;
end;

function TCurriculumRepo.CurriculumIdExistsLocked(
  const ACurriculumId: string): Boolean;
var
  Q: TSQLQuery;
begin
  Result := False;
  if Trim(ACurriculumId) = '' then
    Exit;

  Q := GetDb.CreateQuery(True);
  try
    Q.SQL.Text := 'SELECT 1 FROM curricula WHERE curriculum_id = :cid LIMIT 1;';
    Q.ParamByName('cid').AsString := ACurriculumId;
    Q.Open;
    Result := not Q.EOF;
  finally
    Q.Free;
  end;
end;

function TCurriculumRepo.GetAllCurricula: TCurriculumInfoArray;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  Count, Cap: Integer;
  Item: TCurriculumInfo;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT curriculum_id, title, description, version, author, ' +
        '       access_policy, created_at, updated_at ' +
        'FROM curricula ' +
        'ORDER BY title ASC;';
      Q.Open;

      Count := 0;
      Cap := 4;
      SetLength(Result, Cap);
      while not Q.EOF do
      begin
        if Count >= Cap then
        begin
          Cap := Cap * 2;
          SetLength(Result, Cap);
        end;

        Item := Default(TCurriculumInfo);
        Item.CurriculumId := Q.FieldByName('curriculum_id').AsString;
        Item.Title := Q.FieldByName('title').AsString;
        Item.Description := Q.FieldByName('description').AsString;
        Item.Version := Q.FieldByName('version').AsString;
        Item.Author := Q.FieldByName('author').AsString;
        Item.AccessPolicy := StrToAccessPolicy(Q.FieldByName('access_policy').AsString);
        Item.CreatedAt := Q.FieldByName('created_at').AsString;
        Item.UpdatedAt := Q.FieldByName('updated_at').AsString;

        Result[Count] := Item;
        Inc(Count);
        Q.Next;
      end;
      SetLength(Result, Count);
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetCurriculumById(const ACurriculumId: string;
  out AInfo: TCurriculumInfo): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  AInfo := Default(TCurriculumInfo);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ACurriculumId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT curriculum_id, title, description, version, author, ' +
        '       access_policy, created_at, updated_at ' +
        'FROM curricula ' +
        'WHERE curriculum_id = :curriculum_id;';
      Q.ParamByName('curriculum_id').AsString := ACurriculumId;
      Q.Open;

      if not Q.EOF then
      begin
        AInfo.CurriculumId := Q.FieldByName('curriculum_id').AsString;
        AInfo.Title := Q.FieldByName('title').AsString;
        AInfo.Description := Q.FieldByName('description').AsString;
        AInfo.Version := Q.FieldByName('version').AsString;
        AInfo.Author := Q.FieldByName('author').AsString;
        AInfo.AccessPolicy := StrToAccessPolicy(Q.FieldByName('access_policy').AsString);
        AInfo.CreatedAt := Q.FieldByName('created_at').AsString;
        AInfo.UpdatedAt := Q.FieldByName('updated_at').AsString;
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.CurriculumExists(const ACurriculumId: string): Boolean;
var
  Mgr: TDatabaseManager;
begin
  Result := False;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ACurriculumId) = '') then
    Exit;

  Mgr.Lock;
  try
    Result := CurriculumIdExistsLocked(Trim(ACurriculumId));
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetChaptersByCurriculum(
  const ACurriculumId: string): TChapterInfoArray;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  Count, Cap: Integer;
  Item: TChapterInfo;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ACurriculumId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT chapter_id, curriculum_id, order_index, title, summary, ' +
        '       COALESCE(prerequisite_chapter_id, '''') AS prerequisite_chapter_id, ' +
        '       min_pass_ratio ' +
        'FROM chapters ' +
        'WHERE curriculum_id = :curriculum_id ' +
        'ORDER BY order_index ASC;';
      Q.ParamByName('curriculum_id').AsString := ACurriculumId;
      Q.Open;

      Count := 0;
      Cap := 8;
      SetLength(Result, Cap);
      while not Q.EOF do
      begin
        if Count >= Cap then
        begin
          Cap := Cap * 2;
          SetLength(Result, Cap);
        end;

        Item := Default(TChapterInfo);
        Item.ChapterId := Q.FieldByName('chapter_id').AsString;
        Item.CurriculumId := Q.FieldByName('curriculum_id').AsString;
        Item.OrderIndex := Q.FieldByName('order_index').AsInteger;
        Item.Title := Q.FieldByName('title').AsString;
        Item.Summary := Q.FieldByName('summary').AsString;
        Item.PrerequisiteChapterId := Q.FieldByName('prerequisite_chapter_id').AsString;
        Item.MinPassRatio := Q.FieldByName('min_pass_ratio').AsFloat;

        Result[Count] := Item;
        Inc(Count);
        Q.Next;
      end;
      SetLength(Result, Count);
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetChapterById(const AChapterId: string;
  out AInfo: TChapterInfo): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  AInfo := Default(TChapterInfo);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(AChapterId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT chapter_id, curriculum_id, order_index, title, summary, ' +
        '       COALESCE(prerequisite_chapter_id, '''') AS prerequisite_chapter_id, ' +
        '       min_pass_ratio ' +
        'FROM chapters ' +
        'WHERE chapter_id = :chapter_id;';
      Q.ParamByName('chapter_id').AsString := AChapterId;
      Q.Open;

      if not Q.EOF then
      begin
        AInfo.ChapterId := Q.FieldByName('chapter_id').AsString;
        AInfo.CurriculumId := Q.FieldByName('curriculum_id').AsString;
        AInfo.OrderIndex := Q.FieldByName('order_index').AsInteger;
        AInfo.Title := Q.FieldByName('title').AsString;
        AInfo.Summary := Q.FieldByName('summary').AsString;
        AInfo.PrerequisiteChapterId := Q.FieldByName('prerequisite_chapter_id').AsString;
        AInfo.MinPassRatio := Q.FieldByName('min_pass_ratio').AsFloat;
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetLessonsByChapter(
  const AChapterId: string): TLessonInfoArray;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  Count, Cap: Integer;
  Item: TLessonInfo;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(AChapterId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT lesson_id, chapter_id, order_index, title, lesson_type, ' +
        '       instruction_md, starter_code, solution_code, ' +
        '       default_timeout_ms, is_required, unlock_solution_after_attempts ' +
        'FROM lessons ' +
        'WHERE chapter_id = :chapter_id ' +
        'ORDER BY order_index ASC;';
      Q.ParamByName('chapter_id').AsString := AChapterId;
      Q.Open;

      Count := 0;
      Cap := 8;
      SetLength(Result, Cap);
      while not Q.EOF do
      begin
        if Count >= Cap then
        begin
          Cap := Cap * 2;
          SetLength(Result, Cap);
        end;

        Item := Default(TLessonInfo);
        Item.LessonId := Q.FieldByName('lesson_id').AsString;
        Item.ChapterId := Q.FieldByName('chapter_id').AsString;
        Item.OrderIndex := Q.FieldByName('order_index').AsInteger;
        Item.Title := Q.FieldByName('title').AsString;
        Item.LessonType := StrToLessonType(Q.FieldByName('lesson_type').AsString);
        Item.InstructionMd := Q.FieldByName('instruction_md').AsString;
        Item.StarterCode := Q.FieldByName('starter_code').AsString;
        Item.SolutionCode := Q.FieldByName('solution_code').AsString;
        Item.DefaultTimeoutMs := Q.FieldByName('default_timeout_ms').AsInteger;
        Item.IsRequired := Q.FieldByName('is_required').AsInteger <> 0;
        Item.UnlockSolutionAfterAttempts := Q.FieldByName('unlock_solution_after_attempts').AsInteger;

        Result[Count] := Item;
        Inc(Count);
        Q.Next;
      end;
      SetLength(Result, Count);
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetLessonById(const ALessonId: string;
  out AInfo: TLessonInfo): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  AInfo := Default(TLessonInfo);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT lesson_id, chapter_id, order_index, title, lesson_type, ' +
        '       instruction_md, starter_code, solution_code, ' +
        '       default_timeout_ms, is_required, unlock_solution_after_attempts ' +
        'FROM lessons ' +
        'WHERE lesson_id = :lesson_id;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.Open;

      if not Q.EOF then
      begin
        AInfo.LessonId := Q.FieldByName('lesson_id').AsString;
        AInfo.ChapterId := Q.FieldByName('chapter_id').AsString;
        AInfo.OrderIndex := Q.FieldByName('order_index').AsInteger;
        AInfo.Title := Q.FieldByName('title').AsString;
        AInfo.LessonType := StrToLessonType(Q.FieldByName('lesson_type').AsString);
        AInfo.InstructionMd := Q.FieldByName('instruction_md').AsString;
        AInfo.StarterCode := Q.FieldByName('starter_code').AsString;
        AInfo.SolutionCode := Q.FieldByName('solution_code').AsString;
        AInfo.DefaultTimeoutMs := Q.FieldByName('default_timeout_ms').AsInteger;
        AInfo.IsRequired := Q.FieldByName('is_required').AsInteger <> 0;
        AInfo.UnlockSolutionAfterAttempts := Q.FieldByName('unlock_solution_after_attempts').AsInteger;
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetLessonCurriculumId(const ALessonId: string): string;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := '';
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT c.curriculum_id ' +
        'FROM lessons l ' +
        'INNER JOIN chapters c ON c.chapter_id = l.chapter_id ' +
        'WHERE l.lesson_id = :lesson_id;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.Open;
      if not Q.EOF then
        Result := Q.Fields[0].AsString;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetFirstLessonId(const ACurriculumId: string): string;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := '';
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ACurriculumId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT l.lesson_id ' +
        'FROM lessons l ' +
        'INNER JOIN chapters c ON c.chapter_id = l.chapter_id ' +
        'WHERE c.curriculum_id = :curriculum_id ' +
        'ORDER BY c.order_index ASC, l.order_index ASC ' +
        'LIMIT 1;';
      Q.ParamByName('curriculum_id').AsString := ACurriculumId;
      Q.Open;
      if not Q.EOF then
        Result := Q.Fields[0].AsString;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetAdjacentLessonId(const ACurriculumId,
  ACurrentLessonId: string; ANext: Boolean): string;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  PrevId, CurId: string;
  FoundCurrent: Boolean;
begin
  Result := '';
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or
     (Trim(ACurriculumId) = '') or (Trim(ACurrentLessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT l.lesson_id ' +
        'FROM lessons l ' +
        'INNER JOIN chapters c ON c.chapter_id = l.chapter_id ' +
        'WHERE c.curriculum_id = :curriculum_id ' +
        'ORDER BY c.order_index ASC, l.order_index ASC;';
      Q.ParamByName('curriculum_id').AsString := ACurriculumId;
      Q.Open;

      PrevId := '';
      FoundCurrent := False;
      while not Q.EOF do
      begin
        CurId := Q.Fields[0].AsString;
        if FoundCurrent then
          Exit(CurId);

        if SameText(CurId, ACurrentLessonId) then
        begin
          if not ANext then
            Exit(PrevId);
          FoundCurrent := True;
        end;

        PrevId := CurId;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetLessonHints(const ALessonId: string;
  AMaxLevel: Integer): TLessonHintArray;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  Count: Integer;
  Item: TLessonHint;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  if AMaxLevel < 1 then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT hint_id, lesson_id, hint_level, hint_text ' +
        'FROM lesson_hints ' +
        'WHERE lesson_id = :lesson_id AND hint_level <= :max_level ' +
        'ORDER BY hint_level ASC;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.ParamByName('max_level').AsInteger := AMaxLevel;
      Q.Open;

      Count := 0;
      SetLength(Result, 3);
      while not Q.EOF do
      begin
        if Count >= Length(Result) then
          SetLength(Result, Count + 3);
        Item.HintId := Q.FieldByName('hint_id').AsString;
        Item.LessonId := Q.FieldByName('lesson_id').AsString;
        Item.HintLevel := Q.FieldByName('hint_level').AsInteger;
        Item.HintText := Q.FieldByName('hint_text').AsString;
        Result[Count] := Item;
        Inc(Count);
        Q.Next;
      end;
      SetLength(Result, Count);
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetLessonHintByLevel(const ALessonId: string;
  ALevel: Integer; out AHint: TLessonHint): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  AHint := Default(TLessonHint);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT hint_id, lesson_id, hint_level, hint_text ' +
        'FROM lesson_hints ' +
        'WHERE lesson_id = :lesson_id AND hint_level = :hint_level;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.ParamByName('hint_level').AsInteger := ALevel;
      Q.Open;

      if not Q.EOF then
      begin
        AHint.HintId := Q.FieldByName('hint_id').AsString;
        AHint.LessonId := Q.FieldByName('lesson_id').AsString;
        AHint.HintLevel := Q.FieldByName('hint_level').AsInteger;
        AHint.HintText := Q.FieldByName('hint_text').AsString;
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.GetTestCasesByLesson(
  const ALessonId: string): TTestCaseDefArray;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  Count, Cap: Integer;
  Item: TTestCaseDef;
  TimeoutField: TField;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(True);
    try
      Q.SQL.Text :=
        'SELECT test_case_id, lesson_id, order_index, title, test_type, ' +
        '       is_hidden, is_required, weight, timeout_ms, failure_hint, config_json ' +
        'FROM test_cases ' +
        'WHERE lesson_id = :lesson_id ' +
        'ORDER BY order_index ASC;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.Open;

      TimeoutField := Q.FieldByName('timeout_ms');
      Count := 0;
      Cap := 8;
      SetLength(Result, Cap);
      while not Q.EOF do
      begin
        if Count >= Cap then
        begin
          Cap := Cap * 2;
          SetLength(Result, Cap);
        end;

        Item := Default(TTestCaseDef);
        Item.TestCaseId := Q.FieldByName('test_case_id').AsString;
        Item.LessonId := Q.FieldByName('lesson_id').AsString;
        Item.OrderIndex := Q.FieldByName('order_index').AsInteger;
        Item.Title := Q.FieldByName('title').AsString;
        Item.TestType := StrToTestType(Q.FieldByName('test_type').AsString);
        Item.IsHidden := Q.FieldByName('is_hidden').AsInteger <> 0;
        Item.IsRequired := Q.FieldByName('is_required').AsInteger <> 0;
        Item.Weight := Q.FieldByName('weight').AsInteger;
        if TimeoutField.IsNull then
          Item.TimeoutMs := 0
        else
          Item.TimeoutMs := TimeoutField.AsInteger;
        Item.FailureHint := Q.FieldByName('failure_hint').AsString;
        Item.ConfigJson := Q.FieldByName('config_json').AsString;

        Result[Count] := Item;
        Inc(Count);
        Q.Next;
      end;
      SetLength(Result, Count);
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TCurriculumRepo.ResolveEffectivePolicy(const ACurriculumId,
  AAccessPolicyOverride: string): TAppAccessPolicy;
var
  Info: TCurriculumInfo;
begin
  if Trim(AAccessPolicyOverride) <> '' then
    Exit(StrToAccessPolicy(AAccessPolicyOverride));

  if GetCurriculumById(ACurriculumId, Info) then
    Result := Info.AccessPolicy
  else
    Result := apFree;
end;

procedure TCurriculumRepo.ApplyPrerequisiteLocks(
  var AChapters: TChapterNavItemArray; APolicy: TAppAccessPolicy);
var
  I, J, K, PrereqIdx: Integer;
  Ratio: Double;
  Changed: Boolean;
begin
  if APolicy <> apPrerequisite then
    Exit;

  { Evaluasi berulang agar rantai prasyarat multi-bab selalu konsisten }
  repeat
    Changed := False;
    for I := 0 to High(AChapters) do
    begin
      if AChapters[I].IsLocked or (AChapters[I].PrerequisiteChapterId = '') then
        Continue;

      PrereqIdx := -1;
      for J := 0 to High(AChapters) do
        if SameText(AChapters[J].ChapterId, AChapters[I].PrerequisiteChapterId) then
        begin
          PrereqIdx := J;
          Break;
        end;

      if PrereqIdx < 0 then
        Continue;

      if AChapters[PrereqIdx].IsLocked then
      begin
        AChapters[I].IsLocked := True;
        Changed := True;
      end
      else if AChapters[PrereqIdx].TotalRequiredLessons > 0 then
      begin
        Ratio := AChapters[PrereqIdx].PassedRequiredLessons /
                 AChapters[PrereqIdx].TotalRequiredLessons;
        if Ratio + 1e-9 < AChapters[PrereqIdx].MinPassRatio then
        begin
          AChapters[I].IsLocked := True;
          Changed := True;
        end;
      end;
    end;
  until not Changed;

  for I := 0 to High(AChapters) do
    if AChapters[I].IsLocked then
      for K := 0 to High(AChapters[I].Lessons) do
        AChapters[I].Lessons[K].IsLocked := True;
end;

function TCurriculumRepo.GetNavigationTree(const ACurriculumId: string;
  const AAccessPolicyOverride: string): TChapterNavItemArray;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  Policy: TAppAccessPolicy;
  ChCount, ChCap, CurChIdx, LessonLen: Integer;
  CurChapterId, RowChapterId, RowLessonId: string;
  LessonItem: TLessonNavItem;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ACurriculumId) = '') then
    Exit;

  Policy := ResolveEffectivePolicy(ACurriculumId, AAccessPolicyOverride);

  Mgr.Lock;
  try
    { Koneksi utama (progress.db) dengan curriculum.db terpasang sebagai alias 'curr' }
    Q := Mgr.CreateQuery(False);
    try
      Q.SQL.Text :=
        'SELECT ' +
        '  c.chapter_id, c.curriculum_id, c.order_index AS ch_order, ' +
        '  c.title AS ch_title, c.summary AS ch_summary, ' +
        '  COALESCE(c.prerequisite_chapter_id, '''') AS prereq_id, ' +
        '  c.min_pass_ratio, ' +
        '  COALESCE(l.lesson_id, '''') AS lesson_id, ' +
        '  COALESCE(l.order_index, 0) AS l_order, ' +
        '  COALESCE(l.title, '''') AS l_title, ' +
        '  COALESCE(l.lesson_type, ''exercise'') AS lesson_type, ' +
        '  COALESCE(l.is_required, 1) AS is_required, ' +
        '  COALESCE(p.status, ''not_started'') AS prog_status, ' +
        '  COALESCE(p.best_score, 0) AS best_score, ' +
        '  COALESCE(p.attempts_count, 0) AS attempts_count ' +
        'FROM ' + DB_ATTACH_ALIAS + '.chapters c ' +
        'LEFT JOIN ' + DB_ATTACH_ALIAS + '.lessons l ON l.chapter_id = c.chapter_id ' +
        'LEFT JOIN lesson_progress p ON p.lesson_id = l.lesson_id ' +
        'WHERE c.curriculum_id = :curriculum_id ' +
        'ORDER BY c.order_index ASC, l.order_index ASC;';
      Q.ParamByName('curriculum_id').AsString := ACurriculumId;
      Q.Open;

      ChCount := 0;
      ChCap := 8;
      SetLength(Result, ChCap);
      CurChapterId := '';
      CurChIdx := -1;

      while not Q.EOF do
      begin
        RowChapterId := Q.FieldByName('chapter_id').AsString;
        if (CurChIdx < 0) or (not SameText(RowChapterId, CurChapterId)) then
        begin
          if ChCount >= ChCap then
          begin
            ChCap := ChCap * 2;
            SetLength(Result, ChCap);
          end;

          CurChIdx := ChCount;
          Inc(ChCount);
          CurChapterId := RowChapterId;

          Result[CurChIdx] := Default(TChapterNavItem);
          Result[CurChIdx].ChapterId := RowChapterId;
          Result[CurChIdx].CurriculumId := Q.FieldByName('curriculum_id').AsString;
          Result[CurChIdx].OrderIndex := Q.FieldByName('ch_order').AsInteger;
          Result[CurChIdx].Title := Q.FieldByName('ch_title').AsString;
          Result[CurChIdx].Summary := Q.FieldByName('ch_summary').AsString;
          Result[CurChIdx].PrerequisiteChapterId := Q.FieldByName('prereq_id').AsString;
          Result[CurChIdx].MinPassRatio := Q.FieldByName('min_pass_ratio').AsFloat;
          Result[CurChIdx].IsLocked := False;
        end;

        RowLessonId := Q.FieldByName('lesson_id').AsString;
        if RowLessonId <> '' then
        begin
          LessonItem := Default(TLessonNavItem);
          LessonItem.LessonId := RowLessonId;
          LessonItem.ChapterId := RowChapterId;
          LessonItem.OrderIndex := Q.FieldByName('l_order').AsInteger;
          LessonItem.Title := Q.FieldByName('l_title').AsString;
          LessonItem.LessonType := StrToLessonType(Q.FieldByName('lesson_type').AsString);
          LessonItem.IsRequired := Q.FieldByName('is_required').AsInteger <> 0;
          LessonItem.Status := StrToProgressStatus(Q.FieldByName('prog_status').AsString);
          LessonItem.BestScore := Q.FieldByName('best_score').AsInteger;
          LessonItem.AttemptsCount := Q.FieldByName('attempts_count').AsInteger;
          LessonItem.IsLocked := False;

          LessonLen := Length(Result[CurChIdx].Lessons);
          SetLength(Result[CurChIdx].Lessons, LessonLen + 1);
          Result[CurChIdx].Lessons[LessonLen] := LessonItem;

          if LessonItem.IsRequired then
          begin
            Inc(Result[CurChIdx].TotalRequiredLessons);
            if LessonItem.Status = lpsPassed then
              Inc(Result[CurChIdx].PassedRequiredLessons);
          end;
        end;

        Q.Next;
      end;

      SetLength(Result, ChCount);
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;

  ApplyPrerequisiteLocks(Result, Policy);
end;

function TCurriculumRepo.GetCurriculumProgressStats(const ACurriculumId: string;
  out ATotalRequired, APassedRequired: Integer): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  ATotalRequired := 0;
  APassedRequired := 0;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ACurriculumId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(False);
    try
      Q.SQL.Text :=
        'SELECT ' +
        '  COUNT(l.lesson_id) AS total_req, ' +
        '  COALESCE(SUM(CASE WHEN p.status = ''passed'' THEN 1 ELSE 0 END), 0) AS passed_req ' +
        'FROM ' + DB_ATTACH_ALIAS + '.lessons l ' +
        'INNER JOIN ' + DB_ATTACH_ALIAS + '.chapters c ON c.chapter_id = l.chapter_id ' +
        'LEFT JOIN lesson_progress p ON p.lesson_id = l.lesson_id ' +
        'WHERE c.curriculum_id = :curriculum_id AND l.is_required = 1;';
      Q.ParamByName('curriculum_id').AsString := ACurriculumId;
      Q.Open;

      if not Q.EOF then
      begin
        ATotalRequired := Q.FieldByName('total_req').AsInteger;
        APassedRequired := Q.FieldByName('passed_req').AsInteger;
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

{ ======================== Editor Kurikulum & Persistensi ======================== }

class function TCurriculumRepo.SanitizeSlugId(const ARaw, APrefix: string;
  AMaxLen: Integer): string;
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

function TCurriculumRepo.GenerateUniqueCurriculumId(
  const ATitleOrBase: string): string;
var
  BaseId, Candidate: string;
  Counter: Integer;
  Mgr: TDatabaseManager;
begin
  BaseId := SanitizeSlugId(ATitleOrBase, CURR_ID_PREFIX_CUSTOM, MAX_CURR_ID_LENGTH - 6);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) then
    Exit(BaseId);

  Mgr.Lock;
  try
    Candidate := BaseId;
    Counter := 2;
    while CurriculumIdExistsLocked(Candidate) do
    begin
      Candidate := BaseId + '_' + IntToStr(Counter);
      Inc(Counter);
    end;
    Result := Candidate;
  finally
    Mgr.Unlock;
  end;
end;

class procedure TCurriculumRepo.ReKeyBundleIds(var ABundle: TCurriculumBundle;
  const ANewCurriculumId: string);
var
  CurrId, OldChId, NewChId, NewLesId: string;
  OldChIds, NewChIds: array of string;
  I, J, K, M: Integer;
begin
  CurrId := SanitizeSlugId(ANewCurriculumId, '', MAX_CURR_ID_LENGTH);
  ABundle.Info.CurriculumId := CurrId;

  SetLength(OldChIds, Length(ABundle.Chapters));
  SetLength(NewChIds, Length(ABundle.Chapters));

  for I := 0 to High(ABundle.Chapters) do
  begin
    OldChIds[I] := ABundle.Chapters[I].Info.ChapterId;
    NewChId := Format('%s_%s%d', [CurrId, CURR_ID_PREFIX_CHAPTER, I + 1]);
    if Length(NewChId) > MAX_CURR_ID_LENGTH then
      NewChId := Copy(NewChId, 1, MAX_CURR_ID_LENGTH);
    NewChIds[I] := NewChId;

    ABundle.Chapters[I].Info.ChapterId := NewChId;
    ABundle.Chapters[I].Info.CurriculumId := CurrId;
    ABundle.Chapters[I].Info.OrderIndex := I + 1;
  end;

  { Perbarui referensi prerequisite_chapter_id berdasarkan peta ID bab baru }
  for I := 0 to High(ABundle.Chapters) do
  begin
    OldChId := Trim(ABundle.Chapters[I].Info.PrerequisiteChapterId);
    ABundle.Chapters[I].Info.PrerequisiteChapterId := '';
    if OldChId <> '' then
    begin
      for J := 0 to High(OldChIds) do
        if (J <> I) and SameText(OldChIds[J], OldChId) then
        begin
          ABundle.Chapters[I].Info.PrerequisiteChapterId := NewChIds[J];
          Break;
        end;
    end;

    for J := 0 to High(ABundle.Chapters[I].Lessons) do
    begin
      NewLesId := Format('%s_%s%d_%d', [CurrId, CURR_ID_PREFIX_LESSON, I + 1, J + 1]);
      if Length(NewLesId) > MAX_CURR_ID_LENGTH then
        NewLesId := Copy(NewLesId, 1, MAX_CURR_ID_LENGTH);

      ABundle.Chapters[I].Lessons[J].Info.LessonId := NewLesId;
      ABundle.Chapters[I].Lessons[J].Info.ChapterId := ABundle.Chapters[I].Info.ChapterId;
      ABundle.Chapters[I].Lessons[J].Info.OrderIndex := J + 1;

      for K := 0 to High(ABundle.Chapters[I].Lessons[J].Hints) do
      begin
        ABundle.Chapters[I].Lessons[J].Hints[K].LessonId := NewLesId;
        ABundle.Chapters[I].Lessons[J].Hints[K].HintId :=
          Format('%s_%s%d', [NewLesId, CURR_ID_PREFIX_HINT,
            ABundle.Chapters[I].Lessons[J].Hints[K].HintLevel]);
      end;

      for M := 0 to High(ABundle.Chapters[I].Lessons[J].TestCases) do
      begin
        ABundle.Chapters[I].Lessons[J].TestCases[M].LessonId := NewLesId;
        ABundle.Chapters[I].Lessons[J].TestCases[M].OrderIndex := M + 1;
        ABundle.Chapters[I].Lessons[J].TestCases[M].TestCaseId :=
          Format('%s_%s%d', [NewLesId, CURR_ID_PREFIX_TEST, M + 1]);
      end;
    end;
  end;
end;

function TCurriculumRepo.LoadCurriculumBundle(const ACurriculumId: string;
  out ABundle: TCurriculumBundle): Boolean;
var
  ChList: TChapterInfoArray;
  LesList: TLessonInfoArray;
  I, J: Integer;
begin
  Result := False;
  ABundle := Default(TCurriculumBundle);
  FLastError := '';

  if not GetCurriculumById(ACurriculumId, ABundle.Info) then
  begin
    FLastError := 'Curriculum not found: ' + ACurriculumId;
    Exit;
  end;

  ChList := GetChaptersByCurriculum(ACurriculumId);
  SetLength(ABundle.Chapters, Length(ChList));

  for I := 0 to High(ChList) do
  begin
    ABundle.Chapters[I].Info := ChList[I];
    LesList := GetLessonsByChapter(ChList[I].ChapterId);
    SetLength(ABundle.Chapters[I].Lessons, Length(LesList));

    for J := 0 to High(LesList) do
    begin
      ABundle.Chapters[I].Lessons[J].Info := LesList[J];
      ABundle.Chapters[I].Lessons[J].Hints := GetLessonHints(LesList[J].LessonId, MAX_CURR_HINTS_PER_LESSON);
      ABundle.Chapters[I].Lessons[J].TestCases := GetTestCasesByLesson(LesList[J].LessonId);
    end;
  end;

  Result := True;
end;

procedure TCurriculumRepo.NormalizeCurriculumBundle(
  var ABundle: TCurriculumBundle);
var
  I, J, K, M, LevelVal, ValidHintCount: Integer;
  CurrId, ChId, LesId, PrereqId: string;
  SeenLevels: array[1..3] of Boolean;
  CleanHints: TLessonHintArray;
  PrereqValid: Boolean;
begin
  ABundle.Info.Title := Trim(ABundle.Info.Title);
  if Length(ABundle.Info.Title) > MAX_CURR_TITLE_LENGTH then
    ABundle.Info.Title := Copy(ABundle.Info.Title, 1, MAX_CURR_TITLE_LENGTH);

  CurrId := Trim(ABundle.Info.CurriculumId);
  if CurrId = '' then
    CurrId := SanitizeSlugId(ABundle.Info.Title, CURR_ID_PREFIX_CUSTOM, MAX_CURR_ID_LENGTH)
  else
    CurrId := SanitizeSlugId(CurrId, '', MAX_CURR_ID_LENGTH);
  ABundle.Info.CurriculumId := CurrId;

  if Trim(ABundle.Info.Version) = '' then
    ABundle.Info.Version := DEFAULT_CURR_VERSION;

  for I := 0 to High(ABundle.Chapters) do
  begin
    ChId := Trim(ABundle.Chapters[I].Info.ChapterId);
    if ChId = '' then
      ChId := Format('%s_%s%d', [CurrId, CURR_ID_PREFIX_CHAPTER, I + 1]);
    ABundle.Chapters[I].Info.ChapterId := ChId;
    ABundle.Chapters[I].Info.CurriculumId := CurrId;
    ABundle.Chapters[I].Info.OrderIndex := I + 1;
    ABundle.Chapters[I].Info.Title := Trim(ABundle.Chapters[I].Info.Title);
    ABundle.Chapters[I].Info.MinPassRatio :=
      ClampDouble(ABundle.Chapters[I].Info.MinPassRatio, 0.0, 1.0);
  end;

  for I := 0 to High(ABundle.Chapters) do
  begin
    ChId := ABundle.Chapters[I].Info.ChapterId;

    { Pastikan prerequisite_chapter_id mengacu ke bab valid di kurikulum ini }
    PrereqId := Trim(ABundle.Chapters[I].Info.PrerequisiteChapterId);
    if PrereqId <> '' then
    begin
      PrereqValid := False;
      for J := 0 to High(ABundle.Chapters) do
        if (J <> I) and SameText(ABundle.Chapters[J].Info.ChapterId, PrereqId) then
        begin
          PrereqValid := True;
          ABundle.Chapters[I].Info.PrerequisiteChapterId := ABundle.Chapters[J].Info.ChapterId;
          Break;
        end;
      if not PrereqValid then
        ABundle.Chapters[I].Info.PrerequisiteChapterId := '';
    end;

    for J := 0 to High(ABundle.Chapters[I].Lessons) do
    begin
      LesId := Trim(ABundle.Chapters[I].Lessons[J].Info.LessonId);
      if LesId = '' then
        LesId := Format('%s_%s%d_%d', [CurrId, CURR_ID_PREFIX_LESSON, I + 1, J + 1]);

      ABundle.Chapters[I].Lessons[J].Info.LessonId := LesId;
      ABundle.Chapters[I].Lessons[J].Info.ChapterId := ChId;
      ABundle.Chapters[I].Lessons[J].Info.OrderIndex := J + 1;
      ABundle.Chapters[I].Lessons[J].Info.Title := Trim(ABundle.Chapters[I].Lessons[J].Info.Title);
      ABundle.Chapters[I].Lessons[J].Info.DefaultTimeoutMs :=
        ClampInt(ABundle.Chapters[I].Lessons[J].Info.DefaultTimeoutMs,
          MIN_TEST_TIMEOUT_MS, MAX_TEST_TIMEOUT_MS);
      if ABundle.Chapters[I].Lessons[J].Info.UnlockSolutionAfterAttempts < 0 then
        ABundle.Chapters[I].Lessons[J].Info.UnlockSolutionAfterAttempts := 0;

      { Normalisasi petunjuk: maksimal 3 level unik (1..3) dengan teks non-kosong }
      FillChar(SeenLevels, SizeOf(SeenLevels), 0);
      CleanHints := nil;
      ValidHintCount := 0;
      SetLength(CleanHints, MAX_CURR_HINTS_PER_LESSON);

      for K := 0 to High(ABundle.Chapters[I].Lessons[J].Hints) do
      begin
        if Trim(ABundle.Chapters[I].Lessons[J].Hints[K].HintText) = '' then
          Continue;
        LevelVal := ClampInt(ABundle.Chapters[I].Lessons[J].Hints[K].HintLevel, 1, 3);
        if SeenLevels[LevelVal] then
          Continue;
        SeenLevels[LevelVal] := True;

        CleanHints[ValidHintCount] := ABundle.Chapters[I].Lessons[J].Hints[K];
        CleanHints[ValidHintCount].LessonId := LesId;
        CleanHints[ValidHintCount].HintLevel := LevelVal;
        if Trim(CleanHints[ValidHintCount].HintId) = '' then
          CleanHints[ValidHintCount].HintId :=
            Format('%s_%s%d', [LesId, CURR_ID_PREFIX_HINT, LevelVal]);
        Inc(ValidHintCount);
      end;
      SetLength(CleanHints, ValidHintCount);
      ABundle.Chapters[I].Lessons[J].Hints := CleanHints;

      { Normalisasi kasus uji }
      for M := 0 to High(ABundle.Chapters[I].Lessons[J].TestCases) do
      begin
        if Trim(ABundle.Chapters[I].Lessons[J].TestCases[M].TestCaseId) = '' then
          ABundle.Chapters[I].Lessons[J].TestCases[M].TestCaseId :=
            Format('%s_%s%d', [LesId, CURR_ID_PREFIX_TEST, M + 1]);
        ABundle.Chapters[I].Lessons[J].TestCases[M].LessonId := LesId;
        ABundle.Chapters[I].Lessons[J].TestCases[M].OrderIndex := M + 1;
        ABundle.Chapters[I].Lessons[J].TestCases[M].Title :=
          Trim(ABundle.Chapters[I].Lessons[J].TestCases[M].Title);
        ABundle.Chapters[I].Lessons[J].TestCases[M].Weight :=
          ClampInt(ABundle.Chapters[I].Lessons[J].TestCases[M].Weight,
            0, MAX_CURR_TEST_WEIGHT);
        if ABundle.Chapters[I].Lessons[J].TestCases[M].TimeoutMs > 0 then
          ABundle.Chapters[I].Lessons[J].TestCases[M].TimeoutMs :=
            ClampInt(ABundle.Chapters[I].Lessons[J].TestCases[M].TimeoutMs,
              MIN_TEST_TIMEOUT_MS, MAX_TEST_TIMEOUT_MS)
        else
          ABundle.Chapters[I].Lessons[J].TestCases[M].TimeoutMs := 0;
        if Trim(ABundle.Chapters[I].Lessons[J].TestCases[M].ConfigJson) = '' then
          ABundle.Chapters[I].Lessons[J].TestCases[M].ConfigJson := '{}';
      end;
    end;
  end;
end;

function TCurriculumRepo.ValidateCurriculumBundle(
  const ABundle: TCurriculumBundle): TCurriculumValidationResult;
var
  ChIds, LesIds, TcIds: TStringList;
  I, J, M: Integer;
  Ch: TChapterDraft;
  Les: TLessonDraft;
  TC: TTestCaseDef;
begin
  Result := Default(TCurriculumValidationResult);

  if Trim(ABundle.Info.CurriculumId) = '' then
  begin
    Result.ErrorMessage := 'ID kurikulum tidak boleh kosong.';
    Exit;
  end;

  if Trim(ABundle.Info.Title) = '' then
  begin
    Result.ErrorMessage := 'Judul kurikulum tidak boleh kosong.';
    Exit;
  end;

  if Length(ABundle.Chapters) = 0 then
  begin
    Result.ErrorMessage := 'Kurikulum harus memiliki minimal satu bab.';
    Exit;
  end;

  ChIds := TStringList.Create;
  LesIds := TStringList.Create;
  TcIds := TStringList.Create;
  try
    ChIds.Sorted := True;
    ChIds.Duplicates := dupError;
    LesIds.Sorted := True;
    LesIds.Duplicates := dupError;
    TcIds.Sorted := True;
    TcIds.Duplicates := dupError;

    for I := 0 to High(ABundle.Chapters) do
    begin
      Ch := ABundle.Chapters[I];
      if Trim(Ch.Info.ChapterId) = '' then
      begin
        Result.ErrorMessage := Format('Bab #%d belum memiliki ID.', [I + 1]);
        Exit;
      end;
      if Trim(Ch.Info.Title) = '' then
      begin
        Result.ErrorMessage := Format('Judul Bab #%d tidak boleh kosong.', [I + 1]);
        Exit;
      end;

      try
        ChIds.Add(LowerCase(Trim(Ch.Info.ChapterId)));
      except
        Result.ErrorMessage := 'ID bab duplikat: ' + Ch.Info.ChapterId;
        Exit;
      end;

      if Length(Ch.Lessons) = 0 then
      begin
        if Result.WarningMessage <> '' then
          Result.WarningMessage := Result.WarningMessage + LineEnding;
        Result.WarningMessage := Result.WarningMessage +
          Format('Bab "%s" belum memiliki unit latihan.', [Ch.Info.Title]);
      end;

      for J := 0 to High(Ch.Lessons) do
      begin
        Les := Ch.Lessons[J];
        if Trim(Les.Info.LessonId) = '' then
        begin
          Result.ErrorMessage := Format('Latihan #%d pada bab "%s" belum memiliki ID.',
            [J + 1, Ch.Info.Title]);
          Exit;
        end;
        if Trim(Les.Info.Title) = '' then
        begin
          Result.ErrorMessage := Format('Judul latihan #%d pada bab "%s" tidak boleh kosong.',
            [J + 1, Ch.Info.Title]);
          Exit;
        end;

        try
          LesIds.Add(LowerCase(Trim(Les.Info.LessonId)));
        except
          Result.ErrorMessage := 'ID latihan duplikat: ' + Les.Info.LessonId;
          Exit;
        end;

        for M := 0 to High(Les.TestCases) do
        begin
          TC := Les.TestCases[M];
          if Trim(TC.TestCaseId) = '' then
          begin
            Result.ErrorMessage := Format('Kasus uji #%d pada latihan "%s" belum memiliki ID.',
              [M + 1, Les.Info.Title]);
            Exit;
          end;
          if Trim(TC.Title) = '' then
          begin
            Result.ErrorMessage := Format('Judul kasus uji #%d pada latihan "%s" tidak boleh kosong.',
              [M + 1, Les.Info.Title]);
            Exit;
          end;
          if not IsValidJsonString(TC.ConfigJson) then
          begin
            Result.ErrorMessage := Format('JSON konfigurasi tidak valid pada kasus uji "%s" (latihan "%s").',
              [TC.Title, Les.Info.Title]);
            Exit;
          end;

          try
            TcIds.Add(LowerCase(Trim(TC.TestCaseId)));
          except
            Result.ErrorMessage := 'ID kasus uji duplikat: ' + TC.TestCaseId;
            Exit;
          end;
        end;
      end;
    end;

    Result.IsValid := True;
  finally
    TcIds.Free;
    LesIds.Free;
    ChIds.Free;
  end;
end;

function TCurriculumRepo.SaveCurriculumBundle(const ABundle: TCurriculumBundle;
  ACreateBackup: Boolean): Boolean;
var
  Mgr: TDatabaseManager;
  Work: TCurriculumBundle;
  ValRes: TCurriculumValidationResult;
  Q: TSQLQuery;
  NowIso, CreatedIso, BackupPath: string;
  Existed: Boolean;
  I, J, K, M: Integer;
  Ch: TChapterDraft;
  Les: TLessonDraft;
  H: TLessonHint;
  TC: TTestCaseDef;
begin
  Result := False;
  FLastError := '';

  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) then
  begin
    FLastError := 'Database is not initialized.';
    Exit;
  end;

  Work := ABundle;
  NormalizeCurriculumBundle(Work);
  ValRes := ValidateCurriculumBundle(Work);
  if not ValRes.IsValid then
  begin
    FLastError := ValRes.ErrorMessage;
    Exit;
  end;

  if ACreateBackup then
    Mgr.BackupCurriculumDb(BackupPath);

  NowIso := NowUtcIso8601;
  CreatedIso := Trim(Work.Info.CreatedAt);
  if CreatedIso = '' then
    CreatedIso := NowIso;

  Mgr.Lock;
  try
    Existed := CurriculumIdExistsLocked(Work.Info.CurriculumId);
    Mgr.BeginTransaction(True);
    try
      Q := Mgr.CreateQuery(True);
      try
        { 1. Upsert baris curricula }
        Q.SQL.Text :=
          'INSERT INTO curricula (' +
          '  curriculum_id, title, description, version, author, ' +
          '  access_policy, created_at, updated_at' +
          ') VALUES (' +
          '  :cid, :title, :desc, :ver, :author, :policy, :created_at, :updated_at' +
          ') ON CONFLICT(curriculum_id) DO UPDATE SET ' +
          '  title = excluded.title,' +
          '  description = excluded.description,' +
          '  version = excluded.version,' +
          '  author = excluded.author,' +
          '  access_policy = excluded.access_policy,' +
          '  updated_at = excluded.updated_at;';
        Q.ParamByName('cid').AsString := Work.Info.CurriculumId;
        Q.ParamByName('title').AsString := Work.Info.Title;
        Q.ParamByName('desc').AsString := Work.Info.Description;
        Q.ParamByName('ver').AsString := Work.Info.Version;
        Q.ParamByName('author').AsString := Work.Info.Author;
        Q.ParamByName('policy').AsString := AccessPolicyToStr(Work.Info.AccessPolicy);
        Q.ParamByName('created_at').AsString := CreatedIso;
        Q.ParamByName('updated_at').AsString := NowIso;
        Q.ExecSQL;

        { 2. Hapus bab lama agar seluruh anak (lessons, hints, test_cases) tergantikan bersih via CASCADE }
        if Existed then
        begin
          Q.SQL.Text := 'DELETE FROM chapters WHERE curriculum_id = :cid;';
          Q.ParamByName('cid').AsString := Work.Info.CurriculumId;
          Q.ExecSQL;
        end;

        { 3. Sisipkan seluruh bab tahap 1 (prerequisite_chapter_id = NULL dahulu agar bebas urutan FK) }
        Q.SQL.Text :=
          'INSERT INTO chapters (' +
          '  chapter_id, curriculum_id, order_index, title, summary, ' +
          '  prerequisite_chapter_id, min_pass_ratio' +
          ') VALUES (' +
          '  :chid, :cid, :ord, :title, :summary, NULL, :ratio' +
          ');';
        for I := 0 to High(Work.Chapters) do
        begin
          Ch := Work.Chapters[I];
          Q.ParamByName('chid').AsString := Ch.Info.ChapterId;
          Q.ParamByName('cid').AsString := Work.Info.CurriculumId;
          Q.ParamByName('ord').AsInteger := Ch.Info.OrderIndex;
          Q.ParamByName('title').AsString := Ch.Info.Title;
          Q.ParamByName('summary').AsString := Ch.Info.Summary;
          Q.ParamByName('ratio').AsFloat := Ch.Info.MinPassRatio;
          Q.ExecSQL;
        end;

        { 4. Perbarui prerequisite_chapter_id tahap 2 }
        Q.SQL.Text :=
          'UPDATE chapters SET prerequisite_chapter_id = :prereq ' +
          'WHERE chapter_id = :chid;';
        for I := 0 to High(Work.Chapters) do
        begin
          Ch := Work.Chapters[I];
          if Trim(Ch.Info.PrerequisiteChapterId) <> '' then
          begin
            Q.ParamByName('prereq').AsString := Ch.Info.PrerequisiteChapterId;
            Q.ParamByName('chid').AsString := Ch.Info.ChapterId;
            Q.ExecSQL;
          end;
        end;

        { 5. Sisipkan seluruh unit latihan, petunjuk, dan kasus uji }
        for I := 0 to High(Work.Chapters) do
        begin
          Ch := Work.Chapters[I];
          for J := 0 to High(Ch.Lessons) do
          begin
            Les := Ch.Lessons[J];

            Q.SQL.Text :=
              'INSERT INTO lessons (' +
              '  lesson_id, chapter_id, order_index, title, lesson_type, ' +
              '  instruction_md, starter_code, solution_code, ' +
              '  default_timeout_ms, is_required, unlock_solution_after_attempts' +
              ') VALUES (' +
              '  :lid, :chid, :ord, :title, :ltype, :instr, :starter, :solution, ' +
              '  :timeout_ms, :is_req, :unlock_after' +
              ');';
            Q.ParamByName('lid').AsString := Les.Info.LessonId;
            Q.ParamByName('chid').AsString := Ch.Info.ChapterId;
            Q.ParamByName('ord').AsInteger := Les.Info.OrderIndex;
            Q.ParamByName('title').AsString := Les.Info.Title;
            Q.ParamByName('ltype').AsString := LessonTypeToStr(Les.Info.LessonType);
            Q.ParamByName('instr').AsString := Les.Info.InstructionMd;
            Q.ParamByName('starter').AsString := Les.Info.StarterCode;
            Q.ParamByName('solution').AsString := Les.Info.SolutionCode;
            Q.ParamByName('timeout_ms').AsInteger := Les.Info.DefaultTimeoutMs;
            if Les.Info.IsRequired then
              Q.ParamByName('is_req').AsInteger := 1
            else
              Q.ParamByName('is_req').AsInteger := 0;
            Q.ParamByName('unlock_after').AsInteger := Les.Info.UnlockSolutionAfterAttempts;
            Q.ExecSQL;

            if Length(Les.Hints) > 0 then
            begin
              Q.SQL.Text :=
                'INSERT INTO lesson_hints (hint_id, lesson_id, hint_level, hint_text) ' +
                'VALUES (:hid, :lid, :lvl, :htext);';
              for K := 0 to High(Les.Hints) do
              begin
                H := Les.Hints[K];
                Q.ParamByName('hid').AsString := H.HintId;
                Q.ParamByName('lid').AsString := Les.Info.LessonId;
                Q.ParamByName('lvl').AsInteger := H.HintLevel;
                Q.ParamByName('htext').AsString := H.HintText;
                Q.ExecSQL;
              end;
            end;

            if Length(Les.TestCases) > 0 then
            begin
              Q.SQL.Text :=
                'INSERT INTO test_cases (' +
                '  test_case_id, lesson_id, order_index, title, test_type, ' +
                '  is_hidden, is_required, weight, timeout_ms, failure_hint, config_json' +
                ') VALUES (' +
                '  :tcid, :lid, :ord, :title, :ttype, :hidden, :req, ' +
                '  :weight, :timeout_ms, :fhint, :cfg_json' +
                ');';
              for M := 0 to High(Les.TestCases) do
              begin
                TC := Les.TestCases[M];
                Q.ParamByName('tcid').AsString := TC.TestCaseId;
                Q.ParamByName('lid').AsString := Les.Info.LessonId;
                Q.ParamByName('ord').AsInteger := TC.OrderIndex;
                Q.ParamByName('title').AsString := TC.Title;
                Q.ParamByName('ttype').AsString := TestTypeToStr(TC.TestType);
                if TC.IsHidden then
                  Q.ParamByName('hidden').AsInteger := 1
                else
                  Q.ParamByName('hidden').AsInteger := 0;
                if TC.IsRequired then
                  Q.ParamByName('req').AsInteger := 1
                else
                  Q.ParamByName('req').AsInteger := 0;
                Q.ParamByName('weight').AsInteger := TC.Weight;
                if TC.TimeoutMs > 0 then
                  Q.ParamByName('timeout_ms').AsInteger := TC.TimeoutMs
                else
                  Q.ParamByName('timeout_ms').Clear;
                Q.ParamByName('fhint').AsString := TC.FailureHint;
                Q.ParamByName('cfg_json').AsString := TC.ConfigJson;
                Q.ExecSQL;
              end;
            end;
          end;
        end;
      finally
        Q.Free;
      end;

      Mgr.CommitTransaction(True);
      Result := True;
    except
      on E: Exception do
      begin
        Mgr.RollbackTransaction(True);
        FLastError := E.Message;
        Result := False;
      end;
    end;
  finally
    Mgr.Unlock;
  end;

  if Result then
  begin
    Mgr.CheckpointCurriculum;
    if Existed then
      Mgr.CleanupOrphanedProgress;
  end;
end;

function TCurriculumRepo.DeleteCurriculum(const ACurriculumId: string;
  ADeleteProgress: Boolean): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  CleanId: string;
begin
  Result := False;
  FLastError := '';
  CleanId := Trim(ACurriculumId);
  if CleanId = '' then
  begin
    FLastError := 'Curriculum ID is empty.';
    Exit;
  end;

  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) then
  begin
    FLastError := 'Database is not initialized.';
    Exit;
  end;

  Mgr.Lock;
  try
    Mgr.BeginTransaction(True);
    try
      Q := Mgr.CreateQuery(True);
      try
        Q.SQL.Text := 'DELETE FROM curricula WHERE curriculum_id = :cid;';
        Q.ParamByName('cid').AsString := CleanId;
        Q.ExecSQL;
      finally
        Q.Free;
      end;
      Mgr.CommitTransaction(True);
      Result := True;
    except
      on E: Exception do
      begin
        Mgr.RollbackTransaction(True);
        FLastError := E.Message;
        Result := False;
      end;
    end;
  finally
    Mgr.Unlock;
  end;

  if Result then
  begin
    Mgr.CheckpointCurriculum;
    if ADeleteProgress then
      Mgr.DeleteProgressForCurriculum(CleanId);
  end;
end;

function TCurriculumRepo.DuplicateCurriculum(const ASourceCurriculumId,
  ANewTitle: string; out ANewCurriculumId: string): Boolean;
var
  Bundle: TCurriculumBundle;
  TargetTitle: string;
begin
  Result := False;
  ANewCurriculumId := '';
  FLastError := '';

  if not LoadCurriculumBundle(ASourceCurriculumId, Bundle) then
    Exit;

  TargetTitle := Trim(ANewTitle);
  if TargetTitle = '' then
    TargetTitle := Bundle.Info.Title + ' (Copy)';

  ANewCurriculumId := GenerateUniqueCurriculumId(TargetTitle);
  Bundle.Info.Title := TargetTitle;
  Bundle.Info.CreatedAt := NowUtcIso8601;
  Bundle.Info.UpdatedAt := Bundle.Info.CreatedAt;
  ReKeyBundleIds(Bundle, ANewCurriculumId);

  Result := SaveCurriculumBundle(Bundle, False);
end;

{ ======================== Ekspor & Impor JSON ======================== }

class function TCurriculumRepo.ExportBundleToJson(
  const ABundle: TCurriculumBundle): string;
var
  RootObj, CurrObj, ChObj, LesObj, HObj, TcObj: TJSONObject;
  ChArr, LesArr, HArr, TcArr: TJSONArray;
  I, J, K, M: Integer;
  Ch: TChapterDraft;
  Les: TLessonDraft;
  H: TLessonHint;
  TC: TTestCaseDef;
begin
  RootObj := TJSONObject.Create;
  try
    RootObj.Add('schema_version', CURR_EXPORT_SCHEMA_VER);
    RootObj.Add('exported_at', NowUtcIso8601);

    CurrObj := TJSONObject.Create;
    CurrObj.Add('curriculum_id', ABundle.Info.CurriculumId);
    CurrObj.Add('title', ABundle.Info.Title);
    CurrObj.Add('description', ABundle.Info.Description);
    CurrObj.Add('version', ABundle.Info.Version);
    CurrObj.Add('author', ABundle.Info.Author);
    CurrObj.Add('access_policy', AccessPolicyToStr(ABundle.Info.AccessPolicy));

    ChArr := TJSONArray.Create;
    for I := 0 to High(ABundle.Chapters) do
    begin
      Ch := ABundle.Chapters[I];
      ChObj := TJSONObject.Create;
      ChObj.Add('chapter_id', Ch.Info.ChapterId);
      ChObj.Add('order_index', Ch.Info.OrderIndex);
      ChObj.Add('title', Ch.Info.Title);
      ChObj.Add('summary', Ch.Info.Summary);
      ChObj.Add('prerequisite_chapter_id', Ch.Info.PrerequisiteChapterId);
      ChObj.Add('min_pass_ratio', Ch.Info.MinPassRatio);

      LesArr := TJSONArray.Create;
      for J := 0 to High(Ch.Lessons) do
      begin
        Les := Ch.Lessons[J];
        LesObj := TJSONObject.Create;
        LesObj.Add('lesson_id', Les.Info.LessonId);
        LesObj.Add('order_index', Les.Info.OrderIndex);
        LesObj.Add('title', Les.Info.Title);
        LesObj.Add('lesson_type', LessonTypeToStr(Les.Info.LessonType));
        LesObj.Add('instruction_md', Les.Info.InstructionMd);
        LesObj.Add('starter_code', Les.Info.StarterCode);
        LesObj.Add('solution_code', Les.Info.SolutionCode);
        LesObj.Add('default_timeout_ms', Les.Info.DefaultTimeoutMs);
        LesObj.Add('is_required', Les.Info.IsRequired);
        LesObj.Add('unlock_solution_after_attempts', Les.Info.UnlockSolutionAfterAttempts);

        HArr := TJSONArray.Create;
        for K := 0 to High(Les.Hints) do
        begin
          H := Les.Hints[K];
          HObj := TJSONObject.Create;
          HObj.Add('hint_id', H.HintId);
          HObj.Add('hint_level', H.HintLevel);
          HObj.Add('hint_text', H.HintText);
          HArr.Add(HObj);
        end;
        LesObj.Add('hints', HArr);

        TcArr := TJSONArray.Create;
        for M := 0 to High(Les.TestCases) do
        begin
          TC := Les.TestCases[M];
          TcObj := TJSONObject.Create;
          TcObj.Add('test_case_id', TC.TestCaseId);
          TcObj.Add('order_index', TC.OrderIndex);
          TcObj.Add('title', TC.Title);
          TcObj.Add('test_type', TestTypeToStr(TC.TestType));
          TcObj.Add('is_hidden', TC.IsHidden);
          TcObj.Add('is_required', TC.IsRequired);
          TcObj.Add('weight', TC.Weight);
          TcObj.Add('timeout_ms', TC.TimeoutMs);
          TcObj.Add('failure_hint', TC.FailureHint);
          TcObj.Add('config_json', TC.ConfigJson);
          TcArr.Add(TcObj);
        end;
        LesObj.Add('test_cases', TcArr);
        LesArr.Add(LesObj);
      end;

      ChObj.Add('lessons', LesArr);
      ChArr.Add(ChObj);
    end;

    CurrObj.Add('chapters', ChArr);
    RootObj.Add('curriculum', CurrObj);
    Result := RootObj.FormatJSON([], 2);
  finally
    RootObj.Free;
  end;
end;

class function TCurriculumRepo.ImportBundleFromJson(const AJsonText: string;
  out ABundle: TCurriculumBundle; out AError: string): Boolean;
var
  Parsed, CfgNode: TJSONData;
  RootObj, CurrObj, ChObj, LesObj, HObj, TcObj: TJSONObject;
  ChArr, LesArr, HArr, TcArr: TJSONArray;
  I, J, K, M: Integer;
begin
  Result := False;
  ABundle := Default(TCurriculumBundle);
  AError := '';

  if Trim(AJsonText) = '' then
  begin
    AError := 'Konten JSON kosong.';
    Exit;
  end;

  try
    Parsed := GetJSON(UTF8String(AJsonText), True);
    if (Parsed = nil) or (Parsed.JSONType <> jtObject) then
    begin
      if Parsed <> nil then Parsed.Free;
      AError := 'Format JSON tidak valid (root bukan objek).';
      Exit;
    end;

    try
      RootObj := TJSONObject(Parsed);
      if (RootObj.Find('curriculum') <> nil) and
         (RootObj.Find('curriculum').JSONType = jtObject) then
        CurrObj := TJSONObject(RootObj.Find('curriculum'))
      else
        CurrObj := RootObj;

      InitDefaultCurriculumInfo(ABundle.Info, CurrObj.Get('curriculum_id', ''));
      ABundle.Info.Title := CurrObj.Get('title', '');
      ABundle.Info.Description := CurrObj.Get('description', '');
      ABundle.Info.Version := CurrObj.Get('version', DEFAULT_CURR_VERSION);
      ABundle.Info.Author := CurrObj.Get('author', '');
      ABundle.Info.AccessPolicy := StrToAccessPolicy(CurrObj.Get('access_policy', ACCESS_FREE));

      ChArr := CurrObj.Find('chapters', jtArray) as TJSONArray;
      if ChArr <> nil then
      begin
        SetLength(ABundle.Chapters, ChArr.Count);
        for I := 0 to ChArr.Count - 1 do
        begin
          if ChArr.Items[I].JSONType <> jtObject then
            Continue;
          ChObj := TJSONObject(ChArr.Items[I]);
          InitDefaultChapterDraft(ABundle.Chapters[I], ABundle.Info.CurriculumId, I + 1);
          ABundle.Chapters[I].Info.ChapterId := ChObj.Get('chapter_id', '');
          ABundle.Chapters[I].Info.OrderIndex := ChObj.Get('order_index', I + 1);
          ABundle.Chapters[I].Info.Title := ChObj.Get('title', '');
          ABundle.Chapters[I].Info.Summary := ChObj.Get('summary', '');
          ABundle.Chapters[I].Info.PrerequisiteChapterId := ChObj.Get('prerequisite_chapter_id', '');
          ABundle.Chapters[I].Info.MinPassRatio := ChObj.Get('min_pass_ratio', DEFAULT_CURR_MIN_PASS_RATIO);

          LesArr := ChObj.Find('lessons', jtArray) as TJSONArray;
          if LesArr <> nil then
          begin
            SetLength(ABundle.Chapters[I].Lessons, LesArr.Count);
            for J := 0 to LesArr.Count - 1 do
            begin
              if LesArr.Items[J].JSONType <> jtObject then
                Continue;
              LesObj := TJSONObject(LesArr.Items[J]);
              InitDefaultLessonDraft(ABundle.Chapters[I].Lessons[J],
                ABundle.Chapters[I].Info.ChapterId, J + 1);
              ABundle.Chapters[I].Lessons[J].Info.LessonId := LesObj.Get('lesson_id', '');
              ABundle.Chapters[I].Lessons[J].Info.OrderIndex := LesObj.Get('order_index', J + 1);
              ABundle.Chapters[I].Lessons[J].Info.Title := LesObj.Get('title', '');
              ABundle.Chapters[I].Lessons[J].Info.LessonType :=
                StrToLessonType(LesObj.Get('lesson_type', LESSON_TYPE_EXERCISE));
              ABundle.Chapters[I].Lessons[J].Info.InstructionMd := LesObj.Get('instruction_md', '');
              ABundle.Chapters[I].Lessons[J].Info.StarterCode := LesObj.Get('starter_code', '');
              ABundle.Chapters[I].Lessons[J].Info.SolutionCode := LesObj.Get('solution_code', '');
              ABundle.Chapters[I].Lessons[J].Info.DefaultTimeoutMs :=
                LesObj.Get('default_timeout_ms', DEFAULT_TEST_TIMEOUT_MS);
              ABundle.Chapters[I].Lessons[J].Info.IsRequired := LesObj.Get('is_required', True);
              ABundle.Chapters[I].Lessons[J].Info.UnlockSolutionAfterAttempts :=
                LesObj.Get('unlock_solution_after_attempts', DEFAULT_CURR_UNLOCK_AFTER);

              HArr := LesObj.Find('hints', jtArray) as TJSONArray;
              if HArr <> nil then
              begin
                SetLength(ABundle.Chapters[I].Lessons[J].Hints, HArr.Count);
                for K := 0 to HArr.Count - 1 do
                begin
                  if HArr.Items[K].JSONType <> jtObject then
                    Continue;
                  HObj := TJSONObject(HArr.Items[K]);
                  ABundle.Chapters[I].Lessons[J].Hints[K].HintId := HObj.Get('hint_id', '');
                  ABundle.Chapters[I].Lessons[J].Hints[K].LessonId :=
                    ABundle.Chapters[I].Lessons[J].Info.LessonId;
                  ABundle.Chapters[I].Lessons[J].Hints[K].HintLevel :=
                    HObj.Get('hint_level', K + 1);
                  ABundle.Chapters[I].Lessons[J].Hints[K].HintText :=
                    HObj.Get('hint_text', '');
                end;
              end;

              TcArr := LesObj.Find('test_cases', jtArray) as TJSONArray;
              if TcArr <> nil then
              begin
                SetLength(ABundle.Chapters[I].Lessons[J].TestCases, TcArr.Count);
                for M := 0 to TcArr.Count - 1 do
                begin
                  if TcArr.Items[M].JSONType <> jtObject then
                    Continue;
                  TcObj := TJSONObject(TcArr.Items[M]);
                  InitDefaultTestCaseDef(ABundle.Chapters[I].Lessons[J].TestCases[M],
                    ABundle.Chapters[I].Lessons[J].Info.LessonId, M + 1);
                  ABundle.Chapters[I].Lessons[J].TestCases[M].TestCaseId :=
                    TcObj.Get('test_case_id', '');
                  ABundle.Chapters[I].Lessons[J].TestCases[M].OrderIndex :=
                    TcObj.Get('order_index', M + 1);
                  ABundle.Chapters[I].Lessons[J].TestCases[M].Title :=
                    TcObj.Get('title', '');
                  ABundle.Chapters[I].Lessons[J].TestCases[M].TestType :=
                    StrToTestType(TcObj.Get('test_type', TEST_TYPE_OUTPUT_MATCH));
                  ABundle.Chapters[I].Lessons[J].TestCases[M].IsHidden :=
                    TcObj.Get('is_hidden', False);
                  ABundle.Chapters[I].Lessons[J].TestCases[M].IsRequired :=
                    TcObj.Get('is_required', True);
                  ABundle.Chapters[I].Lessons[J].TestCases[M].Weight :=
                    TcObj.Get('weight', DEFAULT_CURR_TEST_WEIGHT);
                  ABundle.Chapters[I].Lessons[J].TestCases[M].TimeoutMs :=
                    TcObj.Get('timeout_ms', 0);
                  ABundle.Chapters[I].Lessons[J].TestCases[M].FailureHint :=
                    TcObj.Get('failure_hint', '');

                  CfgNode := TcObj.Find('config_json');
                  if CfgNode = nil then
                    CfgNode := TcObj.Find('config');
                  if CfgNode <> nil then
                  begin
                    if CfgNode.JSONType = jtString then
                      ABundle.Chapters[I].Lessons[J].TestCases[M].ConfigJson := CfgNode.AsString
                    else
                      ABundle.Chapters[I].Lessons[J].TestCases[M].ConfigJson := CfgNode.AsJSON;
                  end;
                end;
              end;
            end;
          end;
        end;
      end;

      Result := True;
    finally
      Parsed.Free;
    end;
  except
    on E: Exception do
    begin
      AError := 'Gagal mengurai JSON kurikulum: ' + E.Message;
      Result := False;
    end;
  end;
end;

function TCurriculumRepo.ExportCurriculumToFile(const ACurriculumId,
  AFilePath: string): Boolean;
var
  Bundle: TCurriculumBundle;
  JsonText: string;
begin
  Result := False;
  FLastError := '';

  if not LoadCurriculumBundle(ACurriculumId, Bundle) then
    Exit;

  JsonText := ExportBundleToJson(Bundle);
  if not WriteFileUtf8NoBom(AFilePath, JsonText) then
  begin
    FLastError := 'Gagal menulis berkas ekspor: ' + AFilePath;
    Exit;
  end;

  Result := True;
end;

function TCurriculumRepo.ImportCurriculumFromFile(const AFilePath: string;
  AMode: TCurriculumImportMode; out AImportedCurriculumId: string): Boolean;
var
  JsonText, ParseErr, NewId: string;
  Bundle: TCurriculumBundle;
begin
  Result := False;
  AImportedCurriculumId := '';
  FLastError := '';

  if not ReadFileUtf8(AFilePath, JsonText) then
  begin
    FLastError := 'Gagal membaca berkas JSON: ' + AFilePath;
    Exit;
  end;

  if not ImportBundleFromJson(JsonText, Bundle, ParseErr) then
  begin
    FLastError := ParseErr;
    Exit;
  end;

  NormalizeCurriculumBundle(Bundle);

  if (AMode = cimMerge) and CurriculumExists(Bundle.Info.CurriculumId) then
  begin
    NewId := GenerateUniqueCurriculumId(Bundle.Info.Title);
    ReKeyBundleIds(Bundle, NewId);
  end;

  if SaveCurriculumBundle(Bundle, True) then
  begin
    AImportedCurriculumId := Bundle.Info.CurriculumId;
    Result := True;
  end;
end;

function CurriculumRepo: TCurriculumRepo;
begin
  if GCurriculumRepo = nil then
    GCurriculumRepo := TCurriculumRepo.Create(nil);
  Result := GCurriculumRepo;
end;

finalization
  FreeAndNil(GCurriculumRepo);

end.
