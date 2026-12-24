unit YtDlp.Protocol;
{ ============================================================================
  YtDlp.Protocol - request builders and response parsers for the
  zYtDlp-LF v1 JSON envelope (ytdlp_lf_service.py, App "YtDlp", protocol v1).

  Envelope (JSON objects, shown here without braces):
      success  ok=true, v=1, api, data, meta
      failure  ok=false, v=1, api, error.code, error.message, meta
  Parsers never raise: a malformed payload fills Ok=False with an error text.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib, Z.ListEngine,
  YtDlp.Types, YtDlp.Json;

function YTDLPWrapRequest(const Params: TZ_JsonObject; Seq: Integer = 0): TZ_JsonObject;
function YTDLPBuildParamsRequest(const ParamsJson: TPascalString; Seq: Integer = 0): TZ_JsonObject;
function YTDLPBuildUrlRequest(const Url: string; Seq: Integer = 0): TZ_JsonObject; overload;
function YTDLPBuildUrlRequest(const Url: string; const ExtraParamsJson: TPascalString; Seq: Integer = 0): TZ_JsonObject; overload;

function YTDLPEnvelopeOk(root: TZ_JsonObject): Boolean;
procedure YTDLPReadError(root: TZ_JsonObject; out Code, Msg: TPascalString);
procedure YTDLPParseBlob(root: TZ_JsonObject; out Blob: TYtDlpBlobRef);
procedure YTDLPParseFileRef(obj: TZ_JsonObject; out F: TYtDlpFileRef);
function YTDLPJoinStrings(arr: TZ_JsonArray): TPascalString;

function YTDLPParseInfo(root: TZ_JsonObject; const Raw: TPascalString): TYtDlpServiceInfo;
function YTDLPParseHealth(root: TZ_JsonObject; const Raw: TPascalString): TYtDlpHealth;
function YTDLPParseLookup(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpLookupResult;
function YTDLPParseFormats(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpFormatsResult;
function YTDLPParsePlaylist(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpPlaylistResult;
function YTDLPParseDownload(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpDownloadResult;
function YTDLPParseThumbnail(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpThumbnailResult;
function YTDLPParseSubtitles(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpSubtitlesResult;
function YTDLPParseSearch(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpSearchResult;

implementation

{ ---------------------------------------------------------------- builders }

function YTDLPWrapRequest(const Params: TZ_JsonObject; Seq: Integer): TZ_JsonObject;
var
  inner: TZ_JsonString;
  dataObj: TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
  Result.I['v'] := YTDLP_PROTOCOL_VERSION;
  Result.I['seq'] := Seq;
  if Params = nil then
    Exit;
  inner := Params.ToJSONString(False);
  dataObj := Result.O['data'];
  if dataObj <> nil then
    dataObj.ParseText(inner, True);
end;

function YTDLPJsonObjectFromText(const Text: TPascalString): TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
  if (Text <> '') and (Trim(Text.Text) <> '') then
    try
      Result.ParseText(Text.Text, True);
    except
    end;
end;

function YTDLPBuildParamsRequest(const ParamsJson: TPascalString; Seq: Integer): TZ_JsonObject;
begin
  Result := YTDLPWrapRequest(YTDLPJsonObjectFromText(ParamsJson), Seq);
end;

function YTDLPBuildUrlRequest(const Url: string; Seq: Integer): TZ_JsonObject;
var
  params: TZ_JsonObject;
begin
  params := YTDLPNewObject;
  try
    YTDLPSetS(params, 'url', Url);
    Result := YTDLPWrapRequest(params, Seq);
  finally
    DisposeObject(params);
  end;
end;

function YTDLPBuildUrlRequest(const Url: string; const ExtraParamsJson: TPascalString; Seq: Integer): TZ_JsonObject;
var
  params: TZ_JsonObject;
begin
  params := YTDLPJsonObjectFromText(ExtraParamsJson);
  try
    YTDLPSetS(params, 'url', Url);
    Result := YTDLPWrapRequest(params, Seq);
  finally
    DisposeObject(params);
  end;
end;

{ ---------------------------------------------------------------- helpers }

function YTDLPEnvelopeOk(root: TZ_JsonObject): Boolean;
begin
  Result := (root <> nil) and YTDLPGetB(root, 'ok', False);
end;

procedure YTDLPReadError(root: TZ_JsonObject; out Code, Msg: TPascalString);
var
  err: TZ_JsonObject;
  detail: TPascalString;
begin
  Code := '';
  Msg := '';
  if root = nil then
    Exit;
  err := YTDLPObj(root, 'error');
  if err <> nil then
    begin
      Code := YTDLPGetS(err, 'code');
      Msg := YTDLPGetS(err, 'message');
      detail := YTDLPGetS(err, 'detail');
      if detail <> '' then
        Msg := Msg + ' [' + Copy(detail.Text, 1, 400) + ']';
    end
  else
    Msg := YTDLPGetS(root, 'message');
end;

procedure YTDLPParseBlob(root: TZ_JsonObject; out Blob: TYtDlpBlobRef);
var
  b: TZ_JsonObject;
begin
  Blob.Present := False;
  Blob.Path := '';
  Blob.Name := '';
  Blob.Mime := '';
  Blob.Sha256 := '';
  Blob.Size := 0;
  if root = nil then
    Exit;
  b := YTDLPObj(root, 'blob');
  if b = nil then
    Exit;
  Blob.Path := YTDLPGetS(b, 'path');
  Blob.Name := YTDLPGetS(b, 'name');
  Blob.Mime := YTDLPGetS(b, 'mime');
  Blob.Sha256 := YTDLPGetS(b, 'sha256');
  Blob.Size := YTDLPGetI64(b, 'size', 0);
  Blob.Present := Blob.Path <> '';
end;

procedure YTDLPParseFileRef(obj: TZ_JsonObject; out F: TYtDlpFileRef);
begin
  F.Present := False;
  F.Role := '';
  F.Path := '';
  F.Name := '';
  F.Mime := '';
  F.Ext := '';
  F.Sha256 := '';
  F.Size := 0;
  if obj = nil then
    Exit;
  F.Role := YTDLPGetS(obj, 'role');
  F.Path := YTDLPGetS(obj, 'path');
  F.Name := YTDLPGetS(obj, 'name');
  F.Mime := YTDLPGetS(obj, 'mime');
  F.Ext := YTDLPGetS(obj, 'ext');
  F.Sha256 := YTDLPGetS(obj, 'sha256');
  F.Size := YTDLPGetI64(obj, 'size', 0);
  F.Present := F.Path <> '';
end;

function YTDLPJoinStrings(arr: TZ_JsonArray): TPascalString;
var
  i: Integer;
  s: string;
begin
  Result := '';
  if arr = nil then
    Exit;
  s := '';
  for i := 0 to arr.Count - 1 do
    begin
      if i > 0 then
        s := s + ',';
      s := s + arr.S[i];
    end;
  Result := TPascalString(s);
end;

function YTDLPArrayText(root: TZ_JsonObject; const Name: string): TPascalString;
var
  arr: TZ_JsonArray;
begin
  Result := '';
  if root = nil then
    Exit;
  arr := YTDLPArr(root, Name);
  if arr <> nil then
    Result := YTDLPJsonArrayText(arr);
end;

{ ---------------------------------------------------------------- parsers }

function YTDLPParseInfo(root: TZ_JsonObject; const Raw: TPascalString): TYtDlpServiceInfo;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.Service := YTDLPGetS(data, 'service');
  Result.Version := YTDLPGetS(data, 'version');
  Result.App := YTDLPGetS(data, 'app');
  Result.Endpoint := YTDLPGetS(data, 'endpoint');
  Result.Backend := YTDLPGetS(data, 'backend');
  Result.BackendVersion := YTDLPGetS(data, 'backend_version');
  Result.Python := YTDLPGetS(data, 'python');
  Result.FfmpegDir := YTDLPGetS(data, 'ffmpeg_dir');
  Result.FfmpegAvailable := YTDLPGetB(data, 'ffmpeg_available', False);
  Result.SpoolDir := YTDLPGetS(data, 'spool_dir');
  Result.MaxParallel := YTDLPGetI(data, 'max_parallel', 0);
  Result.Clients := YTDLPGetI(data, 'clients', 0);
end;

function YTDLPParseHealth(root: TZ_JsonObject; const Raw: TPascalString): TYtDlpHealth;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.Status := YTDLPGetS(data, 'status');
  Result.BackendReady := YTDLPGetB(data, 'backend_ready', False);
  Result.FfmpegAvailable := YTDLPGetB(data, 'ffmpeg_available', False);
  Result.ActiveJobs := YTDLPGetI(data, 'active_jobs', 0);
  Result.JobsTotal := YTDLPGetI(data, 'jobs_total', 0);
  Result.JobsOk := YTDLPGetI(data, 'jobs_ok', 0);
  Result.JobsFailed := YTDLPGetI(data, 'jobs_failed', 0);
  Result.UptimeS := YTDLPGetF(data, 'uptime_s', 0);
end;

function YTDLPParseLookup(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpLookupResult;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.ItemsCount := YTDLPGetI(data, 'items_count', 0);
  Result.OkCount := YTDLPGetI(data, 'ok_count', 0);
  Result.ErrorCount := YTDLPGetI(data, 'error_count', 0);
  Result.ElapsedMs := YTDLPGetF(data, 'elapsed_ms', 0);
  Result.JobId := YTDLPGetS(data, 'job_id');
  Result.ItemsJson := YTDLPArrayText(data, 'items');
  YTDLPParseBlob(data, Result.Blob);
end;

function YTDLPParseFormats(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpFormatsResult;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.Title := YTDLPGetS(data, 'title');
  Result.Url := YTDLPGetS(data, 'url');
  Result.DefaultFormat := YTDLPGetS(data, 'default_format');
  Result.RecommendedFormat := YTDLPGetS(data, 'recommended_format');
  Result.FormatsCount := YTDLPGetI(data, 'formats_count', 0);
  Result.FormatsTotal := YTDLPGetI(data, 'formats_total', 0);
  Result.VideoOnlyCount := YTDLPGetI(data, 'video_only_count', 0);
  Result.AudioOnlyCount := YTDLPGetI(data, 'audio_only_count', 0);
  Result.CombinedCount := YTDLPGetI(data, 'combined_count', 0);
  Result.ElapsedMs := YTDLPGetF(data, 'elapsed_ms', 0);
  Result.JobId := YTDLPGetS(data, 'job_id');
  Result.FormatsJson := YTDLPArrayText(data, 'formats');
  YTDLPParseBlob(data, Result.Blob);
end;

function YTDLPParsePlaylist(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpPlaylistResult;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.EntriesCount := YTDLPGetI(data, 'entries_count', 0);
  Result.SourcesCount := YTDLPGetI(data, 'sources_count', 0);
  Result.OkSources := YTDLPGetI(data, 'ok_sources', 0);
  Result.ErrorSources := YTDLPGetI(data, 'error_sources', 0);
  Result.PlaylistsCount := YTDLPGetI(data, 'playlists_count', 0);
  Result.ElapsedMs := YTDLPGetF(data, 'elapsed_ms', 0);
  Result.JobId := YTDLPGetS(data, 'job_id');
  Result.EntriesJson := YTDLPArrayText(data, 'entries');
  YTDLPParseBlob(data, Result.Blob);
end;

function YTDLPParseDownload(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpDownloadResult;
var
  data, fobj: TZ_JsonObject;
  arr: TZ_JsonArray;
  i: Integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.Title := YTDLPGetS(data, 'title');
  Result.Id := YTDLPGetS(data, 'id');
  Result.Url := YTDLPGetS(data, 'url');
  Result.Extractor := YTDLPGetS(data, 'extractor');
  Result.FormatId := YTDLPGetS(data, 'format_id');
  Result.RequestedFormat := YTDLPGetS(data, 'requested_format');
  Result.Ext := YTDLPGetS(data, 'ext');
  Result.Resolution := YTDLPGetS(data, 'resolution');
  Result.Mode := YTDLPGetS(data, 'mode');
  Result.AudioFormat := YTDLPGetS(data, 'audio_format');
  Result.FilesCount := YTDLPGetI(data, 'files_count', 0);
  Result.Bytes := YTDLPGetI64(data, 'bytes', 0);
  Result.ElapsedMs := YTDLPGetF(data, 'elapsed_ms', 0);
  Result.JobId := YTDLPGetS(data, 'job_id');
  YTDLPParseFileRef(YTDLPObj(data, 'file'), Result.FileRef);
  arr := YTDLPArr(data, 'files');
  if arr <> nil then
    begin
      SetLength(Result.Files, arr.Count);
      for i := 0 to arr.Count - 1 do
        begin
          fobj := arr.O[i];
          YTDLPParseFileRef(fobj, Result.Files[i]);
        end;
      if Result.FilesCount = 0 then
        Result.FilesCount := arr.Count;
    end;
  YTDLPParseBlob(data, Result.Blob);
end;

function YTDLPParseThumbnail(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpThumbnailResult;
var
  data, first: TZ_JsonObject;
  arr: TZ_JsonArray;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.Title := YTDLPGetS(data, 'title');
  Result.Id := YTDLPGetS(data, 'id');
  Result.Url := YTDLPGetS(data, 'url');
  Result.ItemsCount := YTDLPGetI(data, 'items_count', 0);
  Result.DownloadedCount := YTDLPGetI(data, 'downloaded_count', 0);
  Result.ThumbnailsTotal := YTDLPGetI(data, 'thumbnails_total', 0);
  Result.ElapsedMs := YTDLPGetF(data, 'elapsed_ms', 0);
  Result.JobId := YTDLPGetS(data, 'job_id');
  arr := YTDLPArr(data, 'items');
  if arr <> nil then
    begin
      Result.ItemsJson := YTDLPJsonArrayText(arr);
      if arr.Count > 0 then
        begin
          first := arr.O[0];
          if first <> nil then
            begin
              Result.FirstPath := YTDLPGetS(first, 'path');
              Result.FirstName := YTDLPGetS(first, 'name');
              Result.FirstExt := YTDLPGetS(first, 'ext');
              Result.FirstSha256 := YTDLPGetS(first, 'sha256');
              Result.FirstSize := YTDLPGetI64(first, 'size', 0);
            end;
        end;
    end;
  YTDLPParseBlob(data, Result.Blob);
end;

function YTDLPParseSubtitles(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpSubtitlesResult;
var
  data, first: TZ_JsonObject;
  arr, a: TZ_JsonArray;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.Title := YTDLPGetS(data, 'title');
  Result.Id := YTDLPGetS(data, 'id');
  Result.Url := YTDLPGetS(data, 'url');
  Result.ItemsCount := YTDLPGetI(data, 'items_count', 0);
  Result.DownloadedCount := YTDLPGetI(data, 'downloaded_count', 0);
  Result.ElapsedMs := YTDLPGetF(data, 'elapsed_ms', 0);
  Result.JobId := YTDLPGetS(data, 'job_id');
  a := YTDLPArr(data, 'available');
  if a <> nil then
    Result.AvailableLangs := YTDLPJoinStrings(a);
  a := YTDLPArr(data, 'automatic');
  if a <> nil then
    Result.AutomaticLangs := YTDLPJoinStrings(a);
  arr := YTDLPArr(data, 'items');
  if arr <> nil then
    begin
      Result.ItemsJson := YTDLPJsonArrayText(arr);
      if arr.Count > 0 then
        begin
          first := arr.O[0];
          if first <> nil then
            begin
              Result.FirstPath := YTDLPGetS(first, 'path');
              Result.FirstName := YTDLPGetS(first, 'name');
              Result.FirstExt := YTDLPGetS(first, 'ext');
              Result.FirstLang := YTDLPGetS(first, 'lang');
              Result.FirstTextHead := YTDLPGetS(first, 'text_head');
              Result.FirstSha256 := YTDLPGetS(first, 'sha256');
              Result.FirstSize := YTDLPGetI64(first, 'size', 0);
            end;
        end;
    end;
  YTDLPParseBlob(data, Result.Blob);
end;

function YTDLPParseSearch(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TYtDlpSearchResult;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := YTDLPEnvelopeOk(root);
  if not Result.Ok then
    begin
      YTDLPReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := YTDLPObj(root, 'data');
  Result.Query := YTDLPGetS(data, 'query');
  Result.EntriesCount := YTDLPGetI(data, 'entries_count', 0);
  Result.ElapsedMs := YTDLPGetF(data, 'elapsed_ms', 0);
  Result.JobId := YTDLPGetS(data, 'job_id');
  Result.EntriesJson := YTDLPArrayText(data, 'entries');
  YTDLPParseBlob(data, Result.Blob);
end;

end.