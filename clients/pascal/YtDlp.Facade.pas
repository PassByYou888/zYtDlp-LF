unit YtDlp.Facade;
{ ============================================================================
  YtDlp.Facade - the smallest entry point for Pascal callers of zYtDlp-LF.

      F := TYtDlpFacade.Create(ExeDir, YTDLP_DEFAULT_ENDPOINT, True);
      try
        if not F.EnsureService then ...
        R := F.LookupUrl('https://www.bilibili.com/video/BV1GJ411x7h7');
        if R.Ok then WriteLn(R.ItemsJson.Text);
      finally
        F.Free;
      end;

  EnsureService probes the endpoint, attaches to a running service or starts
  ytdlp_lf_service.py from the repository root (config/service.json).
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  YtDlp.Types, YtDlp.Json, YtDlp.Protocol, YtDlp.Client,
  YtDlp.Service.Manager;

type
  TYtDlpFacade = class(TCore_Object)
  private
    FBaseDir: string;
    FEndpoint: string;
    FAutoStart: Boolean;
    FClient: TYtDlpClient;
    FManager: TYtDlpServiceManager;
    FLastMessage: TPascalString;
    FServiceEnsured: Boolean;
    function GetLastMessage: TPascalString;
  public
    constructor Create(const BaseDir: string = ''; const Endpoint: string = YTDLP_DEFAULT_ENDPOINT;
      AutoStart: Boolean = True);
    destructor Destroy; override;

    function EnsureService: Boolean;
    function ServiceAlive: Boolean;
    function Info: TYtDlpServiceInfo;
    function Health: TYtDlpHealth;

    function Lookup(const ParamsJson: TPascalString): TYtDlpLookupResult;
    function LookupUrl(const Url: string): TYtDlpLookupResult; overload;
    function LookupUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpLookupResult; overload;

    function Formats(const ParamsJson: TPascalString): TYtDlpFormatsResult;
    function FormatsUrl(const Url: string): TYtDlpFormatsResult; overload;
    function FormatsUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpFormatsResult; overload;

    function Playlist(const ParamsJson: TPascalString): TYtDlpPlaylistResult;
    function PlaylistUrl(const Url: string): TYtDlpPlaylistResult; overload;
    function PlaylistUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpPlaylistResult; overload;

    function Download(const ParamsJson: TPascalString): TYtDlpDownloadResult;
    function DownloadUrl(const Url: string): TYtDlpDownloadResult; overload;
    function DownloadUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpDownloadResult; overload;

    function Audio(const ParamsJson: TPascalString): TYtDlpDownloadResult;
    function AudioUrl(const Url: string): TYtDlpDownloadResult; overload;
    function AudioUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpDownloadResult; overload;

    function Thumbnail(const ParamsJson: TPascalString): TYtDlpThumbnailResult;
    function ThumbnailUrl(const Url: string): TYtDlpThumbnailResult; overload;
    function ThumbnailUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpThumbnailResult; overload;

    function Subtitles(const ParamsJson: TPascalString): TYtDlpSubtitlesResult;
    function SubtitlesUrl(const Url: string): TYtDlpSubtitlesResult; overload;
    function SubtitlesUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpSubtitlesResult; overload;

    function Search(const ParamsJson: TPascalString): TYtDlpSearchResult;
    function StopService: Boolean;

    property Endpoint: string read FEndpoint;
    property Client: TYtDlpClient read FClient;
    property Manager: TYtDlpServiceManager read FManager;
    property LastMessage: TPascalString read GetLastMessage;
  end;

implementation

constructor TYtDlpFacade.Create(const BaseDir, Endpoint: string; AutoStart: Boolean);
begin
  inherited Create;
  if BaseDir <> '' then
    FBaseDir := BaseDir
  else
    FBaseDir := YtDlpExeDir;
  FEndpoint := Endpoint;
  FAutoStart := AutoStart;
  FLastMessage := '';
  FServiceEnsured := False;
  FClient := TYtDlpClient.Create(FEndpoint, YTDLP_SERVICE_APP_NAME);
  FManager := nil;
end;

destructor TYtDlpFacade.Destroy;
begin
  if FClient <> nil then
    DisposeObject(FClient);
  if FManager <> nil then
    DisposeObject(FManager);
  inherited Destroy;
end;

function TYtDlpFacade.GetLastMessage: TPascalString;
begin
  if FLastMessage <> '' then
    Result := FLastMessage
  else if FClient <> nil then
    Result := FClient.LastError
  else
    Result := '';
end;

function TYtDlpFacade.ServiceAlive: Boolean;
begin
  Result := (FClient <> nil) and FClient.ServicePresent(8000);
end;

function TYtDlpFacade.EnsureService: Boolean;
var
  cfg: TYtDlpServiceConfig;
  msg: TPascalString;
begin
  if FServiceEnsured then
    Exit(True);
  if ServiceAlive then
    begin
      FServiceEnsured := True;
      FLastMessage := 'zYtDlp-LF service already running at ' + FEndpoint;
      Exit(True);
    end;
  if not FAutoStart then
    begin
      FLastMessage := 'zYtDlp-LF service is not answering at ' + FEndpoint + ' (auto-start disabled)';
      Exit(False);
    end;
  cfg := YtDlpDefaultServiceConfig(FBaseDir, FEndpoint, '');
  FManager := TYtDlpServiceManager.Create(cfg);
  if not FManager.EnsureRunning(msg) then
    begin
      FLastMessage := msg;
      Exit(False);
    end;
  FLastMessage := msg;
  FServiceEnsured := True;
  Result := True;
end;

function TYtDlpFacade.Info: TYtDlpServiceInfo;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Info(YTDLP_TIMEOUT_INFO_MS);
end;

function TYtDlpFacade.Health: TYtDlpHealth;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Health(YTDLP_TIMEOUT_INFO_MS);
end;

function TYtDlpFacade.Lookup(const ParamsJson: TPascalString): TYtDlpLookupResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Lookup(ParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.LookupUrl(const Url: string): TYtDlpLookupResult;
var
  e: TPascalString;
begin
  e := '';
  Result := LookupUrl(Url, e);
end;

function TYtDlpFacade.LookupUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpLookupResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.LookupUrl(Url, ExtraParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.Formats(const ParamsJson: TPascalString): TYtDlpFormatsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Formats(ParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.FormatsUrl(const Url: string): TYtDlpFormatsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := FormatsUrl(Url, e);
end;

function TYtDlpFacade.FormatsUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpFormatsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.FormatsUrl(Url, ExtraParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.Playlist(const ParamsJson: TPascalString): TYtDlpPlaylistResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Playlist(ParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.PlaylistUrl(const Url: string): TYtDlpPlaylistResult;
var
  e: TPascalString;
begin
  e := '';
  Result := PlaylistUrl(Url, e);
end;

function TYtDlpFacade.PlaylistUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpPlaylistResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.PlaylistUrl(Url, ExtraParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.Download(const ParamsJson: TPascalString): TYtDlpDownloadResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Download(ParamsJson, YTDLP_TIMEOUT_DOWNLOAD_MS);
end;

function TYtDlpFacade.DownloadUrl(const Url: string): TYtDlpDownloadResult;
var
  e: TPascalString;
begin
  e := '';
  Result := DownloadUrl(Url, e);
end;

function TYtDlpFacade.DownloadUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpDownloadResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.DownloadUrl(Url, ExtraParamsJson, YTDLP_TIMEOUT_DOWNLOAD_MS);
end;

function TYtDlpFacade.Audio(const ParamsJson: TPascalString): TYtDlpDownloadResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Audio(ParamsJson, YTDLP_TIMEOUT_DOWNLOAD_MS);
end;

function TYtDlpFacade.AudioUrl(const Url: string): TYtDlpDownloadResult;
var
  e: TPascalString;
begin
  e := '';
  Result := AudioUrl(Url, e);
end;

function TYtDlpFacade.AudioUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpDownloadResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.AudioUrl(Url, ExtraParamsJson, YTDLP_TIMEOUT_DOWNLOAD_MS);
end;

function TYtDlpFacade.Thumbnail(const ParamsJson: TPascalString): TYtDlpThumbnailResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Thumbnail(ParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.ThumbnailUrl(const Url: string): TYtDlpThumbnailResult;
var
  e: TPascalString;
begin
  e := '';
  Result := ThumbnailUrl(Url, e);
end;

function TYtDlpFacade.ThumbnailUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpThumbnailResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.ThumbnailUrl(Url, ExtraParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.Subtitles(const ParamsJson: TPascalString): TYtDlpSubtitlesResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Subtitles(ParamsJson, YTDLP_TIMEOUT_SUBTITLE_MS);
end;

function TYtDlpFacade.SubtitlesUrl(const Url: string): TYtDlpSubtitlesResult;
var
  e: TPascalString;
begin
  e := '';
  Result := SubtitlesUrl(Url, e);
end;

function TYtDlpFacade.SubtitlesUrl(const Url: string; const ExtraParamsJson: TPascalString): TYtDlpSubtitlesResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.SubtitlesUrl(Url, ExtraParamsJson, YTDLP_TIMEOUT_SUBTITLE_MS);
end;

function TYtDlpFacade.Search(const ParamsJson: TPascalString): TYtDlpSearchResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Search(ParamsJson, YTDLP_TIMEOUT_LOOKUP_MS);
end;

function TYtDlpFacade.StopService: Boolean;
begin
  Result := False;
  if FManager <> nil then
    Result := FManager.StopService(15000)
  else if FClient <> nil then
    Result := FClient.Shutdown;
end;

end.