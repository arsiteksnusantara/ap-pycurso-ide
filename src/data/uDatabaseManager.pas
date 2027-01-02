unit uDatabaseManager;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  Classes,
  SysUtils,
  SQLDB,
  SQLite3Conn,
  uAppConsts;

type
  { Pengelola koneksi ganda SQLite3 64-bit:
    - progress.db (Read-Write) sebagai koneksi utama dengan curriculum.db terpasang via ATTACH (alias 'curr').
    - curriculum.db (koneksi terpisah untuk inisialisasi skema, seeding, dan pembaruan paket kurikulum). }
  TDatabaseManager = class
  private
    FLock: TRTLCriticalSection;
    FInitialized: Boolean;
    FCurriculumDbPath: string;
    FProgressDbPath: string;
    FLastError: string;

    FProgressConn: TSQLite3Connection;
    FProgressTrans: TSQLTransaction;
    FProgressTxDepth: Integer;

    FCurriculumConn: TSQLite3Connection;
    FCurriculumTrans: TSQLTransaction;
    FCurriculumTxDepth: Integer;

    procedure EnsureParentDir(const AFilePath: string);
    procedure ConfigureConnection(AConn: TSQLite3Connection;
      ATrans: TSQLTransaction; const ADbPath: string);
    procedure ApplyPragmas(AConn: TSQLite3Connection; ASetUserVersion: Boolean);
    procedure EnsureCurriculumSchema;
    procedure EnsureProgressSchema;
    procedure AttachCurriculumToProgress;
    procedure DetachCurriculumFromProgress;
    procedure CloseConnections;
  public
    constructor Create;
    destructor Destroy; override;

    { Inisialisasi pustaka sqlite3.dll 64-bit, buka kedua database, buat skema jika belum ada,
      lalu jalankan ATTACH DATABASE curriculum.db AS curr pada koneksi utama. }
    function Initialize(const ACurriculumDbPath, AProgressDbPath: string;
      const ADllPath: string = ''): Boolean;

    { Tutup transaksi, detach database kurikulum, dan lepaskan seluruh koneksi SQLite3. }
    procedure Shutdown;

    { Mekanisme sinkronisasi akses antar-thread (UI Main Thread & Grading Worker Thread). }
    procedure Lock; inline;
    procedure Unlock; inline;

    { Membuat TSQLQuery siap pakai yang terhubung ke koneksi utama (progress + curr) atau curriculum. }
    function CreateQuery(AUseCurriculumConn: Boolean = False): TSQLQuery;

    { Manajemen transaksi eksplisit dengan dukungan SAVEPOINT untuk transaksi bersarang. }
    procedure BeginTransaction(AUseCurriculumConn: Boolean = False);
    procedure CommitTransaction(AUseCurriculumConn: Boolean = False);
    procedure RollbackTransaction(AUseCurriculumConn: Boolean = False);

    { Utilitas eksekusi cepat & metadata SQLite. }
    procedure ExecSQL(const ASql: string; AUseCurriculumConn: Boolean = False);
    function GetLastInsertRowId(AUseCurriculumConn: Boolean = False): Int64;
    function GetUserVersion(AUseCurriculumConn: Boolean = False): Integer;
    function IsCurriculumEmpty: Boolean;

    { Pemeliharaan & sinkronisasi untuk Editor Kurikulum (manual & AI). }
    function CheckpointCurriculum: Boolean;
    function BackupCurriculumDb(out ABackupPath: string): Boolean;
    function ReattachCurriculum: Boolean;
    function DeleteProgressForCurriculum(const ACurriculumId: string): Boolean;
    function CleanupOrphanedProgress: Boolean;

    property Initialized: Boolean read FInitialized;
    property CurriculumDbPath: string read FCurriculumDbPath;
    property ProgressDbPath: string read FProgressDbPath;
    property LastError: string read FLastError;
    property ProgressConn: TSQLite3Connection read FProgressConn;
    property CurriculumConn: TSQLite3Connection read FCurriculumConn;
  end;

{ Akses singleton global pengelola database. }
function DbMgr: TDatabaseManager;

{ Helper waktu UTC ISO-8601 (YYYY-MM-DDTHH:MM:SSZ) dan escaping literal path SQL. }
function NowUtcIso8601: string;
function SqlEscapeLiteral(const AValue: string): string;

implementation

var
  GDatabaseManager: TDatabaseManager = nil;

function NowUtcIso8601: string;
var
  ST: TSystemTime;
begin
  GetSystemTime(ST);
  Result := Format('%.4d-%.2d-%.2dT%.2d:%.2d:%.2dZ',
    [ST.wYear, ST.wMonth, ST.wDay, ST.wHour, ST.wMinute, ST.wSecond]);
end;

function SqlEscapeLiteral(const AValue: string): string;
begin
  Result := StringReplace(AValue, '''', '''''', [rfReplaceAll]);
end;

{ TDatabaseManager }

constructor TDatabaseManager.Create;
begin
  inherited Create;
  InitializeCriticalSection(FLock);
  FInitialized := False;
  FCurriculumDbPath := '';
  FProgressDbPath := '';
  FLastError := '';
  FProgressConn := nil;
  FProgressTrans := nil;
  FProgressTxDepth := 0;
  FCurriculumConn := nil;
  FCurriculumTrans := nil;
  FCurriculumTxDepth := 0;
end;

destructor TDatabaseManager.Destroy;
begin
  Shutdown;
  DeleteCriticalSection(FLock);
  inherited Destroy;
end;

procedure TDatabaseManager.EnsureParentDir(const AFilePath: string);
var
  DirPath: string;
begin
  DirPath := ExtractFileDir(AFilePath);
  if (DirPath <> '') and (not DirectoryExists(DirPath)) then
    ForceDirectories(DirPath);
end;

procedure TDatabaseManager.ConfigureConnection(AConn: TSQLite3Connection;
  ATrans: TSQLTransaction; const ADbPath: string);
begin
  { Gunakan stoUseImplicit agar PRAGMA WAL dan ATTACH DATABASE berjalan di luar
    transaksi implisit SQLDB, sementara transaksi multi-step dikendalikan eksplisit. }
  ATrans.Options := [stoUseImplicit];
  ATrans.Database := AConn;

  AConn.DatabaseName := ADbPath;
  AConn.Transaction := ATrans;
  AConn.CharSet := 'UTF8';
  AConn.Options := [scoApplyUpdatesChecksRowsAffected];
end;

procedure TDatabaseManager.ApplyPragmas(AConn: TSQLite3Connection;
  ASetUserVersion: Boolean);
begin
  AConn.ExecuteDirect(SQLITE_PRAGMA_UTF8);
  AConn.ExecuteDirect(SQLITE_PRAGMA_FK_ON);
  AConn.ExecuteDirect(SQLITE_PRAGMA_WAL);
  AConn.ExecuteDirect(SQLITE_PRAGMA_SYNC);
  AConn.ExecuteDirect(SQLITE_PRAGMA_TIMEOUT);
  if ASetUserVersion then
    AConn.ExecuteDirect(SQLITE_PRAGMA_USER_VER);
end;

procedure TDatabaseManager.EnsureCurriculumSchema;
begin
  BeginTransaction(True);
  try
    FCurriculumConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS curricula (' +
      '  curriculum_id   TEXT PRIMARY KEY,' +
      '  title           TEXT NOT NULL,' +
      '  description     TEXT NOT NULL DEFAULT '''',' +
      '  version         TEXT NOT NULL DEFAULT ''1.0.0'',' +
      '  author          TEXT NOT NULL DEFAULT '''',' +
      '  access_policy   TEXT NOT NULL DEFAULT ''free''' +
      '                  CHECK (access_policy IN (''free'', ''prerequisite'')),' +
      '  created_at      TEXT NOT NULL,' +
      '  updated_at      TEXT NOT NULL' +
      ');'
    );

    FCurriculumConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS chapters (' +
      '  chapter_id              TEXT PRIMARY KEY,' +
      '  curriculum_id           TEXT NOT NULL,' +
      '  order_index             INTEGER NOT NULL,' +
      '  title                   TEXT NOT NULL,' +
      '  summary                 TEXT NOT NULL DEFAULT '''',' +
      '  prerequisite_chapter_id TEXT NULL,' +
      '  min_pass_ratio          REAL NOT NULL DEFAULT 1.0' +
      '                          CHECK (min_pass_ratio >= 0.0 AND min_pass_ratio <= 1.0),' +
      '  FOREIGN KEY (curriculum_id) REFERENCES curricula(curriculum_id) ON DELETE CASCADE,' +
      '  FOREIGN KEY (prerequisite_chapter_id) REFERENCES chapters(chapter_id) ON DELETE SET NULL' +
      ');'
    );

    FCurriculumConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS lessons (' +
      '  lesson_id           TEXT PRIMARY KEY,' +
      '  chapter_id          TEXT NOT NULL,' +
      '  order_index         INTEGER NOT NULL,' +
      '  title               TEXT NOT NULL,' +
      '  lesson_type         TEXT NOT NULL DEFAULT ''exercise''' +
      '                      CHECK (lesson_type IN (''reading'', ''exercise'', ''challenge'')),' +
      '  instruction_md      TEXT NOT NULL,' +
      '  starter_code        TEXT NOT NULL DEFAULT '''',' +
      '  solution_code       TEXT NOT NULL DEFAULT '''',' +
      '  default_timeout_ms  INTEGER NOT NULL DEFAULT 3000' +
      '                      CHECK (default_timeout_ms >= 500 AND default_timeout_ms <= 30000),' +
      '  is_required         INTEGER NOT NULL DEFAULT 1 CHECK (is_required IN (0, 1)),' +
      '  unlock_solution_after_attempts INTEGER NOT NULL DEFAULT 3,' +
      '  FOREIGN KEY (chapter_id) REFERENCES chapters(chapter_id) ON DELETE CASCADE' +
      ');'
    );

    FCurriculumConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS lesson_hints (' +
      '  hint_id     TEXT PRIMARY KEY,' +
      '  lesson_id   TEXT NOT NULL,' +
      '  hint_level  INTEGER NOT NULL CHECK (hint_level IN (1, 2, 3)),' +
      '  hint_text   TEXT NOT NULL,' +
      '  FOREIGN KEY (lesson_id) REFERENCES lessons(lesson_id) ON DELETE CASCADE,' +
      '  UNIQUE (lesson_id, hint_level)' +
      ');'
    );

    FCurriculumConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS test_cases (' +
      '  test_case_id    TEXT PRIMARY KEY,' +
      '  lesson_id       TEXT NOT NULL,' +
      '  order_index     INTEGER NOT NULL,' +
      '  title           TEXT NOT NULL,' +
      '  test_type       TEXT NOT NULL' +
      '                  CHECK (test_type IN (''output_match'', ''io_sim'', ''unit_test'', ''ast_check'')),' +
      '  is_hidden       INTEGER NOT NULL DEFAULT 0 CHECK (is_hidden IN (0, 1)),' +
      '  is_required     INTEGER NOT NULL DEFAULT 1 CHECK (is_required IN (0, 1)),' +
      '  weight          INTEGER NOT NULL DEFAULT 10 CHECK (weight >= 0),' +
      '  timeout_ms      INTEGER NULL CHECK (timeout_ms IS NULL OR timeout_ms >= 500),' +
      '  failure_hint    TEXT NOT NULL DEFAULT '''',' +
      '  config_json     TEXT NOT NULL,' +
      '  FOREIGN KEY (lesson_id) REFERENCES lessons(lesson_id) ON DELETE CASCADE' +
      ');'
    );

    FCurriculumConn.ExecuteDirect(
      'CREATE INDEX IF NOT EXISTS idx_chapters_curriculum_order ' +
      'ON chapters(curriculum_id, order_index);'
    );
    FCurriculumConn.ExecuteDirect(
      'CREATE INDEX IF NOT EXISTS idx_lessons_chapter_order ' +
      'ON lessons(chapter_id, order_index);'
    );
    FCurriculumConn.ExecuteDirect(
      'CREATE INDEX IF NOT EXISTS idx_test_cases_lesson_order ' +
      'ON test_cases(lesson_id, order_index);'
    );

    CommitTransaction(True);
  except
    RollbackTransaction(True);
    raise;
  end;
end;

procedure TDatabaseManager.EnsureProgressSchema;
begin
  BeginTransaction(False);
  try
    FProgressConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS lesson_progress (' +
      '  lesson_id            TEXT PRIMARY KEY,' +
      '  curriculum_id        TEXT NOT NULL,' +
      '  status               TEXT NOT NULL DEFAULT ''not_started''' +
      '                       CHECK (status IN (''not_started'', ''in_progress'', ''failed'', ''passed'')),' +
      '  current_code         TEXT NOT NULL DEFAULT '''',' +
      '  best_score           INTEGER NOT NULL DEFAULT 0 CHECK (best_score >= 0 AND best_score <= 100),' +
      '  attempts_count       INTEGER NOT NULL DEFAULT 0,' +
      '  hints_used_level     INTEGER NOT NULL DEFAULT 0 CHECK (hints_used_level BETWEEN 0 AND 3),' +
      '  is_solution_unlocked INTEGER NOT NULL DEFAULT 0 CHECK (is_solution_unlocked IN (0, 1)),' +
      '  last_attempt_id      INTEGER NULL,' +
      '  first_passed_at      TEXT NULL,' +
      '  last_opened_at       TEXT NULL,' +
      '  updated_at           TEXT NOT NULL' +
      ');'
    );

    FProgressConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS submission_attempts (' +
      '  attempt_id      INTEGER PRIMARY KEY AUTOINCREMENT,' +
      '  lesson_id       TEXT NOT NULL,' +
      '  submitted_code  TEXT NOT NULL,' +
      '  overall_status  TEXT NOT NULL' +
      '                  CHECK (overall_status IN (' +
      '                    ''passed'', ''failed'', ''syntax_error'',' +
      '                    ''runtime_error'', ''timeout'', ''cancelled''' +
      '                  )),' +
      '  passed_tests    INTEGER NOT NULL DEFAULT 0,' +
      '  total_tests     INTEGER NOT NULL DEFAULT 0,' +
      '  score           INTEGER NOT NULL DEFAULT 0 CHECK (score >= 0 AND score <= 100),' +
      '  execution_ms    INTEGER NOT NULL DEFAULT 0,' +
      '  summary_message TEXT NOT NULL DEFAULT '''',' +
      '  created_at      TEXT NOT NULL' +
      ');'
    );

    FProgressConn.ExecuteDirect(
      'CREATE TABLE IF NOT EXISTS attempt_test_results (' +
      '  result_id           INTEGER PRIMARY KEY AUTOINCREMENT,' +
      '  attempt_id          INTEGER NOT NULL,' +
      '  test_case_id        TEXT NOT NULL,' +
      '  test_title          TEXT NOT NULL,' +
      '  test_type           TEXT NOT NULL,' +
      '  is_hidden           INTEGER NOT NULL DEFAULT 0 CHECK (is_hidden IN (0, 1)),' +
      '  status              TEXT NOT NULL' +
      '                      CHECK (status IN (''passed'', ''failed'', ''error'', ''timeout'', ''skipped'')),' +
      '  duration_ms         INTEGER NOT NULL DEFAULT 0,' +
      '  expected_snapshot   TEXT NULL,' +
      '  actual_output       TEXT NULL,' +
      '  diff_message        TEXT NOT NULL DEFAULT '''',' +
      '  error_traceback     TEXT NULL,' +
      '  FOREIGN KEY (attempt_id) REFERENCES submission_attempts(attempt_id) ON DELETE CASCADE' +
      ');'
    );

    FProgressConn.ExecuteDirect(
      'CREATE INDEX IF NOT EXISTS idx_progress_curriculum_status ' +
      'ON lesson_progress(curriculum_id, status);'
    );
    FProgressConn.ExecuteDirect(
      'CREATE INDEX IF NOT EXISTS idx_attempts_lesson_created ' +
      'ON submission_attempts(lesson_id, created_at DESC);'
    );
    FProgressConn.ExecuteDirect(
      'CREATE INDEX IF NOT EXISTS idx_results_attempt ' +
      'ON attempt_test_results(attempt_id);'
    );

    CommitTransaction(False);
  except
    RollbackTransaction(False);
    raise;
  end;
end;

procedure TDatabaseManager.AttachCurriculumToProgress;
var
  Sql: string;
begin
  if (FProgressConn = nil) or (not FProgressConn.Connected) then
    Exit;
  Sql := Format('ATTACH DATABASE ''%s'' AS %s;',
    [SqlEscapeLiteral(FCurriculumDbPath), DB_ATTACH_ALIAS]);
  FProgressConn.ExecuteDirect(Sql);
end;

procedure TDatabaseManager.DetachCurriculumFromProgress;
begin
  if (FProgressConn = nil) or (not FProgressConn.Connected) then
    Exit;
  try
    FProgressConn.ExecuteDirect('DETACH DATABASE ' + DB_ATTACH_ALIAS + ';');
  except
    { Abaikan jika alias belum pernah di-attach }
  end;
end;

procedure TDatabaseManager.CloseConnections;
begin
  FProgressTxDepth := 0;
  FCurriculumTxDepth := 0;

  if FProgressConn <> nil then
  begin
    try
      DetachCurriculumFromProgress;
      if FProgressConn.Connected then
        FProgressConn.Connected := False;
    except
      { Pastikan pelepasan objek tetap berjalan bersih }
    end;
  end;

  if FCurriculumConn <> nil then
  begin
    try
      if FCurriculumConn.Connected then
        FCurriculumConn.Connected := False;
    except
    end;
  end;

  FreeAndNil(FProgressTrans);
  FreeAndNil(FProgressConn);
  FreeAndNil(FCurriculumTrans);
  FreeAndNil(FCurriculumConn);
end;

function TDatabaseManager.Initialize(const ACurriculumDbPath,
  AProgressDbPath: string; const ADllPath: string): Boolean;
var
  TargetDll: string;
begin
  Lock;
  try
    if FInitialized then
      Shutdown;

    Result := False;
    FLastError := '';

    FCurriculumDbPath := ExpandFileName(Trim(ACurriculumDbPath));
    FProgressDbPath := ExpandFileName(Trim(AProgressDbPath));

    { Arahkan SQLite3Conn ke sqlite3.dll 64-bit di folder bin\ sebelum koneksi dibuka }
    if Trim(ADllPath) <> '' then
      TargetDll := ExpandFileName(ADllPath)
    else
      TargetDll := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + DLL_SQLITE3;

    if FileExists(TargetDll) then
      SQLiteLibraryName := TargetDll;

    try
      EnsureParentDir(FCurriculumDbPath);
      EnsureParentDir(FProgressDbPath);

      { 1. Buka dan pastikan skema curriculum.db }
      FCurriculumConn := TSQLite3Connection.Create(nil);
      FCurriculumTrans := TSQLTransaction.Create(nil);
      ConfigureConnection(FCurriculumConn, FCurriculumTrans, FCurriculumDbPath);
      FCurriculumConn.Connected := True;
      ApplyPragmas(FCurriculumConn, True);
      EnsureCurriculumSchema;

      { 2. Buka dan pastikan skema progress.db }
      FProgressConn := TSQLite3Connection.Create(nil);
      FProgressTrans := TSQLTransaction.Create(nil);
      ConfigureConnection(FProgressConn, FProgressTrans, FProgressDbPath);
      FProgressConn.Connected := True;
      ApplyPragmas(FProgressConn, True);
      EnsureProgressSchema;

      { 3. Pasang curriculum.db ke koneksi utama untuk query JOIN lintas database }
      AttachCurriculumToProgress;

      FInitialized := True;
      Result := True;
    except
      on E: Exception do
      begin
        FLastError := E.Message;
        CloseConnections;
        FInitialized := False;
        Result := False;
      end;
    end;
  finally
    Unlock;
  end;
end;

procedure TDatabaseManager.Shutdown;
begin
  Lock;
  try
    CloseConnections;
    FInitialized := False;
  finally
    Unlock;
  end;
end;

procedure TDatabaseManager.Lock;
begin
  EnterCriticalSection(FLock);
end;

procedure TDatabaseManager.Unlock;
begin
  LeaveCriticalSection(FLock);
end;

function TDatabaseManager.CreateQuery(AUseCurriculumConn: Boolean): TSQLQuery;
begin
  Result := TSQLQuery.Create(nil);
  if AUseCurriculumConn then
  begin
    Result.Database := FCurriculumConn;
    Result.Transaction := FCurriculumTrans;
  end
  else
  begin
    Result.Database := FProgressConn;
    Result.Transaction := FProgressTrans;
  end;
  Result.PacketRecords := -1;
end;

procedure TDatabaseManager.BeginTransaction(AUseCurriculumConn: Boolean);
var
  Conn: TSQLite3Connection;
  Depth: PInteger;
begin
  if AUseCurriculumConn then
  begin
    Conn := FCurriculumConn;
    Depth := @FCurriculumTxDepth;
  end
  else
  begin
    Conn := FProgressConn;
    Depth := @FProgressTxDepth;
  end;

  if (Conn = nil) or (not Conn.Connected) then
    raise Exception.Create('Database connection is not active.');

  if Depth^ = 0 then
    Conn.ExecuteDirect('BEGIN IMMEDIATE;')
  else
    Conn.ExecuteDirect(Format('SAVEPOINT sp_%d;', [Depth^]));
  Inc(Depth^);
end;

procedure TDatabaseManager.CommitTransaction(AUseCurriculumConn: Boolean);
var
  Conn: TSQLite3Connection;
  Depth: PInteger;
begin
  if AUseCurriculumConn then
  begin
    Conn := FCurriculumConn;
    Depth := @FCurriculumTxDepth;
  end
  else
  begin
    Conn := FProgressConn;
    Depth := @FProgressTxDepth;
  end;

  if (Conn = nil) or (not Conn.Connected) or (Depth^ <= 0) then
    Exit;

  Dec(Depth^);
  if Depth^ = 0 then
    Conn.ExecuteDirect('COMMIT;')
  else
    Conn.ExecuteDirect(Format('RELEASE SAVEPOINT sp_%d;', [Depth^]));
end;

procedure TDatabaseManager.RollbackTransaction(AUseCurriculumConn: Boolean);
var
  Conn: TSQLite3Connection;
  Depth: PInteger;
begin
  if AUseCurriculumConn then
  begin
    Conn := FCurriculumConn;
    Depth := @FCurriculumTxDepth;
  end
  else
  begin
    Conn := FProgressConn;
    Depth := @FProgressTxDepth;
  end;

  if (Conn = nil) or (not Conn.Connected) or (Depth^ <= 0) then
    Exit;

  Dec(Depth^);
  if Depth^ = 0 then
    Conn.ExecuteDirect('ROLLBACK;')
  else
  begin
    Conn.ExecuteDirect(Format('ROLLBACK TO SAVEPOINT sp_%d;', [Depth^]));
    Conn.ExecuteDirect(Format('RELEASE SAVEPOINT sp_%d;', [Depth^]));
  end;
end;

procedure TDatabaseManager.ExecSQL(const ASql: string;
  AUseCurriculumConn: Boolean);
begin
  if AUseCurriculumConn then
    FCurriculumConn.ExecuteDirect(ASql)
  else
    FProgressConn.ExecuteDirect(ASql);
end;

function TDatabaseManager.GetLastInsertRowId(AUseCurriculumConn: Boolean): Int64;
var
  Q: TSQLQuery;
begin
  Result := 0;
  Q := CreateQuery(AUseCurriculumConn);
  try
    Q.SQL.Text := 'SELECT last_insert_rowid() AS id;';
    Q.Open;
    if not Q.EOF then
      Result := Q.FieldByName('id').AsLargeInt;
  finally
    Q.Free;
  end;
end;

function TDatabaseManager.GetUserVersion(AUseCurriculumConn: Boolean): Integer;
var
  Q: TSQLQuery;
begin
  Result := 0;
  Q := CreateQuery(AUseCurriculumConn);
  try
    Q.SQL.Text := 'PRAGMA user_version;';
    Q.Open;
    if not Q.EOF then
      Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

function TDatabaseManager.IsCurriculumEmpty: Boolean;
var
  Q: TSQLQuery;
begin
  Lock;
  try
    Result := True;
    if not FInitialized then
      Exit;
    Q := CreateQuery(True);
    try
      Q.SQL.Text := 'SELECT COUNT(*) FROM curricula;';
      Q.Open;
      if not Q.EOF then
        Result := Q.Fields[0].AsLargeInt = 0;
    finally
      Q.Free;
    end;
  finally
    Unlock;
  end;
end;

function TDatabaseManager.CheckpointCurriculum: Boolean;
begin
  Lock;
  try
    Result := False;
    if (not FInitialized) or (FCurriculumConn = nil) or (not FCurriculumConn.Connected) then
      Exit;
    try
      FCurriculumConn.ExecuteDirect('PRAGMA wal_checkpoint(PASSIVE);');
      Result := True;
    except
      on E: Exception do
        FLastError := E.Message;
    end;
  finally
    Unlock;
  end;
end;

function TDatabaseManager.BackupCurriculumDb(out ABackupPath: string): Boolean;
var
  SrcW, DstW: UnicodeString;
begin
  ABackupPath := '';
  Lock;
  try
    Result := False;
    if (not FInitialized) or (FCurriculumDbPath = '') or (not FileExists(FCurriculumDbPath)) then
    begin
      FLastError := 'Curriculum database is not initialized.';
      Exit;
    end;

    try
      if (FCurriculumConn <> nil) and FCurriculumConn.Connected then
        FCurriculumConn.ExecuteDirect('PRAGMA wal_checkpoint(PASSIVE);');
    except
      { Tetap lanjutkan penyalinan meski checkpoint pasif sibuk }
    end;

    ABackupPath := FCurriculumDbPath + CURR_DB_BACKUP_SUFFIX;
    SrcW := UnicodeString(FCurriculumDbPath);
    DstW := UnicodeString(ABackupPath);
    if CopyFileW(PWideChar(SrcW), PWideChar(DstW), False) then
      Result := True
    else
    begin
      FLastError := SysErrorMessage(GetLastError);
      ABackupPath := '';
    end;
  finally
    Unlock;
  end;
end;

function TDatabaseManager.ReattachCurriculum: Boolean;
begin
  Lock;
  try
    Result := False;
    if (not FInitialized) or (FProgressConn = nil) or (not FProgressConn.Connected) then
      Exit;
    try
      DetachCurriculumFromProgress;
      AttachCurriculumToProgress;
      Result := True;
    except
      on E: Exception do
        FLastError := E.Message;
    end;
  finally
    Unlock;
  end;
end;

function TDatabaseManager.DeleteProgressForCurriculum(
  const ACurriculumId: string): Boolean;
var
  Q: TSQLQuery;
  CleanId: string;
begin
  CleanId := Trim(ACurriculumId);
  if CleanId = '' then
    Exit(True);

  Lock;
  try
    Result := False;
    if (not FInitialized) or (FProgressConn = nil) or (not FProgressConn.Connected) then
      Exit;

    BeginTransaction(False);
    try
      Q := CreateQuery(False);
      try
        Q.SQL.Text :=
          'DELETE FROM submission_attempts ' +
          'WHERE lesson_id IN (SELECT lesson_id FROM lesson_progress WHERE curriculum_id = :cid);';
        Q.ParamByName('cid').AsString := CleanId;
        Q.ExecSQL;

        Q.SQL.Text := 'DELETE FROM lesson_progress WHERE curriculum_id = :cid;';
        Q.ParamByName('cid').AsString := CleanId;
        Q.ExecSQL;
      finally
        Q.Free;
      end;

      CommitTransaction(False);
      Result := True;
    except
      on E: Exception do
      begin
        RollbackTransaction(False);
        FLastError := E.Message;
      end;
    end;
  finally
    Unlock;
  end;
end;

function TDatabaseManager.CleanupOrphanedProgress: Boolean;
begin
  Lock;
  try
    Result := False;
    if (not FInitialized) or (FProgressConn = nil) or (not FProgressConn.Connected) then
      Exit;

    BeginTransaction(False);
    try
      FProgressConn.ExecuteDirect(
        'DELETE FROM submission_attempts ' +
        'WHERE lesson_id NOT IN (SELECT lesson_id FROM ' + DB_ATTACH_ALIAS + '.lessons);'
      );
      FProgressConn.ExecuteDirect(
        'DELETE FROM lesson_progress ' +
        'WHERE lesson_id NOT IN (SELECT lesson_id FROM ' + DB_ATTACH_ALIAS + '.lessons);'
      );
      CommitTransaction(False);
      Result := True;
    except
      on E: Exception do
      begin
        RollbackTransaction(False);
        FLastError := E.Message;
      end;
    end;
  finally
    Unlock;
  end;
end;

function DbMgr: TDatabaseManager;
begin
  if GDatabaseManager = nil then
    GDatabaseManager := TDatabaseManager.Create;
  Result := GDatabaseManager;
end;

finalization
  FreeAndNil(GDatabaseManager);

end.
