# Third-Party Notices

Original code and documentation in zYtDlp-LF (`ytdlp_lf_service.py`, `src/ytdlplf/`, `clients/pascal/YtDlp.*.pas`, `demos/pascal/`, `scripts/`, `docs/`, `tests/`) are released under Apache-2.0; see `LICENSE`. The LingoFuse service/client skeleton follows the conventions of the author's earlier zTrafilatura-LF / zScrapling-LF / zCrawl-LF projects; the Pascal client and demos were adapted for yt-dlp.

## 1. Third-party source included in the repository

- **LingoFuse Pascal bindings `clients/pascal/lf/lingofuse_import.pas` and `clients/pascal/lf/lingofuse_helper.pas`** (also copied to `demos/pascal/Common/`): from the LingoFuse project, MIT license, Copyright (c) 2026 Lao Zhang. Unmodified; full license text in `LICENSES/lingofuse-MIT.txt`.
- **Demo code under `demos/pascal/`** is original work for this project.

## 2. Runtime dependency: yt-dlp (not bundled)

- **yt-dlp 2026.12.12** — Unlicense, Copyright (c) yt-dlp contributors, https://github.com/yt-dlp/yt-dlp. Installed by the user with `pip install -r requirements/worker-ytdlp.txt`; license text in `LICENSES/yt-dlp-Unlicense.txt`.
- **FFmpeg** (detected at runtime, not bundled): used for merging video+audio streams and extracting audio (mp3/m4a/aac/opus/wav/flac). Install separately and pass `ffmpeg_dir` in `config/service.local.json` or set `YTDLP_LF_FFMPEG`. FFmpeg is LGPL/GPL depending on build; this repository does not redistribute FFmpeg binaries.
- yt-dlp's transitive pip dependencies are installed from official PyPI distributions and are not bundled here.

## 3. Binaries and runtime not distributed in the repository

- **LingoFuse native runtime**: `LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`. They are copied from a local LingoFuse distribution into `deploy/`; they are not committed to Git. LingoFuse is MIT; mimalloc is MIT (https://github.com/microsoft/mimalloc).
- **LingoFuse Python binding**: the `lingofuse` package is imported from the local LingoFuse Python installation and is not bundled in this repository.
- **Pascal toolchain**: Lazarus and Free Pascal Compiler (GPL/LGPL with linking exception) and Delphi are not distributed here. Z core library units referenced through compiler configuration are not redistributed here either.

## 4. Test data

- Smoke tests and demos access public media and pages including `https://www.w3schools.com/html/mov_bbb.mp4`, `https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/360/Big_Buck_Bunny_360_10s_1MB.mp4`, `https://www.bilibili.com/video/BV1GJ411x7h7` and `https://www.bilibili.com/video/BV1kWUSzSETq`. No downloaded media is redistributed in this repository; screenshots show only small rendered previews, metadata excerpts or thumbnail images displayed by the demo applications.