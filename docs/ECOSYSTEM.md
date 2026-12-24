# Ecosystem Notes

zYtDlp-LF is the fourth entry in the author's z-series of crawler / media-extraction bridges. The goal is consistent: wrap a best-in-class Python crawler or media tool behind a language-neutral LingoFuse JSON v1 service, then ship a first-class Pascal client and a broad demo matrix, so future language bindings (30+ planned) only need to speak the same protocol.

## Position in the z-series

| Project | Upstream | Focus | Endpoint |
| --- | --- | --- | --- |
| zCrawl-LF | crawl4ai | browser crawling | `ipc:zcrawl` |
| zScrapling-LF | Scrapling | adaptive scraping | `ipc:scrapling` |
| zTrafilatura-LF | trafilatura 2.4.0 | article text | `ipc:trafilatura` |
| **zYtDlp-LF** | **yt-dlp 2026.12.12** | **video/audio media** | **`ipc:ytdlp`** |

## Upstream

- yt-dlp (Unlicense, https://github.com/yt-dlp/yt-dlp) is the community-maintained fork of youtube-dl and supports thousands of sites. Version tested here: 2026.12.12.
- FFmpeg is used as an external runtime helper for muxing and transcoding; it is not bundled.

## Design choices

- **Local temp workdir, then copy to spool**: all yt-dlp/FFmpeg work happens in a local temp directory to avoid FFmpeg `file:` output issues on SMB shares; final files are copied into the spool directory with `dl_<job>_<name>` names and returned with size and SHA-256.
- **Zero-copy summaries**: `save_blob=true` writes JSON/text summaries to spool for mapping with `TYtDlpBlobView`; binary media files can be mapped directly by path.
- **Protocol first**: the JSON envelope is language-neutral; Pascal is the first client, not the only one.
- **Real media only**: smoke tests and demos use public direct MP4 files and public Bilibili videos; no mock data.