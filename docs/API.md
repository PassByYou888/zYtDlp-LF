# zYtDlp-LF Service API

App: `YtDlp`. Endpoint: `ipc:ytdlp`. Protocol version: `1`.

Every call carries UTF-8 JSON text through LingoFuse string-bytes handles.

Request envelope:

```json
{"v": 1, "seq": 7, "data": {"url": "https://www.bilibili.com/video/BV1GJ411x7h7"}}
```

Success response:

```json
{"ok": true, "v": 1, "api": "ytdlp.lookup", "data": {}, "meta": {"elapsed_ms": 420.5, "ts": 1766600000}}
```

Failure response:

```json
{"ok": false, "v": 1, "api": "ytdlp.lookup", "error": {"code": "INVALID_URL", "message": "..."}, "meta": {}}
```

## Common parameters

- `url`: single HTTP/HTTPS URL (video page, direct media URL, or playlist URL).
- `urls`: array of URLs, maximum 20 after de-duplication.
- `max_items`: maximum entries for lookup/playlist, default 50, range 1 to 200.
- `timeout_s`: per-job timeout, default 120 s for download/audio and 60 s otherwise, clamped to 5 to 600.
- `save_blob`: when true, the result summary is written to a spool file and returned as a `blob` reference instead of an inline payload.
- `blob_format`: `json` (default) or `text`; `text` writes a compact text summary (`.txt`), `json` writes pretty JSON (`.json`).
- `proxy`, `user_agent`, `headers`: optional network overrides.

## `ytdlp.info`

Returns `service`, `version`, `app`, `endpoint`, `backend`, `backend_version`, `python`, `ffmpeg_dir`, `spool_dir`, `max_parallel`, `clients`.

## `ytdlp.health`

Returns `status`, `backend_ready`, `ffmpeg_available`, `active_jobs`, `jobs_total`, `jobs_ok`, `jobs_failed`, `uptime_s`.

## `ytdlp.ping`

Returns `{pong: true, ts: ...}`.

## `ytdlp.lookup`

Read video metadata without downloading. Accepts `url` or `urls[]`; `flat_playlist` controls playlist flattening.

Response `data` fields: `items` (each with `url`, `ok`, `error`, `type`, `id`, `title`, `duration`, `uploader`, `view_count`, `formats_count`, `subtitle track` hints, `thumbnail`), `items_count`, `ok_count`, `error_count`, `job_id`, `elapsed_ms`; or `blob` when `save_blob=true`.

## `ytdlp.formats`

Enumerate available formats for a video URL.

Options: `video_only`, `audio_only`, `combined`, `min_height`, `max_height` (pixels, 0 = unlimited), `limit` (default 200, max 1000).

Response `data`: `title`, `url`, `formats_count`, `formats_total`, `video_only_count`, `audio_only_count`, `combined_count`, `default_format`, `recommended_format`, `formats[]` (format_id, ext, resolution, vcodec, acodec, filesize, format_note, etc.), `job_id`, `elapsed_ms`.

## `ytdlp.playlist`

Expand a playlist URL or a batch of URLs into entries. Accepts `url` or `urls[]`; `flat_playlist` (default true for playlist), `playlist_items`, `max_items`.

Response `data`: `entries[]` (id, title, url, webpage_url, duration, uploader, extractor, thumbnail, view_count), `entries_count`, `sources[]`, `sources_count`, `ok_sources`, `error_sources`, `playlists_count`, `errors[]`, `job_id`, `elapsed_ms`.

## `ytdlp.download`

Download and merge a video via yt-dlp + FFmpeg.

Options: `format` (default `bv*+ba/b`), `output_name` (max 120 chars), `max_filesize` (bytes, 100 KB to 500 MB, 0 = unlimited), `merge_output_format` (default `mp4`), `write_thumbnail`, `write_subtitles`, `sub_langs` (default `all`), `sub_format` (default `vtt`).

Response `data`: `title`, `id`, `url`, `extractor`, `format_id`, `requested_format`, `ext`, `resolution`, `mode`, `file` ({path, name, size, sha256, mime, ext, role}), `files[]`, `files_count`, `bytes`, `job_id`, `elapsed_ms`. Files are copied to the spool directory and also referenced as zero-copy blobs when available.

## `ytdlp.audio`

Extract audio from a video URL.

Options: `audio_format` (`mp3` default, `m4a`, `aac`, `opus`, `wav`, `flac`), `audio_quality` (default `128`, passed to yt-dlp/FFmpeg as preferred quality), `format` (default `bestaudio/best`), `output_name`, `timeout_s`.

Response has the same shape as `ytdlp.download`, with `mode="audio"`, `audio_format`, `requested_format`, and the produced audio file in `file`/`files[]`.

## `ytdlp.thumbnail`

Fetch video thumbnails.

Options: `max_thumbnails` (1 to 10, default 1), `download` (default true), `url` or `urls[]`.

Response `data`: `title`, `id`, `url`, `thumbnails_total`, `items_count`, `downloaded_count`, `items[]` (url, width, height, ok, error, size, sha256, ext, mime, path, name), `job_id`, `elapsed_ms`.

## `ytdlp.subtitles`

Read subtitle/danmaku tracks from a video page, or fetch a direct subtitle URL.

Options: `url`, `urls[]`, or `subtitle_url` (direct VTT/SRT/ASS/XML URL); `langs` (default `all`, or `und` for a direct URL), `auto` (default true, include automatic captions), `format` (`vtt/best` default, `vtt`, `srt`, `ass`, `best`), `download`.

Response `data`: `title`, `id`, `url`, `available` (language list), `automatic` (language list), `items[]` (path, name, ext, lang, size, sha256, text_head), `items_count`, `downloaded_count`, `job_id`, `elapsed_ms`.

## `ytdlp.search`

Search using yt-dlp search prefixes.

Options: `query` (required), `prefix` (`ytsearch` default; also `ytsearchall`, `ytsearchdate`, `bilisearch`, `bilisearchall`, `bilisearchdate`, `nicosearch`, `soundcloudsearch`, `bandcampsearch`, `archiveorgsearch`), `limit` (1 to 50, default 5).

Response `data`: `query`, `search`, `entries[]`, `entries_count`, `job_id`, `elapsed_ms`.

## `ytdlp.bye` and `ytdlp.shutdown`

`bye` records a client goodbye; `shutdown` asks the service to exit gracefully.

## Error codes

`BAD_REQUEST`, `INVALID_URL`, `INVALID_RULE`, `BACKEND_UNAVAILABLE`, `JOB_TIMEOUT`, `JOB_FAILED`, `TOO_MANY_URLS`, `BUSY`, `INTERNAL`.