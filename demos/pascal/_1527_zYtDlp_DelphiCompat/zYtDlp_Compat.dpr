program zYtDlp_Compat;
{ ============================================================================
  zYtDlp_Compat - lightweight Delphi compatibility demo for zYtDlp-LF.
  Representative flow: ensure service -> Info -> Health -> Lookup(Bilibili) ->
  Download(direct mp4) -> Audio(mp3) -> zero-copy TYtDlpBlobView.
  Lazarus/FPC demos 1519-1526 are the main set.
  ============================================================================ }
{$APPTYPE CONSOLE}

uses
  SysUtils,
  YtDlp.Types, YtDlp.Facade, YtDlp.Blob;

var
  F: TYtDlpFacade;
  Info: TYtDlpServiceInfo;
  H: TYtDlpHealth;
  L: TYtDlpLookupResult;
  R: TYtDlpDownloadResult;
  A: TYtDlpDownloadResult;
  V: TYtDlpBlobView;
  Base, BlobText: string;
  OkInfo, OkHealth, OkLookup, OkDownload, OkAudio, OkBlob: Boolean;
begin
  ExitCode := 1;
  Base := '';
  if ParamCount >= 1 then
    Base := ParamStr(1);
  F := TYtDlpFacade.Create(Base, YTDLP_DEFAULT_ENDPOINT, True);
  try
    if not F.EnsureService then
      begin
        WriteLn('SERVICE_NOT_READY: ', F.LastMessage.Text);
        Exit;
      end;

    Info := F.Info;
    OkInfo := Info.Ok and (Info.Backend.Text = 'yt-dlp');
    WriteLn('INFO ok=', OkInfo, ' ', Info.Summary.Text);

    H := F.Health;
    OkHealth := H.Ok and H.BackendReady and H.FfmpegAvailable;
    WriteLn('HEALTH ok=', OkHealth, ' ', H.Summary.Text);

    L := F.LookupUrl('https://www.bilibili.com/video/BV1GJ411x7h7');
    OkLookup := L.Ok and (L.ItemsCount > 0) and (L.OkCount > 0);
    WriteLn('LOOKUP ok=', OkLookup, ' ', L.Summary.Text);

    R := F.DownloadUrl('https://www.w3schools.com/html/mov_bbb.mp4',
      '{"format":"best","output_name":"compat_video"}');
    OkDownload := R.Ok and (R.FilesCount > 0) and (R.FileRef.Size > 0);
    WriteLn('DOWNLOAD ok=', OkDownload, ' ', R.Summary.Text);

    A := F.AudioUrl('https://www.w3schools.com/html/mov_bbb.mp4',
      '{"audio_format":"mp3","audio_quality":"128","output_name":"compat_audio"}');
    OkAudio := A.Ok and (A.FilesCount > 0) and (A.FileRef.Size > 0);
    WriteLn('AUDIO ok=', OkAudio, ' ', A.Summary.Text);

    OkBlob := False;
    if OkDownload and (R.FileRef.Path.Text <> '') then
      begin
        V := TYtDlpBlobView.Create;
        try
          if V.Open(R.FileRef.Path.Text) and (V.Size > 0) then
            begin
              OkBlob := True;
              BlobText := V.AsString;
              WriteLn(Format('BLOB mapped=%s size=%d ptr=0x%p chars=%d',
                [BoolToStr(V.IsMapped, True), V.Size, Pointer(V.Data), Length(BlobText)]));
            end;
        finally
          V.Free;
        end;
      end;

    if OkInfo and OkHealth and OkLookup and OkDownload and OkAudio and OkBlob then
      begin
        WriteLn('DELPHI_COMPAT_OK');
        ExitCode := 0;
      end
    else
      WriteLn('DELPHI_COMPAT_FAILED');
  finally
    F.Free;
  end;
end.