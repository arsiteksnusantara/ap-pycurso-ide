unit uPythonDetector;

{$mode objfpc}{$H+}

interface

uses
  SysUtils,
  uAppTypes;

type
  { Detektor dan validator instalasi Python untuk Windows 64-bit (x86_64-win64).
    Memindai virtual environment proyek, Windows Registry (PEP 514),
    direktori instalasi umum, dan variabel lingkungan PATH, lalu memverifikasi
    versi serta arsitektur 64-bit secara aman dengan batas waktu. }
  TPythonDetector = class
  public
    { Memindai seluruh instalasi Python valid pada sistem, diurutkan berdasarkan
      prioritas (64-bit, versi tertinggi, serta venv proyek bila disediakan). }
    class function DetectInstallations(APrefer64Bit: Boolean = True;
      const AProjectDir: string = ''): TPythonInstallationArray;

    { Memilih interpreter terbaik; memprioritaskan APreferredPath jika valid. }
    class function FindBestInstallation(APrefer64Bit: Boolean = True;
      const APreferredPath: string = '';
      const AProjectDir: string = ''): TPythonInstallation;

    { Memeriksa satu berkas python.exe secara langsung (PE header + probe versi). }
    class function InspectExecutable(const AExePath: string;
      const ASourceLabel: string = 'Manual';
      ATimeoutMs: Cardinal = 2500): TPythonInstallation;

    { Validasi cepat apakah path menunjuk ke interpreter Python 3 yang berfungsi. }
    class function ValidateExecutable(const AExePath: string;
      out AInfo: TPythonInstallation; ARequire64Bit: Boolean = False): Boolean;

    { Memeriksa arsitektur PE (64-bit vs 32-bit) langsung dari header berkas. }
    class function IsPe64BitExecutable(const AExePath: string): Boolean;
  end;

implementation

uses
  Windows,
  Classes,
  uAppConsts;

const
  REG_KEY_WOW64_64KEY = $0100;
  REG_KEY_WOW64_32KEY = $0200;
  IMAGE_FILE_MACHINE_AMD64 = $8664;
  IMAGE_FILE_MACHINE_ARM64 = $AA64;
  PROBE_MAX_BYTES = 4096;

type
  TCandidateEntry = record
    ExePath: string;
    SourceLabel: string;
    IsProjectVenv: Boolean;
  end;
  TCandidateList = array of TCandidateEntry;

function NormalizePathKey(const APath: string): string; inline;
begin
  Result := LowerCase(ExpandFileName(Trim(APath)));
end;

function IsWindowsAppsAlias(const APath: string): Boolean;
begin
  { Lewati alias Microsoft Store yang tidak memiliki biner Python nyata }
  Result := Pos('\microsoft\windowsapps\', LowerCase(APath)) > 0;
end;

function AddCandidateUnique(var AList: TCandidateList; const AExePath,
  ASourceLabel: string; AIsProjectVenv: Boolean = False): Boolean;
var
  NormPath, NormKey: string;
  I, Len: Integer;
begin
  Result := False;
  NormPath := Trim(AExePath);
  if NormPath = '' then
    Exit;

  NormPath := ExpandFileName(NormPath);
  if IsWindowsAppsAlias(NormPath) then
    Exit;
  if not FileExists(NormPath) then
    Exit;

  NormKey := LowerCase(NormPath);
  for I := 0 to High(AList) do
    if LowerCase(AList[I].ExePath) = NormKey then
      Exit;

  Len := Length(AList);
  SetLength(AList, Len + 1);
  AList[Len].ExePath := NormPath;
  AList[Len].SourceLabel := ASourceLabel;
  AList[Len].IsProjectVenv := AIsProjectVenv;
  Result := True;
end;

function ReadRegStringW(AKey: HKEY; const AValueName: UnicodeString): string;
var
  DataType, DataSize: DWORD;
  Buf: UnicodeString;
  PName: PWideChar;
begin
  Result := '';
  if AValueName = '' then
    PName := nil
  else
    PName := PWideChar(AValueName);

  DataType := 0;
  DataSize := 0;
  if RegQueryValueExW(AKey, PName, nil, @DataType, nil, @DataSize) <> ERROR_SUCCESS then
    Exit;
  if (DataType <> REG_SZ) and (DataType <> REG_EXPAND_SZ) then
    Exit;
  if DataSize <= SizeOf(WideChar) then
    Exit;

  SetLength(Buf, DataSize div SizeOf(WideChar));
  if RegQueryValueExW(AKey, PName, nil, @DataType, PByte(PWideChar(Buf)), @DataSize) = ERROR_SUCCESS then
    Result := Trim(UTF8Encode(UnicodeString(PWideChar(Buf))));
end;

procedure ScanRegistryHive(ARoot: HKEY; AWowFlag: REGSAM; const ASourcePrefix: string;
  var ACandidates: TCandidateList);
const
  BASE_SUBKEY: UnicodeString = 'SOFTWARE\Python\PythonCore';
var
  HBase, HInstall: HKEY;
  Idx: DWORD;
  SubKeyBuf: array[0..255] of WideChar;
  SubKeyLen: DWORD;
  VerName, InstallSubKey: UnicodeString;
  ExePath, InstallDir: string;
begin
  HBase := 0;
  if RegOpenKeyExW(ARoot, PWideChar(BASE_SUBKEY), 0, KEY_READ or AWowFlag, HBase) <> ERROR_SUCCESS then
    Exit;

  try
    Idx := 0;
    while True do
    begin
      SubKeyLen := Length(SubKeyBuf);
      if RegEnumKeyExW(HBase, Idx, @SubKeyBuf[0], SubKeyLen, nil, nil, nil, nil) <> ERROR_SUCCESS then
        Break;
      Inc(Idx);

      SetString(VerName, PWideChar(@SubKeyBuf[0]), SubKeyLen);
      InstallSubKey := VerName + '\InstallPath';
      HInstall := 0;
      if RegOpenKeyExW(HBase, PWideChar(InstallSubKey), 0, KEY_READ or AWowFlag, HInstall) = ERROR_SUCCESS then
      begin
        try
          { PEP 514 menyediakan ExecutablePath atau direktori default }
          ExePath := ReadRegStringW(HInstall, 'ExecutablePath');
          if ExePath = '' then
          begin
            InstallDir := ReadRegStringW(HInstall, '');
            if InstallDir <> '' then
              ExePath := IncludeTrailingPathDelimiter(InstallDir) + 'python.exe';
          end;

          if ExePath <> '' then
            AddCandidateUnique(ACandidates, ExePath, ASourcePrefix + ' (' + UTF8Encode(VerName) + ')');
        finally
          RegCloseKey(HInstall);
        end;
      end;
    end;
  finally
    RegCloseKey(HBase);
  end;
end;

procedure ScanProjectVenvs(const AProjectDir: string; var ACandidates: TCandidateList);
const
  VENV_NAMES: array[0..3] of string = ('.venv', 'venv', 'env', '.env');
var
  BaseDir, ExePath: string;
  I: Integer;
begin
  if (Trim(AProjectDir) = '') or (not DirectoryExists(AProjectDir)) then
    Exit;

  BaseDir := IncludeTrailingPathDelimiter(ExpandFileName(AProjectDir));
  for I := Low(VENV_NAMES) to High(VENV_NAMES) do
  begin
    ExePath := BaseDir + VENV_NAMES[I] + '\Scripts\python.exe';
    AddCandidateUnique(ACandidates, ExePath, 'Project venv (' + VENV_NAMES[I] + ')', True);
  end;
end;

procedure ScanCommonDirectories(var ACandidates: TCandidateList);
var
  SR: TSearchRec;
  SearchRoots: array[0..3] of string;
  RootDir, ExePath: string;
  I: Integer;
begin
  SearchRoots[0] := SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if SearchRoots[0] <> '' then
    SearchRoots[0] := IncludeTrailingPathDelimiter(SearchRoots[0]) + 'Programs\Python\';
  SearchRoots[1] := SysUtils.GetEnvironmentVariable('ProgramFiles');
  if SearchRoots[1] <> '' then
    SearchRoots[1] := IncludeTrailingPathDelimiter(SearchRoots[1]);
  SearchRoots[2] := 'C:\';
  SearchRoots[3] := SysUtils.GetEnvironmentVariable('USERPROFILE');
  if SearchRoots[3] <> '' then
    SearchRoots[3] := IncludeTrailingPathDelimiter(SearchRoots[3]) + 'AppData\Local\Programs\Python\';

  for I := Low(SearchRoots) to High(SearchRoots) do
  begin
    RootDir := SearchRoots[I];
    if (RootDir = '') or (not DirectoryExists(RootDir)) then
      Continue;

    if FindFirst(RootDir + 'Python3*', faDirectory, SR) = 0 then
    try
      repeat
        if ((SR.Attr and faDirectory) <> 0) and (SR.Name <> '.') and (SR.Name <> '..') then
        begin
          ExePath := RootDir + SR.Name + '\python.exe';
          AddCandidateUnique(ACandidates, ExePath, 'System Directory');
        end;
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
  end;
end;

procedure ScanPathEnv(var ACandidates: TCandidateList);
var
  PathEnv, Entry, ExePath: string;
  PStart, PSep, Len: SizeInt;
begin
  PathEnv := SysUtils.GetEnvironmentVariable('PATH');
  Len := Length(PathEnv);
  if Len = 0 then
    Exit;

  PStart := 1;
  while PStart <= Len do
  begin
    PSep := Pos(';', PathEnv, PStart);
    if PSep = 0 then
      PSep := Len + 1;

    Entry := Trim(Copy(PathEnv, PStart, PSep - PStart));
    { Hapus tanda kutip jika entri PATH dibungkus kutip }
    if (Length(Entry) >= 2) and (Entry[1] = '"') and (Entry[Length(Entry)] = '"') then
      Entry := Copy(Entry, 2, Length(Entry) - 2);

    if Entry <> '' then
    begin
      ExePath := IncludeTrailingPathDelimiter(Entry) + 'python.exe';
      AddCandidateUnique(ACandidates, ExePath, 'PATH');
    end;

    PStart := PSep + 1;
  end;
end;

function RunPythonProbe(const AExePath: string; ATimeoutMs: Cardinal;
  out AStdOut: string): Boolean;
var
  SA: TSecurityAttributes;
  HReadOut, HWriteOut, HNul: THandle;
  SI: TStartupInfoW;
  PI: TProcessInformation;
  CmdLine: UnicodeString;
  Deadline, NowTick: QWord;
  WaitRes, Avail, BytesRead, ExitCode: DWORD;
  Buf: array[0..1023] of AnsiChar;
  Chunk: RawByteString;
  Accum: RawByteString;
begin
  Result := False;
  AStdOut := '';
  HReadOut := 0;
  HWriteOut := 0;
  HNul := INVALID_HANDLE_VALUE;

  FillChar(SA, SizeOf(SA), 0);
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;

  if not CreatePipe(HReadOut, HWriteOut, @SA, 0) then
    Exit;

  try
    { Nonaktifkan pewarisan ujung baca agar pipa tertutup bersih saat anak selesai }
    SetHandleInformation(HReadOut, HANDLE_FLAG_INHERIT, 0);

    HNul := CreateFileW('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE,
      @SA, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);

    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
    SI.wShowWindow := SW_HIDE;
    if HNul <> INVALID_HANDLE_VALUE then
      SI.hStdInput := HNul
    else
      SI.hStdInput := 0;
    SI.hStdOutput := HWriteOut;
    SI.hStdError := HWriteOut;

    FillChar(PI, SizeOf(PI), 0);
    CmdLine := UnicodeString('"' + AExePath + '" -I -c "import sys,struct; ' +
      'v=sys.version_info; print(f''{v.major}.{v.minor}.{v.micro}|{struct.calcsize(''''P'''')*8}'')"');
    UniqueString(CmdLine);

    if not CreateProcessW(nil, PWideChar(CmdLine), nil, nil, True,
      CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT, nil, nil, SI, PI) then
      Exit;

    { Tutup handle tulis di induk agar pembacaan mencapai EOF saat anak berhenti }
    CloseHandle(HWriteOut);
    HWriteOut := 0;
    if HNul <> INVALID_HANDLE_VALUE then
    begin
      CloseHandle(HNul);
      HNul := INVALID_HANDLE_VALUE;
    end;
    CloseHandle(PI.hThread);

    try
      Accum := '';
      Deadline := GetTickCount64 + QWord(ATimeoutMs);

      while True do
      begin
        { Kuras output secara berkala untuk mencegah pipe deadlock }
        while PeekNamedPipe(HReadOut, nil, 0, nil, @Avail, nil) and (Avail > 0) do
        begin
          if Avail > SizeOf(Buf) then
            Avail := SizeOf(Buf);
          BytesRead := 0;
          if not ReadFile(HReadOut, Buf[0], Avail, BytesRead, nil) or (BytesRead = 0) then
            Break;
          if Length(Accum) < PROBE_MAX_BYTES then
          begin
            SetString(Chunk, PAnsiChar(@Buf[0]), BytesRead);
            Accum := Accum + Chunk;
          end;
        end;

        WaitRes := WaitForSingleObject(PI.hProcess, 20);
        if WaitRes = WAIT_OBJECT_0 then
          Break;

        NowTick := GetTickCount64;
        if NowTick >= Deadline then
        begin
          TerminateProcess(PI.hProcess, EXIT_CODE_TIMEOUT);
          WaitForSingleObject(PI.hProcess, 200);
          Exit(False);
        end;
      end;

      { Kuras sisa byte terakhir setelah proses selesai }
      while PeekNamedPipe(HReadOut, nil, 0, nil, @Avail, nil) and (Avail > 0) do
      begin
        if Avail > SizeOf(Buf) then
          Avail := SizeOf(Buf);
        BytesRead := 0;
        if not ReadFile(HReadOut, Buf[0], Avail, BytesRead, nil) or (BytesRead = 0) then
          Break;
        if Length(Accum) < PROBE_MAX_BYTES then
        begin
          SetString(Chunk, PAnsiChar(@Buf[0]), BytesRead);
          Accum := Accum + Chunk;
        end;
      end;

      ExitCode := 1;
      if GetExitCodeProcess(PI.hProcess, ExitCode) and (ExitCode = 0) then
      begin
        SetCodePage(Accum, CP_UTF8, False);
        AStdOut := Trim(string(Accum));
        Result := AStdOut <> '';
      end;
    finally
      CloseHandle(PI.hProcess);
    end;
  finally
    if HWriteOut <> 0 then
      CloseHandle(HWriteOut);
    if HReadOut <> 0 then
      CloseHandle(HReadOut);
    if HNul <> INVALID_HANDLE_VALUE then
      CloseHandle(HNul);
  end;
end;

function ParseVersionParts(const AVerStr: string; out AMajor, AMinor, APatch: Integer): Boolean;
var
  P1, P2: SizeInt;
  S1, S2, S3: string;
begin
  Result := False;
  AMajor := 0;
  AMinor := 0;
  APatch := 0;

  P1 := Pos('.', AVerStr);
  if P1 <= 1 then
    Exit;
  S1 := Copy(AVerStr, 1, P1 - 1);

  P2 := Pos('.', AVerStr, P1 + 1);
  if P2 > P1 + 1 then
  begin
    S2 := Copy(AVerStr, P1 + 1, P2 - P1 - 1);
    S3 := Copy(AVerStr, P2 + 1, Length(AVerStr) - P2);
  end
  else
  begin
    S2 := Copy(AVerStr, P1 + 1, Length(AVerStr) - P1);
    S3 := '0';
  end;

  if TryStrToInt(S1, AMajor) and TryStrToInt(S2, AMinor) then
  begin
    TryStrToInt(S3, APatch);
    Result := True;
  end;
end;

function CompareInstallations(const A, B: TPythonInstallation;
  AIsVenvA, AIsVenvB, APrefer64Bit: Boolean): Integer;
var
  MajA, MinA, PatA, MajB, MinB, PatB: Integer;
begin
  { 1. Prioritaskan arsitektur 64-bit jika APrefer64Bit aktif }
  if APrefer64Bit and (A.Is64Bit <> B.Is64Bit) then
  begin
    if A.Is64Bit then Exit(-1) else Exit(1);
  end;

  { 2. Prioritaskan virtual environment proyek jika ada }
  if AIsVenvA <> AIsVenvB then
  begin
    if AIsVenvA then Exit(-1) else Exit(1);
  end;

  { 3. Urutkan versi Python tertinggi lebih dahulu }
  ParseVersionParts(A.VersionStr, MajA, MinA, PatA);
  ParseVersionParts(B.VersionStr, MajB, MinB, PatB);

  if MajA <> MajB then
    Exit(MajB - MajA);
  if MinA <> MinB then
    Exit(MinB - MinA);
  if PatA <> PatB then
    Exit(PatB - PatA);

  Result := CompareText(A.ExePath, B.ExePath);
end;

{ TPythonDetector }

class function TPythonDetector.IsPe64BitExecutable(const AExePath: string): Boolean;
var
  FS: TFileStream;
  DosMagic: Word;
  PeOffset: DWORD;
  PeSig: DWORD;
  Machine: Word;
begin
  Result := False;
  if not FileExists(AExePath) then
    Exit;

  try
    FS := TFileStream.Create(AExePath, fmOpenRead or fmShareDenyNone);
    try
      if FS.Size < 64 then
        Exit;

      DosMagic := 0;
      FS.ReadBuffer(DosMagic, SizeOf(DosMagic));
      if DosMagic <> $5A4D then { 'MZ' }
        Exit;

      FS.Position := 60; { e_lfanew }
      PeOffset := 0;
      FS.ReadBuffer(PeOffset, SizeOf(PeOffset));
      if Int64(PeOffset) + 6 > FS.Size then
        Exit;

      FS.Position := Int64(PeOffset);
      PeSig := 0;
      Machine := 0;
      FS.ReadBuffer(PeSig, SizeOf(PeSig));
      if PeSig <> $00004550 then { 'PE\0\0' }
        Exit;

      FS.ReadBuffer(Machine, SizeOf(Machine));
      Result := (Machine = IMAGE_FILE_MACHINE_AMD64) or
                (Machine = IMAGE_FILE_MACHINE_ARM64);
    finally
      FS.Free;
    end;
  except
    Result := False;
  end;
end;

class function TPythonDetector.InspectExecutable(const AExePath: string;
  const ASourceLabel: string; ATimeoutMs: Cardinal): TPythonInstallation;
var
  FullPath, OutText, FirstLine, VerPart, BitPart: string;
  SepPos, LineEndPos, Bits, Patch: Integer;
begin
  Result := Default(TPythonInstallation);
  Result.SourceLabel := ASourceLabel;

  FullPath := Trim(AExePath);
  if FullPath = '' then
    Exit;
  FullPath := ExpandFileName(FullPath);
  Result.ExePath := FullPath;

  if IsWindowsAppsAlias(FullPath) or (not FileExists(FullPath)) then
    Exit;

  Result.Is64Bit := IsPe64BitExecutable(FullPath);

  if not RunPythonProbe(FullPath, ATimeoutMs, OutText) then
    Exit;

  { Ambil baris pertama yang valid dari output probe }
  LineEndPos := Pos(#10, OutText);
  if LineEndPos > 0 then
    FirstLine := Trim(Copy(OutText, 1, LineEndPos - 1))
  else
    FirstLine := Trim(OutText);

  SepPos := Pos('|', FirstLine);
  if SepPos <= 1 then
    Exit;

  VerPart := Trim(Copy(FirstLine, 1, SepPos - 1));
  BitPart := Trim(Copy(FirstLine, SepPos + 1, Length(FirstLine) - SepPos));

  if not ParseVersionParts(VerPart, Result.MajorVersion, Result.MinorVersion, Patch) then
    Exit;

  Result.VersionStr := VerPart;
  if TryStrToInt(BitPart, Bits) then
    Result.Is64Bit := (Bits = 64);

  { Hanya dukung Python 3.x untuk test harness modern }
  Result.IsValid := Result.MajorVersion >= 3;
end;

class function TPythonDetector.ValidateExecutable(const AExePath: string;
  out AInfo: TPythonInstallation; ARequire64Bit: Boolean): Boolean;
begin
  AInfo := InspectExecutable(AExePath, 'Configured');
  Result := AInfo.IsValid and ((not ARequire64Bit) or AInfo.Is64Bit);
end;

class function TPythonDetector.DetectInstallations(APrefer64Bit: Boolean;
  const AProjectDir: string): TPythonInstallationArray;
var
  Candidates: TCandidateList;
  IsVenvFlags: array of Boolean;
  Info: TPythonInstallation;
  I, J, Count: Integer;
  TmpInfo: TPythonInstallation;
  TmpVenv: Boolean;
begin
  Result := nil;
  Candidates := nil;

  { 1. Kumpulkan seluruh kandidat unik dari berbagai sumber Windows 64-bit }
  ScanProjectVenvs(AProjectDir, Candidates);
  ScanRegistryHive(HKEY_CURRENT_USER, REG_KEY_WOW64_64KEY, 'Registry HKCU', Candidates);
  ScanRegistryHive(HKEY_LOCAL_MACHINE, REG_KEY_WOW64_64KEY, 'Registry HKLM', Candidates);
  ScanCommonDirectories(Candidates);
  ScanPathEnv(Candidates);

  if not APrefer64Bit then
  begin
    ScanRegistryHive(HKEY_CURRENT_USER, REG_KEY_WOW64_32KEY, 'Registry HKCU (32-bit)', Candidates);
    ScanRegistryHive(HKEY_LOCAL_MACHINE, REG_KEY_WOW64_32KEY, 'Registry HKLM (32-bit)', Candidates);
  end;

  if Length(Candidates) = 0 then
    Exit;

  { 2. Probe setiap kandidat valid }
  SetLength(Result, Length(Candidates));
  SetLength(IsVenvFlags, Length(Candidates));
  Count := 0;

  for I := 0 to High(Candidates) do
  begin
    Info := InspectExecutable(Candidates[I].ExePath, Candidates[I].SourceLabel);
    if Info.IsValid then
    begin
      Result[Count] := Info;
      IsVenvFlags[Count] := Candidates[I].IsProjectVenv;
      Inc(Count);
    end;
  end;

  SetLength(Result, Count);
  SetLength(IsVenvFlags, Count);

  { 3. Urutkan hasil dengan insertion sort (jumlah instalasi umumnya < 15) }
  for I := 1 to Count - 1 do
  begin
    TmpInfo := Result[I];
    TmpVenv := IsVenvFlags[I];
    J := I - 1;
    while (J >= 0) and
      (CompareInstallations(TmpInfo, Result[J], TmpVenv, IsVenvFlags[J], APrefer64Bit) < 0) do
    begin
      Result[J + 1] := Result[J];
      IsVenvFlags[J + 1] := IsVenvFlags[J];
      Dec(J);
    end;
    Result[J + 1] := TmpInfo;
    IsVenvFlags[J + 1] := TmpVenv;
  end;
end;

class function TPythonDetector.FindBestInstallation(APrefer64Bit: Boolean;
  const APreferredPath: string; const AProjectDir: string): TPythonInstallation;
var
  All: TPythonInstallationArray;
begin
  Result := Default(TPythonInstallation);

  if Trim(APreferredPath) <> '' then
  begin
    Result := InspectExecutable(APreferredPath, 'Configured');
    if Result.IsValid and ((not APrefer64Bit) or Result.Is64Bit) then
      Exit;
  end;

  All := DetectInstallations(APrefer64Bit, AProjectDir);
  if Length(All) > 0 then
    Result := All[0]
  else if Trim(APreferredPath) <> '' then
  begin
    { Fallback jika hanya interpreter non-64-bit yang tersedia pada path pilihan }
    Result := InspectExecutable(APreferredPath, 'Configured');
  end;
end;

end.
