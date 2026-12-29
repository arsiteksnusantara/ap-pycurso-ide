unit bass;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  SysUtils;

const
  { Versi API BASS yang didukung (2.4.x Win64) }
  BASSVERSION     = $204;
  BASSVERSIONTEXT = '2.4';

  { Kode Kesalahan BASS }
  BASS_OK                   = 0;
  BASS_ERROR_MEM            = 1;
  BASS_ERROR_FILEOPEN       = 2;
  BASS_ERROR_DRIVER         = 3;
  BASS_ERROR_BUFLOST        = 4;
  BASS_ERROR_HANDLE         = 5;
  BASS_ERROR_FORMAT         = 6;
  BASS_ERROR_POSITION       = 7;
  BASS_ERROR_INIT           = 8;
  BASS_ERROR_START          = 9;
  BASS_ERROR_SSL            = 10;
  BASS_ERROR_REINIT         = 11;
  BASS_ERROR_ALREADY        = 14;
  BASS_ERROR_NOTAUDIO       = 17;
  BASS_ERROR_NOCHAN         = 18;
  BASS_ERROR_ILLTYPE        = 19;
  BASS_ERROR_ILLPARAM       = 20;
  BASS_ERROR_NO3D           = 21;
  BASS_ERROR_NOEAX          = 22;
  BASS_ERROR_DEVICE         = 23;
  BASS_ERROR_NOPLAY         = 24;
  BASS_ERROR_FREQ           = 25;
  BASS_ERROR_NOTFILE        = 27;
  BASS_ERROR_NOHW           = 29;
  BASS_ERROR_EMPTY          = 31;
  BASS_ERROR_NONET          = 32;
  BASS_ERROR_CREATE         = 33;
  BASS_ERROR_NOFX           = 34;
  BASS_ERROR_NOTAVAIL       = 37;
  BASS_ERROR_DECODE         = 38;
  BASS_ERROR_DX             = 39;
  BASS_ERROR_TIMEOUT        = 40;
  BASS_ERROR_FILEFORM       = 41;
  BASS_ERROR_SPEAKER        = 42;
  BASS_ERROR_VERSION        = 43;
  BASS_ERROR_CODEC          = 44;
  BASS_ERROR_ENDED          = 45;
  BASS_ERROR_BUSY           = 46;
  BASS_ERROR_UNSTREAMABLE   = 47;
  BASS_ERROR_UNKNOWN        = -1;

  { Opsi Konfigurasi BASS_SetConfig / BASS_GetConfig }
  BASS_CONFIG_BUFFER        = 0;
  BASS_CONFIG_UPDATEPERIOD  = 1;
  BASS_CONFIG_GVOL_SAMPLE   = 4;
  BASS_CONFIG_GVOL_STREAM   = 5;
  BASS_CONFIG_GVOL_MUSIC    = 6;
  BASS_CONFIG_CURVE_VOL     = 7;
  BASS_CONFIG_CURVE_PAN     = 8;
  BASS_CONFIG_FLOATDSP      = 9;
  BASS_CONFIG_PAUSE_NOPLAY  = 13;
  BASS_CONFIG_DEV_BUFFER    = 27;
  BASS_CONFIG_DEV_DEFAULT   = 36;
  BASS_CONFIG_UNICODE       = 42;

  { Flag Inisialisasi Perangkat BASS_Init }
  BASS_DEVICE_8BITS         = 1;
  BASS_DEVICE_MONO          = 2;
  BASS_DEVICE_3D            = 4;
  BASS_DEVICE_16BITS        = 8;
  BASS_DEVICE_REINIT        = 128;
  BASS_DEVICE_LATENCY       = $100;
  BASS_DEVICE_CPSPEAKERS    = $400;
  BASS_DEVICE_SPEAKERS      = $800;
  BASS_DEVICE_NOSPEAKER     = $1000;
  BASS_DEVICE_FREQ          = $4000;
  BASS_DEVICE_STEREO        = $8000;
  BASS_DEVICE_DSOUND        = $40000;
  BASS_DEVICE_SOFTWARE      = $80000;

  { Flag Info Perangkat }
  BASS_DEVICE_ENABLED       = 1;
  BASS_DEVICE_DEFAULT       = 2;
  BASS_DEVICE_INIT          = 4;

  { Flag Sample & Stream }
  BASS_SAMPLE_8BITS         = 1;
  BASS_SAMPLE_FLOAT         = 256;
  BASS_SAMPLE_MONO          = 2;
  BASS_SAMPLE_LOOP          = 4;
  BASS_SAMPLE_3D            = 8;
  BASS_SAMPLE_SOFTWARE      = 16;
  BASS_SAMPLE_MUTEMAX       = 32;
  BASS_SAMPLE_VAM           = 64;
  BASS_SAMPLE_FX            = 128;
  BASS_SAMPLE_OVER_VOL      = $10000;
  BASS_SAMPLE_OVER_POS      = $20000;
  BASS_SAMPLE_OVER_DIST     = $30000;

  BASS_STREAM_PRESCAN       = $20000;
  BASS_STREAM_AUTOFREE      = $40000;
  BASS_STREAM_RESTRATE      = $80000;
  BASS_STREAM_BLOCK         = $100000;
  BASS_STREAM_DECODE        = $200000;
  BASS_STREAM_STATUS        = $800000;

  BASS_UNICODE              = DWORD($80000000);

  { Flag BASS_SampleGetChannel (BASS 2.4.15+) }
  BASS_SAMCHAN_NEW          = 1;
  BASS_SAMCHAN_STREAM       = 2;

  { Status Kanal BASS_ChannelIsActive }
  BASS_ACTIVE_STOPPED       = 0;
  BASS_ACTIVE_PLAYING       = 1;
  BASS_ACTIVE_STALLED       = 2;
  BASS_ACTIVE_PAUSED        = 3;
  BASS_ACTIVE_PAUSED_DEVICE = 4;

  { Atribut Kanal BASS_ChannelSetAttribute / GetAttribute }
  BASS_ATTRIB_FREQ          = 1;
  BASS_ATTRIB_VOL           = 2;
  BASS_ATTRIB_PAN           = 3;
  BASS_ATTRIB_NOBUFFER      = 5;
  BASS_ATTRIB_CPU           = 7;
  BASS_ATTRIB_SRC           = 8;
  BASS_ATTRIB_NORAMP        = 11;
  BASS_ATTRIB_BUFFER        = 13;

  { Mode Posisi Kanal }
  BASS_POS_BYTE             = 0;
  BASS_POS_MUSIC_ORDER      = 1;

type
  HMUSIC   = DWORD;
  HSAMPLE  = DWORD;
  HCHANNEL = DWORD;
  HSTREAM  = DWORD;
  HRECORD  = DWORD;
  HSYNC    = DWORD;
  HDSP     = DWORD;
  HFX      = DWORD;
  HPLUGIN  = DWORD;

  BASS_DEVICEINFO = record
    name: PAnsiChar;
    driver: PAnsiChar;
    flags: DWORD;
  end;
  PBASS_DEVICEINFO = ^BASS_DEVICEINFO;

  BASS_INFO = record
    flags: DWORD;
    hwsize: DWORD;
    hwfree: DWORD;
    freesam: DWORD;
    free3d: DWORD;
    minrate: DWORD;
    maxrate: DWORD;
    eax: BOOL;
    minbuf: DWORD;
    dsver: DWORD;
    latency: DWORD;
    initflags: DWORD;
    speakers: DWORD;
    freq: DWORD;
  end;
  PBASS_INFO = ^BASS_INFO;

  BASS_SAMPLE = record
    freq: DWORD;
    volume: Single;
    pan: Single;
    flags: DWORD;
    length: DWORD;
    max: DWORD;
    origres: DWORD;
    chans: DWORD;
    mingap: DWORD;
    mode3d: DWORD;
    mindist: Single;
    maxdist: Single;
    iangle: DWORD;
    oangle: DWORD;
    outvol: Single;
    vam: DWORD;
    priority: DWORD;
  end;
  PBASS_SAMPLE = ^BASS_SAMPLE;

  { Deklarasi pointer fungsi BASS 2.4 Win64 (dimuat dinamis agar aman jika DLL tidak tersedia) }
  TBassGetVersion          = function: DWORD; stdcall;
  TBassErrorGetCode        = function: LongInt; stdcall;
  TBassSetConfig           = function(option, value: DWORD): BOOL; stdcall;
  TBassGetConfig           = function(option: DWORD): DWORD; stdcall;
  TBassGetDeviceInfo       = function(device: DWORD; var info: BASS_DEVICEINFO): BOOL; stdcall;
  TBassInit                = function(device: LongInt; freq, flags: DWORD; win: HWND; clsid: Pointer): BOOL; stdcall;
  TBassFree                = function: BOOL; stdcall;
  TBassGetInfo             = function(var info: BASS_INFO): BOOL; stdcall;
  TBassStart               = function: BOOL; stdcall;
  TBassStop                = function: BOOL; stdcall;
  TBassPause               = function: BOOL; stdcall;
  TBassSetVolume           = function(volume: Single): BOOL; stdcall;
  TBassGetVolume           = function: Single; stdcall;

  TBassSampleLoad          = function(mem: BOOL; f: Pointer; offset: QWORD; length, max, flags: DWORD): HSAMPLE; stdcall;
  TBassSampleFree          = function(handle: HSAMPLE): BOOL; stdcall;
  TBassSampleGetInfo       = function(handle: HSAMPLE; var info: BASS_SAMPLE): BOOL; stdcall;
  TBassSampleSetInfo       = function(handle: HSAMPLE; const info: BASS_SAMPLE): BOOL; stdcall;
  TBassSampleGetChannel    = function(handle: HSAMPLE; flags: DWORD): HCHANNEL; stdcall;
  TBassSampleStop          = function(handle: HSAMPLE): BOOL; stdcall;

  TBassStreamCreateFile    = function(mem: BOOL; f: Pointer; offset, length: QWORD; flags: DWORD): HSTREAM; stdcall;
  TBassStreamFree          = function(handle: HSTREAM): BOOL; stdcall;

  TBassChannelPlay         = function(handle: DWORD; restart: BOOL): BOOL; stdcall;
  TBassChannelStop         = function(handle: DWORD): BOOL; stdcall;
  TBassChannelPause        = function(handle: DWORD): BOOL; stdcall;
  TBassChannelIsActive     = function(handle: DWORD): DWORD; stdcall;
  TBassChannelSetAttribute = function(handle, attrib: DWORD; value: Single): BOOL; stdcall;
  TBassChannelGetAttribute = function(handle, attrib: DWORD; var value: Single): BOOL; stdcall;
  TBassChannelSlideAttribute = function(handle, attrib: DWORD; value: Single; time: DWORD): BOOL; stdcall;
  TBassChannelSetPosition  = function(handle: DWORD; pos: QWORD; mode: DWORD): BOOL; stdcall;
  TBassChannelGetPosition  = function(handle, mode: DWORD): QWORD; stdcall;
  TBassChannelGetLength    = function(handle, mode: DWORD): QWORD; stdcall;

var
  BASS_GetVersion:            TBassGetVersion = nil;
  BASS_ErrorGetCode:          TBassErrorGetCode = nil;
  BASS_SetConfig:             TBassSetConfig = nil;
  BASS_GetConfig:             TBassGetConfig = nil;
  BASS_GetDeviceInfo:         TBassGetDeviceInfo = nil;
  BASS_Init:                  TBassInit = nil;
  BASS_Free:                  TBassFree = nil;
  BASS_GetInfo:               TBassGetInfo = nil;
  BASS_Start:                 TBassStart = nil;
  BASS_Stop:                  TBassStop = nil;
  BASS_Pause:                 TBassPause = nil;
  BASS_SetVolume:             TBassSetVolume = nil;
  BASS_GetVolume:             TBassGetVolume = nil;

  BASS_SampleLoad:            TBassSampleLoad = nil;
  BASS_SampleFree:            TBassSampleFree = nil;
  BASS_SampleGetInfo:         TBassSampleGetInfo = nil;
  BASS_SampleSetInfo:         TBassSampleSetInfo = nil;
  BASS_SampleGetChannel:      TBassSampleGetChannel = nil;
  BASS_SampleStop:            TBassSampleStop = nil;

  BASS_StreamCreateFile:      TBassStreamCreateFile = nil;
  BASS_StreamFree:            TBassStreamFree = nil;

  BASS_ChannelPlay:           TBassChannelPlay = nil;
  BASS_ChannelStop:           TBassChannelStop = nil;
  BASS_ChannelPause:          TBassChannelPause = nil;
  BASS_ChannelIsActive:       TBassChannelIsActive = nil;
  BASS_ChannelSetAttribute:   TBassChannelSetAttribute = nil;
  BASS_ChannelGetAttribute:   TBassChannelGetAttribute = nil;
  BASS_ChannelSlideAttribute: TBassChannelSlideAttribute = nil;
  BASS_ChannelSetPosition:    TBassChannelSetPosition = nil;
  BASS_ChannelGetPosition:    TBassChannelGetPosition = nil;
  BASS_ChannelGetLength:      TBassChannelGetLength = nil;

{ Pemuatan dan pelepasan dinamis bass.dll (64-bit) }
function LoadBassLibrary(const ADllPath: string = ''): Boolean;
procedure UnloadBassLibrary;
function IsBassLoaded: Boolean; inline;
function GetBassLibraryError: string;

implementation

uses
  uAppConsts;

var
  GBassHandle: HMODULE = 0;
  GBassLastError: string = '';

procedure ResetBassProcs;
begin
  BASS_GetVersion            := nil;
  BASS_ErrorGetCode          := nil;
  BASS_SetConfig             := nil;
  BASS_GetConfig             := nil;
  BASS_GetDeviceInfo         := nil;
  BASS_Init                  := nil;
  BASS_Free                  := nil;
  BASS_GetInfo               := nil;
  BASS_Start                 := nil;
  BASS_Stop                  := nil;
  BASS_Pause                 := nil;
  BASS_SetVolume             := nil;
  BASS_GetVolume             := nil;

  BASS_SampleLoad            := nil;
  BASS_SampleFree            := nil;
  BASS_SampleGetInfo         := nil;
  BASS_SampleSetInfo         := nil;
  BASS_SampleGetChannel      := nil;
  BASS_SampleStop            := nil;

  BASS_StreamCreateFile      := nil;
  BASS_StreamFree            := nil;

  BASS_ChannelPlay           := nil;
  BASS_ChannelStop           := nil;
  BASS_ChannelPause          := nil;
  BASS_ChannelIsActive       := nil;
  BASS_ChannelSetAttribute   := nil;
  BASS_ChannelGetAttribute   := nil;
  BASS_ChannelSlideAttribute := nil;
  BASS_ChannelSetPosition    := nil;
  BASS_ChannelGetPosition    := nil;
  BASS_ChannelGetLength      := nil;
end;

function BindProc(AHandle: HMODULE; const AName: PAnsiChar; out ATarget: Pointer): Boolean; inline;
begin
  ATarget := GetProcAddress(AHandle, AName);
  Result := ATarget <> nil;
end;

function LoadBassLibrary(const ADllPath: string): Boolean;
var
  TargetPath: string;
  WPath: UnicodeString;
  Ver: DWORD;
  AllBound: Boolean;
begin
  if GBassHandle <> 0 then
    Exit(True);

  GBassLastError := '';
  if Trim(ADllPath) <> '' then
    TargetPath := ADllPath
  else
    TargetPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + DLL_BASS;

  WPath := UnicodeString(TargetPath);
  GBassHandle := LoadLibraryW(PWideChar(WPath));
  if GBassHandle = 0 then
  begin
    { Fallback pencarian standar DLL Windows jika path penuh tidak ditemukan }
    WPath := UnicodeString(DLL_BASS);
    GBassHandle := LoadLibraryW(PWideChar(WPath));
  end;

  if GBassHandle = 0 then
  begin
    GBassLastError := Format('Failed to load %s (Win32 error %d)', [TargetPath, GetLastError]);
    Exit(False);
  end;

  AllBound :=
    BindProc(GBassHandle, 'BASS_GetVersion', Pointer(BASS_GetVersion)) and
    BindProc(GBassHandle, 'BASS_ErrorGetCode', Pointer(BASS_ErrorGetCode)) and
    BindProc(GBassHandle, 'BASS_SetConfig', Pointer(BASS_SetConfig)) and
    BindProc(GBassHandle, 'BASS_GetConfig', Pointer(BASS_GetConfig)) and
    BindProc(GBassHandle, 'BASS_GetDeviceInfo', Pointer(BASS_GetDeviceInfo)) and
    BindProc(GBassHandle, 'BASS_Init', Pointer(BASS_Init)) and
    BindProc(GBassHandle, 'BASS_Free', Pointer(BASS_Free)) and
    BindProc(GBassHandle, 'BASS_GetInfo', Pointer(BASS_GetInfo)) and
    BindProc(GBassHandle, 'BASS_Start', Pointer(BASS_Start)) and
    BindProc(GBassHandle, 'BASS_Stop', Pointer(BASS_Stop)) and
    BindProc(GBassHandle, 'BASS_Pause', Pointer(BASS_Pause)) and
    BindProc(GBassHandle, 'BASS_SetVolume', Pointer(BASS_SetVolume)) and
    BindProc(GBassHandle, 'BASS_GetVolume', Pointer(BASS_GetVolume)) and
    BindProc(GBassHandle, 'BASS_SampleLoad', Pointer(BASS_SampleLoad)) and
    BindProc(GBassHandle, 'BASS_SampleFree', Pointer(BASS_SampleFree)) and
    BindProc(GBassHandle, 'BASS_SampleGetInfo', Pointer(BASS_SampleGetInfo)) and
    BindProc(GBassHandle, 'BASS_SampleSetInfo', Pointer(BASS_SampleSetInfo)) and
    BindProc(GBassHandle, 'BASS_SampleGetChannel', Pointer(BASS_SampleGetChannel)) and
    BindProc(GBassHandle, 'BASS_SampleStop', Pointer(BASS_SampleStop)) and
    BindProc(GBassHandle, 'BASS_StreamCreateFile', Pointer(BASS_StreamCreateFile)) and
    BindProc(GBassHandle, 'BASS_StreamFree', Pointer(BASS_StreamFree)) and
    BindProc(GBassHandle, 'BASS_ChannelPlay', Pointer(BASS_ChannelPlay)) and
    BindProc(GBassHandle, 'BASS_ChannelStop', Pointer(BASS_ChannelStop)) and
    BindProc(GBassHandle, 'BASS_ChannelPause', Pointer(BASS_ChannelPause)) and
    BindProc(GBassHandle, 'BASS_ChannelIsActive', Pointer(BASS_ChannelIsActive)) and
    BindProc(GBassHandle, 'BASS_ChannelSetAttribute', Pointer(BASS_ChannelSetAttribute)) and
    BindProc(GBassHandle, 'BASS_ChannelGetAttribute', Pointer(BASS_ChannelGetAttribute)) and
    BindProc(GBassHandle, 'BASS_ChannelSlideAttribute', Pointer(BASS_ChannelSlideAttribute)) and
    BindProc(GBassHandle, 'BASS_ChannelSetPosition', Pointer(BASS_ChannelSetPosition)) and
    BindProc(GBassHandle, 'BASS_ChannelGetPosition', Pointer(BASS_ChannelGetPosition)) and
    BindProc(GBassHandle, 'BASS_ChannelGetLength', Pointer(BASS_ChannelGetLength));

  if not AllBound then
  begin
    GBassLastError := 'One or more required BASS 2.4 exports are missing.';
    UnloadBassLibrary;
    Exit(False);
  end;

  { Verifikasi kesesuaian versi mayor/minor (2.4) }
  Ver := BASS_GetVersion();
  if HiWord(Ver) <> BASSVERSION then
  begin
    GBassLastError := Format('Incompatible BASS version: expected 2.4, found %d.%d',
      [HiWord(Ver) shr 8, HiWord(Ver) and $FF]);
    UnloadBassLibrary;
    Exit(False);
  end;

  Result := True;
end;

procedure UnloadBassLibrary;
begin
  ResetBassProcs;
  if GBassHandle <> 0 then
  begin
    FreeLibrary(GBassHandle);
    GBassHandle := 0;
  end;
end;

function IsBassLoaded: Boolean;
begin
  Result := GBassHandle <> 0;
end;

function GetBassLibraryError: string;
begin
  Result := GBassLastError;
end;

finalization
  UnloadBassLibrary;

end.

