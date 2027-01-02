unit uCurriculumRepo;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts,
  uAppTypes,
  uDatabaseManager;

type
  { Repositori akses baca untuk kurikulum, bab, unit latihan, petunjuk statis,
    definisi test case, serta pohon navigasi gabungan lintas-database (ATTACH). }
  TCurriculumRepo = class
  private
    FDb: TDatabaseManager;
    function GetDb: TDatabaseManager; inline;
    function ResolveEffectivePolicy(const ACurriculumId,
      AAccessPolicyOverride: string): TAppAccessPolicy;
    procedure ApplyPrerequisiteLocks(var AChapters: TChapterNavItemArray;
      APolicy: TAppAccessPolicy);
  public
    constructor Create(ADb: TDatabaseManager = nil);

    { Katalog Kurikulum }
    function GetAllCurricula: TCurriculumInfoArray;
    function GetCurriculumById(const ACurriculumId: string;
      out AInfo: TCurriculumInfo): Boolean;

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
  end;

{ Akses singleton global repositori kurikulum. }
function CurriculumRepo: TCurriculumRepo;

implementation

uses
  DB,
  SQLDB;

var
  GCurriculumRepo: TCurriculumRepo = nil;

{ TCurriculumRepo }

constructor TCurriculumRepo.Create(ADb: TDatabaseManager);
begin
  inherited Create;
  FDb := ADb;
end;

function TCurriculumRepo.GetDb: TDatabaseManager;
begin
  if FDb <> nil then
    Result := FDb
  else
    Result := DbMgr;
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

function CurriculumRepo: TCurriculumRepo;
begin
  if GCurriculumRepo = nil then
    GCurriculumRepo := TCurriculumRepo.Create(nil);
  Result := GCurriculumRepo;
end;

finalization
  FreeAndNil(GCurriculumRepo);

end.

