# zYtDlp-LF Pascal Client

`clients\pascal\` holds the official Pascal bridge: FPC 3.2.2 / Lazarus compatible and Delphi 37 Win64 compatible. It talks to the LingoFuse service through `App "YtDlp"`, endpoint `ipc:ytdlp`, with UTF-8 JSON text envelopes.

## Units

- `YtDlp.Types.pas` — constants, API names, timeouts and typed result records (`TYtDlpLookupResult`, `TYtDlpFormatsResult`, `TYtDlpPlaylistResult`, `TYtDlpDownloadResult`, `TYtDlpThumbnailResult`, `TYtDlpSubtitlesResult`, `TYtDlpSearchResult`, `TYtDlpBlobRef`, `TYtDlpFileRef`, `Summary` helpers).
- `YtDlp.Json.pas` — non-mutating JSON lookups and fresh-root parsing; the only unit touching Z.Json internals for request/response fields.
- `YtDlp.Protocol.pas` — request builders (`YTDLPBuildUrlRequest`, `YTDLPBuildParamsRequest`) and response parsers.
- `YtDlp.Client.pas` — transport layer (mesh/refcount/LingoFuse call) plus per-API methods.
- `YtDlp.Blob.pas` — `TYtDlpBlobView`: Windows `CreateFileMapping + MapViewOfFile` read-only mapping over a spool file, with `Open(path)` / `OpenRef(blob)`, `Size`, `IsMapped`, `Bytes`, `AsString`.
- `YtDlp.Service.Manager.pas` — locates the service script and Python interpreter, starts `ytdlp_lf_service.py` when needed and waits for readiness.
- `YtDlp.Facade.pas` — `TYtDlpFacade`: automatic service ensure and convenience wrappers (`Info`, `Health`, `Lookup/LookupUrl`, `Formats/FormatsUrl`, `Playlist`, `Download/DownloadUrl`, `Audio/AudioUrl`, `Thumbnail/ThumbnailUrl`, `Subtitles/SubtitlesUrl`, `Search`, `Bye`, `Shutdown`).
- `lf\lingofuse_import.pas`, `lf\lingofuse_helper.pas` — unmodified LingoFuse Pascal bindings (MIT).

## Typical use

```pascal
uses YtDlp.Types, YtDlp.Facade, YtDlp.Blob;

F := TYtDlpFacade.Create(BaseDir, YTDLP_DEFAULT_ENDPOINT, True);
try
  if not F.EnsureService then
    raise Exception.Create(F.LastMessage.Text);

  R := F.DownloadUrl('https://www.w3schools.com/html/mov_bbb.mp4',
    '{"format":"best","output_name":"demo"}');
  if R.Ok and (R.FilesCount > 0) then
  begin
    V := TYtDlpBlobView.Create;
    try
      if V.Open(R.FileRef.Path.Text) then
        WriteLn('mapped ', V.Size, ' bytes');
    finally
      V.Free;
    end;
  end;
finally
  F.Free;
end;
```

## Notes

- `save_blob=true` returns a `blob` reference for large JSON/text summaries (lookup/playlist/formats/subtitles/thumbnail/search). Download/audio results return spool file paths directly; map them with `TYtDlpBlobView.Open(FilePath)`.
- Timeouts: lookup 90 s, download/audio 300 s, subtitles 180 s, startup 60 s (`YtDlp.Types.pas`).
- Compile with `-Mdelphi` under FPC; add `clients\pascal` and `clients\pascal\lf` plus a folder holding Z core units to the unit search path. `YtDlp.Protocol.pas` emits managed-result initialization warnings under FPC 3.2.2 but compiles cleanly.
- Delphi: add `clients\pascal` and `clients\pascal\lf` to the unit search path; `YtDlp.Blob.pas` uses `Winapi.Windows` mapping APIs.