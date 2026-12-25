# zYtDlp-LF Pascal Demos

本目录是 zYtDlp-LF 的 Pascal 演示集合：**8 个 Lazarus/FPC Demo（1519–1526）+ 1 个 Delphi 轻量兼容 Demo（1527）**。全部通过 Pascal 客户端、LingoFuse IPC 调用真实 yt-dlp 2026.12.12 + FFmpeg 后端，不使用模拟数据。

## 演示一览

- **1519 zYtDlp CLI**：命令行工作台，`--mode=all` 一次覆盖 info、health、lookup（直链+B站）、formats、playlist 批量、download、audio、thumbnail、subtitles、零拷贝 Blob 共 11 项真实调用，`SUMMARY passed=11/11`。
- **1520 zYtDlp Info**：视频元数据检查器，读取标题、时长、作者、播放量、缩略图、格式数量与字幕轨道，展示 JSON 元数据。
- **1521 zYtDlp Formats**：格式浏览器，按全部/仅视频/仅音频/合并流/≤720P 筛选 DASH/HLS 格式，并显示推荐组合与默认格式。
- **1522 zYtDlp Playlist**：播放列表/批量条目展开器，一次提交 3 个 URL 并列出标题、时长、来源站点与链接。
- **1523 zYtDlp Downloader**：视频下载台，可选最佳画质/720P/1080P/仅合并流，输出文件大小、SHA-256 与零拷贝 mmap 预览（MP4 `ftyp` 魔数）。
- **1524 zYtDlp Audio**：音频提取器，支持 MP3/M4A/AAC/Opus/WAV/FLAC 与音质设置，显示转码结果与 mmap 映射。
- **1525 zYtDlp Thumbnail**：封面前瞻，抓取 B 站缩略图并在 TImage 中直接预览（1920×1080 JPEG）。
- **1526 zYtDlp Subtitle**：字幕/弹幕提取器，读取视频字幕轨道与 B 站弹幕 XML，或直接抓取 VTT/SRT/ASS 字幕链接并预览文本。
- **1527 zYtDlp DelphiCompat**：Delphi 37 Win64 兼容示例，覆盖 EnsureService、Info、Health、Lookup、Download、Audio 与 BlobView，输出 `DELPHI_COMPAT_OK`；主力 Demo 仍为 Lazarus/FPC。

## 图形 Demo 用法

双击对应可执行文件即可交互使用。所有图形 Demo 均支持自动运行模式：

```powershell
_1520_zYtDlp_Info.exe --auto --base=<repo-dir>
_1521_zYtDlp_Formats.exe --auto --base=<repo-dir> --filter=0
_1522_zYtDlp_Playlist.exe --auto --base=<repo-dir>
_1523_zYtDlp_Downloader.exe --auto --base=<repo-dir>
_1524_zYtDlp_Audio.exe --auto --base=<repo-dir>
_1525_zYtDlp_Thumbnail.exe --auto --base=<repo-dir>
_1526_zYtDlp_Subtitle.exe --auto --base=<repo-dir>
```

通用选项：`--base=<服务仓库目录>`、`--json=<result.json>`、`--log=<run.log>`、`--shot=<screen.png>`、`--url=<url>`、`--filter=<0-4>`、`--name=<输出名>`、`--afmt=<0-5>`、`--quality=<kbps>`、`--max=<0-2>`、`--lang=<all|zh|en>`。自动模式完成后写入结果 JSON、运行日志并截取窗口 PNG，日志末尾有 `DEMO_OK`。

## 命令行 Demo 用法

```powershell
_1519_zYtDlp_CLI.exe --mode=all --base=<repo-dir> --json=result.json --log=run.log
_1519_zYtDlp_CLI.exe --mode=lookup --url=https://www.bilibili.com/video/BV1GJ411x7h7
_1519_zYtDlp_CLI.exe --mode=download --url=https://www.w3schools.com/html/mov_bbb.mp4
```

## 构建

在演示目录执行 `powershell -File build_q_demo.ps1`，会用 lazbuild 编译 1519–1526，并在检测到 Delphi 37 时用 dcc64 编译 1527。公共单元 `YtDlp.*.pas` 与 `lingofuse_*.pas` 位于 `Common\`，由仓库 `clients\pascal\` 同步生成；Z 核心单元暂存在 `Temp\zcore\`，不随仓库提交。

## 本次实跑记录

2026-12-25 编译并运行：1519 CLI `SUMMARY passed=11/11`，1520–1526 七个图形 Demo 全部退出码 0 且日志 `DEMO_OK`，1527 Delphi 兼容 Demo 退出码 0 且输出 `DELPHI_COMPAT_OK`。截图位于 `screenshots\`，结果与日志位于 Q 盘工作副本的 `screenshots\`。


## 2026-12-25 补充实际应用 Demo（1585–1588，实跑与截图）

本次全部新增 Demo 均按知识库 UI 刚性红线用 `.lfm` + `.pas` 成对实现（`{$R *.lfm}`、`Application.Scaled := False`、正文 `Font.Height = -16`），全部经 `lazbuild` 编译并通过 `--auto` 实跑，日志末尾 `DEMO_OK`；截图为真实窗口 PNG（归档在 `screenshots\`），业务导出文件写在 Q 盘工作副本的 `Binary\`。

- **1585 `_1585_zYtDlp_ArchiveManifest`** — 视频归档清单：真实 B 站视频元信息与格式清单；实跑：《【官方 MV】Never Gon》索尼音乐中国，时长 3:32，格式 15 个；截图 `screenshots\1585_zYtDlp_ArchiveManifest.png`。
- **1586 `_1586_zYtDlp_DanmakuDigest`** — 弹幕摘要：抓取并解析 1200 条弹幕样本；实跑：弹幕 1200 条，抽样 10 条，导出 danmaku_digest.txt；截图 `screenshots\1586_zYtDlp_DanmakuDigest.png`。
- **1587 `_1587_zYtDlp_QualityPlanner`** — 画质规划器：按 ≤1080p 选择视频+音频并估体积；实跑：推荐 30080+30280，≤1080p，预计 71.7 MB，共 15 个格式；截图 `screenshots\1587_zYtDlp_QualityPlanner.png`。
- **1588 `_1588_zYtDlp_AudioPlanner`** — 音轨规划器：挑选最佳 m4a 音轨并估算体积；实跑：最佳音轨 30280 m4a 204kbps 约 5.2 MB，共 3 条；截图 `screenshots\1588_zYtDlp_AudioPlanner.png`。

常用运行方式（示例）：

```powershell
.\Binary\_1585_zYtDlp_ArchiveManifest.exe --auto --base=<demo-dir> --json=result.json --log=run.log --shot=screen.png
```

每个新增 GUI Demo 都接受 `--auto --base=<demo-dir> --json=<result.json> --log=<run.log> --shot=<screen.png>`，并支持 `--url=` / `--input1=` / `--extra=` / `--input2=` 覆盖默认输入；默认值均指向可访问的真实公开站点，可直接点击窗口按钮复跑。
