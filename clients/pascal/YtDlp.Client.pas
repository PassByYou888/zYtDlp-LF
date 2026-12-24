unit YtDlp.Client;
{ ============================================================================
  YtDlp.Client - the Pascal side of the zYtDlp-LF media extraction and
  download service (App "YtDlp", endpoint ipc:ytdlp).

      Client := TYtDlpClient.Create(YTDLP_DEFAULT_ENDPOINT,
                                    YTDLP_SERVICE_APP_NAME);
      try
        if Client.Connect then
          R := Client.LookupUrl('https://www.bilibili.com/video/BV1GJ411x7h7');
      finally
        Client.Free;
      end;

  Transport is the same proven pattern as the other *-LF bridges: a
  process-wide ref-counted LingoFuse mesh, a serialising critical section and
  UTF-8 JSON text carried through string-bytes handles.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes, SyncObjs,
  {$IFDEF MSWINDOWS}
  {$IFDEF FPC}Windows{$ELSE}Winapi.Windows{$ENDIF},
  {$ENDIF}
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib, Z.ListEngine,
  lingofuse_import, lingofuse_helper,
  YtDlp.Types, YtDlp.Json, YtDlp.Protocol;

type
  TYtDlpClient = class(TCore_Object)
  private
    FEndpoint: string;
    FServiceApp: string;
    FLock: TCritical;
    FConnected: Boolean;
    FPreparedAttempt: Boolean;
    FQuiet: Boolean;
    FWarm: Boolean;
    FSeq: Integer;
    FLastError: TPascalString;
    FLastRaw: TPascalString;
    FCallCount: Integer;
    FTimeoutCount: Integer;
    function NextSeq: Integer;
    function CallBytes(const Api: string; const ReqBytes: TBytes; TimeoutMs: UInt64): TPascalString;
  public
    constructor Create(const Endpoint: string = YTDLP_DEFAULT_ENDPOINT;
      const ServiceApp: string = YTDLP_SERVICE_APP_NAME);
    destructor Destroy; override;

    function Connect(SettleMs: Integer = 0): Boolean;
    procedure Sync;
    procedure Disconnect;
    function WaitForApi(const ApiName: string; TimeoutMs: Integer = 15000): Boolean;
    function ServicePresent(TimeoutMs: Integer = 800): Boolean;
    function Ping(TimeoutMs: UInt64 = YTDLP_TIMEOUT_INFO_MS): Boolean;

    function CallRaw(const Api: string; Request: TZ_JsonObject;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TPascalString;
    function CallRawText(const Api: string; const RequestJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TPascalString;
    function CallRawParams(const Api: string; const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TPascalString;

    function Info(TimeoutMs: UInt64 = YTDLP_TIMEOUT_INFO_MS): TYtDlpServiceInfo;
    function Health(TimeoutMs: UInt64 = YTDLP_TIMEOUT_INFO_MS): TYtDlpHealth;

    { ytdlp.lookup: URL or URL batch -> media metadata. }
    function Lookup(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpLookupResult;
    function LookupUrl(const Url: string): TYtDlpLookupResult; overload;
    function LookupUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpLookupResult; overload;

    { ytdlp.formats: list available formats, optionally filtered. }
    function Formats(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpFormatsResult;
    function FormatsUrl(const Url: string): TYtDlpFormatsResult; overload;
    function FormatsUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpFormatsResult; overload;

    { ytdlp.playlist: expand a playlist or collect a URL batch. }
    function Playlist(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpPlaylistResult;
    function PlaylistUrl(const Url: string): TYtDlpPlaylistResult; overload;
    function PlaylistUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpPlaylistResult; overload;

    { ytdlp.download: download video to the service spool. }
    function Download(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_DOWNLOAD_MS): TYtDlpDownloadResult;
    function DownloadUrl(const Url: string): TYtDlpDownloadResult; overload;
    function DownloadUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_DOWNLOAD_MS): TYtDlpDownloadResult; overload;

    { ytdlp.audio: extract audio-only media (mp3/m4a/aac/opus/wav/flac). }
    function Audio(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_DOWNLOAD_MS): TYtDlpDownloadResult;
    function AudioUrl(const Url: string): TYtDlpDownloadResult; overload;
    function AudioUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_DOWNLOAD_MS): TYtDlpDownloadResult; overload;

    { ytdlp.thumbnail: list/download video thumbnails. }
    function Thumbnail(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpThumbnailResult;
    function ThumbnailUrl(const Url: string): TYtDlpThumbnailResult; overload;
    function ThumbnailUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpThumbnailResult; overload;

    { ytdlp.subtitles: video subtitle tracks or a direct subtitle URL. }
    function Subtitles(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_SUBTITLE_MS): TYtDlpSubtitlesResult;
    function SubtitlesUrl(const Url: string): TYtDlpSubtitlesResult; overload;
    function SubtitlesUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_SUBTITLE_MS): TYtDlpSubtitlesResult; overload;

    { ytdlp.search: search via yt-dlp search prefixes (ytsearch / bilisearch...). }
    function Search(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_LOOKUP_MS): TYtDlpSearchResult;

    function Bye(const Reason: string = 'client done';
      TimeoutMs: UInt64 = YTDLP_TIMEOUT_FAST_MS): Boolean;
    function Shutdown: Boolean;

    property Connected: Boolean read FConnected;
    property Endpoint: string read FEndpoint;
    property ServiceApp: string read FServiceApp;
    property LastError: TPascalString read FLastError;
    property LastRaw: TPascalString read FLastRaw;
    property CallCount: Integer read FCallCount;
    property TimeoutCount: Integer read FTimeoutCount;
  end;

var
  { Process-wide mesh state (shared by every TYtDlpClient in this process). }
  YTDLPMeshPrepared: Boolean = False;
  YTDLPMeshRefCount: Integer = 0;

implementation

const
  YTDLP_CONNECT_WAIT_MS = 5000;
  YTDLP_WARM_RETRIES = 24;
  YTDLP_WARM_RETRY_DELAY_MS = 250;

function NowMs64: UInt64;
begin
{$IFDEF MSWINDOWS}
  Result := UInt64(GetTickCount64);
{$ELSE}
  Result := UInt64(Trunc(Now * 86400000));
{$ENDIF}
end;

constructor TYtDlpClient.Create(const Endpoint, ServiceApp: string);
begin
  inherited Create;
  FEndpoint := Endpoint;
  FServiceApp := ServiceApp;
  FLock := TCritical.Create;
  FConnected := False;
  FPreparedAttempt := False;
  FQuiet := True;
  FWarm := True;
  FSeq := 0;
  FCallCount := 0;
  FTimeoutCount := 0;
end;

destructor TYtDlpClient.Destroy;
begin
  if FConnected or FPreparedAttempt then
    Disconnect;
  DisposeObject(FLock);
  inherited Destroy;
end;

function TYtDlpClient.NextSeq: Integer;
begin
  Inc(FSeq);
  Result := FSeq;
end;

function TYtDlpClient.Connect(SettleMs: Integer): Boolean;
var
  t0: UInt64;
begin
  FLock.Acquire;
  try
    if FConnected then
      Exit(True);
    if YTDLPMeshPrepared then
      begin
        Inc(YTDLPMeshRefCount);
        FConnected := True;
        FWarm := False;
        Exit(True);
      end;

    LF.Set_Opt_Quiet(FQuiet);
    LF.Set_Opt_Wait_Connection_ReadyOk(False);
    LF.Set_Opt_Wait_Connection_Timeout(YTDLP_CONNECT_WAIT_MS);
    LF.ResetPrepare;
    FPreparedAttempt := True;
    if LF.PrepareClient(FEndpoint, nil) < 0 then
      begin
        FLastError := 'LF_PrepareClient rejected the address: ' + FEndpoint;
        FPreparedAttempt := False;
        Exit(False);
      end;
    if not LF.PrepareDone then
      begin
        FLastError := 'LF_PrepareDone failed (service not running?): ' + FEndpoint;
        try
          LF.ExitMainThread;
        except
        end;
        try
          LF.Shutdown;
        except
        end;
        FPreparedAttempt := False;
        Exit(False);
      end;
    YTDLPMeshPrepared := True;
    YTDLPMeshRefCount := 1;
    if SettleMs > 0 then
      begin
        t0 := NowMs64;
        while (NowMs64 - t0) < UInt64(SettleMs) do
          begin
            LF.Sync;
            Sleep(20);
          end;
      end;
    FConnected := True;
    FWarm := True;
    FLastError := '';
    Result := True;
  finally
    FLock.Release;
  end;
end;

procedure TYtDlpClient.Sync;
begin
  if FConnected then
    LF.Sync;
end;

procedure TYtDlpClient.Disconnect;
begin
  FLock.Acquire;
  try
    if FConnected or FPreparedAttempt then
      begin
        if YTDLPMeshRefCount > 1 then
          Dec(YTDLPMeshRefCount)
        else
          begin
            try
              LF.ExitMainThread;
              LF.Shutdown;
            except
            end;
            YTDLPMeshPrepared := False;
            YTDLPMeshRefCount := 0;
          end;
        FConnected := False;
        FPreparedAttempt := False;
        FWarm := True;
      end;
  finally
    FLock.Release;
  end;
end;

function SafeCheckApi(const AppName, ApiName: string): Boolean;
var
  a, b: AnsiString;
begin
  a := UTF8Encode(AppName);
  b := UTF8Encode(ApiName);
  Result := lingofuse_import.LF_CheckApi(pansichar(a), pansichar(b)) <> 0;
end;

function TYtDlpClient.WaitForApi(const ApiName: string; TimeoutMs: Integer): Boolean;
var
  t0: UInt64;
begin
  Result := False;
  if not Connect then
    Exit;
  t0 := NowMs64;
  repeat
    LF.Sync;
    if SafeCheckApi(FServiceApp, ApiName) then
      Exit(True);
    Sleep(50);
  until (NowMs64 - t0) >= UInt64(TimeoutMs);
end;

function TYtDlpClient.ServicePresent(TimeoutMs: Integer): Boolean;
var
  t0: UInt64;
begin
  Result := False;
  if not Connect then
    Exit;
  t0 := NowMs64;
  repeat
    LF.Sync;
    if SafeCheckApi(FServiceApp, YTDLP_API_INFO) then
      Exit(True);
    Sleep(40);
  until (NowMs64 - t0) >= UInt64(TimeoutMs);
end;

function TYtDlpClient.Ping(TimeoutMs: UInt64): Boolean;
var
  r: TYtDlpServiceInfo;
begin
  r := Info(TimeoutMs);
  Result := r.Ok;
end;

function TYtDlpClient.CallBytes(const Api: string; const ReqBytes: TBytes;
  TimeoutMs: UInt64): TPascalString;
var
  hnd, res: LF.TDataHandle;
  resBytes: TBytes;
  attempt, attempts: Integer;
  isLeaving, gotIt: Boolean;
begin
  Result := '';
  if not Connect then
    Exit;

  isLeaving := SameText(Api, YTDLP_API_SHUTDOWN);
  FLock.Acquire;
  try
    Inc(FCallCount);
    if FWarm and (not isLeaving) then
      attempts := YTDLP_WARM_RETRIES
    else
      attempts := 1;
    gotIt := False;
    for attempt := 1 to attempts do
      begin
        if FWarm then
          LF.Sync;
        hnd := LF.TDataHandle.Create(Api);
        try
          hnd.WriteStringBytes(ReqBytes);
          res := LF.CallApp(FServiceApp, hnd, TimeoutMs);
          try
            if (res <> nil) and (res.Handle <> nil) then
              begin
                resBytes := res.ReadStringBytes();
                if Length(resBytes) > 0 then
                  begin
                    Result.Bytes := resBytes;
                    FLastRaw := Result;
                    FLastError := '';
                    gotIt := True;
                  end;
              end;
          finally
            if res <> nil then
              res.Free;
          end;
        finally
          hnd.Free;
        end;
        if gotIt then
          begin
            FWarm := False;
            Break;
          end;
        if attempt < attempts then
          Sleep(YTDLP_WARM_RETRY_DELAY_MS);
      end;
    if not gotIt then
      begin
        Inc(FTimeoutCount);
        FLastError := 'call timed out or service vanished: ' + Api;
      end;
  finally
    FLock.Release;
  end;
end;

function TYtDlpClient.CallRawText(const Api: string; const RequestJson: TPascalString;
  TimeoutMs: UInt64): TPascalString;
begin
  Result := CallBytes(Api, RequestJson.Bytes, TimeoutMs);
end;

function TYtDlpClient.CallRaw(const Api: string; Request: TZ_JsonObject;
  TimeoutMs: UInt64): TPascalString;
begin
  Result := CallBytes(Api, YTDLPJsonBytes(Request), TimeoutMs);
end;

function TYtDlpClient.CallRawParams(const Api: string; const ParamsJson: TPascalString;
  TimeoutMs: UInt64): TPascalString;
var
  req: TZ_JsonObject;
begin
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    Result := CallRaw(Api, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
end;

function TYtDlpClient.Info(TimeoutMs: UInt64): TYtDlpServiceInfo;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  req := YTDLPNewObject;
  try
    raw := CallRaw(YTDLP_API_INFO, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseInfo(root, raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Health(TimeoutMs: UInt64): TYtDlpHealth;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  req := YTDLPNewObject;
  try
    raw := CallRaw(YTDLP_API_HEALTH, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseHealth(root, raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Lookup(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpLookupResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_LOOKUP, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseLookup(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.LookupUrl(const Url: string): TYtDlpLookupResult;
var
  e: TPascalString;
begin
  e := '';
  Result := LookupUrl(Url, e, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpClient.LookupUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TYtDlpLookupResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_LOOKUP, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseLookup(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Formats(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpFormatsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_FORMATS, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseFormats(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.FormatsUrl(const Url: string): TYtDlpFormatsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := FormatsUrl(Url, e, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpClient.FormatsUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TYtDlpFormatsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_FORMATS, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseFormats(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Playlist(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpPlaylistResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_PLAYLIST, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParsePlaylist(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.PlaylistUrl(const Url: string): TYtDlpPlaylistResult;
var
  e: TPascalString;
begin
  e := '';
  Result := PlaylistUrl(Url, e, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpClient.PlaylistUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TYtDlpPlaylistResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_PLAYLIST, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParsePlaylist(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Download(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpDownloadResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_DOWNLOAD, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseDownload(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.DownloadUrl(const Url: string): TYtDlpDownloadResult;
var
  e: TPascalString;
begin
  e := '';
  Result := DownloadUrl(Url, e, YTDLP_TIMEOUT_DOWNLOAD_MS);
end;

function TYtDlpClient.DownloadUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TYtDlpDownloadResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_DOWNLOAD, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseDownload(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Audio(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpDownloadResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_AUDIO, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseDownload(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.AudioUrl(const Url: string): TYtDlpDownloadResult;
var
  e: TPascalString;
begin
  e := '';
  Result := AudioUrl(Url, e, YTDLP_TIMEOUT_DOWNLOAD_MS);
end;

function TYtDlpClient.AudioUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TYtDlpDownloadResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_AUDIO, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseDownload(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Thumbnail(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpThumbnailResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_THUMBNAIL, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseThumbnail(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.ThumbnailUrl(const Url: string): TYtDlpThumbnailResult;
var
  e: TPascalString;
begin
  e := '';
  Result := ThumbnailUrl(Url, e, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpClient.ThumbnailUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TYtDlpThumbnailResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_THUMBNAIL, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseThumbnail(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Subtitles(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpSubtitlesResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_SUBTITLES, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseSubtitles(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.SubtitlesUrl(const Url: string): TYtDlpSubtitlesResult;
var
  e: TPascalString;
begin
  e := '';
  Result := SubtitlesUrl(Url, e, YTDLP_TIMEOUT_SUBTITLE_MS);
end;

function TYtDlpClient.SubtitlesUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TYtDlpSubtitlesResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_SUBTITLES, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseSubtitles(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Search(const ParamsJson: TPascalString; TimeoutMs: UInt64): TYtDlpSearchResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := YTDLPBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(YTDLP_API_SEARCH, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPParseSearch(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Bye(const Reason: string; TimeoutMs: UInt64): Boolean;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  Result := False;
  req := YTDLPNewObject;
  try
    YTDLPSetS(req, 'reason', Reason);
    raw := CallRaw(YTDLP_API_BYE, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPEnvelopeOk(root);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TYtDlpClient.Shutdown: Boolean;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  Result := False;
  req := YTDLPNewObject;
  try
    raw := CallRaw(YTDLP_API_SHUTDOWN, req, 5000);
  finally
    DisposeObject(req);
  end;
  root := YTDLPParseText(raw);
  try
    Result := YTDLPEnvelopeOk(root);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

end.