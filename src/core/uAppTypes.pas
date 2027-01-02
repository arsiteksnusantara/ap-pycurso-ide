unit uAppTypes;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts;

type
  { ======================== Enumerasi Domain ======================== }

  TAppAccessPolicy = (
    apFree,
    apPrerequisite
  );

  TLessonType = (
    ltReading,
    ltExercise,
    ltChallenge
  );

  TTestType = (
    ttOutputMatch,
    ttIoSim,
    ttUnitTest,
    ttAstCheck
  );

  TLessonProgressStatus = (
    lpsNotStarted,
    lpsInProgress,
    lpsFailed,
    lpsPassed
  );

  TAttemptStatus = (
    asPassed,
    asFailed,
    asSyntaxError,
    asRuntimeError,
    asTimeout,
    asCancelled
  );

  TTestResultStatus = (
    trsPassed,
    trsFailed,
    trsError,
    trsTimeout,
    trsSkipped
  );

  TTraceEventKind = (
    tekLine,
    tekCall,
    tekReturn,
    tekException
  );

  TAiProviderType = (
    aptOllama,
    aptLmStudio,
    aptGemini,
    aptOpenAI
  );

  TAiAuthType = (
    aatNone,
    aatBearer,
    aatHeaderKey
  );

  TAiActionKind = (
    aakCustom,
    aakExplain,
    aakFixError,
    aakHintFailed,
    aakVariation,
    aakRefactor,
    aakExplainTraceStep,
    aakGenerateCurriculum
  );

  TAiChatRole = (
    acrSystem,
    acrUser,
    acrAssistant,
    acrTutor
  );

  TSfxKind = (
    sfxClick,
    sfxRun,
    sfxPass,
    sfxFail,
    sfxNotify
  );

  TEditorTabKind = (
    etkFreeFile,
    etkLesson,
    etkReadOnlySolution
  );

  TExecState = (
    esIdle,
    esRunningScript,
    esGrading,
    esTracing
  );

  TCurriculumGenScope = (
    cgsFullCurriculum,
    cgsSingleChapter,
    cgsSingleLesson,
    cgsLessonTests
  );

  TCurriculumDifficulty = (
    cdBeginner,
    cdIntermediate,
    cdAdvanced
  );

  TCurriculumImportMode = (
    cimReplace,
    cimMerge
  );

  { ======================== Konfigurasi Aplikasi ======================== }

  TLayoutConfig = record
    WindowWidth: Integer;
    WindowHeight: Integer;
    WindowMaximized: Boolean;
    LeftPanelWidth: Integer;
    RightPanelWidth: Integer;
    OutputPanelHeight: Integer;
    ShowNavPanel: Boolean;
    ShowOutputPanel: Boolean;
    ShowAiPanel: Boolean;
    ShowInstructionPanel: Boolean;
    NavActiveTab: Integer;
  end;

  TEditorConfig = record
    FontName: string;
    FontSize: Integer;
    TabWidth: Integer;
    IndentWithSpaces: Boolean;
    AutoIndent: Boolean;
    ShowLineNumbers: Boolean;
    WordWrap: Boolean;
    HighlightBrackets: Boolean;
    CodeFolding: Boolean;
  end;

  TPythonConfig = record
    InterpreterPath: string;
    AutoDetectOnStartup: Boolean;
    Prefer64Bit: Boolean;
    EnforceUtf8: Boolean;
    UnbufferedIO: Boolean;
    ConsoleMaxBufferKB: Integer;
  end;

  TGradingConfig = record
    CurriculumDbPath: string;
    ProgressDbPath: string;
    HarnessScriptPath: string;
    TempWorkspacePrefix: string;
    PreFlightTimeoutMs: Integer;
    DefaultTimeoutMs: Integer;
    MinTimeoutMs: Integer;
    MaxTimeoutMs: Integer;
    JobMemoryLimitMB: Integer;
    MaxActiveProcesses: Integer;
    MaxCaptureBytes: Integer;
    PipeDrainWaitMs: Integer;
    MaxRetainedAttempts: Integer;
    UiQueueThrottleMs: Integer;
  end;

  TAiGeneralConfig = record
    ProfilesFile: string;
    ActiveProfileId: string;
    TutorMode: Boolean;
    SendSelectionIfPresent: Boolean;
    AutoIncludeLastError: Boolean;
    AutoIncludeFailedTests: Boolean;
    ConnectTimeoutMs: Integer;
    ReceiveTimeoutMs: Integer;
    MaxChatHistoryItems: Integer;
  end;

  TAudioConfig = record
    Enabled: Boolean;
    Volume: Integer;
    AudioDir: string;
    SfxClick: string;
    SfxRun: string;
    SfxPass: string;
    SfxFail: string;
    SfxNotify: string;
  end;

  TAppConfig = record
    SchemaVersion: Integer;
    Language: string;
    AutoSaveBeforeRun: Boolean;
    RestoreSession: Boolean;
    ActiveCurriculumId: string;
    LastProjectFolder: string;
    LastOpenLessonId: string;
    AccessPolicyOverride: string;
    Layout: TLayoutConfig;
    Editor: TEditorConfig;
    Python: TPythonConfig;
    Grading: TGradingConfig;
    AI: TAiGeneralConfig;
    Audio: TAudioConfig;
  end;

  { ======================== Kurikulum & Progres (SQLite) ======================== }

  TCurriculumInfo = record
    CurriculumId: string;
    Title: string;
    Description: string;
    Version: string;
    Author: string;
    AccessPolicy: TAppAccessPolicy;
    CreatedAt: string;
    UpdatedAt: string;
  end;
  TCurriculumInfoArray = array of TCurriculumInfo;

  TChapterInfo = record
    ChapterId: string;
    CurriculumId: string;
    OrderIndex: Integer;
    Title: string;
    Summary: string;
    PrerequisiteChapterId: string;
    MinPassRatio: Double;
  end;
  TChapterInfoArray = array of TChapterInfo;

  TLessonHint = record
    HintId: string;
    LessonId: string;
    HintLevel: Integer; { 1..3 }
    HintText: string;
  end;
  TLessonHintArray = array of TLessonHint;

  TTestCaseDef = record
    TestCaseId: string;
    LessonId: string;
    OrderIndex: Integer;
    Title: string;
    TestType: TTestType;
    IsHidden: Boolean;
    IsRequired: Boolean;
    Weight: Integer;
    TimeoutMs: Integer; { <= 0 berarti pakai default_timeout_ms milik lesson }
    FailureHint: string;
    ConfigJson: string;
  end;
  TTestCaseDefArray = array of TTestCaseDef;

  TLessonInfo = record
    LessonId: string;
    ChapterId: string;
    OrderIndex: Integer;
    Title: string;
    LessonType: TLessonType;
    InstructionMd: string;
    StarterCode: string;
    SolutionCode: string;
    DefaultTimeoutMs: Integer;
    IsRequired: Boolean;
    UnlockSolutionAfterAttempts: Integer;
  end;
  TLessonInfoArray = array of TLessonInfo;

  { ======================== Draft & Generator Kurikulum ======================== }

  TLessonDraft = record
    Info: TLessonInfo;
    Hints: TLessonHintArray;
    TestCases: TTestCaseDefArray;
  end;
  TLessonDraftArray = array of TLessonDraft;

  TChapterDraft = record
    Info: TChapterInfo;
    Lessons: TLessonDraftArray;
  end;
  TChapterDraftArray = array of TChapterDraft;

  TCurriculumBundle = record
    Info: TCurriculumInfo;
    Chapters: TChapterDraftArray;
  end;

  TCurriculumValidationResult = record
    IsValid: Boolean;
    ErrorMessage: string;
    WarningMessage: string;
  end;

  TAiCurriculumGenRequest = record
    Scope: TCurriculumGenScope;
    Difficulty: TCurriculumDifficulty;
    LanguageCode: string;
    Topic: string;
    AdditionalNotes: string;
    ChapterCount: Integer;
    LessonsPerChapter: Integer;
    IncludeHiddenTests: Boolean;
    IncludeHints: Boolean;
    TargetCurriculumTitle: string;
    TargetChapterTitle: string;
    TargetLessonTitle: string;
    TargetLessonInstruction: string;
    TargetLessonSolution: string;
  end;

  TAiCurriculumParseResult = record
    Success: Boolean;
    Scope: TCurriculumGenScope;
    ErrorMessage: string;
    RawJson: string;
    Curriculum: TCurriculumBundle;
    Chapter: TChapterDraft;
    Lesson: TLessonDraft;
    TestCases: TTestCaseDefArray;
  end;

  TLessonProgress = record
    LessonId: string;
    CurriculumId: string;
    Status: TLessonProgressStatus;
    CurrentCode: string;
    BestScore: Integer;
    AttemptsCount: Integer;
    HintsUsedLevel: Integer;
    IsSolutionUnlocked: Boolean;
    LastAttemptId: Int64;
    FirstPassedAt: string;
    LastOpenedAt: string;
    UpdatedAt: string;
  end;

  { Struktur gabungan curriculum + progress untuk render cepat TreeView Navigasi }
  TLessonNavItem = record
    LessonId: string;
    ChapterId: string;
    OrderIndex: Integer;
    Title: string;
    LessonType: TLessonType;
    IsRequired: Boolean;
    Status: TLessonProgressStatus;
    BestScore: Integer;
    AttemptsCount: Integer;
    IsLocked: Boolean;
  end;
  TLessonNavItemArray = array of TLessonNavItem;

  TChapterNavItem = record
    ChapterId: string;
    CurriculumId: string;
    OrderIndex: Integer;
    Title: string;
    Summary: string;
    PrerequisiteChapterId: string;
    MinPassRatio: Double;
    TotalRequiredLessons: Integer;
    PassedRequiredLessons: Integer;
    IsLocked: Boolean;
    Lessons: TLessonNavItemArray;
  end;
  TChapterNavItemArray = array of TChapterNavItem;

  { ======================== Hasil Evaluasi & Grading ======================== }

  TTestCaseResult = record
    ResultId: Int64;
    AttemptId: Int64;
    TestCaseId: string;
    TestTitle: string;
    TestType: TTestType;
    IsHidden: Boolean;
    IsRequired: Boolean;
    Weight: Integer;
    Status: TTestResultStatus;
    DurationMs: Integer;
    OutputTruncated: Boolean;
    ExpectedSnapshot: string; { Selalu kosong bila IsHidden = True }
    ActualOutput: string;     { Selalu kosong bila IsHidden = True }
    DiffMessage: string;
    ErrorTraceback: string;
  end;
  TTestCaseResultArray = array of TTestCaseResult;

  TSubmissionAttempt = record
    AttemptId: Int64;
    LessonId: string;
    SubmittedCode: string;
    OverallStatus: TAttemptStatus;
    PassedTests: Integer;
    TotalTests: Integer;
    Score: Integer;
    ExecutionMs: Integer;
    SummaryMessage: string;
    CreatedAt: string;
    Results: TTestCaseResultArray;
  end;
  TSubmissionAttemptArray = array of TSubmissionAttempt;

  { ======================== Time-Travel Execution Tracer ======================== }

  TTraceVarItem = record
    Name: string;
    TypeName: string;
    ValueRepr: string;
    Changed: Boolean;
  end;
  TTraceVarItemArray = array of TTraceVarItem;

  TTraceStep = record
    Index: Integer;
    EventKind: TTraceEventKind;
    LineNo: Integer;
    FuncName: string;
    Locals: TTraceVarItemArray;
    CallStack: array of string;
    StdOutDelta: string;
    ErrorMessage: string;
  end;
  TTraceStepArray = array of TTraceStep;

  TTraceReport = record
    Status: string;
    DurationMs: Int64;
    Truncated: Boolean;
    MaxSteps: Integer;
    StdOut: string;
    StdErr: string;
    ErrorMessage: string;
    Traceback: string;
    Steps: TTraceStepArray;
  end;

  { ======================== Python Interpreter & Proses Win64 ======================== }

  TPythonInstallation = record
    ExePath: string;
    VersionStr: string;
    MajorVersion: Integer;
    MinorVersion: Integer;
    Is64Bit: Boolean;
    SourceLabel: string;
    IsValid: Boolean;
  end;
  TPythonInstallationArray = array of TPythonInstallation;

  TWinJobLimits = record
    MemoryLimitMB: QWord;
    MaxActiveProcesses: Cardinal;
  end;

  TProcessRunResult = record
    ExitCode: Cardinal;
    StdOut: string;
    StdErr: string;
    DurationMs: Int64;
    TimedOut: Boolean;
    Cancelled: Boolean;
    OutputTruncated: Boolean;
  end;

  { ======================== AI Profiles & Konteks Tersanitasi ======================== }

  TAiProfile = record
    ProfileId: string;
    DisplayName: string;
    ProviderType: TAiProviderType;
    IsLocal: Boolean;
    Enabled: Boolean;
    BaseUrl: string;
    ChatEndpoint: string;
    StreamEndpoint: string;
    HealthEndpoint: string;
    Model: string;
    RequiresApiKey: Boolean;
    AuthType: TAiAuthType;
    AuthHeader: string;
    ApiKeyDpapi: string; { Ciphertext Base64 DPAPI dari file JSON }
    ApiKeyPlain: string; { Hanya hidup di memori saat dibutuhkan }
    Stream: Boolean;
    Temperature: Double;
    MaxTokens: Integer;
    ConnectTimeoutMs: Integer;
    ReceiveTimeoutMs: Integer;
  end;
  TAiProfileArray = array of TAiProfile;

  TAiChatMessage = record
    Role: TAiChatRole;
    Content: string;
    TimestampIso: string;
  end;
  TAiChatMessageArray = array of TAiChatMessage;

  { Kontrak konteks AI tersanitasi: tidak pernah memuat solution_code maupun isi hidden test }
  TAiFailedTestContext = record
    TestTitle: string;
    TestType: TTestType;
    IsHidden: Boolean;
    ExpectedSnapshot: string; { Kosong bila IsHidden = True }
    ActualOutput: string;     { Kosong bila IsHidden = True }
    DiffMessage: string;
    ErrorTraceback: string;   { Kosong bila IsHidden = True }
  end;
  TAiFailedTestContextArray = array of TAiFailedTestContext;

  TAiContextPayload = record
    ActionKind: TAiActionKind;
    LanguageCode: string;
    TutorMode: Boolean;
    HintLevel: Integer;
    LessonTitle: string;
    InstructionMd: string;
    ActiveFileName: string;
    UserCode: string;
    SelectedCode: string;
    LastConsoleError: string;
    FailedTests: TAiFailedTestContextArray;
    TraceStepIndex: Integer;
    TraceLineNo: Integer;
    TraceFuncName: string;
    TraceLocalsSummary: string;
    UserPrompt: string;
  end;

  { ======================== Metadata Tab Editor ======================== }

  TEditorTabMeta = record
    TabKind: TEditorTabKind;
    FilePath: string;
    DisplayTitle: string;
    LessonId: string;
    ChapterId: string;
    IsModified: Boolean;
    LastAttemptId: Int64;
  end;

  { ======================== Tipe Event Thread-Safe ======================== }

  TConsoleOutputEvent = procedure(const AText: string; AIsStdErr: Boolean) of object;
  TProcessFinishedEvent = procedure(AExitCode: Cardinal; ADurationMs: Int64;
    ACancelled, ATruncated: Boolean) of object;
  TGradingProgressEvent = procedure(AStepIndex, ATotalSteps: Integer;
    const AStatusText: string) of object;
  TGradingStepResultEvent = procedure(const AResult: TTestCaseResult) of object;
  TGradingCompletedEvent = procedure(const AAttempt: TSubmissionAttempt) of object;
  TTraceProgressEvent = procedure(const AStatusText: string) of object;
  TTraceCompletedEvent = procedure(const AReport: TTraceReport; ACancelled: Boolean) of object;
  TAiStreamChunkEvent = procedure(const AChunk: string) of object;
  TAiCompletedEvent = procedure(const AFullText: string; ACancelled: Boolean) of object;
  TAiErrorEvent = procedure(AHttpStatus: Integer; const AErrorMessage: string) of object;

{ ======================== Fungsi Konversi & Inisialisasi Default ======================== }

procedure InitDefaultAppConfig(out ACfg: TAppConfig);
procedure ClearLessonProgress(out AProg: TLessonProgress);

procedure InitDefaultCurriculumInfo(out AInfo: TCurriculumInfo;
  const ACurriculumId: string = '');
procedure InitDefaultChapterDraft(out AChap: TChapterDraft;
  const ACurriculumId: string; AOrderIndex: Integer);
procedure InitDefaultLessonDraft(out ALes: TLessonDraft;
  const AChapterId: string; AOrderIndex: Integer);
procedure InitDefaultTestCaseDef(out ATC: TTestCaseDef;
  const ALessonId: string; AOrderIndex: Integer);
procedure InitDefaultAiCurrGenRequest(out AReq: TAiCurriculumGenRequest;
  const ALangCode: string = DEFAULT_LANGUAGE_CODE);

function AccessPolicyToStr(APolicy: TAppAccessPolicy): string;
function StrToAccessPolicy(const AStr: string): TAppAccessPolicy;

function LessonTypeToStr(AType: TLessonType): string;
function StrToLessonType(const AStr: string): TLessonType;

function TestTypeToStr(AType: TTestType): string;
function StrToTestType(const AStr: string): TTestType;

function ProgressStatusToStr(AStatus: TLessonProgressStatus): string;
function StrToProgressStatus(const AStr: string): TLessonProgressStatus;

function AttemptStatusToStr(AStatus: TAttemptStatus): string;
function StrToAttemptStatus(const AStr: string): TAttemptStatus;

function TestResultStatusToStr(AStatus: TTestResultStatus): string;
function StrToTestResultStatus(const AStr: string): TTestResultStatus;

function TraceEventToStr(AKind: TTraceEventKind): string;
function StrToTraceEvent(const AStr: string): TTraceEventKind;

function AiProviderToStr(AProvider: TAiProviderType): string;
function StrToAiProvider(const AStr: string): TAiProviderType;

function AiAuthTypeToStr(AAuth: TAiAuthType): string;
function StrToAiAuthType(const AStr: string): TAiAuthType;

function CurriculumGenScopeToStr(AScope: TCurriculumGenScope): string;
function StrToCurriculumGenScope(const AStr: string): TCurriculumGenScope;

function CurriculumDifficultyToStr(ADiff: TCurriculumDifficulty): string;
function StrToCurriculumDifficulty(const AStr: string): TCurriculumDifficulty;

function CurriculumImportModeToStr(AMode: TCurriculumImportMode): string;
function StrToCurriculumImportMode(const AStr: string): TCurriculumImportMode;

implementation

procedure InitDefaultAppConfig(out ACfg: TAppConfig);
begin
  ACfg := Default(TAppConfig);

  ACfg.SchemaVersion := CONFIG_SCHEMA_VERSION;
  ACfg.Language := DEFAULT_LANGUAGE_CODE;
  ACfg.AutoSaveBeforeRun := True;
  ACfg.RestoreSession := True;
  ACfg.ActiveCurriculumId := DEFAULT_CURRICULUM_ID;
  ACfg.LastProjectFolder := '';
  ACfg.LastOpenLessonId := '';
  ACfg.AccessPolicyOverride := '';

  ACfg.Layout.WindowWidth := DEFAULT_WINDOW_WIDTH;
  ACfg.Layout.WindowHeight := DEFAULT_WINDOW_HEIGHT;
  ACfg.Layout.WindowMaximized := True;
  ACfg.Layout.LeftPanelWidth := DEFAULT_LEFT_PANEL_W;
  ACfg.Layout.RightPanelWidth := DEFAULT_RIGHT_PANEL_W;
  ACfg.Layout.OutputPanelHeight := DEFAULT_OUTPUT_PANEL_H;
  ACfg.Layout.ShowNavPanel := True;
  ACfg.Layout.ShowOutputPanel := True;
  ACfg.Layout.ShowAiPanel := True;
  ACfg.Layout.ShowInstructionPanel := True;
  ACfg.Layout.NavActiveTab := DEFAULT_NAV_ACTIVE_TAB;

  ACfg.Editor.FontName := DEFAULT_EDITOR_FONT;
  ACfg.Editor.FontSize := DEFAULT_EDITOR_FONT_SIZE;
  ACfg.Editor.TabWidth := DEFAULT_TAB_WIDTH;
  ACfg.Editor.IndentWithSpaces := True;
  ACfg.Editor.AutoIndent := True;
  ACfg.Editor.ShowLineNumbers := True;
  ACfg.Editor.WordWrap := False;
  ACfg.Editor.HighlightBrackets := True;
  ACfg.Editor.CodeFolding := True;

  ACfg.Python.InterpreterPath := '';
  ACfg.Python.AutoDetectOnStartup := True;
  ACfg.Python.Prefer64Bit := True;
  ACfg.Python.EnforceUtf8 := True;
  ACfg.Python.UnbufferedIO := True;
  ACfg.Python.ConsoleMaxBufferKB := DEFAULT_CONSOLE_MAX_KB;

  ACfg.Grading.CurriculumDbPath := REL_FILE_CURRICULUM_DB;
  ACfg.Grading.ProgressDbPath := REL_FILE_PROGRESS_DB;
  ACfg.Grading.HarnessScriptPath := REL_FILE_HARNESS_PY;
  ACfg.Grading.TempWorkspacePrefix := DEFAULT_TEMP_WS_PREFIX;
  ACfg.Grading.PreFlightTimeoutMs := DEFAULT_PREFLIGHT_TIMEOUT_MS;
  ACfg.Grading.DefaultTimeoutMs := DEFAULT_TEST_TIMEOUT_MS;
  ACfg.Grading.MinTimeoutMs := MIN_TEST_TIMEOUT_MS;
  ACfg.Grading.MaxTimeoutMs := MAX_TEST_TIMEOUT_MS;
  ACfg.Grading.JobMemoryLimitMB := DEFAULT_JOB_MEMORY_MB;
  ACfg.Grading.MaxActiveProcesses := DEFAULT_MAX_ACTIVE_PROCS;
  ACfg.Grading.MaxCaptureBytes := DEFAULT_MAX_CAPTURE_BYTES;
  ACfg.Grading.PipeDrainWaitMs := DEFAULT_PIPE_DRAIN_WAIT_MS;
  ACfg.Grading.MaxRetainedAttempts := DEFAULT_MAX_RETAINED_ATTEMPT;
  ACfg.Grading.UiQueueThrottleMs := DEFAULT_UI_QUEUE_THROTTLE_MS;

  ACfg.AI.ProfilesFile := REL_FILE_AI_PROFILES;
  ACfg.AI.ActiveProfileId := DEFAULT_AI_PROFILE_ID;
  ACfg.AI.TutorMode := True;
  ACfg.AI.SendSelectionIfPresent := True;
  ACfg.AI.AutoIncludeLastError := True;
  ACfg.AI.AutoIncludeFailedTests := True;
  ACfg.AI.ConnectTimeoutMs := DEFAULT_AI_CONNECT_MS;
  ACfg.AI.ReceiveTimeoutMs := DEFAULT_AI_RECEIVE_MS;
  ACfg.AI.MaxChatHistoryItems := DEFAULT_AI_MAX_HISTORY;

  ACfg.Audio.Enabled := True;
  ACfg.Audio.Volume := DEFAULT_AUDIO_VOLUME;
  ACfg.Audio.AudioDir := REL_DIR_AUDIO;
  ACfg.Audio.SfxClick := DEFAULT_SFX_CLICK;
  ACfg.Audio.SfxRun := DEFAULT_SFX_RUN;
  ACfg.Audio.SfxPass := DEFAULT_SFX_PASS;
  ACfg.Audio.SfxFail := DEFAULT_SFX_FAIL;
  ACfg.Audio.SfxNotify := DEFAULT_SFX_NOTIFY;
end;

procedure ClearLessonProgress(out AProg: TLessonProgress);
begin
  AProg := Default(TLessonProgress);
  AProg.Status := lpsNotStarted;
end;

procedure InitDefaultCurriculumInfo(out AInfo: TCurriculumInfo;
  const ACurriculumId: string);
begin
  AInfo := Default(TCurriculumInfo);
  AInfo.CurriculumId := Trim(ACurriculumId);
  AInfo.Version := DEFAULT_CURR_VERSION;
  AInfo.AccessPolicy := apFree;
end;

procedure InitDefaultChapterDraft(out AChap: TChapterDraft;
  const ACurriculumId: string; AOrderIndex: Integer);
begin
  AChap := Default(TChapterDraft);
  AChap.Info.CurriculumId := Trim(ACurriculumId);
  AChap.Info.OrderIndex := AOrderIndex;
  AChap.Info.MinPassRatio := DEFAULT_CURR_MIN_PASS_RATIO;
end;

procedure InitDefaultLessonDraft(out ALes: TLessonDraft;
  const AChapterId: string; AOrderIndex: Integer);
begin
  ALes := Default(TLessonDraft);
  ALes.Info.ChapterId := Trim(AChapterId);
  ALes.Info.OrderIndex := AOrderIndex;
  ALes.Info.LessonType := ltExercise;
  ALes.Info.DefaultTimeoutMs := DEFAULT_TEST_TIMEOUT_MS;
  ALes.Info.IsRequired := True;
  ALes.Info.UnlockSolutionAfterAttempts := DEFAULT_CURR_UNLOCK_AFTER;
end;

procedure InitDefaultTestCaseDef(out ATC: TTestCaseDef;
  const ALessonId: string; AOrderIndex: Integer);
begin
  ATC := Default(TTestCaseDef);
  ATC.LessonId := Trim(ALessonId);
  ATC.OrderIndex := AOrderIndex;
  ATC.TestType := ttOutputMatch;
  ATC.IsHidden := False;
  ATC.IsRequired := True;
  ATC.Weight := DEFAULT_CURR_TEST_WEIGHT;
  ATC.TimeoutMs := 0;
  ATC.ConfigJson := '{"expected_stdout": "", "strip_trailing_whitespace": true}';
end;

procedure InitDefaultAiCurrGenRequest(out AReq: TAiCurriculumGenRequest;
  const ALangCode: string);
begin
  AReq := Default(TAiCurriculumGenRequest);
  AReq.Scope := cgsFullCurriculum;
  AReq.Difficulty := cdBeginner;
  if Trim(ALangCode) <> '' then
    AReq.LanguageCode := LowerCase(Trim(ALangCode))
  else
    AReq.LanguageCode := DEFAULT_LANGUAGE_CODE;
  AReq.ChapterCount := DEFAULT_CURR_CHAPTER_COUNT;
  AReq.LessonsPerChapter := DEFAULT_CURR_LESSONS_PER_CH;
  AReq.IncludeHiddenTests := True;
  AReq.IncludeHints := True;
end;

function AccessPolicyToStr(APolicy: TAppAccessPolicy): string;
begin
  case APolicy of
    apPrerequisite: Result := ACCESS_PREREQUISITE;
  else
    Result := ACCESS_FREE;
  end;
end;

function StrToAccessPolicy(const AStr: string): TAppAccessPolicy;
begin
  if SameText(Trim(AStr), ACCESS_PREREQUISITE) then
    Result := apPrerequisite
  else
    Result := apFree;
end;

function LessonTypeToStr(AType: TLessonType): string;
begin
  case AType of
    ltReading:   Result := LESSON_TYPE_READING;
    ltChallenge: Result := LESSON_TYPE_CHALLENGE;
  else
    Result := LESSON_TYPE_EXERCISE;
  end;
end;

function StrToLessonType(const AStr: string): TLessonType;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = LESSON_TYPE_READING then
    Result := ltReading
  else if S = LESSON_TYPE_CHALLENGE then
    Result := ltChallenge
  else
    Result := ltExercise;
end;

function TestTypeToStr(AType: TTestType): string;
begin
  case AType of
    ttIoSim:    Result := TEST_TYPE_IO_SIM;
    ttUnitTest: Result := TEST_TYPE_UNIT_TEST;
    ttAstCheck: Result := TEST_TYPE_AST_CHECK;
  else
    Result := TEST_TYPE_OUTPUT_MATCH;
  end;
end;

function StrToTestType(const AStr: string): TTestType;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = TEST_TYPE_IO_SIM then
    Result := ttIoSim
  else if S = TEST_TYPE_UNIT_TEST then
    Result := ttUnitTest
  else if S = TEST_TYPE_AST_CHECK then
    Result := ttAstCheck
  else
    Result := ttOutputMatch;
end;

function ProgressStatusToStr(AStatus: TLessonProgressStatus): string;
begin
  case AStatus of
    lpsInProgress: Result := PROG_IN_PROGRESS;
    lpsFailed:     Result := PROG_FAILED;
    lpsPassed:     Result := PROG_PASSED;
  else
    Result := PROG_NOT_STARTED;
  end;
end;

function StrToProgressStatus(const AStr: string): TLessonProgressStatus;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = PROG_IN_PROGRESS then
    Result := lpsInProgress
  else if S = PROG_FAILED then
    Result := lpsFailed
  else if S = PROG_PASSED then
    Result := lpsPassed
  else
    Result := lpsNotStarted;
end;

function AttemptStatusToStr(AStatus: TAttemptStatus): string;
begin
  case AStatus of
    asPassed:       Result := ATTEMPT_PASSED;
    asSyntaxError:  Result := ATTEMPT_SYNTAX_ERROR;
    asRuntimeError: Result := ATTEMPT_RUNTIME_ERROR;
    asTimeout:      Result := ATTEMPT_TIMEOUT;
    asCancelled:    Result := ATTEMPT_CANCELLED;
  else
    Result := ATTEMPT_FAILED;
  end;
end;

function StrToAttemptStatus(const AStr: string): TAttemptStatus;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = ATTEMPT_PASSED then
    Result := asPassed
  else if S = ATTEMPT_SYNTAX_ERROR then
    Result := asSyntaxError
  else if S = ATTEMPT_RUNTIME_ERROR then
    Result := asRuntimeError
  else if S = ATTEMPT_TIMEOUT then
    Result := asTimeout
  else if S = ATTEMPT_CANCELLED then
    Result := asCancelled
  else
    Result := asFailed;
end;

function TestResultStatusToStr(AStatus: TTestResultStatus): string;
begin
  case AStatus of
    trsPassed:  Result := RES_PASSED;
    trsError:   Result := RES_ERROR;
    trsTimeout: Result := RES_TIMEOUT;
    trsSkipped: Result := RES_SKIPPED;
  else
    Result := RES_FAILED;
  end;
end;

function StrToTestResultStatus(const AStr: string): TTestResultStatus;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = RES_PASSED then
    Result := trsPassed
  else if S = RES_ERROR then
    Result := trsError
  else if S = RES_TIMEOUT then
    Result := trsTimeout
  else if S = RES_SKIPPED then
    Result := trsSkipped
  else
    Result := trsFailed;
end;

function TraceEventToStr(AKind: TTraceEventKind): string;
begin
  case AKind of
    tekCall:      Result := TRACE_EVT_CALL;
    tekReturn:    Result := TRACE_EVT_RETURN;
    tekException: Result := TRACE_EVT_EXCEPTION;
  else
    Result := TRACE_EVT_LINE;
  end;
end;

function StrToTraceEvent(const AStr: string): TTraceEventKind;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = TRACE_EVT_CALL then
    Result := tekCall
  else if S = TRACE_EVT_RETURN then
    Result := tekReturn
  else if S = TRACE_EVT_EXCEPTION then
    Result := tekException
  else
    Result := tekLine;
end;

function AiProviderToStr(AProvider: TAiProviderType): string;
begin
  case AProvider of
    aptLmStudio: Result := AI_PROVIDER_LMSTUDIO;
    aptGemini:   Result := AI_PROVIDER_GEMINI;
    aptOpenAI:   Result := AI_PROVIDER_OPENAI;
  else
    Result := AI_PROVIDER_OLLAMA;
  end;
end;

function StrToAiProvider(const AStr: string): TAiProviderType;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = AI_PROVIDER_LMSTUDIO then
    Result := aptLmStudio
  else if S = AI_PROVIDER_GEMINI then
    Result := aptGemini
  else if S = AI_PROVIDER_OPENAI then
    Result := aptOpenAI
  else
    Result := aptOllama;
end;

function AiAuthTypeToStr(AAuth: TAiAuthType): string;
begin
  case AAuth of
    aatBearer:    Result := AI_AUTH_BEARER;
    aatHeaderKey: Result := AI_AUTH_HEADER_KEY;
  else
    Result := AI_AUTH_NONE;
  end;
end;

function StrToAiAuthType(const AStr: string): TAiAuthType;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = AI_AUTH_BEARER then
    Result := aatBearer
  else if S = AI_AUTH_HEADER_KEY then
    Result := aatHeaderKey
  else
    Result := aatNone;
end;

function CurriculumGenScopeToStr(AScope: TCurriculumGenScope): string;
begin
  case AScope of
    cgsSingleChapter: Result := CURR_GEN_SCOPE_CHAPTER;
    cgsSingleLesson:  Result := CURR_GEN_SCOPE_LESSON;
    cgsLessonTests:   Result := CURR_GEN_SCOPE_TESTS;
  else
    Result := CURR_GEN_SCOPE_FULL;
  end;
end;

function StrToCurriculumGenScope(const AStr: string): TCurriculumGenScope;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = CURR_GEN_SCOPE_CHAPTER then
    Result := cgsSingleChapter
  else if S = CURR_GEN_SCOPE_LESSON then
    Result := cgsSingleLesson
  else if S = CURR_GEN_SCOPE_TESTS then
    Result := cgsLessonTests
  else
    Result := cgsFullCurriculum;
end;

function CurriculumDifficultyToStr(ADiff: TCurriculumDifficulty): string;
begin
  case ADiff of
    cdIntermediate: Result := CURR_LEVEL_INTERMEDIATE;
    cdAdvanced:     Result := CURR_LEVEL_ADVANCED;
  else
    Result := CURR_LEVEL_BEGINNER;
  end;
end;

function StrToCurriculumDifficulty(const AStr: string): TCurriculumDifficulty;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = CURR_LEVEL_INTERMEDIATE then
    Result := cdIntermediate
  else if S = CURR_LEVEL_ADVANCED then
    Result := cdAdvanced
  else
    Result := cdBeginner;
end;

function CurriculumImportModeToStr(AMode: TCurriculumImportMode): string;
begin
  case AMode of
    cimMerge: Result := CURR_IMPORT_MERGE;
  else
    Result := CURR_IMPORT_REPLACE;
  end;
end;

function StrToCurriculumImportMode(const AStr: string): TCurriculumImportMode;
begin
  if SameText(Trim(AStr), CURR_IMPORT_MERGE) then
    Result := cimMerge
  else
    Result := cimReplace;
end;

end.
