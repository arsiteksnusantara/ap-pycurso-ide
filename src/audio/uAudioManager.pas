unit uAudioManager;

{$mode objfpc}{$H+}

interface

uses
  Windows,
  SysUtils,
  uAppConsts,
  uAppTypes;

type
  { Pengelola efek suara antarmuka (SFX WAV) berbasis BASS 2.4 Win64.
    Menggunakan preloading sample di memori agar pemutaran instan tanpa I/O disk,
    serta aman berjalan dalam mode senyap apabila bass.dll atau perangkat audio tidak tersedia. }
  TAudioManager = class
  private
    FLock: TRTLCriticalSection;
    FInitialized: Boolean;
    FEnabled: Boolean;
    FVolume: Integer; { Rentang 0..100 }
    FLastError: string;
    FSamples: array[TSfxKind] of DWORD;

    procedure SetEnabled(AValue: Boolean);
    procedure SetVolume(AValue: Integer);
    procedure ApplyGlobalVolumeLocked;
    procedure UnloadSamplesLocked;
    function LoadSampleLocked(AKind: TSfxKind; const AFilePath: string): Boolean;
  public
    constructor Create;
    destructor Destroy; override;

    { Muat bass.dll 64-bit, inisialisasi perangkat audio default, dan muat seluruh SFX. }
    function Initialize(AWindowHandle: HWND = 0; const ADllPath: string = ''): Boolean;

    { Hentikan semua suara, lepaskan sample dari memori, dan tutup sesi BASS. }
    procedure Shutdown;

    { Sinkronkan status aktif, volume, dan berkas WAV dari konfigurasi aplikasi. }
    procedure ApplyConfig(const AAudioCfg: TAudioConfig);
    procedure ReloadSamples;
    function LoadSample(AKind: TSfxKind; const AFilePath: string): Boolean;
    procedure UnloadSamples;

    { Putar SFX tertentu secara non-blocking; aman dipanggil dari thread mana pun. }
    procedure PlaySfx(AKind: TSfxKind);

    { Putar berkas audio WAV ad-hoc (misalnya tombol Uji Suara pada dialog Pengaturan). }
    function PlayFile(const AFilePath: string): Boolean;

    procedure StopAll;
    function IsSampleLoaded(AKind: TSfxKind): Boolean;

    property Initialized: Boolean read FInitialized;
    property Enabled: Boolean read FEnabled write SetEnabled;
    property Volume: Integer read FVolume write SetVolume;
    property LastError: string read FLastError;
  end;

{ Akses singleton global pengelola audio. }
function AudioMgr: TAudioManager;

implementation

uses
  bass,
  uConfigManager;

const
  SFX_MAX_CONCURRENT_CHANNELS = 4;
  BASS_DEFAULT_FREQ           = 44100;

var
  GAudioManager: TAudioManager = nil;

function ClampVolume(AVol: Integer): Integer; inline;
begin
  if AVol < MIN_AUDIO_VOLUME then
    Result := MIN_AUDIO_VOLUME
  else if AVol > MAX_AUDIO_VOLUME then
    Result := MAX_AUDIO_VOLUME
  else
    Result := AVol;
end;

{ TAudioManager }

constructor TAudioManager.Create;
var
  Kind: TSfxKind;
begin
  inherited Create;
  InitializeCriticalSection(FLock);
  FInitialized := False;
  FEnabled := True;
  FVolume := DEFAULT_AUDIO_VOLUME;
  FLastError := '';
  for Kind := Low(TSfxKind) to High(TSfxKind) do
    FSamples[Kind] := 0;
end;

destructor TAudioManager.Destroy;
begin
  Shutdown;
  DeleteCriticalSection(FLock);
  inherited Destroy;
end;

procedure TAudioManager.ApplyGlobalVolumeLocked;
var
  BassGlobalVol: DWORD;
begin
  if (not FInitialized) or (not IsBassLoaded) then
    Exit;
  { BASS_CONFIG_GVOL_SAMPLE menerima nilai 0..10000 }
  BassGlobalVol := DWORD(FVolume) * 100;
  BASS_SetConfig(BASS_CONFIG_GVOL_SAMPLE, BassGlobalVol);
  BASS_SetConfig(BASS_CONFIG_GVOL_STREAM, BassGlobalVol);
end;

procedure TAudioManager.UnloadSamplesLocked;
var
  Kind: TSfxKind;
begin
  for Kind := Low(TSfxKind) to High(TSfxKind) do
  begin
    if (FSamples[Kind] <> 0) and IsBassLoaded then
      BASS_SampleFree(FSamples[Kind]);
    FSamples[Kind] := 0;
  end;
end;

function TAudioManager.LoadSampleLocked(AKind: TSfxKind;
  const AFilePath: string): Boolean;
var
  WPath: UnicodeString;
  NewSample: HSAMPLE;
begin
  Result := False;
  if (not FInitialized) or (not IsBassLoaded) then
    Exit;

  { Bebaskan handle lama sebelum memuat ulang }
  if FSamples[AKind] <> 0 then
  begin
    BASS_SampleFree(FSamples[AKind]);
    FSamples[AKind] := 0;
  end;

  if (Trim(AFilePath) = '') or (not FileExists(AFilePath)) then
    Exit;

  WPath := UnicodeString(AFilePath);
  NewSample := BASS_SampleLoad(
    False,
    PWideChar(WPath),
    0,
    0,
    SFX_MAX_CONCURRENT_CHANNELS,
    BASS_SAMPLE_OVER_POS or BASS_UNICODE
  );

  if NewSample = 0 then
  begin
    FLastError := Format('BASS_SampleLoad failed (%d) for: %s',
      [BASS_ErrorGetCode(), AFilePath]);
    Exit;
  end;

  FSamples[AKind] := NewSample;
  Result := True;
end;

function TAudioManager.Initialize(AWindowHandle: HWND;
  const ADllPath: string): Boolean;
var
  ErrCode: LongInt;
begin
  EnterCriticalSection(FLock);
  try
    if FInitialized then
      Exit(True);

    FLastError := '';
    if not LoadBassLibrary(ADllPath) then
    begin
      FLastError := GetBassLibraryError;
      FEnabled := False;
      Exit(False);
    end;

    { Gunakan perangkat output default (-1) pada 44.1 kHz }
    if not BASS_Init(-1, BASS_DEFAULT_FREQ, 0, AWindowHandle, nil) then
    begin
      ErrCode := BASS_ErrorGetCode();
      if ErrCode <> BASS_ERROR_ALREADY then
      begin
        FLastError := Format('BASS_Init failed (error %d)', [ErrCode]);
        FEnabled := False;
        Exit(False);
      end;
    end;

    FInitialized := True;
    ApplyGlobalVolumeLocked;
    Result := True;
  finally
    LeaveCriticalSection(FLock);
  end;

  { Muat konfigurasi awal & sample dari ConfigManager setelah inisialisasi berhasil }
  if Result then
    ApplyConfig(ConfigMgr.Config.Audio);
end;

procedure TAudioManager.Shutdown;
begin
  EnterCriticalSection(FLock);
  try
    if not FInitialized then
      Exit;

    UnloadSamplesLocked;
    if IsBassLoaded then
      BASS_Free();

    FInitialized := False;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TAudioManager.ApplyConfig(const AAudioCfg: TAudioConfig);
begin
  EnterCriticalSection(FLock);
  try
    FEnabled := AAudioCfg.Enabled;
    FVolume := ClampVolume(AAudioCfg.Volume);
    ApplyGlobalVolumeLocked;
  finally
    LeaveCriticalSection(FLock);
  end;

  if FInitialized then
    ReloadSamples;
end;

procedure TAudioManager.ReloadSamples;
var
  Kind: TSfxKind;
  Path: string;
begin
  EnterCriticalSection(FLock);
  try
    if not FInitialized then
      Exit;

    for Kind := Low(TSfxKind) to High(TSfxKind) do
    begin
      Path := ConfigMgr.GetSfxFilePath(Kind);
      LoadSampleLocked(Kind, Path);
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TAudioManager.LoadSample(AKind: TSfxKind;
  const AFilePath: string): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := LoadSampleLocked(AKind, AFilePath);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TAudioManager.UnloadSamples;
begin
  EnterCriticalSection(FLock);
  try
    UnloadSamplesLocked;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TAudioManager.PlaySfx(AKind: TSfxKind);
var
  Sample: HSAMPLE;
  Chan: HCHANNEL;
  VolScalar: Single;
begin
  if (not FEnabled) or (not FInitialized) or (FVolume <= 0) then
    Exit;

  EnterCriticalSection(FLock);
  try
    if (not FEnabled) or (not FInitialized) or (not IsBassLoaded) then
      Exit;

    Sample := FSamples[AKind];
    if Sample = 0 then
      Exit;

    Chan := BASS_SampleGetChannel(Sample, 0);
    if Chan = 0 then
      Exit;

    VolScalar := FVolume / 100.0;
    BASS_ChannelSetAttribute(Chan, BASS_ATTRIB_VOL, VolScalar);
    BASS_ChannelPlay(Chan, True);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TAudioManager.PlayFile(const AFilePath: string): Boolean;
var
  WPath: UnicodeString;
  Stream: HSTREAM;
  VolScalar: Single;
begin
  Result := False;
  if (not FInitialized) or (not IsBassLoaded) or (FVolume <= 0) then
    Exit;
  if (Trim(AFilePath) = '') or (not FileExists(AFilePath)) then
    Exit;

  EnterCriticalSection(FLock);
  try
    if (not FInitialized) or (not IsBassLoaded) then
      Exit;

    WPath := UnicodeString(AFilePath);
    { BASS_STREAM_AUTOFREE otomatis melepas stream begitu pemutaran selesai }
    Stream := BASS_StreamCreateFile(
      False,
      PWideChar(WPath),
      0,
      0,
      BASS_STREAM_AUTOFREE or BASS_UNICODE
    );
    if Stream = 0 then
    begin
      FLastError := Format('BASS_StreamCreateFile failed (%d) for: %s',
        [BASS_ErrorGetCode(), AFilePath]);
      Exit;
    end;

    VolScalar := FVolume / 100.0;
    BASS_ChannelSetAttribute(Stream, BASS_ATTRIB_VOL, VolScalar);
    Result := BASS_ChannelPlay(Stream, True);
    if not Result then
      BASS_StreamFree(Stream);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TAudioManager.StopAll;
var
  Kind: TSfxKind;
begin
  EnterCriticalSection(FLock);
  try
    if (not FInitialized) or (not IsBassLoaded) then
      Exit;
    for Kind := Low(TSfxKind) to High(TSfxKind) do
      if FSamples[Kind] <> 0 then
        BASS_SampleStop(FSamples[Kind]);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TAudioManager.IsSampleLoaded(AKind: TSfxKind): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FSamples[AKind] <> 0;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TAudioManager.SetEnabled(AValue: Boolean);
begin
  EnterCriticalSection(FLock);
  try
    FEnabled := AValue;
    if (not FEnabled) and FInitialized and IsBassLoaded then
    begin
      if FSamples[sfxClick] <> 0 then BASS_SampleStop(FSamples[sfxClick]);
      if FSamples[sfxRun] <> 0 then BASS_SampleStop(FSamples[sfxRun]);
      if FSamples[sfxPass] <> 0 then BASS_SampleStop(FSamples[sfxPass]);
      if FSamples[sfxFail] <> 0 then BASS_SampleStop(FSamples[sfxFail]);
      if FSamples[sfxNotify] <> 0 then BASS_SampleStop(FSamples[sfxNotify]);
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TAudioManager.SetVolume(AValue: Integer);
begin
  EnterCriticalSection(FLock);
  try
    FVolume := ClampVolume(AValue);
    ApplyGlobalVolumeLocked;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function AudioMgr: TAudioManager;
begin
  if GAudioManager = nil then
    GAudioManager := TAudioManager.Create;
  Result := GAudioManager;
end;

finalization
  FreeAndNil(GAudioManager);

end.

