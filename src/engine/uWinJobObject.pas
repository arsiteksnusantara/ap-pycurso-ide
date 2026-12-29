unit uWinJobObject;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  SysUtils,
  uAppConsts,
  uAppTypes;

type
  { Pembungkus native Windows Job Object untuk Win64 (x86_64-win64).
    Mengisolasi proses Python 64-bit beserta seluruh proses turunannya
    (batas memori, batas jumlah proses, terminasi otomatis saat handle ditutup,
    serta penonaktifan dialog Windows Error Reporting). }
  TWinJobObject = class
  private
    FHandle: THandle;
    FLastErrorCode: DWORD;
    FLastErrorMessage: string;

    function GetIsActive: Boolean; inline;
    procedure ClearError; inline;
    procedure CaptureLastError(const AContext: string);
  public
    constructor Create;
    destructor Destroy; override;

    { Membuat dan mengonfigurasi Job Object dengan batas sumber daya spesifik. }
    function CreateAndConfigure(const ALimits: TWinJobLimits;
      AKillOnClose: Boolean = True;
      ADieOnUnhandledException: Boolean = True;
      const AJobName: string = ''): Boolean;

    { Membuat Job Object dengan konfigurasi standar grading/eksekusi. }
    function CreateDefault(AMemoryLimitMB: QWord = DEFAULT_JOB_MEMORY_MB;
      AMaxActiveProcesses: Cardinal = DEFAULT_MAX_ACTIVE_PROCS): Boolean;

    { Mengikat handle proses (idealnya diluncurkan dengan CREATE_SUSPENDED)
      ke dalam Job Object sebelum ResumeThread dipanggil. }
    function AssignProcess(AProcessHandle: THandle): Boolean;

    { Menghentikan paksa seluruh pohon proses di dalam Job Object secara atomik. }
    function Terminate(AExitCode: Cardinal = EXIT_CODE_CANCELLED): Boolean;

    { Membaca puncak pemakaian memori (byte) dan jumlah proses aktif di dalam Job. }
    function QueryPeakJobMemoryBytes(out APeakBytes: QWord): Boolean;
    function QueryActiveProcessCount(out AActiveCount: Cardinal): Boolean;

    { Menutup handle Job Object (memicu terminasi otomatis bila KILL_ON_JOB_CLOSE aktif). }
    procedure Close;

    property Handle: THandle read FHandle;
    property IsActive: Boolean read GetIsActive;
    property LastErrorCode: DWORD read FLastErrorCode;
    property LastErrorMessage: string read FLastErrorMessage;
  end;

function MakeWinJobLimits(AMemoryLimitMB: QWord = DEFAULT_JOB_MEMORY_MB;
  AMaxActiveProcesses: Cardinal = DEFAULT_MAX_ACTIVE_PROCS): TWinJobLimits; inline;

implementation

const
  { Kelas informasi Job Object WinAPI }
  JobObjectBasicAccountingInformation = 1;
  JobObjectExtendedLimitInformation   = 9;

  { Flag pembatasan Job Object }
  JOB_OBJECT_LIMIT_ACTIVE_PROCESS             = $00000008;
  JOB_OBJECT_LIMIT_JOB_MEMORY                 = $00000200;
  JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION = $00000400;
  JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE          = $00002000;

{$PUSH}
{$PACKRECORDS C}
type
  { Layout ABI C Win64 (x86_64): total 48 byte }
  TJobObjectBasicAccountingInfo = record
    TotalUserTime: Int64;
    TotalKernelTime: Int64;
    ThisPeriodTotalUserTime: Int64;
    ThisPeriodTotalKernelTime: Int64;
    TotalPageFaultCount: DWORD;
    TotalProcesses: DWORD;
    ActiveProcesses: DWORD;
    TotalTerminatedProcesses: DWORD;
  end;

  { Layout ABI C Win64 (x86_64): total 64 byte }
  TJobObjectBasicLimitInfo = record
    PerProcessUserTimeLimit: Int64;
    PerJobUserTimeLimit: Int64;
    LimitFlags: DWORD;
    MinimumWorkingSetSize: PtrUInt;
    MaximumWorkingSetSize: PtrUInt;
    ActiveProcessLimit: DWORD;
    Affinity: PtrUInt;
    PriorityClass: DWORD;
    SchedulingClass: DWORD;
  end;

  { Layout ABI C Win64 (x86_64): total 48 byte }
  TJobIoCounters = record
    ReadOperationCount: QWord;
    WriteOperationCount: QWord;
    OtherOperationCount: QWord;
    ReadTransferCount: QWord;
    WriteTransferCount: QWord;
    OtherTransferCount: QWord;
  end;

  { Layout ABI C Win64 (x86_64): total 144 byte }
  TJobObjectExtendedLimitInfo = record
    BasicLimitInformation: TJobObjectBasicLimitInfo;
    IoInfo: TJobIoCounters;
    ProcessMemoryLimit: PtrUInt;
    JobMemoryLimit: PtrUInt;
    PeakProcessMemoryUsed: PtrUInt;
    PeakJobMemoryUsed: PtrUInt;
  end;
{$POP}

function CreateJobObjectW(lpJobAttributes: PSecurityAttributes;
  lpName: PWideChar): THandle; stdcall; external 'kernel32.dll' name 'CreateJobObjectW';

function SetInformationJobObject(hJob: THandle;
  JobObjectInformationClass: DWORD;
  lpJobObjectInformation: Pointer;
  cbJobObjectInformationLength: DWORD): BOOL; stdcall; external 'kernel32.dll' name 'SetInformationJobObject';

function QueryInformationJobObject(hJob: THandle;
  JobObjectInformationClass: DWORD;
  lpJobObjectInformation: Pointer;
  cbJobObjectInformationLength: DWORD;
  lpReturnLength: PDWORD): BOOL; stdcall; external 'kernel32.dll' name 'QueryInformationJobObject';

function AssignProcessToJobObject(hJob: THandle;
  hProcess: THandle): BOOL; stdcall; external 'kernel32.dll' name 'AssignProcessToJobObject';

function TerminateJobObject(hJob: THandle;
  uExitCode: UINT): BOOL; stdcall; external 'kernel32.dll' name 'TerminateJobObject';

function MakeWinJobLimits(AMemoryLimitMB: QWord;
  AMaxActiveProcesses: Cardinal): TWinJobLimits;
begin
  Result.MemoryLimitMB := AMemoryLimitMB;
  Result.MaxActiveProcesses := AMaxActiveProcesses;
end;

{ TWinJobObject }

constructor TWinJobObject.Create;
begin
  inherited Create;
  FHandle := 0;
  FLastErrorCode := 0;
  FLastErrorMessage := '';
end;

destructor TWinJobObject.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TWinJobObject.GetIsActive: Boolean;
begin
  Result := FHandle <> 0;
end;

procedure TWinJobObject.ClearError;
begin
  FLastErrorCode := 0;
  FLastErrorMessage := '';
end;

procedure TWinJobObject.CaptureLastError(const AContext: string);
begin
  FLastErrorCode := GetLastError;
  FLastErrorMessage := Format('%s (WinError %d: %s)',
    [AContext, FLastErrorCode, SysErrorMessage(FLastErrorCode)]);
end;

function TWinJobObject.CreateAndConfigure(const ALimits: TWinJobLimits;
  AKillOnClose: Boolean; ADieOnUnhandledException: Boolean;
  const AJobName: string): Boolean;
var
  WName: UnicodeString;
  PName: PWideChar;
  ExtInfo: TJobObjectExtendedLimitInfo;
  Flags: DWORD;
  MemBytes: QWord;
begin
  Result := False;
  Close;
  ClearError;

  if Trim(AJobName) <> '' then
  begin
    WName := UnicodeString(AJobName);
    PName := PWideChar(WName);
  end
  else
    PName := nil;

  FHandle := CreateJobObjectW(nil, PName);
  if FHandle = 0 then
  begin
    CaptureLastError('CreateJobObjectW failed');
    Exit;
  end;

  FillChar(ExtInfo, SizeOf(ExtInfo), 0);
  Flags := 0;

  if AKillOnClose then
    Flags := Flags or JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;

  if ADieOnUnhandledException then
    Flags := Flags or JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION;

  if ALimits.MaxActiveProcesses > 0 then
  begin
    Flags := Flags or JOB_OBJECT_LIMIT_ACTIVE_PROCESS;
    ExtInfo.BasicLimitInformation.ActiveProcessLimit := ALimits.MaxActiveProcesses;
  end;

  if ALimits.MemoryLimitMB > 0 then
  begin
    { Konversi MB ke byte pada ruang alamat 64-bit }
    MemBytes := ALimits.MemoryLimitMB * BYTES_PER_MB;
    Flags := Flags or JOB_OBJECT_LIMIT_JOB_MEMORY;
    ExtInfo.JobMemoryLimit := PtrUInt(MemBytes);
  end;

  ExtInfo.BasicLimitInformation.LimitFlags := Flags;

  if not SetInformationJobObject(FHandle, JobObjectExtendedLimitInformation,
    @ExtInfo, SizeOf(ExtInfo)) then
  begin
    CaptureLastError('SetInformationJobObject failed');
    Close;
    Exit;
  end;

  Result := True;
end;

function TWinJobObject.CreateDefault(AMemoryLimitMB: QWord;
  AMaxActiveProcesses: Cardinal): Boolean;
begin
  Result := CreateAndConfigure(
    MakeWinJobLimits(AMemoryLimitMB, AMaxActiveProcesses),
    True,
    True,
    ''
  );
end;

function TWinJobObject.AssignProcess(AProcessHandle: THandle): Boolean;
begin
  Result := False;
  ClearError;

  if FHandle = 0 then
  begin
    FLastErrorMessage := 'Job Object handle is not initialized.';
    Exit;
  end;

  if (AProcessHandle = 0) or (AProcessHandle = INVALID_HANDLE_VALUE) then
  begin
    FLastErrorMessage := 'Invalid process handle.';
    Exit;
  end;

  if not AssignProcessToJobObject(FHandle, AProcessHandle) then
  begin
    CaptureLastError('AssignProcessToJobObject failed');
    Exit;
  end;

  Result := True;
end;

function TWinJobObject.Terminate(AExitCode: Cardinal): Boolean;
begin
  Result := False;
  ClearError;

  if FHandle = 0 then
    Exit(True);

  if not TerminateJobObject(FHandle, AExitCode) then
  begin
    CaptureLastError('TerminateJobObject failed');
    Exit;
  end;

  Result := True;
end;

function TWinJobObject.QueryPeakJobMemoryBytes(out APeakBytes: QWord): Boolean;
var
  ExtInfo: TJobObjectExtendedLimitInfo;
  RetLen: DWORD;
begin
  Result := False;
  APeakBytes := 0;
  ClearError;

  if FHandle = 0 then
    Exit;

  FillChar(ExtInfo, SizeOf(ExtInfo), 0);
  RetLen := 0;
  if not QueryInformationJobObject(FHandle, JobObjectExtendedLimitInformation,
    @ExtInfo, SizeOf(ExtInfo), @RetLen) then
  begin
    CaptureLastError('QueryInformationJobObject (ExtendedLimit) failed');
    Exit;
  end;

  APeakBytes := QWord(ExtInfo.PeakJobMemoryUsed);
  Result := True;
end;

function TWinJobObject.QueryActiveProcessCount(out AActiveCount: Cardinal): Boolean;
var
  AccInfo: TJobObjectBasicAccountingInfo;
  RetLen: DWORD;
begin
  Result := False;
  AActiveCount := 0;
  ClearError;

  if FHandle = 0 then
    Exit;

  FillChar(AccInfo, SizeOf(AccInfo), 0);
  RetLen := 0;
  if not QueryInformationJobObject(FHandle, JobObjectBasicAccountingInformation,
    @AccInfo, SizeOf(AccInfo), @RetLen) then
  begin
    CaptureLastError('QueryInformationJobObject (BasicAccounting) failed');
    Exit;
  end;

  AActiveCount := AccInfo.ActiveProcesses;
  Result := True;
end;

procedure TWinJobObject.Close;
begin
  if FHandle <> 0 then
  begin
    CloseHandle(FHandle);
    FHandle := 0;
  end;
end;

end.

