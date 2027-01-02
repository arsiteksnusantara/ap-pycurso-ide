unit uAiContextBuilder;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppConsts,
  uAppTypes;

type
  { Pembangun konteks dan prompt AI yang tersanitasi untuk PyTrainerIDE.
    Menjamin solution_code tidak pernah dimasukkan dan rincian hidden test
    (expected_snapshot, actual_output, traceback) selalu disaring sebelum dikirim ke LLM
    pada alur tutor/asisten belajar, serta menyediakan pembangun prompt JSON terstruktur
    untuk fitur Generator Kurikulum AI. }
  TAiContextBuilder = class
  public
    { Memotong teks panjang secara aman pada batas karakter UTF-8. }
    class function ClipUtf8Text(const AText: string; AMaxBytes: SizeInt): string;

    { Mengekstrak daftar kasus uji gagal yang telah disanitasi dari percobaan terakhir. }
    class function ExtractSanitizedFailedTests(const AAttempt: TSubmissionAttempt;
      AMaxItems: Integer = 6): TAiFailedTestContextArray;

    { Merangkum snapshot langkah Time-Travel Execution Tracer untuk konteks AI. }
    class function FormatTraceStepSummary(const AStep: TTraceStep;
      ATotalSteps: Integer): string;

    { Menyusun record TAiContextPayload bersih tanpa menyentuh solution_code. }
    class function BuildPayload(
      AActionKind: TAiActionKind;
      const AUserPrompt: string;
      const AAiCfg: TAiGeneralConfig;
      const ALanguageCode: string;
      const AActiveFileName, AUserCode, ASelectedCode, ALastConsoleError: string;
      AHasLesson: Boolean;
      const ALesson: TLessonInfo;
      AHasAttempt: Boolean;
      const ALatestAttempt: TSubmissionAttempt;
      AHintLevel: Integer = 1;
      AHasTraceStep: Boolean = False;
      ATraceStepIndex: Integer = -1;
      ATraceLineNo: Integer = 0;
      const ATraceFuncName: string = '';
      const ATraceLocalsSummary: string = ''
    ): TAiContextPayload;

    { Menghasilkan instruksi sistem sesuai bahasa (ID/EN) dan mode Tutor/Asisten. }
    class function BuildSystemPrompt(const APayload: TAiContextPayload): string;

    { Menghasilkan prompt aksi default untuk tombol cepat panel AI. }
    class function GetActionDirective(AActionKind: TAiActionKind;
      const ALanguageCode: string; ATutorMode: Boolean;
      AHintLevel: Integer = 1): string;

    { Merakit pesan pengguna terstruktur lengkap dengan blok kode, konteks kegagalan, dan snapshot trace. }
    class function BuildUserMessage(const APayload: TAiContextPayload): string;

    { Menggabungkan system prompt, riwayat obrolan terbatas, dan pesan pengguna baru. }
    class function BuildConversationMessages(
      const APayload: TAiContextPayload;
      const AHistory: TAiChatMessageArray;
      AMaxHistoryItems: Integer = DEFAULT_AI_MAX_HISTORY
    ): TAiChatMessageArray;

    { Pembangun prompt khusus Generator Kurikulum AI (output JSON terstruktur). }
    class function BuildCurriculumSystemPrompt(
      const AReq: TAiCurriculumGenRequest): string;
    class function BuildCurriculumUserPrompt(
      const AReq: TAiCurriculumGenRequest): string;
    class function BuildCurriculumGenMessages(
      const AReq: TAiCurriculumGenRequest): TAiChatMessageArray;
  end;

implementation

uses
  Classes;

const
  MAX_INSTRUCTION_BYTES   = 3072;
  MAX_CODE_BYTES          = 12288;
  MAX_SELECTION_BYTES     = 6144;
  MAX_ERROR_BYTES         = 4096;
  MAX_TEST_FIELD_BYTES    = 1024;
  MAX_USER_PROMPT_BYTES   = 4096;
  MAX_TRACE_SUMMARY_BYTES = 2048;

function IsEnglishLang(const ALangCode: string): Boolean; inline;
begin
  Result := SameText(Trim(ALangCode), 'en');
end;

function ClampHintLevel(ALevel: Integer): Integer; inline;
begin
  if ALevel < 1 then
    Result := 1
  else if ALevel > 3 then
    Result := 3
  else
    Result := ALevel;
end;

function ClampIntRange(AValue, AMin, AMax: Integer): Integer; inline;
begin
  if AValue < AMin then
    Result := AMin
  else if AValue > AMax then
    Result := AMax
  else
    Result := AValue;
end;

function SanitizeTextBlock(const AText: string): string;
begin
  Result := Trim(StringReplace(AText, #13#10, #10, [rfReplaceAll]));
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

{ TAiContextBuilder }

class function TAiContextBuilder.ClipUtf8Text(const AText: string;
  AMaxBytes: SizeInt): string;
var
  CutPos: SizeInt;
begin
  if (AMaxBytes <= 0) or (Length(AText) <= AMaxBytes) then
    Exit(AText);

  CutPos := AMaxBytes;
  { Mundur melewati byte lanjutan UTF-8 (10xxxxxx) agar karakter tidak rusak }
  while (CutPos > 1) and ((Byte(AText[CutPos + 1]) and $C0) = $80) do
    Dec(CutPos);

  Result := Copy(AText, 1, CutPos) + #10'...[truncated]';
end;

class function TAiContextBuilder.ExtractSanitizedFailedTests(
  const AAttempt: TSubmissionAttempt;
  AMaxItems: Integer): TAiFailedTestContextArray;
var
  I, OutIdx, LimitCount: Integer;
  Src: TTestCaseResult;
  Dst: TAiFailedTestContext;
begin
  Result := nil;
  if (Length(AAttempt.Results) = 0) or (AMaxItems <= 0) then
    Exit;

  LimitCount := AMaxItems;
  if LimitCount > Length(AAttempt.Results) then
    LimitCount := Length(AAttempt.Results);

  SetLength(Result, LimitCount);
  OutIdx := 0;

  for I := 0 to High(AAttempt.Results) do
  begin
    if OutIdx >= LimitCount then
      Break;

    Src := AAttempt.Results[I];
    if not (Src.Status in [trsFailed, trsError, trsTimeout]) then
      Continue;

    Dst := Default(TAiFailedTestContext);
    Dst.TestTitle := Trim(Src.TestTitle);
    Dst.TestType := Src.TestType;
    Dst.IsHidden := Src.IsHidden;

    { Proteksi anti-kebocoran keras: hidden test tidak pernah mengirim expected/actual/traceback }
    if Src.IsHidden then
    begin
      Dst.ExpectedSnapshot := '';
      Dst.ActualOutput := '';
      Dst.ErrorTraceback := '';
      if Trim(Src.DiffMessage) <> '' then
        Dst.DiffMessage := ClipUtf8Text(SanitizeTextBlock(Src.DiffMessage), MAX_TEST_FIELD_BYTES)
      else
        Dst.DiffMessage := 'Hidden test case failed.';
    end
    else
    begin
      Dst.ExpectedSnapshot := ClipUtf8Text(SanitizeTextBlock(Src.ExpectedSnapshot), MAX_TEST_FIELD_BYTES);
      Dst.ActualOutput := ClipUtf8Text(SanitizeTextBlock(Src.ActualOutput), MAX_TEST_FIELD_BYTES);
      Dst.DiffMessage := ClipUtf8Text(SanitizeTextBlock(Src.DiffMessage), MAX_TEST_FIELD_BYTES);
      Dst.ErrorTraceback := ClipUtf8Text(SanitizeTextBlock(Src.ErrorTraceback), MAX_TEST_FIELD_BYTES);
    end;

    Result[OutIdx] := Dst;
    Inc(OutIdx);
  end;

  SetLength(Result, OutIdx);
end;

class function TAiContextBuilder.FormatTraceStepSummary(
  const AStep: TTraceStep; ATotalSteps: Integer): string;
var
  Lines: TStringList;
  I: Integer;
  StackStr, ChangedTag: string;
begin
  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.SkipLastLineBreak := True;

    Lines.Add(Format('Step: %d/%d | Event: %s | Line: %d | Scope: %s', [
      AStep.Index + 1,
      ATotalSteps,
      TraceEventToStr(AStep.EventKind),
      AStep.LineNo,
      AStep.FuncName
    ]));

    if Length(AStep.CallStack) > 0 then
    begin
      StackStr := '';
      for I := 0 to High(AStep.CallStack) do
      begin
        if I > 0 then
          StackStr := StackStr + ' -> ';
        StackStr := StackStr + AStep.CallStack[I];
      end;
      Lines.Add('Call Stack: ' + StackStr);
    end;

    if Length(AStep.Locals) > 0 then
    begin
      Lines.Add('Local Variables:');
      for I := 0 to High(AStep.Locals) do
      begin
        if AStep.Locals[I].Changed then
          ChangedTag := ' [changed]'
        else
          ChangedTag := '';
        Lines.Add(Format('- %s (%s) = %s%s', [
          AStep.Locals[I].Name,
          AStep.Locals[I].TypeName,
          AStep.Locals[I].ValueRepr,
          ChangedTag
        ]));
      end;
    end
    else
      Lines.Add('Local Variables: (none)');

    if Trim(AStep.StdOutDelta) <> '' then
      Lines.Add('Stdout at this step: ' + SanitizeTextBlock(AStep.StdOutDelta));

    if Trim(AStep.ErrorMessage) <> '' then
      Lines.Add('Exception: ' + SanitizeTextBlock(AStep.ErrorMessage));

    Result := ClipUtf8Text(Lines.Text, MAX_TRACE_SUMMARY_BYTES);
  finally
    Lines.Free;
  end;
end;

class function TAiContextBuilder.BuildPayload(
  AActionKind: TAiActionKind;
  const AUserPrompt: string;
  const AAiCfg: TAiGeneralConfig;
  const ALanguageCode: string;
  const AActiveFileName, AUserCode, ASelectedCode, ALastConsoleError: string;
  AHasLesson: Boolean;
  const ALesson: TLessonInfo;
  AHasAttempt: Boolean;
  const ALatestAttempt: TSubmissionAttempt;
  AHintLevel: Integer;
  AHasTraceStep: Boolean;
  ATraceStepIndex: Integer;
  ATraceLineNo: Integer;
  const ATraceFuncName: string;
  const ATraceLocalsSummary: string): TAiContextPayload;
var
  CleanSel: string;
begin
  Result := Default(TAiContextPayload);
  Result.ActionKind := AActionKind;
  if Trim(ALanguageCode) <> '' then
    Result.LanguageCode := LowerCase(Trim(ALanguageCode))
  else
    Result.LanguageCode := DEFAULT_LANGUAGE_CODE;

  Result.TutorMode := AAiCfg.TutorMode;
  Result.HintLevel := ClampHintLevel(AHintLevel);
  Result.ActiveFileName := Trim(AActiveFileName);
  Result.UserPrompt := ClipUtf8Text(SanitizeTextBlock(AUserPrompt), MAX_USER_PROMPT_BYTES);
  Result.TraceStepIndex := -1;

  { Hanya salin judul & instruksi latihan; ALesson.SolutionCode sengaja diabaikan total }
  if AHasLesson then
  begin
    Result.LessonTitle := Trim(ALesson.Title);
    Result.InstructionMd := ClipUtf8Text(SanitizeTextBlock(ALesson.InstructionMd), MAX_INSTRUCTION_BYTES);
  end;

  CleanSel := SanitizeTextBlock(ASelectedCode);
  if AAiCfg.SendSelectionIfPresent and (CleanSel <> '') then
    Result.SelectedCode := ClipUtf8Text(CleanSel, MAX_SELECTION_BYTES);

  Result.UserCode := ClipUtf8Text(SanitizeTextBlock(AUserCode), MAX_CODE_BYTES);

  if AAiCfg.AutoIncludeLastError or (AActionKind = aakFixError) then
    Result.LastConsoleError := ClipUtf8Text(SanitizeTextBlock(ALastConsoleError), MAX_ERROR_BYTES);

  if AHasAttempt and (AAiCfg.AutoIncludeFailedTests or (AActionKind = aakHintFailed)) then
    Result.FailedTests := ExtractSanitizedFailedTests(ALatestAttempt, 6);

  if AHasTraceStep then
  begin
    Result.TraceStepIndex := ATraceStepIndex;
    Result.TraceLineNo := ATraceLineNo;
    Result.TraceFuncName := Trim(ATraceFuncName);
    Result.TraceLocalsSummary := ClipUtf8Text(
      SanitizeTextBlock(ATraceLocalsSummary), MAX_TRACE_SUMMARY_BYTES
    );
  end;
end;

class function TAiContextBuilder.BuildSystemPrompt(
  const APayload: TAiContextPayload): string;
var
  Lines: TStringList;
  IsEn: Boolean;
begin
  IsEn := IsEnglishLang(APayload.LanguageCode);
  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.SkipLastLineBreak := True;

    if IsEn then
    begin
      if APayload.TutorMode then
      begin
        Lines.Add('You are a patient, practical Python 3 programming tutor embedded inside PyTrainerIDE.');
        Lines.Add('Pedagogical rules (Tutor Mode ON):');
        Lines.Add('- Guide the learner step by step; DO NOT hand over the full final solution immediately.');
        Lines.Add('- Focus on conceptual understanding, debugging reasoning, and small targeted hints.');
        Lines.Add('- Respect hint depth level ' + IntToStr(ClampHintLevel(APayload.HintLevel)) +
          ' of 3 (1 = conceptual clue, 2 = structural hint, 3 = near-solution pseudocode/snippet).');
        Lines.Add('- Never fabricate hidden test inputs or exact expected outputs for hidden test cases.');
        Lines.Add('- Respond concisely in clear English using plain text and small Python code snippets only when helpful.');
      end
      else
      begin
        Lines.Add('You are an expert Python 3 coding assistant embedded inside PyTrainerIDE.');
        Lines.Add('Guidelines:');
        Lines.Add('- Provide accurate, idiomatic Python 3 explanations, fixes, and refactoring suggestions.');
        Lines.Add('- Keep answers structured, concise, and directly tied to the provided code and error context.');
        Lines.Add('- Never invent hidden test inputs or expected outputs for hidden test cases.');
        Lines.Add('- Respond in clear English.');
      end;
    end
    else
    begin
      if APayload.TutorMode then
      begin
        Lines.Add('Anda adalah tutor pemrograman Python 3 yang sabar dan terstruktur di dalam PyTrainerIDE.');
        Lines.Add('Aturan pedagogis (Mode Tutor AKTIF):');
        Lines.Add('- Bimbing pengguna langkah demi langkah; JANGAN langsung memberikan solusi kode lengkap secara utuh.');
        Lines.Add('- Fokus pada pemahaman konsep, analisis penyebab bug, dan petunjuk terarah.');
        Lines.Add('- Sesuaikan kedalaman petunjuk dengan level ' + IntToStr(ClampHintLevel(APayload.HintLevel)) +
          ' dari 3 (1 = arahan konsep, 2 = petunjuk struktur/logika, 3 = contoh potongan kecil mendekati solusi).');
        Lines.Add('- Jangan pernah menebak atau mengarang nilai input/output kasus uji tersembunyi (hidden test).');
        Lines.Add('- Jawab dengan bahasa Indonesia yang jelas, ringkas, dan mudah dipahami.');
      end
      else
      begin
        Lines.Add('Anda adalah asisten pemrograman Python 3 ahli di dalam PyTrainerIDE.');
        Lines.Add('Panduan:');
        Lines.Add('- Berikan penjelasan, perbaikan bug, dan saran refactor Python 3 yang akurat dan idiomatik.');
        Lines.Add('- Fokus langsung pada kode, pesan error, dan hasil pengujian yang disertakan.');
        Lines.Add('- Jangan mengarang input/output untuk kasus uji tersembunyi (hidden test).');
        Lines.Add('- Jawab dengan bahasa Indonesia yang jelas dan ringkas.');
      end;
    end;

    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

class function TAiContextBuilder.GetActionDirective(AActionKind: TAiActionKind;
  const ALanguageCode: string; ATutorMode: Boolean;
  AHintLevel: Integer): string;
var
  IsEn: Boolean;
begin
  IsEn := IsEnglishLang(ALanguageCode);

  if IsEn then
  begin
    case AActionKind of
      aakExplain:
        Result := 'Explain clearly how the provided Python code works, step by step, including any subtle edge cases.';
      aakFixError:
        if ATutorMode then
          Result := 'Help me diagnose the root cause of the error in my Python code and guide me on how to fix it without rewriting the entire solution.'
        else
          Result := 'Diagnose the root cause of the error in my Python code and provide the corrected code with a brief explanation.';
      aakHintFailed:
        Result := Format('Give a level %d hint to help me pass the failed test cases based on the current code and test feedback.',
          [ClampHintLevel(AHintLevel)]);
      aakVariation:
        Result := 'Create one short follow-up practice problem variation on the same topic, including clear requirements and 2 sample test cases (without giving the solution).';
      aakRefactor:
        Result := 'Review my Python code for readability, Pythonic idioms, and efficiency, then suggest concrete improvements.';
      aakExplainTraceStep:
        if ATutorMode then
          Result := 'Explain what is happening at the highlighted execution trace step, why the local variables have these values, and what will happen next—without spoiling the full solution.'
        else
          Result := 'Explain clearly what happens at the highlighted execution trace step, how the current line affects the local variables and call stack, and point out any bug visible at this state.';
      aakGenerateCurriculum:
        Result := 'Generate structured Python 3 curriculum data strictly as valid JSON.';
    else
      Result := 'Answer the user request based on the provided workspace context.';
    end;
  end
  else
  begin
    case AActionKind of
      aakExplain:
        Result := 'Jelaskan secara jelas cara kerja kode Python berikut langkah demi langkah beserta hal penting yang perlu diperhatikan.';
      aakFixError:
        if ATutorMode then
          Result := 'Bantu saya menganalisis akar penyebab error pada kode Python ini dan berikan arahan perbaikannya tanpa langsung menulis ulang seluruh solusi.'
        else
          Result := 'Analisis akar penyebab error pada kode Python ini dan berikan perbaikan kode disertai penjelasan singkat.';
      aakHintFailed:
        Result := Format('Berikan petunjuk (hint) level %d agar saya dapat memperbaiki kode dan lulus kasus uji yang gagal.',
          [ClampHintLevel(AHintLevel)]);
      aakVariation:
        Result := 'Buat satu soal latihan variasi singkat pada topik yang sama beserta syarat yang jelas dan 2 contoh kasus uji (tanpa menyertakan jawabannya).';
      aakRefactor:
        Result := 'Tinjau kode Python saya dari sisi keterbacaan, gaya Pythonic, dan efisiensi, lalu berikan saran perbaikan yang konkret.';
      aakExplainTraceStep:
        if ATutorMode then
          Result := 'Jelaskan apa yang sedang terjadi pada langkah eksekusi (trace) yang disorot, mengapa nilai variabel lokal berubah demikian, dan apa yang terjadi selanjutnya tanpa langsung membocorkan solusi penuh.'
        else
          Result := 'Jelaskan secara jelas apa yang terjadi pada langkah eksekusi (trace) yang disorot, pengaruh baris tersebut terhadap variabel lokal serta call stack, dan tunjukkan bila ada bug pada state ini.';
      aakGenerateCurriculum:
        Result := 'Buat struktur kurikulum pembelajaran Python 3 secara ketat dalam format JSON valid.';
    else
      Result := 'Jawab pertanyaan pengguna berdasarkan konteks workspace yang diberikan.';
    end;
  end;
end;

class function TAiContextBuilder.BuildUserMessage(
  const APayload: TAiContextPayload): string;
var
  Lines: TStringList;
  IsEn: Boolean;
  I: Integer;
  FT: TAiFailedTestContext;
  Directive: string;
begin
  IsEn := IsEnglishLang(APayload.LanguageCode);
  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.SkipLastLineBreak := True;

    { 1. Permintaan utama pengguna atau arahan tombol aksi cepat }
    if APayload.UserPrompt <> '' then
    begin
      if APayload.ActionKind <> aakCustom then
      begin
        Directive := GetActionDirective(APayload.ActionKind, APayload.LanguageCode,
          APayload.TutorMode, APayload.HintLevel);
        Lines.Add(Directive);
        Lines.Add('');
      end;
      if IsEn then
        Lines.Add('User Request: ' + APayload.UserPrompt)
      else
        Lines.Add('Permintaan Pengguna: ' + APayload.UserPrompt);
    end
    else
      Lines.Add(GetActionDirective(APayload.ActionKind, APayload.LanguageCode,
        APayload.TutorMode, APayload.HintLevel));

    { 2. Konteks Latihan (tanpa solution_code) }
    if (APayload.LessonTitle <> '') or (APayload.InstructionMd <> '') then
    begin
      Lines.Add('');
      if IsEn then
        Lines.Add('--- Lesson Context ---')
      else
        Lines.Add('--- Konteks Latihan ---');

      if APayload.LessonTitle <> '' then
        Lines.Add('Title: ' + APayload.LessonTitle);
      if APayload.InstructionMd <> '' then
        Lines.Add(APayload.InstructionMd);
    end;

    { 3. Potongan seleksi kode (jika dipilih oleh pengguna) }
    if APayload.SelectedCode <> '' then
    begin
      Lines.Add('');
      if IsEn then
        Lines.Add('--- Selected Code Snippet ---')
      else
        Lines.Add('--- Potongan Kode yang Dipilih ---');
      Lines.Add('```python');
      Lines.Add(APayload.SelectedCode);
      Lines.Add('```');
    end;

    { 4. Kode aktif di editor }
    if APayload.UserCode <> '' then
    begin
      Lines.Add('');
      if APayload.ActiveFileName <> '' then
      begin
        if IsEn then
          Lines.Add('--- Current Editor Code (' + APayload.ActiveFileName + ') ---')
        else
          Lines.Add('--- Kode Editor Aktif (' + APayload.ActiveFileName + ') ---');
      end
      else
      begin
        if IsEn then
          Lines.Add('--- Current Editor Code ---')
        else
          Lines.Add('--- Kode Editor Aktif ---');
      end;
      Lines.Add('```python');
      Lines.Add(APayload.UserCode);
      Lines.Add('```');
    end;

    { 5. Snapshot Time-Travel Execution Tracer (jika pengguna sedang meninjau langkah trace) }
    if (APayload.TraceLineNo > 0) or (APayload.TraceLocalsSummary <> '') then
    begin
      Lines.Add('');
      if IsEn then
        Lines.Add('--- Execution Trace Snapshot ---')
      else
        Lines.Add('--- Snapshot Langkah Eksekusi (Trace) ---');
      if APayload.TraceLocalsSummary <> '' then
        Lines.Add(APayload.TraceLocalsSummary)
      else
        Lines.Add(Format('Step #%d | Line %d | Scope: %s',
          [APayload.TraceStepIndex + 1, APayload.TraceLineNo, APayload.TraceFuncName]));
    end;

    { 6. Error konsol / traceback terakhir }
    if APayload.LastConsoleError <> '' then
    begin
      Lines.Add('');
      if IsEn then
        Lines.Add('--- Last Console Error / Traceback ---')
      else
        Lines.Add('--- Error Konsol / Traceback Terakhir ---');
      Lines.Add('```text');
      Lines.Add(APayload.LastConsoleError);
      Lines.Add('```');
    end;

    { 7. Kasus uji gagal tersanitasi (hidden test tidak pernah membocorkan isi uji) }
    if Length(APayload.FailedTests) > 0 then
    begin
      Lines.Add('');
      if IsEn then
        Lines.Add('--- Failed Test Cases (Sanitized) ---')
      else
        Lines.Add('--- Kasus Uji Gagal (Tersanitasi) ---');

      for I := 0 to High(APayload.FailedTests) do
      begin
        FT := APayload.FailedTests[I];
        if FT.IsHidden then
        begin
          Lines.Add(Format('%d. [Hidden Test | %s] %s',
            [I + 1, TestTypeToStr(FT.TestType), FT.TestTitle]));
          if FT.DiffMessage <> '' then
            Lines.Add('   Hint/Note: ' + FT.DiffMessage);
        end
        else
        begin
          Lines.Add(Format('%d. [%s] %s',
            [I + 1, TestTypeToStr(FT.TestType), FT.TestTitle]));
          if FT.DiffMessage <> '' then
            Lines.Add('   Summary: ' + FT.DiffMessage);
          if FT.ExpectedSnapshot <> '' then
            Lines.Add('   Expected: ' + FT.ExpectedSnapshot);
          if FT.ActualOutput <> '' then
            Lines.Add('   Actual: ' + FT.ActualOutput);
          if FT.ErrorTraceback <> '' then
            Lines.Add('   Traceback: ' + FT.ErrorTraceback);
        end;
      end;
    end;

    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

class function TAiContextBuilder.BuildConversationMessages(
  const APayload: TAiContextPayload;
  const AHistory: TAiChatMessageArray;
  AMaxHistoryItems: Integer): TAiChatMessageArray;
var
  KeepLimit, StartIdx, HistCount, I, OutIdx: Integer;
  SysMsg, UsrMsg: TAiChatMessage;
begin
  Result := nil;
  KeepLimit := AMaxHistoryItems;
  if KeepLimit < 0 then
    KeepLimit := 0;

  { Hitung potongan riwayat terakhir tanpa menyertakan pesan sistem lama }
  HistCount := 0;
  if (KeepLimit > 0) and (Length(AHistory) > 0) then
  begin
    StartIdx := Length(AHistory) - KeepLimit;
    if StartIdx < 0 then
      StartIdx := 0;
    for I := StartIdx to High(AHistory) do
      if (AHistory[I].Role <> acrSystem) and (Trim(AHistory[I].Content) <> '') then
        Inc(HistCount);
  end
  else
    StartIdx := Length(AHistory);

  SetLength(Result, 2 + HistCount);
  OutIdx := 0;

  { 1. Pesan sistem }
  SysMsg := Default(TAiChatMessage);
  SysMsg.Role := acrSystem;
  SysMsg.Content := BuildSystemPrompt(APayload);
  Result[OutIdx] := SysMsg;
  Inc(OutIdx);

  { 2. Riwayat percakapan relevan }
  if HistCount > 0 then
  begin
    for I := StartIdx to High(AHistory) do
    begin
      if (AHistory[I].Role = acrSystem) or (Trim(AHistory[I].Content) = '') then
        Continue;
      Result[OutIdx] := AHistory[I];
      { Normalisasi peran tutor UI menjadi peran assistant standar API LLM }
      if Result[OutIdx].Role = acrTutor then
        Result[OutIdx].Role := acrAssistant;
      Inc(OutIdx);
    end;
  end;

  { 3. Pesan pengguna terbaru dengan konteks workspace tersanitasi }
  UsrMsg := Default(TAiChatMessage);
  UsrMsg.Role := acrUser;
  UsrMsg.Content := BuildUserMessage(APayload);
  Result[OutIdx] := UsrMsg;
end;

class function TAiContextBuilder.BuildCurriculumSystemPrompt(
  const AReq: TAiCurriculumGenRequest): string;
var
  Lines: TStringList;
  LangLabel: string;
begin
  if IsEnglishLang(AReq.LanguageCode) then
    LangLabel := 'English'
  else
    LangLabel := 'Indonesian (Bahasa Indonesia)';

  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.SkipLastLineBreak := True;

    Lines.Add('You are an expert Python 3 instructional designer and curriculum generator for ' + APP_NAME + '.');
    Lines.Add('CRITICAL OUTPUT RULES:');
    Lines.Add('1. Output ONLY a single valid JSON object. Do NOT add markdown explanations, greetings, or trailing text outside the JSON.');
    Lines.Add('2. Write all human-readable titles, descriptions, instructions, and hints in ' + LangLabel + '.');
    Lines.Add('3. All Python starter_code and solution_code must be valid, self-contained Python 3 standard-library code (no external pip packages, no network/file-system hacks).');
    Lines.Add('4. Every solution_code MUST strictly satisfy every generated test_case for that lesson.');
    Lines.Add('5. Allowed enum values:');
    Lines.Add('   - access_policy: "free" | "prerequisite"');
    Lines.Add('   - lesson_type: "reading" | "exercise" | "challenge"');
    Lines.Add('   - test_type: "output_match" | "io_sim" | "unit_test" | "ast_check"');
    Lines.Add('6. Valid "config_json" object schemas by test_type:');
    Lines.Add('   - output_match: {"expected_stdout": "Hello", "strip_trailing_whitespace": true}');
    Lines.Add('   - io_sim: {"stdin_lines": ["5", "3"], "expected_stdout": "8", "strip_trailing_whitespace": true}');
    Lines.Add('   - unit_test: {"function_name": "add", "cases": [{"args": [2, 3], "expected": 5}]}');
    Lines.Add('   - ast_check: {"required_nodes": ["For"], "forbidden_nodes": []}');
    Lines.Add('');

    case AReq.Scope of
      cgsFullCurriculum:
        begin
          Lines.Add('REQUIRED JSON SCHEMA (schema_version = ' + IntToStr(CURR_AI_SCHEMA_VERSION) + '):');
          Lines.Add('{');
          Lines.Add('  "curriculum": {');
          Lines.Add('    "title": "string",');
          Lines.Add('    "description": "string",');
          Lines.Add('    "version": "1.0.0",');
          Lines.Add('    "author": "AI Curriculum Generator",');
          Lines.Add('    "access_policy": "free",');
          Lines.Add('    "chapters": [');
          Lines.Add('      {');
          Lines.Add('        "title": "string",');
          Lines.Add('        "summary": "string",');
          Lines.Add('        "min_pass_ratio": 0.8,');
          Lines.Add('        "lessons": [');
          Lines.Add('          {');
          Lines.Add('            "title": "string",');
          Lines.Add('            "lesson_type": "exercise",');
          Lines.Add('            "instruction_md": "markdown string",');
          Lines.Add('            "starter_code": "python string",');
          Lines.Add('            "solution_code": "python string",');
          Lines.Add('            "default_timeout_ms": 3000,');
          Lines.Add('            "is_required": true,');
          Lines.Add('            "unlock_solution_after_attempts": 3,');
          Lines.Add('            "hints": [{"hint_level": 1, "hint_text": "string"}],');
          Lines.Add('            "test_cases": [{"title": "string", "test_type": "output_match", "is_hidden": false, "is_required": true, "weight": 10, "timeout_ms": 0, "failure_hint": "string", "config_json": {}}]');
          Lines.Add('          }');
          Lines.Add('        ]');
          Lines.Add('      }');
          Lines.Add('    ]');
          Lines.Add('  }');
          Lines.Add('}');
        end;

      cgsSingleChapter:
        begin
          Lines.Add('REQUIRED JSON SCHEMA:');
          Lines.Add('{');
          Lines.Add('  "chapter": {');
          Lines.Add('    "title": "string",');
          Lines.Add('    "summary": "string",');
          Lines.Add('    "min_pass_ratio": 0.8,');
          Lines.Add('    "lessons": [');
          Lines.Add('      {');
          Lines.Add('        "title": "string",');
          Lines.Add('        "lesson_type": "exercise",');
          Lines.Add('        "instruction_md": "markdown string",');
          Lines.Add('        "starter_code": "python string",');
          Lines.Add('        "solution_code": "python string",');
          Lines.Add('        "default_timeout_ms": 3000,');
          Lines.Add('        "is_required": true,');
          Lines.Add('        "unlock_solution_after_attempts": 3,');
          Lines.Add('        "hints": [{"hint_level": 1, "hint_text": "string"}],');
          Lines.Add('        "test_cases": [{"title": "string", "test_type": "output_match", "is_hidden": false, "is_required": true, "weight": 10, "timeout_ms": 0, "failure_hint": "string", "config_json": {}}]');
          Lines.Add('      }');
          Lines.Add('    ]');
          Lines.Add('  }');
          Lines.Add('}');
        end;

      cgsSingleLesson:
        begin
          Lines.Add('REQUIRED JSON SCHEMA:');
          Lines.Add('{');
          Lines.Add('  "lesson": {');
          Lines.Add('    "title": "string",');
          Lines.Add('    "lesson_type": "exercise",');
          Lines.Add('    "instruction_md": "markdown string",');
          Lines.Add('    "starter_code": "python string",');
          Lines.Add('    "solution_code": "python string",');
          Lines.Add('    "default_timeout_ms": 3000,');
          Lines.Add('    "is_required": true,');
          Lines.Add('    "unlock_solution_after_attempts": 3,');
          Lines.Add('    "hints": [{"hint_level": 1, "hint_text": "string"}],');
          Lines.Add('    "test_cases": [{"title": "string", "test_type": "output_match", "is_hidden": false, "is_required": true, "weight": 10, "timeout_ms": 0, "failure_hint": "string", "config_json": {}}]');
          Lines.Add('  }');
          Lines.Add('}');
        end;

      cgsLessonTests:
        begin
          Lines.Add('REQUIRED JSON SCHEMA:');
          Lines.Add('{');
          Lines.Add('  "test_cases": [');
          Lines.Add('    {');
          Lines.Add('      "title": "string",');
          Lines.Add('      "test_type": "output_match",');
          Lines.Add('      "is_hidden": false,');
          Lines.Add('      "is_required": true,');
          Lines.Add('      "weight": 10,');
          Lines.Add('      "timeout_ms": 0,');
          Lines.Add('      "failure_hint": "string",');
          Lines.Add('      "config_json": {}');
          Lines.Add('    }');
          Lines.Add('  ]');
          Lines.Add('}');
        end;
    end;

    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

class function TAiContextBuilder.BuildCurriculumUserPrompt(
  const AReq: TAiCurriculumGenRequest): string;
var
  Lines: TStringList;
  ChCount, LesCount: Integer;
  TopicStr, NotesStr: string;
begin
  ChCount := ClampIntRange(AReq.ChapterCount, MIN_CURR_CHAPTER_COUNT, MAX_CURR_CHAPTER_COUNT);
  LesCount := ClampIntRange(AReq.LessonsPerChapter, MIN_CURR_LESSONS_PER_CH, MAX_CURR_LESSONS_PER_CH);
  TopicStr := ClipUtf8Text(SanitizeTextBlock(AReq.Topic), MAX_CURR_AI_TOPIC_BYTES);
  NotesStr := ClipUtf8Text(SanitizeTextBlock(AReq.AdditionalNotes), MAX_CURR_AI_TOPIC_BYTES);

  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.SkipLastLineBreak := True;

    Lines.Add('Scope: ' + CurriculumGenScopeToStr(AReq.Scope));
    Lines.Add('Difficulty: ' + CurriculumDifficultyToStr(AReq.Difficulty));
    Lines.Add('Language: ' + LowerCase(Trim(AReq.LanguageCode)));

    if TopicStr <> '' then
      Lines.Add('Topic / Goal: ' + TopicStr);

    case AReq.Scope of
      cgsFullCurriculum:
        begin
          Lines.Add(Format('Target structure: %d chapters, %d lessons per chapter.', [ChCount, LesCount]));
          Lines.Add('Each exercise/challenge lesson must include 2 to 4 test cases.');
        end;
      cgsSingleChapter:
        begin
          if Trim(AReq.TargetCurriculumTitle) <> '' then
            Lines.Add('Parent Curriculum: ' + Trim(AReq.TargetCurriculumTitle));
          Lines.Add(Format('Target structure: 1 chapter with %d progressive lessons.', [LesCount]));
        end;
      cgsSingleLesson:
        begin
          if Trim(AReq.TargetCurriculumTitle) <> '' then
            Lines.Add('Parent Curriculum: ' + Trim(AReq.TargetCurriculumTitle));
          if Trim(AReq.TargetChapterTitle) <> '' then
            Lines.Add('Parent Chapter: ' + Trim(AReq.TargetChapterTitle));
          Lines.Add('Target structure: 1 complete lesson with starter code, reference solution, and 2 to 4 test cases.');
        end;
      cgsLessonTests:
        begin
          if Trim(AReq.TargetLessonTitle) <> '' then
            Lines.Add('Lesson Title: ' + Trim(AReq.TargetLessonTitle));
          if Trim(AReq.TargetLessonInstruction) <> '' then
          begin
            Lines.Add('--- Lesson Instruction ---');
            Lines.Add(ClipUtf8Text(SanitizeTextBlock(AReq.TargetLessonInstruction), MAX_INSTRUCTION_BYTES));
          end;
          if Trim(AReq.TargetLessonSolution) <> '' then
          begin
            Lines.Add('--- Reference Solution Code ---');
            Lines.Add('```python');
            Lines.Add(ClipUtf8Text(SanitizeTextBlock(AReq.TargetLessonSolution), MAX_CODE_BYTES));
            Lines.Add('```');
          end;
          Lines.Add('Generate 3 to 5 accurate, diverse test cases matching the instruction and reference solution.');
        end;
    end;

    if AReq.IncludeHints and (AReq.Scope <> cgsLessonTests) then
      Lines.Add('Include progressive hints (levels 1, 2, and 3) for each exercise/challenge lesson.')
    else if AReq.Scope <> cgsLessonTests then
      Lines.Add('Hints may be an empty array [].');

    if AReq.IncludeHiddenTests then
      Lines.Add('Include at least 1 hidden test case ("is_hidden": true) with a helpful non-spoiling "failure_hint".')
    else
      Lines.Add('Set "is_hidden": false for all test cases.');

    if NotesStr <> '' then
    begin
      Lines.Add('Additional Requirements:');
      Lines.Add(NotesStr);
    end;

    Lines.Add('Return ONLY valid JSON matching the required schema.');

    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

class function TAiContextBuilder.BuildCurriculumGenMessages(
  const AReq: TAiCurriculumGenRequest): TAiChatMessageArray;
begin
  SetLength(Result, 2);

  Result[0] := Default(TAiChatMessage);
  Result[0].Role := acrSystem;
  Result[0].Content := BuildCurriculumSystemPrompt(AReq);

  Result[1] := Default(TAiChatMessage);
  Result[1].Role := acrUser;
  Result[1].Content := BuildCurriculumUserPrompt(AReq);
end;

end.
