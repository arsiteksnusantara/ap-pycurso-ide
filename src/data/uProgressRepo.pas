unit uProgressRepo;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts,
  uAppTypes,
  uDatabaseManager;

type
  { Repositori baca-tulis untuk progres belajar, draf kode latihan, dan riwayat
    percobaan evaluasi pada progress.db (dengan proteksi hidden test cases &
    retensi otomatis riwayat percobaan). }
  TProgressRepo = class
  private
    FDb: TDatabaseManager;
    function GetDb: TDatabaseManager; inline;
    procedure PopulateProgressFromQuery(AQ: TObject; out AProg: TLessonProgress);
    function GetTestResultsLocked(AMgr: TDatabaseManager;
      AAttemptId: Int64): TTestCaseResultArray;
    procedure PruneOldAttemptsLocked(AMgr: TDatabaseManager;
      const ALessonId: string; AMaxRetained: Integer);
  public
    constructor Create(ADb: TDatabaseManager = nil);

    { Ambil status & draf kode latihan. Mengembalikan False jika belum pernah dibuka. }
    function GetLessonProgress(const ALessonId: string;
      out AProgress: TLessonProgress): Boolean;

    { Catat waktu buka terakhir; membuat baris awal bila latihan baru pertama dibuka. }
    function MarkLessonOpened(const ALessonId, ACurriculumId,
      AStarterCode: string): Boolean;

    { Simpan draf kode kerja pengguna saat ini secara aman (parameterized UPSERT). }
    function SaveDraftCode(const ALessonId, ACurriculumId,
      ACode: string): Boolean;

    { Kembalikan current_code ke starter_code tanpa menghapus riwayat kelulusan. }
    function ResetLessonCode(const ALessonId, ACurriculumId,
      AStarterCode: string): Boolean;

    { Perbarui level petunjuk (1..3) tertinggi yang telah digunakan pada latihan ini. }
    function UpdateHintsUsedLevel(const ALessonId, ACurriculumId: string;
      AHintLevel: Integer): Boolean;

    { Buka kunci solusi referensi pada latihan tertentu. }
    function UnlockSolution(const ALessonId, ACurriculumId: string): Boolean;

    { Simpan satu sesi evaluasi lengkap (submission_attempts + attempt_test_results +
      pembaruan lesson_progress + pemangkasan riwayat) dalam satu transaksi tunggal.
      Untuk baris is_hidden=True, expected_snapshot, actual_output, dan error_traceback
      wajib disimpan sebagai NULL. }
    function RecordSubmissionAttempt(const ACurriculumId: string;
      var AAttempt: TSubmissionAttempt;
      AUnlockSolutionAfterAttempts: Integer = 3;
      AMaxRetainedAttempts: Integer = DEFAULT_MAX_RETAINED_ATTEMPT): Boolean;

    { Pengambilan riwayat percobaan & rincian hasil per kasus uji. }
    function GetAttemptById(AAttemptId: Int64; out AAttempt: TSubmissionAttempt;
      AIncludeResults: Boolean = True): Boolean;
    function GetLatestAttemptForLesson(const ALessonId: string;
      out AAttempt: TSubmissionAttempt; AIncludeResults: Boolean = True): Boolean;
    function GetAttemptsHistory(const ALessonId: string;
      ALimit: Integer = DEFAULT_MAX_RETAINED_ATTEMPT): TSubmissionAttemptArray;
    function GetAttemptTestResults(AAttemptId: Int64): TTestCaseResultArray;

    { Jalankan pemangkasan riwayat secara eksplisit (pertahankan N terakhir + lulus pertama). }
    function PruneOldAttempts(const ALessonId: string;
      AMaxRetained: Integer = DEFAULT_MAX_RETAINED_ATTEMPT): Boolean;
  end;

{ Akses singleton global repositori progres. }
function ProgressRepo: TProgressRepo;

implementation

uses
  DB,
  SQLDB;

var
  GProgressRepo: TProgressRepo = nil;

procedure SetNullableStringParam(AParam: TParam; const AValue: string;
  AForceNull: Boolean = False); inline;
begin
  if AForceNull or (AValue = '') then
  begin
    AParam.DataType := ftString;
    AParam.Clear;
  end
  else
    AParam.AsString := AValue;
end;

procedure SetNullableInt64Param(AParam: TParam; AValue: Int64;
  AForceNull: Boolean = False); inline;
begin
  if AForceNull or (AValue <= 0) then
  begin
    AParam.DataType := ftLargeint;
    AParam.Clear;
  end
  else
    AParam.AsLargeInt := AValue;
end;

function ClampInt(AValue, AMin, AMax: Integer): Integer; inline;
begin
  if AValue < AMin then
    Result := AMin
  else if AValue > AMax then
    Result := AMax
  else
    Result := AValue;
end;

{ TProgressRepo }

constructor TProgressRepo.Create(ADb: TDatabaseManager);
begin
  inherited Create;
  FDb := ADb;
end;

function TProgressRepo.GetDb: TDatabaseManager;
begin
  if FDb <> nil then
    Result := FDb
  else
    Result := DbMgr;
end;

procedure TProgressRepo.PopulateProgressFromQuery(AQ: TObject;
  out AProg: TLessonProgress);
var
  Q: TSQLQuery;
  F: TField;
begin
  Q := TSQLQuery(AQ);
  ClearLessonProgress(AProg);

  AProg.LessonId := Q.FieldByName('lesson_id').AsString;
  AProg.CurriculumId := Q.FieldByName('curriculum_id').AsString;
  AProg.Status := StrToProgressStatus(Q.FieldByName('status').AsString);
  AProg.CurrentCode := Q.FieldByName('current_code').AsString;
  AProg.BestScore := Q.FieldByName('best_score').AsInteger;
  AProg.AttemptsCount := Q.FieldByName('attempts_count').AsInteger;
  AProg.HintsUsedLevel := Q.FieldByName('hints_used_level').AsInteger;
  AProg.IsSolutionUnlocked := Q.FieldByName('is_solution_unlocked').AsInteger <> 0;

  F := Q.FieldByName('last_attempt_id');
  if not F.IsNull then
    AProg.LastAttemptId := F.AsLargeInt;

  F := Q.FieldByName('first_passed_at');
  if not F.IsNull then
    AProg.FirstPassedAt := F.AsString;

  F := Q.FieldByName('last_opened_at');
  if not F.IsNull then
    AProg.LastOpenedAt := F.AsString;

  AProg.UpdatedAt := Q.FieldByName('updated_at').AsString;
end;

function TProgressRepo.GetLessonProgress(const ALessonId: string;
  out AProgress: TLessonProgress): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  ClearLessonProgress(AProgress);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(False);
    try
      Q.SQL.Text :=
        'SELECT lesson_id, curriculum_id, status, current_code, best_score, ' +
        '       attempts_count, hints_used_level, is_solution_unlocked, ' +
        '       last_attempt_id, first_passed_at, last_opened_at, updated_at ' +
        'FROM lesson_progress ' +
        'WHERE lesson_id = :lesson_id;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.Open;

      if not Q.EOF then
      begin
        PopulateProgressFromQuery(Q, AProgress);
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.MarkLessonOpened(const ALessonId, ACurriculumId,
  AStarterCode: string): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  NowIso: string;
begin
  Result := False;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or
     (Trim(ALessonId) = '') or (Trim(ACurriculumId) = '') then
    Exit;

  NowIso := NowUtcIso8601;

  Mgr.Lock;
  try
    Mgr.BeginTransaction(False);
    try
      Q := Mgr.CreateQuery(False);
      try
        Q.SQL.Text :=
          'INSERT INTO lesson_progress (' +
          '  lesson_id, curriculum_id, status, current_code, best_score, ' +
          '  attempts_count, hints_used_level, is_solution_unlocked, ' +
          '  last_attempt_id, first_passed_at, last_opened_at, updated_at' +
          ') VALUES (' +
          '  :lesson_id, :curriculum_id, ''in_progress'', :starter_code, 0, ' +
          '  0, 0, 0, NULL, NULL, :now_iso, :now_iso' +
          ') ON CONFLICT(lesson_id) DO UPDATE SET ' +
          '  curriculum_id = excluded.curriculum_id, ' +
          '  status = CASE WHEN lesson_progress.status = ''not_started'' ' +
          '                THEN ''in_progress'' ELSE lesson_progress.status END, ' +
          '  last_opened_at = excluded.last_opened_at, ' +
          '  updated_at = excluded.updated_at;';
        Q.ParamByName('lesson_id').AsString := ALessonId;
        Q.ParamByName('curriculum_id').AsString := ACurriculumId;
        Q.ParamByName('starter_code').AsString := AStarterCode;
        Q.ParamByName('now_iso').AsString := NowIso;
        Q.ExecSQL;
      finally
        Q.Free;
      end;

      Mgr.CommitTransaction(False);
      Result := True;
    except
      Mgr.RollbackTransaction(False);
      raise;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.SaveDraftCode(const ALessonId, ACurriculumId,
  ACode: string): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  NowIso: string;
begin
  Result := False;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or
     (Trim(ALessonId) = '') or (Trim(ACurriculumId) = '') then
    Exit;

  NowIso := NowUtcIso8601;

  Mgr.Lock;
  try
    Mgr.BeginTransaction(False);
    try
      Q := Mgr.CreateQuery(False);
      try
        Q.SQL.Text :=
          'INSERT INTO lesson_progress (' +
          '  lesson_id, curriculum_id, status, current_code, best_score, ' +
          '  attempts_count, hints_used_level, is_solution_unlocked, ' +
          '  last_attempt_id, first_passed_at, last_opened_at, updated_at' +
          ') VALUES (' +
          '  :lesson_id, :curriculum_id, ''in_progress'', :current_code, 0, ' +
          '  0, 0, 0, NULL, NULL, :now_iso, :now_iso' +
          ') ON CONFLICT(lesson_id) DO UPDATE SET ' +
          '  curriculum_id = excluded.curriculum_id, ' +
          '  status = CASE WHEN lesson_progress.status = ''not_started'' ' +
          '                THEN ''in_progress'' ELSE lesson_progress.status END, ' +
          '  current_code = excluded.current_code, ' +
          '  updated_at = excluded.updated_at;';
        Q.ParamByName('lesson_id').AsString := ALessonId;
        Q.ParamByName('curriculum_id').AsString := ACurriculumId;
        Q.ParamByName('current_code').AsString := ACode;
        Q.ParamByName('now_iso').AsString := NowIso;
        Q.ExecSQL;
      finally
        Q.Free;
      end;

      Mgr.CommitTransaction(False);
      Result := True;
    except
      Mgr.RollbackTransaction(False);
      raise;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.ResetLessonCode(const ALessonId, ACurriculumId,
  AStarterCode: string): Boolean;
begin
  Result := SaveDraftCode(ALessonId, ACurriculumId, AStarterCode);
end;

function TProgressRepo.UpdateHintsUsedLevel(const ALessonId,
  ACurriculumId: string; AHintLevel: Integer): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  LevelClamped: Integer;
  NowIso: string;
begin
  Result := False;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or
     (Trim(ALessonId) = '') or (Trim(ACurriculumId) = '') then
    Exit;

  LevelClamped := ClampInt(AHintLevel, 0, 3);
  NowIso := NowUtcIso8601;

  Mgr.Lock;
  try
    Mgr.BeginTransaction(False);
    try
      Q := Mgr.CreateQuery(False);
      try
        Q.SQL.Text :=
          'INSERT INTO lesson_progress (' +
          '  lesson_id, curriculum_id, status, current_code, best_score, ' +
          '  attempts_count, hints_used_level, is_solution_unlocked, ' +
          '  last_attempt_id, first_passed_at, last_opened_at, updated_at' +
          ') VALUES (' +
          '  :lesson_id, :curriculum_id, ''in_progress'', '''', 0, ' +
          '  0, :hint_level, 0, NULL, NULL, :now_iso, :now_iso' +
          ') ON CONFLICT(lesson_id) DO UPDATE SET ' +
          '  hints_used_level = CASE ' +
          '    WHEN excluded.hints_used_level > lesson_progress.hints_used_level ' +
          '    THEN excluded.hints_used_level ' +
          '    ELSE lesson_progress.hints_used_level END, ' +
          '  updated_at = excluded.updated_at;';
        Q.ParamByName('lesson_id').AsString := ALessonId;
        Q.ParamByName('curriculum_id').AsString := ACurriculumId;
        Q.ParamByName('hint_level').AsInteger := LevelClamped;
        Q.ParamByName('now_iso').AsString := NowIso;
        Q.ExecSQL;
      finally
        Q.Free;
      end;

      Mgr.CommitTransaction(False);
      Result := True;
    except
      Mgr.RollbackTransaction(False);
      raise;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.UnlockSolution(const ALessonId,
  ACurriculumId: string): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  NowIso: string;
begin
  Result := False;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or
     (Trim(ALessonId) = '') or (Trim(ACurriculumId) = '') then
    Exit;

  NowIso := NowUtcIso8601;

  Mgr.Lock;
  try
    Mgr.BeginTransaction(False);
    try
      Q := Mgr.CreateQuery(False);
      try
        Q.SQL.Text :=
          'INSERT INTO lesson_progress (' +
          '  lesson_id, curriculum_id, status, current_code, best_score, ' +
          '  attempts_count, hints_used_level, is_solution_unlocked, ' +
          '  last_attempt_id, first_passed_at, last_opened_at, updated_at' +
          ') VALUES (' +
          '  :lesson_id, :curriculum_id, ''in_progress'', '''', 0, ' +
          '  0, 0, 1, NULL, NULL, :now_iso, :now_iso' +
          ') ON CONFLICT(lesson_id) DO UPDATE SET ' +
          '  is_solution_unlocked = 1, ' +
          '  updated_at = excluded.updated_at;';
        Q.ParamByName('lesson_id').AsString := ALessonId;
        Q.ParamByName('curriculum_id').AsString := ACurriculumId;
        Q.ParamByName('now_iso').AsString := NowIso;
        Q.ExecSQL;
      finally
        Q.Free;
      end;

      Mgr.CommitTransaction(False);
      Result := True;
    except
      Mgr.RollbackTransaction(False);
      raise;
    end;
  finally
    Mgr.Unlock;
  end;
end;

procedure TProgressRepo.PruneOldAttemptsLocked(AMgr: TDatabaseManager;
  const ALessonId: string; AMaxRetained: Integer);
var
  Q: TSQLQuery;
  KeepCount: Integer;
begin
  KeepCount := ClampInt(AMaxRetained, 1, 500);
  Q := AMgr.CreateQuery(False);
  try
    { Pertahankan maksimal N percobaan terakhir + percobaan pertama yang berhasil lulus.
      Baris attempt_test_results terkait ikut terhapus otomatis melalui ON DELETE CASCADE. }
    Q.SQL.Text :=
      'DELETE FROM submission_attempts ' +
      'WHERE lesson_id = :lesson_id ' +
      '  AND attempt_id NOT IN (' +
      '    SELECT attempt_id FROM submission_attempts ' +
      '    WHERE lesson_id = :lesson_id ' +
      '    ORDER BY created_at DESC, attempt_id DESC ' +
      '    LIMIT :keep_count' +
      '  ) ' +
      '  AND attempt_id NOT IN (' +
      '    SELECT attempt_id FROM submission_attempts ' +
      '    WHERE lesson_id = :lesson_id AND overall_status = ''passed'' ' +
      '    ORDER BY created_at ASC, attempt_id ASC ' +
      '    LIMIT 1' +
      '  );';
    Q.ParamByName('lesson_id').AsString := ALessonId;
    Q.ParamByName('keep_count').AsInteger := KeepCount;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TProgressRepo.RecordSubmissionAttempt(const ACurriculumId: string;
  var AAttempt: TSubmissionAttempt; AUnlockSolutionAfterAttempts: Integer;
  AMaxRetainedAttempts: Integer): Boolean;
var
  Mgr: TDatabaseManager;
  QInsAttempt, QInsRes, QSelProg, QUpsertProg: TSQLQuery;
  ExistingProg: TLessonProgress;
  HasExisting: Boolean;
  NewStatus: TLessonProgressStatus;
  NewBestScore, NewAttemptsCount, ClampedScore, I: Integer;
  NewSolutionUnlocked: Boolean;
  NewFirstPassedAt, NowIso: string;
  NewAttemptId: Int64;
  IsHiddenRow: Boolean;
begin
  Result := False;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or
     (Trim(AAttempt.LessonId) = '') or (Trim(ACurriculumId) = '') then
    Exit;

  NowIso := AAttempt.CreatedAt;
  if Trim(NowIso) = '' then
  begin
    NowIso := NowUtcIso8601;
    AAttempt.CreatedAt := NowIso;
  end;
  ClampedScore := ClampInt(AAttempt.Score, 0, 100);
  AAttempt.Score := ClampedScore;

  Mgr.Lock;
  try
    Mgr.BeginTransaction(False);
    try
      { 1. Sisipkan ringkasan sesi percobaan ke submission_attempts }
      QInsAttempt := Mgr.CreateQuery(False);
      try
        QInsAttempt.SQL.Text :=
          'INSERT INTO submission_attempts (' +
          '  lesson_id, submitted_code, overall_status, passed_tests, ' +
          '  total_tests, score, execution_ms, summary_message, created_at' +
          ') VALUES (' +
          '  :lesson_id, :submitted_code, :overall_status, :passed_tests, ' +
          '  :total_tests, :score, :execution_ms, :summary_message, :created_at' +
          ');';
        QInsAttempt.ParamByName('lesson_id').AsString := AAttempt.LessonId;
        QInsAttempt.ParamByName('submitted_code').AsString := AAttempt.SubmittedCode;
        QInsAttempt.ParamByName('overall_status').AsString := AttemptStatusToStr(AAttempt.OverallStatus);
        QInsAttempt.ParamByName('passed_tests').AsInteger := AAttempt.PassedTests;
        QInsAttempt.ParamByName('total_tests').AsInteger := AAttempt.TotalTests;
        QInsAttempt.ParamByName('score').AsInteger := ClampedScore;
        QInsAttempt.ParamByName('execution_ms').AsInteger := AAttempt.ExecutionMs;
        QInsAttempt.ParamByName('summary_message').AsString := AAttempt.SummaryMessage;
        QInsAttempt.ParamByName('created_at').AsString := NowIso;
        QInsAttempt.ExecSQL;
      finally
        QInsAttempt.Free;
      end;

      NewAttemptId := Mgr.GetLastInsertRowId(False);
      AAttempt.AttemptId := NewAttemptId;

      { 2. Sisipkan rincian hasil per kasus uji dengan proteksi ketat hidden test cases }
      if Length(AAttempt.Results) > 0 then
      begin
        QInsRes := Mgr.CreateQuery(False);
        try
          QInsRes.SQL.Text :=
            'INSERT INTO attempt_test_results (' +
            '  attempt_id, test_case_id, test_title, test_type, is_hidden, ' +
            '  status, duration_ms, expected_snapshot, actual_output, ' +
            '  diff_message, error_traceback' +
            ') VALUES (' +
            '  :attempt_id, :test_case_id, :test_title, :test_type, :is_hidden, ' +
            '  :status, :duration_ms, :expected_snapshot, :actual_output, ' +
            '  :diff_message, :error_traceback' +
            ');';
          QInsRes.Prepare;

          for I := 0 to High(AAttempt.Results) do
          begin
            AAttempt.Results[I].AttemptId := NewAttemptId;
            IsHiddenRow := AAttempt.Results[I].IsHidden;

            { Paksa sanitasi di sisi host sebelum persisten ke progress.db }
            if IsHiddenRow then
            begin
              AAttempt.Results[I].ExpectedSnapshot := '';
              AAttempt.Results[I].ActualOutput := '';
              AAttempt.Results[I].ErrorTraceback := '';
            end;

            QInsRes.ParamByName('attempt_id').AsLargeInt := NewAttemptId;
            QInsRes.ParamByName('test_case_id').AsString := AAttempt.Results[I].TestCaseId;
            QInsRes.ParamByName('test_title').AsString := AAttempt.Results[I].TestTitle;
            QInsRes.ParamByName('test_type').AsString := TestTypeToStr(AAttempt.Results[I].TestType);
            QInsRes.ParamByName('is_hidden').AsInteger := Ord(IsHiddenRow);
            QInsRes.ParamByName('status').AsString := TestResultStatusToStr(AAttempt.Results[I].Status);
            QInsRes.ParamByName('duration_ms').AsInteger := AAttempt.Results[I].DurationMs;

            SetNullableStringParam(
              QInsRes.ParamByName('expected_snapshot'),
              AAttempt.Results[I].ExpectedSnapshot,
              IsHiddenRow
            );
            SetNullableStringParam(
              QInsRes.ParamByName('actual_output'),
              AAttempt.Results[I].ActualOutput,
              IsHiddenRow
            );
            QInsRes.ParamByName('diff_message').AsString := AAttempt.Results[I].DiffMessage;
            SetNullableStringParam(
              QInsRes.ParamByName('error_traceback'),
              AAttempt.Results[I].ErrorTraceback,
              IsHiddenRow
            );

            QInsRes.ExecSQL;
            AAttempt.Results[I].ResultId := Mgr.GetLastInsertRowId(False);
          end;
        finally
          QInsRes.Free;
        end;
      end;

      { 3. Baca status lesson_progress eksisting lalu hitung pembaruan progres }
      ClearLessonProgress(ExistingProg);
      HasExisting := False;
      QSelProg := Mgr.CreateQuery(False);
      try
        QSelProg.SQL.Text :=
          'SELECT lesson_id, curriculum_id, status, current_code, best_score, ' +
          '       attempts_count, hints_used_level, is_solution_unlocked, ' +
          '       last_attempt_id, first_passed_at, last_opened_at, updated_at ' +
          'FROM lesson_progress ' +
          'WHERE lesson_id = :lesson_id;';
        QSelProg.ParamByName('lesson_id').AsString := AAttempt.LessonId;
        QSelProg.Open;
        if not QSelProg.EOF then
        begin
          PopulateProgressFromQuery(QSelProg, ExistingProg);
          HasExisting := True;
        end;
      finally
        QSelProg.Free;
      end;

      if AAttempt.OverallStatus = asPassed then
        NewStatus := lpsPassed
      else if HasExisting and (ExistingProg.Status = lpsPassed) then
        NewStatus := lpsPassed
      else if AAttempt.OverallStatus = asCancelled then
      begin
        if HasExisting and (ExistingProg.Status <> lpsNotStarted) then
          NewStatus := ExistingProg.Status
        else
          NewStatus := lpsInProgress;
      end
      else
        NewStatus := lpsFailed;

      if HasExisting and (ExistingProg.BestScore > ClampedScore) then
        NewBestScore := ExistingProg.BestScore
      else
        NewBestScore := ClampedScore;

      NewAttemptsCount := ExistingProg.AttemptsCount;
      if AAttempt.OverallStatus <> asCancelled then
        Inc(NewAttemptsCount);

      NewSolutionUnlocked := ExistingProg.IsSolutionUnlocked or
        (NewStatus = lpsPassed) or
        ((AUnlockSolutionAfterAttempts > 0) and
         (NewAttemptsCount >= AUnlockSolutionAfterAttempts));

      NewFirstPassedAt := ExistingProg.FirstPassedAt;
      if (AAttempt.OverallStatus = asPassed) and (NewFirstPassedAt = '') then
        NewFirstPassedAt := NowIso;

      QUpsertProg := Mgr.CreateQuery(False);
      try
        QUpsertProg.SQL.Text :=
          'INSERT INTO lesson_progress (' +
          '  lesson_id, curriculum_id, status, current_code, best_score, ' +
          '  attempts_count, hints_used_level, is_solution_unlocked, ' +
          '  last_attempt_id, first_passed_at, last_opened_at, updated_at' +
          ') VALUES (' +
          '  :lesson_id, :curriculum_id, :status, :current_code, :best_score, ' +
          '  :attempts_count, :hints_used_level, :is_solution_unlocked, ' +
          '  :last_attempt_id, :first_passed_at, :last_opened_at, :updated_at' +
          ') ON CONFLICT(lesson_id) DO UPDATE SET ' +
          '  curriculum_id = excluded.curriculum_id, ' +
          '  status = excluded.status, ' +
          '  current_code = excluded.current_code, ' +
          '  best_score = excluded.best_score, ' +
          '  attempts_count = excluded.attempts_count, ' +
          '  is_solution_unlocked = excluded.is_solution_unlocked, ' +
          '  last_attempt_id = excluded.last_attempt_id, ' +
          '  first_passed_at = excluded.first_passed_at, ' +
          '  updated_at = excluded.updated_at;';
        QUpsertProg.ParamByName('lesson_id').AsString := AAttempt.LessonId;
        QUpsertProg.ParamByName('curriculum_id').AsString := ACurriculumId;
        QUpsertProg.ParamByName('status').AsString := ProgressStatusToStr(NewStatus);
        QUpsertProg.ParamByName('current_code').AsString := AAttempt.SubmittedCode;
        QUpsertProg.ParamByName('best_score').AsInteger := NewBestScore;
        QUpsertProg.ParamByName('attempts_count').AsInteger := NewAttemptsCount;
        QUpsertProg.ParamByName('hints_used_level').AsInteger := ExistingProg.HintsUsedLevel;
        QUpsertProg.ParamByName('is_solution_unlocked').AsInteger := Ord(NewSolutionUnlocked);
        SetNullableInt64Param(QUpsertProg.ParamByName('last_attempt_id'), NewAttemptId);
        SetNullableStringParam(QUpsertProg.ParamByName('first_passed_at'), NewFirstPassedAt);
        if ExistingProg.LastOpenedAt <> '' then
          QUpsertProg.ParamByName('last_opened_at').AsString := ExistingProg.LastOpenedAt
        else
          QUpsertProg.ParamByName('last_opened_at').AsString := NowIso;
        QUpsertProg.ParamByName('updated_at').AsString := NowIso;
        QUpsertProg.ExecSQL;
      finally
        QUpsertProg.Free;
      end;

      { 4. Terapkan kebijakan pemangkasan riwayat percobaan }
      PruneOldAttemptsLocked(Mgr, AAttempt.LessonId, AMaxRetainedAttempts);

      Mgr.CommitTransaction(False);
      Result := True;
    except
      Mgr.RollbackTransaction(False);
      raise;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.GetTestResultsLocked(AMgr: TDatabaseManager;
  AAttemptId: Int64): TTestCaseResultArray;
var
  Q: TSQLQuery;
  Count, Cap: Integer;
  Item: TTestCaseResult;
  FExp, FAct, FTb: TField;
begin
  Result := nil;
  if AAttemptId <= 0 then
    Exit;

  Q := AMgr.CreateQuery(False);
  try
    Q.SQL.Text :=
      'SELECT result_id, attempt_id, test_case_id, test_title, test_type, ' +
      '       is_hidden, status, duration_ms, expected_snapshot, ' +
      '       actual_output, diff_message, error_traceback ' +
      'FROM attempt_test_results ' +
      'WHERE attempt_id = :attempt_id ' +
      'ORDER BY result_id ASC;';
    Q.ParamByName('attempt_id').AsLargeInt := AAttemptId;
    Q.Open;

    FExp := Q.FieldByName('expected_snapshot');
    FAct := Q.FieldByName('actual_output');
    FTb := Q.FieldByName('error_traceback');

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

      Item := Default(TTestCaseResult);
      Item.ResultId := Q.FieldByName('result_id').AsLargeInt;
      Item.AttemptId := Q.FieldByName('attempt_id').AsLargeInt;
      Item.TestCaseId := Q.FieldByName('test_case_id').AsString;
      Item.TestTitle := Q.FieldByName('test_title').AsString;
      Item.TestType := StrToTestType(Q.FieldByName('test_type').AsString);
      Item.IsHidden := Q.FieldByName('is_hidden').AsInteger <> 0;
      Item.IsRequired := True;
      Item.Status := StrToTestResultStatus(Q.FieldByName('status').AsString);
      Item.DurationMs := Q.FieldByName('duration_ms').AsInteger;
      Item.DiffMessage := Q.FieldByName('diff_message').AsString;

      if not Item.IsHidden then
      begin
        if not FExp.IsNull then
          Item.ExpectedSnapshot := FExp.AsString;
        if not FAct.IsNull then
          Item.ActualOutput := FAct.AsString;
        if not FTb.IsNull then
          Item.ErrorTraceback := FTb.AsString;
      end;

      Result[Count] := Item;
      Inc(Count);
      Q.Next;
    end;
    SetLength(Result, Count);
  finally
    Q.Free;
  end;
end;

function TProgressRepo.GetAttemptById(AAttemptId: Int64;
  out AAttempt: TSubmissionAttempt; AIncludeResults: Boolean): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  AAttempt := Default(TSubmissionAttempt);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (AAttemptId <= 0) then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(False);
    try
      Q.SQL.Text :=
        'SELECT attempt_id, lesson_id, submitted_code, overall_status, ' +
        '       passed_tests, total_tests, score, execution_ms, ' +
        '       summary_message, created_at ' +
        'FROM submission_attempts ' +
        'WHERE attempt_id = :attempt_id;';
      Q.ParamByName('attempt_id').AsLargeInt := AAttemptId;
      Q.Open;

      if not Q.EOF then
      begin
        AAttempt.AttemptId := Q.FieldByName('attempt_id').AsLargeInt;
        AAttempt.LessonId := Q.FieldByName('lesson_id').AsString;
        AAttempt.SubmittedCode := Q.FieldByName('submitted_code').AsString;
        AAttempt.OverallStatus := StrToAttemptStatus(Q.FieldByName('overall_status').AsString);
        AAttempt.PassedTests := Q.FieldByName('passed_tests').AsInteger;
        AAttempt.TotalTests := Q.FieldByName('total_tests').AsInteger;
        AAttempt.Score := Q.FieldByName('score').AsInteger;
        AAttempt.ExecutionMs := Q.FieldByName('execution_ms').AsInteger;
        AAttempt.SummaryMessage := Q.FieldByName('summary_message').AsString;
        AAttempt.CreatedAt := Q.FieldByName('created_at').AsString;

        if AIncludeResults then
          AAttempt.Results := GetTestResultsLocked(Mgr, AAttempt.AttemptId);
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.GetLatestAttemptForLesson(const ALessonId: string;
  out AAttempt: TSubmissionAttempt; AIncludeResults: Boolean): Boolean;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
begin
  Result := False;
  AAttempt := Default(TSubmissionAttempt);
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(False);
    try
      Q.SQL.Text :=
        'SELECT attempt_id, lesson_id, submitted_code, overall_status, ' +
        '       passed_tests, total_tests, score, execution_ms, ' +
        '       summary_message, created_at ' +
        'FROM submission_attempts ' +
        'WHERE lesson_id = :lesson_id ' +
        'ORDER BY created_at DESC, attempt_id DESC ' +
        'LIMIT 1;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.Open;

      if not Q.EOF then
      begin
        AAttempt.AttemptId := Q.FieldByName('attempt_id').AsLargeInt;
        AAttempt.LessonId := Q.FieldByName('lesson_id').AsString;
        AAttempt.SubmittedCode := Q.FieldByName('submitted_code').AsString;
        AAttempt.OverallStatus := StrToAttemptStatus(Q.FieldByName('overall_status').AsString);
        AAttempt.PassedTests := Q.FieldByName('passed_tests').AsInteger;
        AAttempt.TotalTests := Q.FieldByName('total_tests').AsInteger;
        AAttempt.Score := Q.FieldByName('score').AsInteger;
        AAttempt.ExecutionMs := Q.FieldByName('execution_ms').AsInteger;
        AAttempt.SummaryMessage := Q.FieldByName('summary_message').AsString;
        AAttempt.CreatedAt := Q.FieldByName('created_at').AsString;

        if AIncludeResults then
          AAttempt.Results := GetTestResultsLocked(Mgr, AAttempt.AttemptId);
        Result := True;
      end;
    finally
      Q.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.GetAttemptsHistory(const ALessonId: string;
  ALimit: Integer): TSubmissionAttemptArray;
var
  Mgr: TDatabaseManager;
  Q: TSQLQuery;
  Count, Cap, MaxRows: Integer;
  Item: TSubmissionAttempt;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  MaxRows := ClampInt(ALimit, 1, 200);

  Mgr.Lock;
  try
    Q := Mgr.CreateQuery(False);
    try
      Q.SQL.Text :=
        'SELECT attempt_id, lesson_id, submitted_code, overall_status, ' +
        '       passed_tests, total_tests, score, execution_ms, ' +
        '       summary_message, created_at ' +
        'FROM submission_attempts ' +
        'WHERE lesson_id = :lesson_id ' +
        'ORDER BY created_at DESC, attempt_id DESC ' +
        'LIMIT :lim;';
      Q.ParamByName('lesson_id').AsString := ALessonId;
      Q.ParamByName('lim').AsInteger := MaxRows;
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

        Item := Default(TSubmissionAttempt);
        Item.AttemptId := Q.FieldByName('attempt_id').AsLargeInt;
        Item.LessonId := Q.FieldByName('lesson_id').AsString;
        Item.SubmittedCode := Q.FieldByName('submitted_code').AsString;
        Item.OverallStatus := StrToAttemptStatus(Q.FieldByName('overall_status').AsString);
        Item.PassedTests := Q.FieldByName('passed_tests').AsInteger;
        Item.TotalTests := Q.FieldByName('total_tests').AsInteger;
        Item.Score := Q.FieldByName('score').AsInteger;
        Item.ExecutionMs := Q.FieldByName('execution_ms').AsInteger;
        Item.SummaryMessage := Q.FieldByName('summary_message').AsString;
        Item.CreatedAt := Q.FieldByName('created_at').AsString;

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

function TProgressRepo.GetAttemptTestResults(
  AAttemptId: Int64): TTestCaseResultArray;
var
  Mgr: TDatabaseManager;
begin
  Result := nil;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (AAttemptId <= 0) then
    Exit;

  Mgr.Lock;
  try
    Result := GetTestResultsLocked(Mgr, AAttemptId);
  finally
    Mgr.Unlock;
  end;
end;

function TProgressRepo.PruneOldAttempts(const ALessonId: string;
  AMaxRetained: Integer): Boolean;
var
  Mgr: TDatabaseManager;
begin
  Result := False;
  Mgr := GetDb;
  if (Mgr = nil) or (not Mgr.Initialized) or (Trim(ALessonId) = '') then
    Exit;

  Mgr.Lock;
  try
    Mgr.BeginTransaction(False);
    try
      PruneOldAttemptsLocked(Mgr, ALessonId, AMaxRetained);
      Mgr.CommitTransaction(False);
      Result := True;
    except
      Mgr.RollbackTransaction(False);
      raise;
    end;
  finally
    Mgr.Unlock;
  end;
end;

function ProgressRepo: TProgressRepo;
begin
  if GProgressRepo = nil then
    GProgressRepo := TProgressRepo.Create(nil);
  Result := GProgressRepo;
end;

finalization
  FreeAndNil(GProgressRepo);

end.

