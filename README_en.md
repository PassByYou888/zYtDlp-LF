# zYtDlp-LF

> **Z-series open-source navigation**: this project is part of the Z-series open-source ecosystem. Project entry [zpascal.net](https://zpascal.net) · Capability and download overview [zpascal.net](https://zpascal.net/) · Desktop workbench [Z-Studio](https://zpascal.net/zstudio.html) · GitHub [@PassByYou888](https://github.com/PassByYou888) · Feedback [Issues](https://github.com/PassByYou888/zYtDlp-LF/issues)

> Chinese version: [README.md](README.md) | English version: [README_en.md](README_en.md)

Video and audio extraction powered by **yt-dlp 2026.12.12**, exposed to **Pascal** (and future languages) through **LingoFuse**. The service speaks a language-neutral JSON v1 envelope (App `YtDlp`, endpoint `ipc:ytdlp`); Pascal is the first client, with 30+ other language bindings planned on the same protocol.

## What it does

- **Video metadata** — `ytdlp.lookup`: title, duration, uploader, view count, format counts, thumbnails and subtitle tracks for one URL or up to 20 URLs.
- **Format explorer** — `ytdlp.formats`: DASH/HLS/direct formats filtered by video-only, audio-only, combined, min/max height, with default and recommended format pairs.
- **Playlists and batches** — `ytdlp.playlist`: expand playlist or batch URLs into entry lists.
- **Video download** — `ytdlp.download`: download and merge via yt-dlp + FFmpeg with format, output name, max filesize, merge container, optional thumbnail/subtitle writes.
- **Audio extraction** — `ytdlp.audio`: mp3, m4a, aac, opus, wav or flac with quality control.
- **Thumbnails** — `ytdlp.thumbnail`: fetch 1–10 thumbnails with size, SHA-256 and path.
- **Subtitles / danmaku** — `ytdlp.subtitles`: read video subtitle tracks (including Bilibili `danmaku` XML) or fetch a direct VTT/SRT/ASS URL with text preview.
- **Search** — `ytdlp.search`: ytsearch, bilisearch, soundcloudsearch and related prefixes.
- **Zero-copy large results** — `save_blob=true` writes JSON/text summaries to spool files; the Pascal client maps them read-only with `CreateFileMapping + MapViewOfFile`. Downloaded media files can be mapped directly by path.
- **Pascal client** — seven units under `clients\pascal\`, compatible with FPC 3.2.2 / Lazarus and Delphi 37 Win64, with automatic service start.

## Quick start

1. Create a Python virtual environment and install yt-dlp 2026.12.12:

```powershell
python -m venv <env-dir>
<env-dir>\Scripts\python.exe -m pip install -r requirements\worker-ytdlp.txt
```

2. Install FFmpeg separately and point `config\service.local.json` at both the worker interpreter and the FFmpeg bin directory (this file is not committed):

```json
{
  "ffmpeg_dir": "<ffmpeg-bin-directory>",
  "python_candidates": ["<env-dir>\Scripts\python.exe"]
}
```

3. Start the service from the repository root:

```powershell
python ytdlp_lf_service.py
python ytdlp_lf_service.py --info
```

4. Run service smoke tests:

```powershell
python tests\service_smoke.py        # ENGINE_SMOKE PASS passed=15/15
python tests\lf_client_smoke.py ipc:ytdlp   # LF_SMOKE PASS passed=16/16
```

5. Build and run the Pascal demos (sources in `demos\pascal\`):

```powershell
$env:Z_CORE_DIR = '<zcore-dir>'
powershell -File demos\pascal\build_demo.ps1
demos\pascal\Binary\_1519_zYtDlp_CLI.exe --mode=all --base=<repo-dir> --json=result.json --log=run.log
demos\pascal\Binary\_1520_zYtDlp_Info.exe --auto --base=<repo-dir>
```

## Service API summary

Requests are LingoFuse calls with `app=YtDlp`, APIs such as `ytdlp.lookup`, and JSON object parameters. Success responses are `{ "ok": true, "v": 1, "api": "...", "data": {...}, "meta": {...} }`; failures are `{ "ok": false, "v": 1, "error": {"code":"...","message":"...","detail":"..."} }`.

- `ytdlp.info` / `ytdlp.health` / `ytdlp.ping`
- `ytdlp.lookup`, `ytdlp.formats`, `ytdlp.playlist`
- `ytdlp.download`, `ytdlp.audio`
- `ytdlp.thumbnail`, `ytdlp.subtitles`, `ytdlp.search`
- `ytdlp.bye`, `ytdlp.shutdown`

Error codes: `BAD_REQUEST`, `INVALID_URL`, `INVALID_RULE`, `BACKEND_UNAVAILABLE`, `JOB_TIMEOUT`, `JOB_FAILED`, `TOO_MANY_URLS`, `BUSY`, `INTERNAL`. See `docs\API.md` for every field.

## Repository layout

- `ytdlp_lf_service.py` — LingoFuse service entry (App `YtDlp`).
- `src\ytdlplf\` — `config.py`, `proto.py`, `rules.py`, `worker.py` (yt-dlp subprocess), `engine.py` (queue, semaphore concurrency, timeout, spool cleanup, blobs), `lfbridge.py`.
- `clients\pascal\` — `YtDlp.Types`, `YtDlp.Json`, `YtDlp.Protocol`, `YtDlp.Client`, `YtDlp.Blob`, `YtDlp.Service.Manager`, `YtDlp.Facade` plus `lf\` bindings.
- `demos\pascal\` — twelve Lazarus/FPC demos (1519–1526, 1585–1588), one Delphi compatibility demo (1527), shared demo kit, real screenshots and docs.
- `docs\` — `API.md`, `PASCAL_CLIENT.md`, `BUILD_AND_RUN.md`, `ECOSYSTEM.md`.
- `tests\` — engine smoke (15 checks) and LingoFuse end-to-end smoke (16 checks).

## Dependencies

- Python: `yt-dlp==2026.12.12` (Unlicense) and its pip dependencies; no model weights, no GPU.
- External runtime: FFmpeg (muxing and audio transcoding, not bundled).
- LingoFuse: Python binding from a local install (MIT, not bundled); native runtime DLLs in local `deploy\` (not committed); unmodified Pascal bindings in `clients\pascal\lf\`.
- Pascal toolchain: FPC 3.2.2 + Lazarus LCL (1520–1526), Delphi 37 Win64 (optional, 1527), local Z core units (not redistributed).
- Reference projects: zTrafilatura-LF, zScrapling-LF, zCrawl-LF; upstream yt-dlp (https://github.com/yt-dlp/yt-dlp).

## Demos and real screenshots

The main set is eight Lazarus/FPC demos (1519–1526), plus one Delphi compatibility demo (1527). All run against real yt-dlp 2026.12.12 + FFmpeg and public media; every log ends with `DEMO_OK` (or `DELPHI_COMPAT_OK` for 1527).

- **1519 zYtDlp CLI** — `--mode=all` covers 11 live calls, `SUMMARY passed=11/11`.
- **1520 zYtDlp Info** — metadata inspector for a Bilibili video.
- **1521 zYtDlp Formats** — format explorer, 15 formats (12 video-only + 3 audio-only), recommended `30080+30280`.
- **1522 zYtDlp Playlist** — batch/playlist expansion, `entries=3 sources=3/3`.
- **1523 zYtDlp Downloader** — downloads `mov_bbb.mp4` (788,493 bytes), zero-copy mmap preview of the MP4 `ftyp` header.
- **1524 zYtDlp Audio** — extracts a 161,108-byte MP3 from `mov_bbb.mp4`, mmap mapped.
- **1525 zYtDlp Thumbnail** — fetches and previews a 651,508-byte Bilibili JPEG (1920×1080).
- **1526 zYtDlp Subtitles** — reads a 13,298-byte Bilibili danmaku XML track and previews its text.
- **1527 zYtDlp DelphiCompat** — Delphi 37 Win64 console demo covering service info/health/lookup/download/audio/blob mmap, prints `DELPHI_COMPAT_OK`.

Screenshots are under `demos/pascal/screenshots/`. See `README.md` for the illustrated Chinese version.

## Author

**Lao Zhang** — independent developer, z-series open-source tools.
