# Source Data Notes

This folder holds small provenance notes for the project; it does not redistribute downloaded media.

## Upstream

- Project: yt-dlp
- Version tested: 2026.12.12
- License: Unlicense
- Repository: https://github.com/yt-dlp/yt-dlp
- Runtime helper: FFmpeg (detected locally, not redistributed)

## Public media used for real smoke and demo runs

- `https://www.w3schools.com/html/mov_bbb.mp4` — direct MP4 (788,493 bytes); used for download/audio/video mmap demos.
- `https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/360/Big_Buck_Bunny_360_10s_1MB.mp4` — batch playlist entry.
- `https://www.bilibili.com/video/BV1GJ411x7h7` — Bilibili video with DASH formats (15 formats / 12 video-only / 3 audio-only), thumbnail 651,508 bytes (1920x1080 JPEG), title `【官方 MV】Never Gonna Give You Up - Rick Astley`.
- `https://www.bilibili.com/video/BV1kWUSzSETq` — Bilibili video exposing a `danmaku` subtitle track (XML, 13,298 bytes).

## Evidence

- `tests/service_smoke.py`: 15 engine-level checks; recorded `ENGINE_SMOKE PASS passed=15/15`.
- `tests/lf_client_smoke.py`: 16 LingoFuse client checks; recorded `LF_SMOKE PASS passed=16/16`.
- Pascal client smoke: 15 checks; recorded `CLIENT_SMOKE 15/15`.
- Demo results and screenshots under `demos/pascal/screenshots/` and the Q-drive working copy `Binary/` (JSON results and run logs).