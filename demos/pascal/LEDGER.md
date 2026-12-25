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

## 补充 Demo 验收（2026-12-25，1585–1588）

- **1585 ArchiveManifest**：视频归档清单：真实 B 站视频元信息与格式清单；实跑结果：《【官方 MV】Never Gon》索尼音乐中国，时长 3:32，格式 15 个；`DEMO_OK`；截图 `screenshots\1585_zYtDlp_ArchiveManifest.png`。
- **1586 DanmakuDigest**：弹幕摘要：抓取并解析 1200 条弹幕样本；实跑结果：弹幕 1200 条，抽样 10 条，导出 danmaku_digest.txt；`DEMO_OK`；截图 `screenshots\1586_zYtDlp_DanmakuDigest.png`。
- **1587 QualityPlanner**：画质规划器：按 ≤1080p 选择视频+音频并估体积；实跑结果：推荐 30080+30280，≤1080p，预计 71.7 MB，共 15 个格式；`DEMO_OK`；截图 `screenshots\1587_zYtDlp_QualityPlanner.png`。
- **1588 AudioPlanner**：音轨规划器：挑选最佳 m4a 音轨并估算体积；实跑结果：最佳音轨 30280 m4a 204kbps 约 5.2 MB，共 3 条；`DEMO_OK`；截图 `screenshots\1588_zYtDlp_AudioPlanner.png`。

新增 GUI 均为 `.lfm` + `.pas` 成对实现并通过实机复验，源码与截图已同步到 `demos\pascal\`；Q 盘工作副本保留各自的 `result.json` 与 `run.log`。
