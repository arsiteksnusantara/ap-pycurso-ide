unit uAppConsts;

{$mode objfpc}{$H+}

interface

const
  { Identitas & Metadata Aplikasi (Target: x86_64-win64) }
  APP_NAME                 = 'PyCurso';
  APP_TITLE_SHORT          = 'Python Code Editor & Alat Pelatihan';
  APP_VERSION              = '1.0.0';
  APP_PLATFORM_TAG         = 'x86_64-win64';
  APP_SCHEMA_VERSION       = 1;
  CONFIG_SCHEMA_VERSION    = 1;
  LANG_SCHEMA_VERSION      = 1;
  AI_PROFILES_SCHEMA_VER   = 1;
  HARNESS_SCHEMA_VERSION   = 1;
  DB_SCHEMA_VERSION        = 1;
  CURR_AI_SCHEMA_VERSION   = 1;
  CURR_EXPORT_SCHEMA_VER   = 1;
  DEFAULT_CURRICULUM_ID    = 'py_basic_v1';
  DEFAULT_LANGUAGE_CODE    = 'id';
  FALLBACK_LANGUAGE_CODE   = 'en';
  USER_AGENT_HTTP          = 'PyCurso/1.0 (Windows NT 10.0; Win64; x64)';

  { Pustaka Eksternal (64-bit) }
  DLL_SQLITE3              = 'sqlite3.dll';
  DLL_BASS                 = 'bass.dll';

  { Path Relatif dari Direktori Executable (bin\) }
  REL_DIR_ASSET            = 'asset\';
  REL_DIR_DATA             = 'asset\data\';
  REL_DIR_CURR_EXPORTS     = 'asset\data\exports\';
  REL_DIR_AUDIO            = 'asset\audio\';
  REL_DIR_CONFIG           = 'asset\config\';
  REL_DIR_HARNESS          = 'harness\';

  REL_FILE_CONFIG_INI      = 'asset\config\app_config.ini';
  REL_FILE_AI_PROFILES     = 'asset\config\ai_profiles.json';
  REL_FILE_LANG_ID         = 'asset\config\lang_id.json';
  REL_FILE_LANG_EN         = 'asset\config\lang_en.json';
  REL_FILE_CURRICULUM_DB   = 'asset\data\curriculum.db';
  REL_FILE_PROGRESS_DB     = 'asset\data\progress.db';
  REL_FILE_HARNESS_PY      = 'harness\pytrainer_harness.py';

  { Nama Default Berkas Audio SFX (WAV) }
  DEFAULT_SFX_CLICK        = 'sfx_click.wav';
  DEFAULT_SFX_RUN          = 'sfx_run.wav';
  DEFAULT_SFX_PASS         = 'sfx_pass.wav';
  DEFAULT_SFX_FAIL         = 'sfx_fail.wav';
  DEFAULT_SFX_NOTIFY       = 'sfx_notify.wav';

  { Konvensi Bagian (Section) INI: app_config.ini }
  INI_SEC_GENERAL          = 'General';
  INI_SEC_LAYOUT           = 'Layout';
  INI_SEC_EDITOR           = 'Editor';
  INI_SEC_PYTHON           = 'Python';
  INI_SEC_GRADING          = 'Grading';
  INI_SEC_AI               = 'AI';
  INI_SEC_AUDIO            = 'Audio';

  { Nilai Default Layout (Konservatif Win32/LCL Light Theme) }
  DEFAULT_WINDOW_WIDTH     = 1280;
  DEFAULT_WINDOW_HEIGHT    = 760;
  MIN_WINDOW_WIDTH         = 960;
  MIN_WINDOW_HEIGHT        = 600;
  DEFAULT_LEFT_PANEL_W     = 270;
  DEFAULT_RIGHT_PANEL_W    = 310;
  DEFAULT_OUTPUT_PANEL_H   = 230;
  DEFAULT_NAV_ACTIVE_TAB   = 0;

  DEFAULT_CURR_EDITOR_W    = 1120;
  DEFAULT_CURR_EDITOR_H    = 720;
  MIN_CURR_EDITOR_W        = 920;
  MIN_CURR_EDITOR_H        = 600;

  { Nilai Default Editor (SynEdit) }
  DEFAULT_EDITOR_FONT      = 'Consolas';
  DEFAULT_EDITOR_FONT_SIZE = 10;
  MIN_EDITOR_FONT_SIZE     = 7;
  MAX_EDITOR_FONT_SIZE     = 32;
  DEFAULT_TAB_WIDTH        = 4;
  DEFAULT_PYTHON_FILE_EXT  = '.py';

  { Eksekusi Python 64-bit & Workspace Sementara }
  DEFAULT_TEMP_WS_PREFIX   = 'PyTrainer_Eval';
  EVAL_USER_CODE_FILE      = 'user_code.py';
  EVAL_SANDBOX_DIR         = 'sandbox_cwd';
  EVAL_PREFLIGHT_TASK_FILE = 'task_preflight.json';
  EVAL_PREFLIGHT_RES_FILE  = 'result_preflight.json';
  EVAL_TRACE_TASK_FILE     = 'task_trace.json';
  EVAL_TRACE_RES_FILE      = 'result_trace.json';
  PYTHON_HARDENED_FLAGS    = '-I -u -X utf8 -B';
  PYTHON_RUN_FLAGS         = '-u -X utf8';
  HARNESS_MODE_PREFLIGHT   = 'preflight';
  HARNESS_MODE_SINGLE_TEST = 'single_test';
  HARNESS_MODE_TRACE       = 'trace';
  RUN_TOKEN_BYTE_LEN       = 16;   { 128-bit -> 32 karakter heksadesimal }

  { Batas Time-Travel Execution Tracer }
  DEFAULT_TRACE_MAX_STEPS  = 400;
  MIN_TRACE_MAX_STEPS      = 20;
  MAX_TRACE_MAX_STEPS      = 1000;
  DEFAULT_TRACE_TIMEOUT_MS = 5000;

  TRACE_EVT_LINE           = 'line';
  TRACE_EVT_CALL           = 'call';
  TRACE_EVT_RETURN         = 'return';
  TRACE_EVT_EXCEPTION      = 'exception';
  TRACE_STATUS_OK          = 'ok';
  TRACE_STATUS_TRUNCATED   = 'truncated';

  { Batas Sumber Daya, Watchdog Timeout, & Buffering (Win64) }
  DEFAULT_PREFLIGHT_TIMEOUT_MS = 2000;
  DEFAULT_TEST_TIMEOUT_MS      = 3000;
  MIN_TEST_TIMEOUT_MS          = 500;
  MAX_TEST_TIMEOUT_MS          = 30000;
  DEFAULT_JOB_MEMORY_MB        = 512;
  MIN_JOB_MEMORY_MB            = 64;
  MAX_JOB_MEMORY_MB            = 8192;
  BYTES_PER_MB                 = QWord(1048576);
  DEFAULT_MAX_ACTIVE_PROCS     = 4;
  DEFAULT_MAX_CAPTURE_BYTES    = 262144; { 256 KB per stream }
  DEFAULT_CONSOLE_MAX_KB       = 512;    { 512 KB buffer UI konsol }
  DEFAULT_PIPE_READ_CHUNK      = 8192;   { 8 KB baca per iterasi pipa }
  DEFAULT_PIPE_DRAIN_WAIT_MS   = 500;
  DEFAULT_WAIT_POLL_MS         = 50;
  DEFAULT_UI_QUEUE_THROTTLE_MS = 50;
  DEFAULT_MAX_RETAINED_ATTEMPT = 20;

  { Kontrak Exit Code Proses & Harness }
  EXIT_OK                  = 0;
  EXIT_HARNESS_ERROR       = 2;
  EXIT_CODE_TIMEOUT        = 124;
  EXIT_CODE_CANCELLED      = 130;

  { Konfigurasi SQLite3 }
  DB_ATTACH_ALIAS          = 'curr';
  DB_BUSY_TIMEOUT_MS       = 3000;
  SQLITE_PRAGMA_UTF8       = 'PRAGMA encoding = ''UTF-8'';';
  SQLITE_PRAGMA_FK_ON      = 'PRAGMA foreign_keys = ON;';
  SQLITE_PRAGMA_WAL        = 'PRAGMA journal_mode = WAL;';
  SQLITE_PRAGMA_SYNC       = 'PRAGMA synchronous = NORMAL;';
  SQLITE_PRAGMA_TIMEOUT    = 'PRAGMA busy_timeout = 3000;';
  SQLITE_PRAGMA_USER_VER   = 'PRAGMA user_version = 1;';

  { Enum String: Kebijakan Akses, Tipe Latihan, & Jenis Tes }
  ACCESS_FREE              = 'free';
  ACCESS_PREREQUISITE      = 'prerequisite';

  LESSON_TYPE_READING      = 'reading';
  LESSON_TYPE_EXERCISE     = 'exercise';
  LESSON_TYPE_CHALLENGE    = 'challenge';

  TEST_TYPE_OUTPUT_MATCH   = 'output_match';
  TEST_TYPE_IO_SIM         = 'io_sim';
  TEST_TYPE_UNIT_TEST      = 'unit_test';
  TEST_TYPE_AST_CHECK      = 'ast_check';

  { Enum String: Status Progres, Percobaan, & Hasil Tes }
  PROG_NOT_STARTED         = 'not_started';
  PROG_IN_PROGRESS         = 'in_progress';
  PROG_FAILED              = 'failed';
  PROG_PASSED              = 'passed';

  ATTEMPT_PASSED           = 'passed';
  ATTEMPT_FAILED           = 'failed';
  ATTEMPT_SYNTAX_ERROR     = 'syntax_error';
  ATTEMPT_RUNTIME_ERROR    = 'runtime_error';
  ATTEMPT_TIMEOUT          = 'timeout';
  ATTEMPT_CANCELLED        = 'cancelled';

  RES_PASSED               = 'passed';
  RES_FAILED               = 'failed';
  RES_ERROR                = 'error';
  RES_TIMEOUT              = 'timeout';
  RES_SKIPPED              = 'skipped';

  { Konfigurasi Editor & Generator AI Kurikulum }
  DEFAULT_CURR_VERSION        = '1.0.0';
  DEFAULT_CURR_MIN_PASS_RATIO = 0.8;
  MIN_CURR_MIN_PASS_RATIO     = 0.1;
  MAX_CURR_MIN_PASS_RATIO     = 1.0;

  DEFAULT_CURR_CHAPTER_COUNT  = 3;
  MIN_CURR_CHAPTER_COUNT      = 1;
  MAX_CURR_CHAPTER_COUNT      = 20;
  DEFAULT_CURR_LESSONS_PER_CH = 3;
  MIN_CURR_LESSONS_PER_CH     = 1;
  MAX_CURR_LESSONS_PER_CH     = 15;
  MAX_CURR_HINTS_PER_LESSON   = 3;
  MAX_CURR_TESTS_PER_LESSON   = 20;

  DEFAULT_CURR_TEST_WEIGHT    = 10;
  MIN_CURR_TEST_WEIGHT        = 1;
  MAX_CURR_TEST_WEIGHT        = 100;
  DEFAULT_CURR_UNLOCK_AFTER   = 3;
  MAX_CURR_ID_LENGTH          = 64;
  MAX_CURR_TITLE_LENGTH       = 160;

  CURR_ID_PREFIX_CUSTOM       = 'custom_';
  CURR_ID_PREFIX_CHAPTER      = 'ch_';
  CURR_ID_PREFIX_LESSON       = 'les_';
  CURR_ID_PREFIX_HINT         = 'hint_';
  CURR_ID_PREFIX_TEST         = 'tc_';

  CURR_GEN_SCOPE_FULL         = 'full_curriculum';
  CURR_GEN_SCOPE_CHAPTER      = 'single_chapter';
  CURR_GEN_SCOPE_LESSON       = 'single_lesson';
  CURR_GEN_SCOPE_TESTS        = 'lesson_tests';

  CURR_LEVEL_BEGINNER         = 'beginner';
  CURR_LEVEL_INTERMEDIATE     = 'intermediate';
  CURR_LEVEL_ADVANCED         = 'advanced';

  CURR_IMPORT_REPLACE         = 'replace';
  CURR_IMPORT_MERGE           = 'merge';

  DEFAULT_CURR_FILE_EXT       = '.json';
  CURR_EXPORT_FILE_FILTER     = 'Curriculum JSON (*.json)|*.json|All Files (*.*)|*.*';
  CURR_DB_BACKUP_SUFFIX       = '.bak';

  { Konfigurasi AI & Keamanan DPAPI }
  AI_PROVIDER_OLLAMA          = 'ollama';
  AI_PROVIDER_LMSTUDIO        = 'lmstudio';
  AI_PROVIDER_GEMINI          = 'gemini';
  AI_PROVIDER_OPENAI          = 'openai';

  AI_AUTH_NONE                = 'none';
  AI_AUTH_BEARER              = 'bearer';
  AI_AUTH_HEADER_KEY          = 'header_key';

  DEFAULT_AI_PROFILE_ID       = 'ollama_local';
  DEFAULT_AI_CONNECT_MS       = 10000;
  DEFAULT_AI_RECEIVE_MS       = 60000;
  DEFAULT_AI_CURR_RECEIVE_MS  = 180000;  { 3 menit untuk respons JSON kurikulum penuh }
  DEFAULT_AI_MAX_HISTORY      = 40;
  DEFAULT_AI_MAX_TOKENS       = 1024;
  DEFAULT_AI_CURR_MAX_TOKENS  = 4096;
  DEFAULT_AI_CURR_TEMPERATURE = 0.4;
  MAX_CURR_AI_TOPIC_BYTES     = 2048;
  MAX_CURR_AI_JSON_BYTES      = 1048576; { 1 MB batas aman payload JSON AI }
  DPAPI_ENTROPY_SIGNATURE     = 'PyTrainerIDE.Win64.ApiKey.v1';

  { Konfigurasi Audio Default }
  DEFAULT_AUDIO_VOLUME     = 80;
  MIN_AUDIO_VOLUME         = 0;
  MAX_AUDIO_VOLUME         = 100;

  { Palet Warna Status & Aksen Ringan (Format TColor $00BBGGRR, Tema Terang Konservatif) }
  CLR_LIGHT_SURFACE        = $00FFFFFF; { #FFFFFF }
  CLR_LIGHT_PANEL_ALT      = $00F7F7F7; { #F7F7F7 }
  CLR_LIGHT_BORDER         = $00DED7D0; { #D0D7DE }
  CLR_TEXT_PRIMARY         = $00242120; { #202124 }
  CLR_TEXT_MUTED           = $0068635F; { #5F6368 }

  CLR_INSTR_BG             = $00FAF2EB; { #EBF2FA - Biru lembut panel instruksi }
  CLR_INSTR_BORDER         = $00E8CDB4; { #B4CDE8 }
  CLR_ACCENT_BLUE          = $00CC6600; { #0066CC }

  CLR_PASS_BADGE           = $00327D2E; { #2E7D32 - Hijau Lulus }
  CLR_PASS_BG              = $00EAF4E6; { #E6F4EA }
  CLR_FAIL_BADGE           = $002828C6; { #C62828 - Merah Gagal }
  CLR_FAIL_BG              = $00EAECFD; { #FDECEA }
  CLR_WARN_BADGE           = $00227EE6; { #E67E22 - Oranye Timeout/Error }
  CLR_WARN_BG              = $00E1F8FF; { #FFF8E1 }
  CLR_IDLE_BADGE           = $00757575; { #757575 - Abu-abu Siap }

  CLR_CURR_AI_BADGE        = $009A1B6A; { #6A1B9A - Ungu indikator hasil generate AI }
  CLR_CURR_AI_BG           = $00F5E5F3; { #F3E5F5 }

  CLR_TRACE_LINE_BG        = $00CCF7FF; { #FFF7CC - Sorot baris eksekusi trace }
  CLR_TRACE_CHANGED        = $00CC6600; { #0066CC - Variabel berubah pada langkah trace }

implementation

end.
