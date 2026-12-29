unit uCurriculumSeeder;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uDatabaseManager;

type
  { Seeder kurikulum bawaan Python 64-bit ke dalam curriculum.db.
    Menggunakan prepared parameterized queries dalam satu transaksi tunggal
    agar inisialisasi awal berjalan cepat, atomik, dan idempoten. }
  TCurriculumSeeder = class
  public
    class function SeedIfEmpty(ADb: TDatabaseManager = nil): Boolean;
    class function SeedDefaultCurriculum(ADb: TDatabaseManager = nil;
      AForceOverwrite: Boolean = False): Boolean;
  end;

implementation

uses
  DB,
  SQLDB,
  uAppConsts;

const
  LF = #10;

class function TCurriculumSeeder.SeedIfEmpty(ADb: TDatabaseManager): Boolean;
var
  Mgr: TDatabaseManager;
begin
  if ADb <> nil then
    Mgr := ADb
  else
    Mgr := DbMgr;

  if (Mgr = nil) or (not Mgr.Initialized) then
    Exit(False);

  if Mgr.IsCurriculumEmpty then
    Result := SeedDefaultCurriculum(Mgr, False)
  else
    Result := True;
end;

class function TCurriculumSeeder.SeedDefaultCurriculum(ADb: TDatabaseManager;
  AForceOverwrite: Boolean): Boolean;
var
  Mgr: TDatabaseManager;
  QCur, QChap, QLesson, QHint, QTest: TSQLQuery;
  InsertVerb, NowIso: string;

  procedure AddCurriculum(const AId, ATitle, ADesc, AVer, AAuthor, APolicy: string);
  begin
    QCur.ParamByName('curriculum_id').AsString := AId;
    QCur.ParamByName('title').AsString := ATitle;
    QCur.ParamByName('description').AsString := ADesc;
    QCur.ParamByName('version').AsString := AVer;
    QCur.ParamByName('author').AsString := AAuthor;
    QCur.ParamByName('access_policy').AsString := APolicy;
    QCur.ParamByName('created_at').AsString := NowIso;
    QCur.ParamByName('updated_at').AsString := NowIso;
    QCur.ExecSQL;
  end;

  procedure AddChapter(const AId, ACurrId: string; AOrder: Integer;
    const ATitle, ASummary, APrereqId: string; AMinPassRatio: Double);
  var
    P: TParam;
  begin
    QChap.ParamByName('chapter_id').AsString := AId;
    QChap.ParamByName('curriculum_id').AsString := ACurrId;
    QChap.ParamByName('order_index').AsInteger := AOrder;
    QChap.ParamByName('title').AsString := ATitle;
    QChap.ParamByName('summary').AsString := ASummary;
    P := QChap.ParamByName('prerequisite_chapter_id');
    if APrereqId = '' then
    begin
      P.DataType := ftString;
      P.Clear;
    end
    else
      P.AsString := APrereqId;
    QChap.ParamByName('min_pass_ratio').AsFloat := AMinPassRatio;
    QChap.ExecSQL;
  end;

  procedure AddLesson(const AId, AChapId: string; AOrder: Integer;
    const ATitle, ALessonType, AInstruction, AStarter, ASolution: string;
    ADefaultTimeoutMs: Integer; AIsRequired: Boolean; AUnlockAfter: Integer);
  begin
    QLesson.ParamByName('lesson_id').AsString := AId;
    QLesson.ParamByName('chapter_id').AsString := AChapId;
    QLesson.ParamByName('order_index').AsInteger := AOrder;
    QLesson.ParamByName('title').AsString := ATitle;
    QLesson.ParamByName('lesson_type').AsString := ALessonType;
    QLesson.ParamByName('instruction_md').AsString := AInstruction;
    QLesson.ParamByName('starter_code').AsString := AStarter;
    QLesson.ParamByName('solution_code').AsString := ASolution;
    QLesson.ParamByName('default_timeout_ms').AsInteger := ADefaultTimeoutMs;
    QLesson.ParamByName('is_required').AsInteger := Ord(AIsRequired);
    QLesson.ParamByName('unlock_solution_after_attempts').AsInteger := AUnlockAfter;
    QLesson.ExecSQL;
  end;

  procedure AddHint(const AHintId, ALessonId: string; ALevel: Integer;
    const AText: string);
  begin
    QHint.ParamByName('hint_id').AsString := AHintId;
    QHint.ParamByName('lesson_id').AsString := ALessonId;
    QHint.ParamByName('hint_level').AsInteger := ALevel;
    QHint.ParamByName('hint_text').AsString := AText;
    QHint.ExecSQL;
  end;

  procedure AddTest(const ATcId, ALessonId: string; AOrder: Integer;
    const ATitle, ATestType: string; AIsHidden, AIsRequired: Boolean;
    AWeight, ATimeoutMs: Integer; const AFailureHint, AConfigJson: string);
  var
    P: TParam;
  begin
    QTest.ParamByName('test_case_id').AsString := ATcId;
    QTest.ParamByName('lesson_id').AsString := ALessonId;
    QTest.ParamByName('order_index').AsInteger := AOrder;
    QTest.ParamByName('title').AsString := ATitle;
    QTest.ParamByName('test_type').AsString := ATestType;
    QTest.ParamByName('is_hidden').AsInteger := Ord(AIsHidden);
    QTest.ParamByName('is_required').AsInteger := Ord(AIsRequired);
    QTest.ParamByName('weight').AsInteger := AWeight;
    P := QTest.ParamByName('timeout_ms');
    if ATimeoutMs <= 0 then
    begin
      P.DataType := ftInteger;
      P.Clear;
    end
    else
      P.AsInteger := ATimeoutMs;
    QTest.ParamByName('failure_hint').AsString := AFailureHint;
    QTest.ParamByName('config_json').AsString := AConfigJson;
    QTest.ExecSQL;
  end;

begin
  Result := False;
  if ADb <> nil then
    Mgr := ADb
  else
    Mgr := DbMgr;

  if (Mgr = nil) or (not Mgr.Initialized) then
    Exit(False);

  if AForceOverwrite then
    InsertVerb := 'INSERT OR REPLACE'
  else
    InsertVerb := 'INSERT OR IGNORE';

  NowIso := NowUtcIso8601;

  Mgr.Lock;
  try
    QCur := Mgr.CreateQuery(True);
    QChap := Mgr.CreateQuery(True);
    QLesson := Mgr.CreateQuery(True);
    QHint := Mgr.CreateQuery(True);
    QTest := Mgr.CreateQuery(True);
    try
      QCur.SQL.Text := InsertVerb +
        ' INTO curricula (curriculum_id, title, description, version, author, access_policy, created_at, updated_at) ' +
        'VALUES (:curriculum_id, :title, :description, :version, :author, :access_policy, :created_at, :updated_at);';
      QCur.Prepare;

      QChap.SQL.Text := InsertVerb +
        ' INTO chapters (chapter_id, curriculum_id, order_index, title, summary, prerequisite_chapter_id, min_pass_ratio) ' +
        'VALUES (:chapter_id, :curriculum_id, :order_index, :title, :summary, :prerequisite_chapter_id, :min_pass_ratio);';
      QChap.Prepare;

      QLesson.SQL.Text := InsertVerb +
        ' INTO lessons (lesson_id, chapter_id, order_index, title, lesson_type, instruction_md, ' +
        'starter_code, solution_code, default_timeout_ms, is_required, unlock_solution_after_attempts) ' +
        'VALUES (:lesson_id, :chapter_id, :order_index, :title, :lesson_type, :instruction_md, ' +
        ':starter_code, :solution_code, :default_timeout_ms, :is_required, :unlock_solution_after_attempts);';
      QLesson.Prepare;

      QHint.SQL.Text := InsertVerb +
        ' INTO lesson_hints (hint_id, lesson_id, hint_level, hint_text) ' +
        'VALUES (:hint_id, :lesson_id, :hint_level, :hint_text);';
      QHint.Prepare;

      QTest.SQL.Text := InsertVerb +
        ' INTO test_cases (test_case_id, lesson_id, order_index, title, test_type, ' +
        'is_hidden, is_required, weight, timeout_ms, failure_hint, config_json) ' +
        'VALUES (:test_case_id, :lesson_id, :order_index, :title, :test_type, ' +
        ':is_hidden, :is_required, :weight, :timeout_ms, :failure_hint, :config_json);';
      QTest.Prepare;

      Mgr.BeginTransaction(True);
      try
        { ==================== Kurikulum Utama ==================== }
        AddCurriculum(
          DEFAULT_CURRICULUM_ID,
          'Pemrograman Python Dasar hingga Menengah',
          'Kurikulum praktik terstruktur Python 64-bit mencakup sintaks dasar, struktur kontrol, fungsi, struktur data, dan OOP.',
          '1.0.0',
          'PyTrainerIDE Team',
          ACCESS_FREE
        );

        { ==================== BAB 1: Dasar Python & Variabel ==================== }
        AddChapter(
          'py_basic_ch01', DEFAULT_CURRICULUM_ID, 1,
          'Bab 1: Dasar Python & Variabel',
          'Memahami fungsi print, variabel, tipe data dasar, dan operasi aritmatika.',
          '', 1.0
        );

        { --- Latihan 1.1 --- }
        AddLesson(
          'py_basic_ch01_l01', 'py_basic_ch01', 1,
          '1.1 Sintaks Dasar & Output', LESSON_TYPE_EXERCISE,
          'Cetak dua baris teks berikut persis menggunakan fungsi `print()`:' + LF +
          'Baris 1: `Halo, Python!` + ' + LF +
          'Baris 2: `Siap belajar pemrograman.`' + LF +
          'Pastikan ejaan, tanda baca, dan kapitalisasi sesuai.',
          '# Latihan 1.1: Sintaks Dasar & Output' + LF +
          '# Cetak dua baris teks sesuai instruksi di atas.' + LF +
          'print("")' + LF,
          'print("Halo, Python!")' + LF +
          'print("Siap belajar pemrograman.")' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch01_l01_h1', 'py_basic_ch01_l01', 1,
          'Gunakan fungsi bawaan print() untuk menampilkan teks ke layar konsol.');
        AddHint('py_basic_ch01_l01_h2', 'py_basic_ch01_l01', 2,
          'Panggil print() dua kali secara berurutan, satu untuk setiap baris teks.');
        AddHint('py_basic_ch01_l01_h3', 'py_basic_ch01_l01', 3,
          'Contoh pola: print("Teks baris 1") diikuti print("Teks baris 2"). Perhatikan huruf kapital dan titik.');
        AddTest(
          'py_basic_ch01_l01_tc01', 'py_basic_ch01_l01', 1,
          'TC-01: Cek Pemanggilan print()', TEST_TYPE_AST_CHECK,
          False, True, 30, 0,
          'Pastikan kode memanggil fungsi print().',
          '{"schema_version":1,"required_calls":["print"],"forbidden_calls":["eval","exec"]}'
        );
        AddTest(
          'py_basic_ch01_l01_tc02', 'py_basic_ch01_l01', 2,
          'TC-02: Pencocokan Output Standar', TEST_TYPE_OUTPUT_MATCH,
          False, True, 70, 0,
          'Periksa kembali kapitalisasi, koma, dan tanda titik pada kedua baris.',
          '{"schema_version":1,"match_mode":"exact","expected_output":"Halo, Python!\nSiap belajar pemrograman.","normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":false,"collapse_spaces":false}}'
        );

        { --- Latihan 1.2 --- }
        AddLesson(
          'py_basic_ch01_l02', 'py_basic_ch01', 2,
          '1.2 Variabel & Tipe Data', LESSON_TYPE_EXERCISE,
          'Buat variabel `nama = "Andi"`, `umur = 20`, dan `tinggi = 172.5`.' + LF +
          'Cetak dalam format satu baris: `Nama: Andi | Umur: 20 | Tinggi: 172.5 cm`.',
          '# Latihan 1.2: Variabel & Tipe Data' + LF +
          'nama = "Andi"' + LF +
          'umur = 20' + LF +
          'tinggi = 172.5' + LF +
          '# Cetak menggunakan f-string' + LF,
          'nama = "Andi"' + LF +
          'umur = 20' + LF +
          'tinggi = 172.5' + LF +
          'print(f"Nama: {nama} | Umur: {umur} | Tinggi: {tinggi} cm")' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch01_l02_h1', 'py_basic_ch01_l02', 1,
          'Gunakan f-string (f"...") agar variabel mudah disisipkan ke dalam teks.');
        AddHint('py_basic_ch01_l02_h2', 'py_basic_ch01_l02', 2,
          'Bungkus nama variabel dengan tanda kurung kurawal seperti {nama}, {umur}, dan {tinggi}.');
        AddHint('py_basic_ch01_l02_h3', 'py_basic_ch01_l02', 3,
          'Periksa spasi di sekitar pemisah "|" serta akhiran " cm".');
        AddTest(
          'py_basic_ch01_l02_tc01', 'py_basic_ch01_l02', 1,
          'TC-01: Cek Penggunaan Variabel', TEST_TYPE_AST_CHECK,
          False, True, 30, 0,
          'Jangan menulis output secara langsung tanpa variabel.',
          '{"schema_version":1,"required_nodes":["Assign"],"forbid_hardcoded_literals":["Nama: Andi | Umur: 20 | Tinggi: 172.5 cm"]}'
        );
        AddTest(
          'py_basic_ch01_l02_tc02', 'py_basic_ch01_l02', 2,
          'TC-02: Output Format Biodata', TEST_TYPE_OUTPUT_MATCH,
          False, True, 70, 0,
          'Pastikan format output persis: Nama: Andi | Umur: 20 | Tinggi: 172.5 cm',
          '{"schema_version":1,"match_mode":"exact","expected_output":"Nama: Andi | Umur: 20 | Tinggi: 172.5 cm","normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":false,"collapse_spaces":false}}'
        );

        { --- Latihan 1.3 --- }
        AddLesson(
          'py_basic_ch01_l03', 'py_basic_ch01', 3,
          '1.3 Operator Aritmatika', LESSON_TYPE_EXERCISE,
          'Baca dua bilangan bulat `panjang` dan `lebar` dari `input()`, lalu cetak luas persegi panjang dengan format: `Luas: <hasil>`.',
          '# Latihan 1.3: Operator Aritmatika' + LF +
          'panjang = int(input())' + LF +
          'lebar = int(input())' + LF +
          '# Hitung dan cetak luas' + LF,
          'panjang = int(input())' + LF +
          'lebar = int(input())' + LF +
          'luas = panjang * lebar' + LF +
          'print(f"Luas: {luas}")' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch01_l03_h1', 'py_basic_ch01_l03', 1,
          'Konversi hasil input() ke integer menggunakan int() sebelum dikalikan.');
        AddHint('py_basic_ch01_l03_h2', 'py_basic_ch01_l03', 2,
          'Gunakan operator perkalian (*) untuk menghitung panjang * lebar.');
        AddHint('py_basic_ch01_l03_h3', 'py_basic_ch01_l03', 3,
          'Cetak hasil dengan format print(f"Luas: {luas}").');
        AddTest(
          'py_basic_ch01_l03_tc01', 'py_basic_ch01_l03', 1,
          'TC-01: Input 8 dan 5', TEST_TYPE_IO_SIM,
          False, True, 50, 0,
          'Untuk panjang=8 dan lebar=5, output harus Luas: 40.',
          '{"schema_version":1,"stdin_lines":["8","5"],"match_mode":"exact","expected_output":"Luas: 40","ignore_prompts":true,"normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":false,"collapse_spaces":false}}'
        );
        AddTest(
          'py_basic_ch01_l03_tc02', 'py_basic_ch01_l03', 2,
          'TC-02: Kasus Tersembunyi (Angka Besar)', TEST_TYPE_IO_SIM,
          True, True, 50, 0,
          'Pastikan perhitungan menggunakan nilai dari input(), bukan angka tetap.',
          '{"schema_version":1,"stdin_lines":["25","12"],"match_mode":"exact","expected_output":"Luas: 300","ignore_prompts":true,"normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":false,"collapse_spaces":false}}'
        );

        { ==================== BAB 2: Struktur Kontrol ==================== }
        AddChapter(
          'py_basic_ch02', DEFAULT_CURRICULUM_ID, 2,
          'Bab 2: Struktur Kontrol',
          'Menguasai percabangan logika if-elif-else serta perulangan for dan while.',
          'py_basic_ch01', 1.0
        );

        { --- Latihan 2.1 --- }
        AddLesson(
          'py_basic_ch02_l01', 'py_basic_ch02', 1,
          '2.1 Percabangan if-elif-else', LESSON_TYPE_EXERCISE,
          'Baca `nama` (string) dan `nilai` (integer) dari `input()`.' + LF +
          'Jika `nilai >= 75`, cetak `Selamat <nama>, status: LULUS`.' + LF +
          'Jika kurang dari 75, cetak `Maaf <nama>, status: BELUM LULUS`.',
          '# Latihan 2.1: Percabangan if-elif-else' + LF +
          'nama = input().strip()' + LF +
          'nilai = int(input())' + LF +
          '# Tulis percabangan di bawah ini' + LF,
          'nama = input().strip()' + LF +
          'nilai = int(input())' + LF +
          'if nilai >= 75:' + LF +
          '    print(f"Selamat {nama}, status: LULUS")' + LF +
          'else:' + LF +
          '    print(f"Maaf {nama}, status: BELUM LULUS")' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch02_l01_h1', 'py_basic_ch02_l01', 1,
          'Gunakan kondisi if nilai >= 75: dan cabang else: untuk dua kemungkinan status.');
        AddHint('py_basic_ch02_l01_h2', 'py_basic_ch02_l01', 2,
          'Perhatikan nilai batas tepat 75 tetap masuk kategori LULUS (>=, bukan >).');
        AddHint('py_basic_ch02_l01_h3', 'py_basic_ch02_l01', 3,
          'Pastikan teks output memuat nama dan status sesuai format instruksi.');
        AddTest(
          'py_basic_ch02_l01_tc01', 'py_basic_ch02_l01', 1,
          'TC-01: Nilai Lulus (Budi, 85)', TEST_TYPE_IO_SIM,
          False, True, 40, 0,
          'Untuk Budi dengan nilai 85, cetak Selamat Budi, status: LULUS.',
          '{"schema_version":1,"stdin_lines":["Budi","85"],"match_mode":"contains","expected_output":"Selamat Budi, status: LULUS","ignore_prompts":true,"normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":true,"collapse_spaces":true}}'
        );
        AddTest(
          'py_basic_ch02_l01_tc02', 'py_basic_ch02_l01', 2,
          'TC-02: Nilai Tidak Lulus (Siti, 60)', TEST_TYPE_IO_SIM,
          False, True, 30, 0,
          'Untuk nilai di bawah 75, cetak Maaf Siti, status: BELUM LULUS.',
          '{"schema_version":1,"stdin_lines":["Siti","60"],"match_mode":"contains","expected_output":"Maaf Siti, status: BELUM LULUS","ignore_prompts":true,"normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":true,"collapse_spaces":true}}'
        );
        AddTest(
          'py_basic_ch02_l01_tc03', 'py_basic_ch02_l01', 3,
          'TC-03: Kasus Batas Tersembunyi (Nilai 75)', TEST_TYPE_IO_SIM,
          True, True, 30, 0,
          'Periksa kembali operator pembanding untuk nilai batas tepat 75.',
          '{"schema_version":1,"stdin_lines":["Rina","75"],"match_mode":"contains","expected_output":"Selamat Rina, status: LULUS","ignore_prompts":true,"normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":true,"collapse_spaces":true}}'
        );

        { --- Latihan 2.2 --- }
        AddLesson(
          'py_basic_ch02_l02', 'py_basic_ch02', 2,
          '2.2 Perulangan for & while', LESSON_TYPE_EXERCISE,
          'Gunakan perulangan `for` untuk menjumlahkan seluruh bilangan bulat dari 1 sampai 100 (inklusif), lalu cetak hasilnya saja (tanpa teks tambahan).',
          '# Latihan 2.2: Jumlah 1 sampai 100 dengan for' + LF +
          'total = 0' + LF +
          '# Lengkapi perulangan for' + LF +
          'print(total)' + LF,
          'total = 0' + LF +
          'for i in range(1, 101):' + LF +
          '    total += i' + LF +
          'print(total)' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch02_l02_h1', 'py_basic_ch02_l02', 1,
          'Gunakan range(1, 101) karena batas akhir range() bersifat eksklusif.');
        AddHint('py_basic_ch02_l02_h2', 'py_basic_ch02_l02', 2,
          'Di dalam blok for, tambahkan setiap angka ke variabel akumulator total.');
        AddHint('py_basic_ch02_l02_h3', 'py_basic_ch02_l02', 3,
          'Jangan langsung menulis print(5050); pemeriksaan AST mewajibkan struktur for.');
        AddTest(
          'py_basic_ch02_l02_tc01', 'py_basic_ch02_l02', 1,
          'TC-01: Cek Struktur For & Anti-Hardcode', TEST_TYPE_AST_CHECK,
          False, True, 40, 0,
          'Wajib menggunakan perulangan for dan dilarang menulis angka 5050 secara langsung.',
          '{"schema_version":1,"required_nodes":["For"],"forbid_hardcoded_literals":["5050"]}'
        );
        AddTest(
          'py_basic_ch02_l02_tc02', 'py_basic_ch02_l02', 2,
          'TC-02: Hasil Penjumlahan 1..100', TEST_TYPE_OUTPUT_MATCH,
          False, True, 60, 0,
          'Jumlah bilangan 1 hingga 100 seharusnya 5050.',
          '{"schema_version":1,"match_mode":"exact","expected_output":"5050","normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":false,"collapse_spaces":false}}'
        );

        { --- Latihan 2.3 --- }
        AddLesson(
          'py_basic_ch02_l03', 'py_basic_ch02', 3,
          '2.3 Latihan: Bilangan Prima', LESSON_TYPE_CHALLENGE,
          'Buat fungsi `is_prima(n: int) -> bool` yang mengembalikan `True` jika `n` adalah bilangan prima, dan `False` jika bukan (termasuk bilangan <= 1).',
          '# Latihan 2.3: Bilangan Prima' + LF +
          'def is_prima(n: int) -> bool:' + LF +
          '    # Tulis logika pengecekan prima di sini' + LF +
          '    return False' + LF,
          'def is_prima(n: int) -> bool:' + LF +
          '    if n < 2:' + LF +
          '        return False' + LF +
          '    for i in range(2, int(n ** 0.5) + 1):' + LF +
          '        if n % i == 0:' + LF +
          '            return False' + LF +
          '    return True' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch02_l03_h1', 'py_basic_ch02_l03', 1,
          'Bilangan kurang dari 2 (seperti 0, 1, atau negatif) bukan bilangan prima.');
        AddHint('py_basic_ch02_l03_h2', 'py_basic_ch02_l03', 2,
          'Periksa apakah ada pembagi antara 2 sampai akar kuadrat n yang menghasilkan n % i == 0.');
        AddHint('py_basic_ch02_l03_h3', 'py_basic_ch02_l03', 3,
          'Gunakan range(2, int(n ** 0.5) + 1) agar efisien dan tetap benar untuk n = 2.');
        AddTest(
          'py_basic_ch02_l03_tc01', 'py_basic_ch02_l03', 1,
          'TC-01: Cek Definisi Fungsi', TEST_TYPE_AST_CHECK,
          False, True, 20, 0,
          'Pastikan fungsi is_prima didefinisikan dengan def.',
          '{"schema_version":1,"required_nodes":["FunctionDef"],"min_function_count":1}'
        );
        AddTest(
          'py_basic_ch02_l03_tc02', 'py_basic_ch02_l03', 2,
          'TC-02: Unit Test is_prima(17)', TEST_TYPE_UNIT_TEST,
          False, True, 30, 0,
          '17 adalah bilangan prima dan harus mengembalikan True.',
          '{"schema_version":1,"target_type":"function","target_name":"is_prima","call_args":[17],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":true,"expected_type":"bool"},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch02_l03_tc03', 'py_basic_ch02_l03', 3,
          'TC-03: Unit Test is_prima(1)', TEST_TYPE_UNIT_TEST,
          False, True, 25, 0,
          '1 bukan bilangan prima dan harus mengembalikan False.',
          '{"schema_version":1,"target_type":"function","target_name":"is_prima","call_args":[1],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":false,"expected_type":"bool"},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch02_l03_tc04', 'py_basic_ch02_l03', 4,
          'TC-04: Kasus Tersembunyi (n=2 dan Komposit)', TEST_TYPE_UNIT_TEST,
          True, True, 25, 0,
          'Pastikan kasus batas bilangan prima terkecil (2) ditangani dengan benar.',
          '{"schema_version":1,"target_type":"function","target_name":"is_prima","call_args":[2],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":true,"expected_type":"bool"},"allow_stdout":true}'
        );

        { ==================== BAB 3: Fungsi & Pemrosesan Data ==================== }
        AddChapter(
          'py_basic_ch03', DEFAULT_CURRICULUM_ID, 3,
          'Bab 3: Fungsi & Pemrosesan Data',
          'Merancang fungsi modular, argumen default, nilai kembalian, dan rekursi.',
          'py_basic_ch02', 1.0
        );

        { --- Latihan 3.1 --- }
        AddLesson(
          'py_basic_ch03_l01', 'py_basic_ch03', 1,
          '3.1 Pengenalan Fungsi & Argumen', LESSON_TYPE_EXERCISE,
          'Buat fungsi `sapa_pengguna(nama: str, peran: str = "Peserta") -> str` yang mengembalikan string `"Halo, <nama> (<peran>)!"`.',
          '# Latihan 3.1: Pengenalan Fungsi & Argumen' + LF +
          'def sapa_pengguna(nama: str, peran: str = "Peserta") -> str:' + LF +
          '    return ""' + LF,
          'def sapa_pengguna(nama: str, peran: str = "Peserta") -> str:' + LF +
          '    return f"Halo, {nama} ({peran})!"' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch03_l01_h1', 'py_basic_ch03_l01', 1,
          'Fungsi harus mengembalikan (return) nilai string, bukan hanya mencetaknya.');
        AddHint('py_basic_ch03_l01_h2', 'py_basic_ch03_l01', 2,
          'Gunakan parameter default peran: str = "Peserta" pada definisi fungsi.');
        AddHint('py_basic_ch03_l01_h3', 'py_basic_ch03_l01', 3,
          'Kembalikan f"Halo, {nama} ({peran})!" dengan spasi dan tanda seru yang tepat.');
        AddTest(
          'py_basic_ch03_l01_tc01', 'py_basic_ch03_l01', 1,
          'TC-01: Argumen Default', TEST_TYPE_UNIT_TEST,
          False, True, 50, 0,
          'Memanggil sapa_pengguna("Dina") harus menghasilkan "Halo, Dina (Peserta)!".',
          '{"schema_version":1,"target_type":"function","target_name":"sapa_pengguna","call_args":["Dina"],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":"Halo, Dina (Peserta)!","expected_type":"str"},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch03_l01_tc02', 'py_basic_ch03_l01', 2,
          'TC-02: Argumen Keyword (Tersembunyi)', TEST_TYPE_UNIT_TEST,
          True, True, 50, 0,
          'Pastikan parameter kedua dapat diisi melalui argumen posisi atau keyword peran.',
          '{"schema_version":1,"target_type":"function","target_name":"sapa_pengguna","call_args":["Budi"],"call_kwargs":{"peran":"Mentor"},"assertion":{"operator":"equals","expected_value":"Halo, Budi (Mentor)!","expected_type":"str"},"allow_stdout":true}'
        );

        { --- Latihan 3.2 (Sesuai Visual Mockup GUI Utama) --- }
        AddLesson(
          'py_basic_ch03_l02', 'py_basic_ch03', 2,
          '3.2 Latihan: hitung_diskon', LESSON_TYPE_EXERCISE,
          'Buat fungsi `hitung_diskon(total_belanja: float, persen_diskon: float, member: bool = True) -> float`.' + LF +
          'Hitung potongan awal berdasarkan `persen_diskon`. Jika `member=True`, berikan tambahan diskon 5% dari total setelah diskon awal. Kembalikan nilai akhir berupa `float`.' + LF +
          'Tambahkan uji cetak di bawah blok utama: `print(f"Total akhir: Rp {hitung_diskon(100000, 15, True):.1f}")`.',
          '# Latihan 3.2: Fungsi hitung_diskon' + LF +
          'def hitung_diskon(total_belanja: float, persen_diskon: float, member: bool = True) -> float:' + LF +
          '    """Menghitung total akhir belanja setelah diskon."""' + LF +
          '    # Tulis implementasi Anda di sini' + LF +
          '    return float(total_belanja)' + LF + LF +
          '# Uji coba fungsi' + LF +
          'hasil = hitung_diskon(100000, 15, True)' + LF +
          'print(f"Total akhir: Rp {hasil:.1f}")' + LF,
          '# Latihan 3.2: Fungsi hitung_diskon' + LF +
          'def hitung_diskon(total_belanja: float, persen_diskon: float, member: bool = True) -> float:' + LF +
          '    """Menghitung total akhir belanja setelah diskon."""' + LF +
          '    potongan_awal = total_belanja * (persen_diskon / 100.0)' + LF +
          '    setelah_diskon = total_belanja - potongan_awal' + LF + LF +
          '    if member:' + LF +
          '        diskon_member = setelah_diskon * 0.05' + LF +
          '        setelah_diskon -= diskon_member' + LF + LF +
          '    return float(setelah_diskon)' + LF + LF +
          '# Uji coba fungsi' + LF +
          'hasil = hitung_diskon(100000, 15, True)' + LF +
          'print(f"Total akhir: Rp {hasil:.1f}")' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch03_l02_h1', 'py_basic_ch03_l02', 1,
          'Diskon tambahan 5% untuk member dihitung dari sisa total setelah diskon awal, bukan langsung menjumlahkan persentase.');
        AddHint('py_basic_ch03_l02_h2', 'py_basic_ch03_l02', 2,
          'Hitung setelah_diskon = total_belanja * (1 - persen_diskon / 100.0), lalu jika member bernilai True kalikan dengan 0.95.');
        AddHint('py_basic_ch03_l02_h3', 'py_basic_ch03_l02', 3,
          'Pastikan nilai kembalian selalu bertipe float dengan return float(setelah_diskon).');
        AddTest(
          'py_basic_ch03_l02_tc01', 'py_basic_ch03_l02', 1,
          'TC-01: Cek Struktur Fungsi (AST)', TEST_TYPE_AST_CHECK,
          False, True, 15, 0,
          'Pastikan fungsi hitung_diskon dibuat tanpa menggunakan eval/exec.',
          '{"schema_version":1,"required_nodes":["FunctionDef","If"],"forbidden_calls":["eval","exec"],"min_function_count":1}'
        );
        AddTest(
          'py_basic_ch03_l02_tc02', 'py_basic_ch03_l02', 2,
          'TC-02: Output Match Demo Utama', TEST_TYPE_OUTPUT_MATCH,
          False, True, 25, 0,
          'Output harus memuat "Total akhir: Rp 80750.0".',
          '{"schema_version":1,"match_mode":"contains","expected_output":"Total akhir: Rp 80750.0","normalize":{"normalize_newlines":true,"trim_trailing_whitespace":true,"strip_final_newline":true,"ignore_case":false,"collapse_spaces":false}}'
        );
        AddTest(
          'py_basic_ch03_l02_tc03', 'py_basic_ch03_l02', 3,
          'TC-03: Unit Test (hitung_diskon Member)', TEST_TYPE_UNIT_TEST,
          False, True, 35, 0,
          'hitung_diskon(100000, 15, member=True) harus mengembalikan 80750.0 bertipe float.',
          '{"schema_version":1,"target_type":"function","target_name":"hitung_diskon","call_args":[100000,15],"call_kwargs":{"member":true},"assertion":{"operator":"almost_equal","expected_value":80750.0,"expected_type":"float","tolerance":0.01},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch03_l02_tc04', 'py_basic_ch03_l02', 4,
          'TC-04: Hidden Case (Non-Member)', TEST_TYPE_UNIT_TEST,
          True, True, 25, 0,
          'Periksa percabangan ketika argumen member bernilai False.',
          '{"schema_version":1,"target_type":"function","target_name":"hitung_diskon","call_args":[100000,15],"call_kwargs":{"member":false},"assertion":{"operator":"almost_equal","expected_value":85000.0,"expected_type":"float","tolerance":0.01},"allow_stdout":true}'
        );

        { --- Latihan 3.3 --- }
        AddLesson(
          'py_basic_ch03_l03', 'py_basic_ch03', 3,
          '3.3 Fungsi Rekursif', LESSON_TYPE_CHALLENGE,
          'Buat fungsi rekursif `faktorial(n: int) -> int` yang menghitung n!.' + LF +
          'Jika `n < 0`, picu `ValueError`. Dilarang menggunakan modul `math`.',
          '# Latihan 3.3: Fungsi Rekursif Faktorial' + LF +
          'def faktorial(n: int) -> int:' + LF +
          '    # Implementasikan secara rekursif' + LF +
          '    return 1' + LF,
          'def faktorial(n: int) -> int:' + LF +
          '    if n < 0:' + LF +
          '        raise ValueError("n tidak boleh negatif")' + LF +
          '    if n <= 1:' + LF +
          '        return 1' + LF +
          '    return n * faktorial(n - 1)' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch03_l03_h1', 'py_basic_ch03_l03', 1,
          'Tentukan base case terlebih dahulu: faktorial(0) = 1 dan faktorial(1) = 1.');
        AddHint('py_basic_ch03_l03_h2', 'py_basic_ch03_l03', 2,
          'Untuk n > 1, kembalikan n * faktorial(n - 1).');
        AddHint('py_basic_ch03_l03_h3', 'py_basic_ch03_l03', 3,
          'Tambahkan validasi if n < 0: raise ValueError(...) sebelum langkah rekursif.');
        AddTest(
          'py_basic_ch03_l03_tc01', 'py_basic_ch03_l03', 1,
          'TC-01: Cek Rekursi & Larangan Import math', TEST_TYPE_AST_CHECK,
          False, True, 25, 0,
          'Gunakan panggilan rekursif faktorial() dan jangan mengimpor modul math.',
          '{"schema_version":1,"required_calls":["faktorial"],"forbidden_imports":["math"]}'
        );
        AddTest(
          'py_basic_ch03_l03_tc02', 'py_basic_ch03_l03', 2,
          'TC-02: Unit Test faktorial(5)', TEST_TYPE_UNIT_TEST,
          False, True, 40, 0,
          'faktorial(5) harus mengembalikan 120.',
          '{"schema_version":1,"target_type":"function","target_name":"faktorial","call_args":[5],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":120,"expected_type":"int"},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch03_l03_tc03', 'py_basic_ch03_l03', 3,
          'TC-03: Validasi Exception Nilai Negatif', TEST_TYPE_UNIT_TEST,
          True, True, 35, 0,
          'Input negatif wajib memicu ValueError.',
          '{"schema_version":1,"target_type":"function","target_name":"faktorial","call_args":[-3],"call_kwargs":{},"assertion":{"operator":"raises","expected_exception":"ValueError"},"allow_stdout":true}'
        );

        { ==================== BAB 4: Struktur Data List & Dictionary ==================== }
        AddChapter(
          'py_basic_ch04', DEFAULT_CURRICULUM_ID, 4,
          'Bab 4: Struktur Data List & Dictionary',
          'Mengolah koleksi data menggunakan List, list comprehension, dan Dictionary.',
          'py_basic_ch03', 1.0
        );

        { --- Latihan 4.1 --- }
        AddLesson(
          'py_basic_ch04_l01', 'py_basic_ch04', 1,
          '4.1 Filter & Transformasi List', LESSON_TYPE_EXERCISE,
          'Buat fungsi `kuadrat_genap(angka: list) -> list` yang menerima list bilangan bulat dan mengembalikan list baru berisi kuadrat dari setiap bilangan genap saja (urutannya dipertahankan).',
          '# Latihan 4.1: Filter & Transformasi List' + LF +
          'def kuadrat_genap(angka: list) -> list:' + LF +
          '    return []' + LF,
          'def kuadrat_genap(angka: list) -> list:' + LF +
          '    return [x * x for x in angka if x % 2 == 0]' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch04_l01_h1', 'py_basic_ch04_l01', 1,
          'Bilangan genap memiliki sisa bagi 0 terhadap 2 (x % 2 == 0).');
        AddHint('py_basic_ch04_l01_h2', 'py_basic_ch04_l01', 2,
          'Anda dapat memakai list comprehension: [x * x for x in angka if ...].');
        AddHint('py_basic_ch04_l01_h3', 'py_basic_ch04_l01', 3,
          'Pastikan jika list kosong atau tidak ada angka genap, fungsi mengembalikan list kosong [].');
        AddTest(
          'py_basic_ch04_l01_tc01', 'py_basic_ch04_l01', 1,
          'TC-01: Daftar Campuran [1, 2, 3, 4, 5, 6]', TEST_TYPE_UNIT_TEST,
          False, True, 60, 0,
          'Untuk [1, 2, 3, 4, 5, 6], hasil harus [4, 16, 36].',
          '{"schema_version":1,"target_type":"function","target_name":"kuadrat_genap","call_args":[[1,2,3,4,5,6]],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":[4,16,36],"expected_type":"list"},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch04_l01_tc02', 'py_basic_ch04_l01', 2,
          'TC-02: Kasus Tersembunyi (Tanpa Angka Genap)', TEST_TYPE_UNIT_TEST,
          True, True, 40, 0,
          'List tanpa angka genap harus menghasilkan list kosong [].',
          '{"schema_version":1,"target_type":"function","target_name":"kuadrat_genap","call_args":[[1,3,7,9]],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":[],"expected_type":"list"},"allow_stdout":true}'
        );

        { --- Latihan 4.2 --- }
        AddLesson(
          'py_basic_ch04_l02', 'py_basic_ch04', 2,
          '4.2 Hitung Frekuensi Kata (Dictionary)', LESSON_TYPE_EXERCISE,
          'Buat fungsi `hitung_kata(kalimat: str) -> dict` yang menghitung frekuensi setiap kata (ubah ke huruf kecil terlebih dahulu dan pisahkan berdasarkan spasi).',
          '# Latihan 4.2: Hitung Frekuensi Kata' + LF +
          'def hitung_kata(kalimat: str) -> dict:' + LF +
          '    return {}' + LF,
          'def hitung_kata(kalimat: str) -> dict:' + LF +
          '    hasil = {}' + LF +
          '    for kata in kalimat.lower().split():' + LF +
          '        hasil[kata] = hasil.get(kata, 0) + 1' + LF +
          '    return hasil' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch04_l02_h1', 'py_basic_ch04_l02', 1,
          'Gunakan kalimat.lower().split() untuk menormalisasi huruf kecil dan memecah kata.');
        AddHint('py_basic_ch04_l02_h2', 'py_basic_ch04_l02', 2,
          'Method dict.get(kata, 0) memudahkan penambahan hitungan tanpa KeyError.');
        AddHint('py_basic_ch04_l02_h3', 'py_basic_ch04_l02', 3,
          'Untuk kalimat kosong, fungsi harus mengembalikan dictionary kosong {}.');
        AddTest(
          'py_basic_ch04_l02_tc01', 'py_basic_ch04_l02', 1,
          'TC-01: Kalimat Berulang Campuran Kapital', TEST_TYPE_UNIT_TEST,
          False, True, 60, 0,
          '"Python itu mudah dan python cepat" harus menghasilkan frekuensi huruf kecil yang tepat.',
          '{"schema_version":1,"target_type":"function","target_name":"hitung_kata","call_args":["Python itu mudah dan python cepat"],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":{"python":2,"itu":1,"mudah":1,"dan":1,"cepat":1},"expected_type":"dict"},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch04_l02_tc02', 'py_basic_ch04_l02', 2,
          'TC-02: Kasus Tersembunyi (String Kosong)', TEST_TYPE_UNIT_TEST,
          True, True, 40, 0,
          'Pastikan string kosong atau berisi spasi saja mengembalikan {}.',
          '{"schema_version":1,"target_type":"function","target_name":"hitung_kata","call_args":["   "],"call_kwargs":{},"assertion":{"operator":"equals","expected_value":{},"expected_type":"dict"},"allow_stdout":true}'
        );

        { ==================== BAB 5: Pemrograman Berorientasi Objek (OOP) ==================== }
        AddChapter(
          'py_basic_ch05', DEFAULT_CURRICULUM_ID, 5,
          'Bab 5: Pemrograman Berorientasi Objek (OOP)',
          'Membangun kelas, konstruktor __init__, atribut instans, dan method.',
          'py_basic_ch04', 1.0
        );

        { --- Latihan 5.1 --- }
        AddLesson(
          'py_basic_ch05_l01', 'py_basic_ch05', 1,
          '5.1 Class Rekening Sederhana', LESSON_TYPE_CHALLENGE,
          'Buat class `Rekening` dengan konstruktor `__init__(self, pemilik: str, saldo: float = 0.0)`.' + LF +
          'Sediakan method `setor(self, jumlah: float) -> float` yang menambahkan `jumlah` ke `self.saldo` lalu mengembalikan saldo terbaru (picu `ValueError` jika `jumlah <= 0`).',
          '# Latihan 5.1: Class Rekening Sederhana' + LF +
          'class Rekening:' + LF +
          '    def __init__(self, pemilik: str, saldo: float = 0.0):' + LF +
          '        self.pemilik = pemilik' + LF +
          '        self.saldo = float(saldo)' + LF + LF +
          '    def setor(self, jumlah: float) -> float:' + LF +
          '        return self.saldo' + LF,
          'class Rekening:' + LF +
          '    def __init__(self, pemilik: str, saldo: float = 0.0):' + LF +
          '        self.pemilik = pemilik' + LF +
          '        self.saldo = float(saldo)' + LF + LF +
          '    def setor(self, jumlah: float) -> float:' + LF +
          '        if jumlah <= 0:' + LF +
          '            raise ValueError("Jumlah setor harus positif")' + LF +
          '        self.saldo += float(jumlah)' + LF +
          '        return self.saldo' + LF,
          3000, True, 3
        );
        AddHint('py_basic_ch05_l01_h1', 'py_basic_ch05_l01', 1,
          'Simpan saldo sebagai atribut instans self.saldo bertipe float.');
        AddHint('py_basic_ch05_l01_h2', 'py_basic_ch05_l01', 2,
          'Di dalam method setor, periksa dahulu if jumlah <= 0: raise ValueError(...).');
        AddHint('py_basic_ch05_l01_h3', 'py_basic_ch05_l01', 3,
          'Tambahkan jumlah ke self.saldo lalu kembalikan self.saldo.');
        AddTest(
          'py_basic_ch05_l01_tc01', 'py_basic_ch05_l01', 1,
          'TC-01: Cek Definisi Class (AST)', TEST_TYPE_AST_CHECK,
          False, True, 25, 0,
          'Pastikan Anda mendefinisikan class Rekening.',
          '{"schema_version":1,"required_nodes":["ClassDef","FunctionDef"]}'
        );
        AddTest(
          'py_basic_ch05_l01_tc02', 'py_basic_ch05_l01', 2,
          'TC-02: Method setor(50000)', TEST_TYPE_UNIT_TEST,
          False, True, 45, 0,
          'Saldo awal 100000 ditambah setor(50000) harus menjadi 150000.0.',
          '{"schema_version":1,"target_type":"class_method","target_name":"_rek.setor","setup_code":"_rek = Rekening(\"Budi\", 100000)","call_args":[50000],"call_kwargs":{},"assertion":{"operator":"almost_equal","expected_value":150000.0,"expected_type":"float","tolerance":0.01},"allow_stdout":true}'
        );
        AddTest(
          'py_basic_ch05_l01_tc03', 'py_basic_ch05_l01', 3,
          'TC-03: Kasus Tersembunyi (Setor Non-Positif)', TEST_TYPE_UNIT_TEST,
          True, True, 30, 0,
          'Penyetoran bernilai 0 atau negatif wajib memicu ValueError.',
          '{"schema_version":1,"target_type":"class_method","target_name":"_rek.setor","setup_code":"_rek = Rekening(\"Budi\", 100000)","call_args":[-5000],"call_kwargs":{},"assertion":{"operator":"raises","expected_exception":"ValueError"},"allow_stdout":true}'
        );

        Mgr.CommitTransaction(True);
        Result := True;
      except
        Mgr.RollbackTransaction(True);
        raise;
      end;
    finally
      QTest.Free;
      QHint.Free;
      QLesson.Free;
      QChap.Free;
      QCur.Free;
    end;
  finally
    Mgr.Unlock;
  end;
end;

end.

