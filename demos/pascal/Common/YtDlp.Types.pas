unit YtDlp.Types;
{ ============================================================================
  YtDlp.Types - value types shared by every unit of the zYtDlp-LF Pascal
  interface (App "YtDlp", endpoint ipc:ytdlp, protocol v1, yt-dlp backend).
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings;

const
  YTDLP_DEFAULT_ENDPOINT   = 'ipc:ytdlp';
  YTDLP_SERVICE_APP_NAME   = 'YtDlp';
  YTDLP_PROTOCOL_VERSION   = 1;
  YTDLP_SERVICE_VERSION    = '0.1.0';

  YTDLP_API_INFO      = 'ytdlp.info';
  YTDLP_API_HEALTH    = 'ytdlp.health';
  YTDLP_API_PING      = 'ytdlp.ping';
  YTDLP_API_LOOKUP    = 'ytdlp.lookup';
  YTDLP_API_FORMATS   = 'ytdlp.formats';
  YTDLP_API_PLAYLIST  = 'ytdlp.playlist';
  YTDLP_API_DOWNLOAD  = 'ytdlp.download';
  YTDLP_API_AUDIO     = 'ytdlp.audio';
  YTDLP_API_THUMBNAIL = 'ytdlp.thumbnail';
  YTDLP_API_SUBTITLES = 'ytdlp.subtitles';
  YTDLP_API_SEARCH    = 'ytdlp.search';
  YTDLP_API_BYE       = 'ytdlp.bye';
  YTDLP_API_SHUTDOWN  = 'ytdlp.shutdown';

  YTDLP_TIMEOUT_FAST_MS     = 15000;
  YTDLP_TIMEOUT_INFO_MS     = 15000;
  YTDLP_TIMEOUT_LOOKUP_MS   = 90000;
  YTDLP_TIMEOUT_DOWNLOAD_MS = 300000;
  YTDLP_TIMEOUT_SUBTITLE_MS = 180000;
  YTDLP_TIMEOUT_STARTUP_MS  = 60000;

  YTDLP_EXIT_NOT_READY = 3;

type
  TYtDlpBlobRef = record
    Present: Boolean;
    Path: TPascalString;
    Name: TPascalString;
    Mime: TPascalString;
    Sha256: TPascalString;
    Size: Int64;
    function Summary: TPascalString;
  end;

  TYtDlpFileRef = record
    Present: Boolean;
    Role: TPascalString;      { media / thumbnail / subtitle / other }
    Path: TPascalString;
    Name: TPascalString;
    Mime: TPascalString;
    Ext: TPascalString;
    Sha256: TPascalString;
    Size: Int64;
    function Summary: TPascalString;
  end;
  TYtDlpFileRefArray = array of TYtDlpFileRef;

  TYtDlpServiceInfo = record
    Ok: Boolean;
    Service: TPascalString;
    Version: TPascalString;
    App: TPascalString;
    Endpoint: TPascalString;
    Backend: TPascalString;
    BackendVersion: TPascalString;
    Python: TPascalString;
    FfmpegDir: TPascalString;
    FfmpegAvailable: Boolean;
    SpoolDir: TPascalString;
    MaxParallel: Integer;
    Clients: Integer;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TYtDlpHealth = record
    Ok: Boolean;
    Status: TPascalString;
    BackendReady: Boolean;
    FfmpegAvailable: Boolean;
    ActiveJobs: Integer;
    JobsTotal: Integer;
    JobsOk: Integer;
    JobsFailed: Integer;
    UptimeS: Double;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TYtDlpBoolResult = record
    Ok: Boolean;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
  end;

  { ytdlp.lookup }
  TYtDlpLookupResult = record
    Ok: Boolean;
    ItemsJson: TPascalString;   { JSON array text; empty when save_blob=true }
    ItemsCount: Integer;
    OkCount: Integer;
    ErrorCount: Integer;
    Blob: TYtDlpBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  { ytdlp.formats }
  TYtDlpFormatsResult = record
    Ok: Boolean;
    Title: TPascalString;
    Url: TPascalString;
    DefaultFormat: TPascalString;
    RecommendedFormat: TPascalString;
    FormatsJson: TPascalString;   { JSON array text; empty when save_blob=true }
    FormatsCount: Integer;
    FormatsTotal: Integer;
    VideoOnlyCount: Integer;
    AudioOnlyCount: Integer;
    CombinedCount: Integer;
    Blob: TYtDlpBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  { ytdlp.playlist }
  TYtDlpPlaylistResult = record
    Ok: Boolean;
    EntriesJson: TPascalString;   { JSON array text; empty when save_blob=true }
    EntriesCount: Integer;
    SourcesCount: Integer;
    OkSources: Integer;
    ErrorSources: Integer;
    PlaylistsCount: Integer;
    Blob: TYtDlpBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  { ytdlp.download / ytdlp.audio }
  TYtDlpDownloadResult = record
    Ok: Boolean;
    Title: TPascalString;
    Id: TPascalString;
    Url: TPascalString;
    Extractor: TPascalString;
    FormatId: TPascalString;
    RequestedFormat: TPascalString;
    Ext: TPascalString;
    Resolution: TPascalString;
    Mode: TPascalString;
    AudioFormat: TPascalString;
    FileRef: TYtDlpFileRef;
    Files: TYtDlpFileRefArray;
    FilesCount: Integer;
    Bytes: Int64;
    Blob: TYtDlpBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  { ytdlp.thumbnail }
  TYtDlpThumbnailResult = record
    Ok: Boolean;
    Title: TPascalString;
    Id: TPascalString;
    Url: TPascalString;
    ItemsJson: TPascalString;   { JSON array text; empty when save_blob=true }
    ItemsCount: Integer;
    DownloadedCount: Integer;
    ThumbnailsTotal: Integer;
    FirstPath: TPascalString;
    FirstName: TPascalString;
    FirstExt: TPascalString;
    FirstSha256: TPascalString;
    FirstSize: Int64;
    Blob: TYtDlpBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  { ytdlp.subtitles }
  TYtDlpSubtitlesResult = record
    Ok: Boolean;
    Title: TPascalString;
    Id: TPascalString;
    Url: TPascalString;
    AvailableLangs: TPascalString;   { comma separated, e.g. danmaku }
    AutomaticLangs: TPascalString;   { comma separated }
    ItemsJson: TPascalString;        { JSON array text; empty when save_blob=true }
    ItemsCount: Integer;
    DownloadedCount: Integer;
    FirstPath: TPascalString;
    FirstName: TPascalString;
    FirstExt: TPascalString;
    FirstLang: TPascalString;
    FirstTextHead: TPascalString;
    FirstSha256: TPascalString;
    FirstSize: Int64;
    Blob: TYtDlpBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  { ytdlp.search }
  TYtDlpSearchResult = record
    Ok: Boolean;
    Query: TPascalString;
    EntriesJson: TPascalString;
    EntriesCount: Integer;
    Blob: TYtDlpBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

implementation

function TYtDlpBlobRef.Summary: TPascalString;
begin
  if not Present then
    Exit('(no blob)');
  Result := 'blob ' + Name + '  ' + IntToStr(Size) + ' bytes  sha256=' + Copy(Sha256.Text, 1, 12) + '...';
end;

function TYtDlpFileRef.Summary: TPascalString;
begin
  if not Present then
    Exit('(no file)');
  Result := Role + ' ' + Name + '  ' + IntToStr(Size) + ' bytes  sha256=' + Copy(Sha256.Text, 1, 12) + '...';
end;

function TYtDlpServiceInfo.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'INFO FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'zYtDlp-LF ' + Version + '  app=' + App + '  backend=' + Backend + ' ' + BackendVersion +
    '  endpoint=' + Endpoint + '  ffmpeg=' + BoolToStr(FfmpegAvailable, True) +
    '  max_parallel=' + IntToStr(MaxParallel);
end;

function TYtDlpHealth.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'HEALTH FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'status=' + Status + ' backend_ready=' + BoolToStr(BackendReady, True) +
    ' ffmpeg=' + BoolToStr(FfmpegAvailable, True) +
    ' active=' + IntToStr(ActiveJobs) + ' jobs=' + IntToStr(JobsTotal) +
    ' ok=' + IntToStr(JobsOk) + ' failed=' + IntToStr(JobsFailed) +
    ' uptime=' + FormatFloat('0.0', UptimeS) + 's';
end;

function TYtDlpLookupResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'LOOKUP FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'items=' + IntToStr(ItemsCount) + '  ok=' + IntToStr(OkCount) +
    '  errors=' + IntToStr(ErrorCount) +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TYtDlpFormatsResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'FORMATS FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'formats=' + IntToStr(FormatsCount) + '/' + IntToStr(FormatsTotal) +
    '  video_only=' + IntToStr(VideoOnlyCount) + '  audio_only=' + IntToStr(AudioOnlyCount) +
    '  combined=' + IntToStr(CombinedCount) +
    '  recommended=' + RecommendedFormat +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TYtDlpPlaylistResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'PLAYLIST FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'entries=' + IntToStr(EntriesCount) + '  sources=' + IntToStr(OkSources) + '/' + IntToStr(SourcesCount) +
    '  playlists=' + IntToStr(PlaylistsCount) +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TYtDlpDownloadResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'DOWNLOAD FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := Title + '  ->  ' + FileRef.Summary + '  files=' + IntToStr(FilesCount) +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TYtDlpThumbnailResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'THUMBNAIL FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'thumbnails=' + IntToStr(ItemsCount) + '/' + IntToStr(ThumbnailsTotal) +
    '  downloaded=' + IntToStr(DownloadedCount);
  if FirstName <> '' then
    Result := Result + '  first=' + FirstName + ' (' + IntToStr(FirstSize) + ' bytes)';
  Result := Result + '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TYtDlpSubtitlesResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'SUBTITLES FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'subtitles=' + IntToStr(ItemsCount) +
    '  available=[' + AvailableLangs + ']  auto=[' + AutomaticLangs + ']';
  if FirstName <> '' then
    Result := Result + '  first=' + FirstName + ' (' + IntToStr(FirstSize) + ' bytes, ' + FirstLang + ')';
  Result := Result + '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TYtDlpSearchResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'SEARCH FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'query=' + Query + '  entries=' + IntToStr(EntriesCount) +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

end.