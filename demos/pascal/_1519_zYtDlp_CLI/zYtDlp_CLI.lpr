program zYtDlp_CLI;
{ ============================================================================
  _1519_zYtDlp_CLI - console workbench for zYtDlp-LF (yt-dlp backend).

  Modes:
    all (default)  info + health + lookup + formats + playlist + download +
                   audio + thumbnail + subtitles + zero-copy blob
    lookup | formats | playlist | download | audio | thumbnail | subtitles | blob
  Options: --url=<url> --mode=<name> --endpoint=ipc:ytdlp
           --base=<repo dir> --json=<out.json> --log=<run.log> --no-start
  ============================================================================ }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

uses
  SysUtils, StrUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  YtDlp.Types, YtDlp.Client, YtDlp.Blob, YtDlp.Facade;

const
  URL_DIRECT = 'https://www.w3schools.com/html/mov_bbb.mp4';
  URL_BBB = 'https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/360/Big_Buck_Bunny_360_10s_1MB.mp4';
  URL_BILI = 'https://www.bilibili.com/video/BV1GJ411x7h7';
  URL_BILI_SUB = 'https://www.bilibili.com/video/BV1kWUSzSETq';

var
  GMode, GUrl, GEndpoint, GBaseDir, GJsonOut, GLogPath: string;
  GPass, GTotal: Integer;
  GDetails: TStringList;

procedure LogLine(const S: string);
begin
  WriteLn(S);
  if GDetails <> nil then GDetails.Add(S);
end;

function HasFlag(const Name: string): Boolean;
var i: Integer;
begin
  Result := False;
  for i := 1 to ParamCount do
    if SameText(ParamStr(i), '--' + Name) then Exit(True);
end;

function FindOpt(const Name, Def: string): string;
var i: Integer; prefix, a: string;
begin
  Result := Def;
  prefix := '--' + LowerCase(Name) + '=';
  for i := 1 to ParamCount do begin
    a := ParamStr(i);
    if Copy(LowerCase(a), 1, Length(prefix)) = prefix then Exit(Copy(a, Length(prefix) + 1, MaxInt));
  end;
end;

function JQ(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(StringReplace(S, '\', '\\', [rfReplaceAll]),
    '"', '\"', [rfReplaceAll]), #13#10, '\n', [rfReplaceAll]) + '"';
end;

procedure SaveText(const Path, Content: string);
var fs: TFileStream; b: TBytes;
begin
  if Path = '' then Exit;
  fs := TFileStream.Create(Path, fmCreate);
  try
    b := TEncoding.UTF8.GetBytes(Content);
    if Length(b) > 0 then fs.WriteBuffer(b[0], Length(b));
  finally fs.Free; end;
end;

function PF(const B: Boolean): string;
begin
  if B then Result := 'PASS' else Result := 'FAIL';
end;

procedure Count(const Name: string; OK: Boolean; const Detail: string);
begin
  Inc(GTotal);
  if OK then Inc(GPass);
  LogLine(Format('[%s] %s %s', [PF(OK), Name, Detail]));
end;

procedure DoInfo(F: TYtDlpFacade);
var info: TYtDlpServiceInfo; h: TYtDlpHealth;
begin
  info := F.Info;
  Count('info', info.Ok and (info.Backend.Text = 'yt-dlp'), info.Summary);
  h := F.Health;
  Count('health', h.Ok and h.BackendReady and h.FfmpegAvailable, h.Summary);
end;

function DoLookup(F: TYtDlpFacade; const Url: string): Boolean;
var R: TYtDlpLookupResult;
begin
  R := F.LookupUrl(Url);
  Result := R.Ok and (R.ItemsCount > 0) and (R.OkCount > 0);
  Count('lookup', Result, R.Summary);
  if Result then LogLine('  json: ' + Copy(StringReplace(R.ItemsJson.Text, #10, ' ', [rfReplaceAll]), 1, 260))
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoFormats(F: TYtDlpFacade; const Url: string): Boolean;
var R: TYtDlpFormatsResult;
begin
  R := F.FormatsUrl(Url);
  Result := R.Ok and (R.FormatsTotal > 0) and (R.VideoOnlyCount > 0) and (R.AudioOnlyCount > 0);
  Count('formats', Result, R.Summary);
  if Result then LogLine('  json: ' + Copy(R.FormatsJson.Text, 1, 260))
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoPlaylist(F: TYtDlpFacade): Boolean;
var R: TYtDlpPlaylistResult; e: TPascalString;
begin
  e := '{"urls":["' + URL_DIRECT + '","' + URL_BBB + '","' + URL_BILI + '"],"flat_playlist":false,"max_items":10}';
  R := F.Playlist(e);
  Result := R.Ok and (R.EntriesCount = 3) and (R.OkSources = 3);
  Count('playlist', Result, R.Summary);
  if Result then LogLine('  entries: ' + Copy(StringReplace(R.EntriesJson.Text, #10, ' ', [rfReplaceAll]), 1, 260))
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoDownload(F: TYtDlpFacade; const Url: string): Boolean;
var R: TYtDlpDownloadResult; V: TYtDlpBlobView; e: TPascalString; mapped: string;
begin
  e := '{"format":"best"}';
  R := F.DownloadUrl(Url, e);
  Result := R.Ok and R.FileRef.Present and FileExists(R.FileRef.Path.Text) and (R.FileRef.Size > 1000);
  mapped := '';
  if Result then begin
    V := TYtDlpBlobView.Create;
    try
      if V.Open(R.FileRef.Path.Text) then mapped := Format(' mmap=%s/%d', [BoolToStr(V.IsMapped, True), V.Size]);
    finally V.Free; end;
  end;
  Count('download', Result, R.Summary + mapped);
  if Result then LogLine('  file: ' + R.FileRef.Path.Text + ' sha256=' + R.FileRef.Sha256.Text)
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoAudio(F: TYtDlpFacade; const Url: string): Boolean;
var R: TYtDlpDownloadResult; e: TPascalString;
begin
  e := '{"audio_format":"mp3","audio_quality":"128"}';
  R := F.AudioUrl(Url, e);
  Result := R.Ok and R.FileRef.Present and (R.FileRef.Ext.Text = 'mp3') and FileExists(R.FileRef.Path.Text);
  Count('audio_mp3', Result, R.Summary);
  if Result then LogLine('  file: ' + R.FileRef.Path.Text + ' sha256=' + R.FileRef.Sha256.Text)
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoThumbnail(F: TYtDlpFacade; const Url: string): Boolean;
var R: TYtDlpThumbnailResult; e: TPascalString;
begin
  e := '{"max_thumbnails":1}';
  R := F.ThumbnailUrl(Url, e);
  Result := R.Ok and (R.ItemsCount > 0) and (R.FirstSize > 1000) and FileExists(R.FirstPath.Text);
  Count('thumbnail', Result, R.Summary);
  if Result then LogLine('  file: ' + R.FirstPath.Text + ' sha256=' + R.FirstSha256.Text)
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoSubtitles(F: TYtDlpFacade; const Url: string): Boolean;
var R: TYtDlpSubtitlesResult; e: TPascalString;
begin
  e := '{"langs":"all","auto":true}';
  R := F.SubtitlesUrl(Url, e);
  Result := R.Ok and (R.ItemsCount > 0) and FileExists(R.FirstPath.Text) and (R.FirstSize > 1000);
  Count('subtitles', Result, R.Summary);
  if Result then LogLine('  head: ' + Copy(StringReplace(R.FirstTextHead.Text, #10, ' ', [rfReplaceAll]), 1, 180))
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoBlob(F: TYtDlpFacade; const Url: string): Boolean;
var R: TYtDlpLookupResult; V: TYtDlpBlobView; e: TPascalString; text: string;
begin
  e := '{"save_blob":true,"blob_format":"text"}';
  R := F.LookupUrl(Url, e);
  text := '';
  if R.Ok and R.Blob.Present and (R.ItemsJson.Text = '') then begin
    V := TYtDlpBlobView.Create;
    try
      if V.OpenRef(R.Blob) then text := V.AsString;
    finally V.Free; end;
  end;
  Result := R.Ok and R.Blob.Present and (Length(text) > 10) and (pos('Never Gonna', text) > 0);
  Count('blob_text', Result, R.Summary + ' chars=' + IntToStr(Length(text)));
  if Result then LogLine('  text: ' + Copy(StringReplace(text, #10, ' ', [rfReplaceAll]), 1, 180))
  else LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

procedure WriteSummary;
var ok: Boolean; s: string;
begin
  ok := (GTotal > 0) and (GPass = GTotal);
  s := Format('SUMMARY passed=%d/%d', [GPass, GTotal]);
  LogLine(s);
  if ok then LogLine('DEMO_OK') else LogLine('DEMO_FAILED');
  if GJsonOut <> '' then
    SaveText(GJsonOut, '{"ok":' + BoolToStr(ok, True) + ',"mode":' + JQ(GMode) +
      ',"passed":' + IntToStr(GPass) + ',"total":' + IntToStr(GTotal) + '}');
end;

var
  F: TYtDlpFacade;
  v: string;
begin
  GDetails := TStringList.Create;
  GMode := LowerCase(FindOpt('mode', 'all'));
  GEndpoint := FindOpt('endpoint', YTDLP_DEFAULT_ENDPOINT);
  GBaseDir := FindOpt('base', '');
  GJsonOut := FindOpt('json', '');
  GLogPath := FindOpt('log', '');
  GUrl := FindOpt('url', URL_BILI);
  GPass := 0; GTotal := 0;
  if GBaseDir = '' then GBaseDir := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  F := TYtDlpFacade.Create(GBaseDir, GEndpoint, not HasFlag('no-start'));
  try
    LogLine('zYtDlp-LF CLI mode=' + GMode + ' endpoint=' + GEndpoint + ' base=' + GBaseDir);
    if not F.EnsureService then begin
      LogLine('SERVICE_NOT_READY: ' + F.LastMessage.Text);
      ExitCode := YTDLP_EXIT_NOT_READY;
      if GLogPath <> '' then try GDetails.SaveToFile(GLogPath); except end;
      exit;
    end;
    if GMode = 'all' then begin
      DoInfo(F);
      DoLookup(F, URL_DIRECT);
      DoLookup(F, URL_BILI);
      DoFormats(F, URL_BILI);
      DoPlaylist(F);
      DoDownload(F, URL_DIRECT);
      DoAudio(F, URL_DIRECT);
      DoThumbnail(F, URL_BILI);
      DoSubtitles(F, URL_BILI_SUB);
      DoBlob(F, URL_BILI);
    end
    else if GMode = 'lookup' then DoLookup(F, GUrl)
    else if GMode = 'formats' then DoFormats(F, GUrl)
    else if GMode = 'playlist' then DoPlaylist(F)
    else if GMode = 'download' then DoDownload(F, GUrl)
    else if GMode = 'audio' then DoAudio(F, GUrl)
    else if GMode = 'thumbnail' then DoThumbnail(F, GUrl)
    else if GMode = 'subtitles' then DoSubtitles(F, GUrl)
    else if GMode = 'blob' then DoBlob(F, GUrl)
    else begin LogLine('unsupported mode: ' + GMode); ExitCode := 2; exit; end;
    WriteSummary;
    if (GTotal > 0) and (GPass = GTotal) then ExitCode := 0 else ExitCode := 1;
  finally
    F.Free;
    GDetails.Free;
  end;
end.