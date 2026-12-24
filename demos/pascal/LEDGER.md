# zYtDlp-LF Demo Ledger

| # | Demo | 后端调用 | 结果 |
| --- | --- | --- | --- |
| 1519 | CLI | 全部 10 类接口（11 项） | `SUMMARY passed=11/11`, `DEMO_OK` |
| 1520 | Info | lookup | items=1 ok=1, `DEMO_OK` |
| 1521 | Formats | formats | 15/15 formats, 12 video, 3 audio, `DEMO_OK` |
| 1522 | Playlist | playlist | entries=3, sources=3/3, `DEMO_OK` |
| 1523 | Downloader | download + mmap | 788493 B, mapped=True, `DEMO_OK` |
| 1524 | Audio | audio mp3 + mmap | 161108 B MP3, mapped=True, `DEMO_OK` |
| 1525 | Thumbnail | thumbnail + preview | JPEG 651508 B, 1920x1080, `DEMO_OK` |
| 1526 | Subtitle | subtitles danmaku | XML 13298 B, `DEMO_OK` |
| 1527 | DelphiCompat | info health lookup download audio blob | `DELPHI_COMPAT_OK` |

All screenshots are real auto-run captures under `screenshots/`. JSON results and run logs stay in the Q-drive working copy (`YtDlpPascal_Demo\screenshots`).