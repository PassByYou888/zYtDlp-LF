# zYtDlp-LF

> **Z 系开源项目导航**：本项目属于 Z 系开源生态。项目入口 [zpascal.net](https://zpascal.net) · 能力与下载总览 [zpascal.net](https://zpascal.net/) · 桌面工作台 [Z-Studio](https://zpascal.net/zstudio.html) · 开源主页 [GitHub @PassByYou888](https://github.com/PassByYou888) · 问题反馈 [Issues](https://github.com/PassByYou888/zYtDlp-LF/issues)

> 中文版：[README.md](README.md) | English version: [README_en.md](README_en.md)

把 **yt-dlp 2026.12.12** 的视频/音频解析与下载能力，通过 **LingoFuse** 接入 **Pascal** 的多语言接口工程：服务端固定为 LingoFuse JSON v1 协议（App `YtDlp`，端点 `ipc:ytdlp`），今天只有 Pascal 客户端，未来可按同一协议接入 30 多种语言。

## 能做什么

- 视频元数据：`ytdlp.lookup` 读取标题、时长、作者、播放量、格式数量、缩略图与字幕轨道，支持单 URL 或最多 20 个 URL。
- 格式枚举：`ytdlp.formats` 列出 DASH/HLS/直链格式，可按仅视频、仅音频、合并流、最小/最大高度筛选，并给出默认与推荐格式组合。
- 播放列表与批量：`ytdlp.playlist` 展开播放列表或批量 URL，返回逐条标题、时长、来源站点与链接。
- 视频下载：`ytdlp.download` 调用 yt-dlp + FFmpeg 下载/合并，可指定格式、输出名、最大体积、合并容器、同时写缩略图或字幕。
- 音频提取：`ytdlp.audio` 支持 mp3、m4a、aac、opus、wav、flac 与音质设置。
- 缩略图：`ytdlp.thumbnail` 抓取 1–10 张缩略图并返回字节数、SHA-256 与路径。
- 字幕/弹幕：`ytdlp.subtitles` 读取视频字幕轨道（含 B 站 `danmaku` XML），或直接抓取 VTT/SRT/ASS 字幕链接并返回文本预览。
- 搜索：`ytdlp.search` 支持 ytsearch、bilisearch、soundcloudsearch 等前缀。
- 零拷贝大结果：`save_blob=true` 时服务端把摘要写到 spool 文件并返回路径、大小、SHA-256；Pascal 端用 `CreateFileMapping + MapViewOfFile` 只读映射，不经过 LingoFuse 复制整份内容；下载的媒体文件也可直接按路径映射。
- Pascal 客户端：`clients\pascal\` 下 7 个单元，支持 Delphi 与 FPC/Lazarus；服务管理器可自动查找并拉起 `ytdlp_lf_service.py`。

## 快速开始

1. 准备 Python 虚拟环境并安装 yt-dlp 2026.12.12：

```powershell
python -m venv <env-dir>
<env-dir>\Scripts\python.exe -m pip install -r requirements\worker-ytdlp.txt
```

2. 准备 FFmpeg，并在 `config\service.local.json` 写入本机 worker Python 与 FFmpeg 目录（该文件不提交）：

```json
{
  "ffmpeg_dir": "<ffmpeg-bin-directory>",
  "python_candidates": ["<env-dir>\Scripts\python.exe"]
}
```

3. 在仓库根目录启动服务：

```powershell
python ytdlp_lf_service.py
python ytdlp_lf_service.py --info
```

4. 运行服务冒烟测试：

```powershell
python tests\lf_client_smoke.py ipc:ytdlp
```

5. 编译并运行 Pascal Demo（源码在 `demos\pascal\`）：

```powershell
$env:Z_CORE_DIR = '<zcore-dir>'
powershell -File demos\pascal\build_demo.ps1
demos\pascal\Binary\_1519_zYtDlp_CLI.exe --mode=all --base=<repo-dir> --json=result.json --log=run.log
demos\pascal\Binary\_1520_zYtDlp_Info.exe --auto --base=<repo-dir>
```

## 服务 API 摘要

请求为 LingoFuse call：`app=YtDlp`，API 名如 `ytdlp.lookup`，参数是 JSON 对象；响应统一为 `{ "ok": true, "v": 1, "api": "...", "data": {...}, "meta": {...} }`，失败为 `{ "ok": false, "v": 1, "error": {"code":"...","message":"...","detail":"..."} }`。

- `ytdlp.info`：服务名、版本、App、端点、后端版本、FFmpeg 目录、spool 目录与并发上限。
- `ytdlp.health`：`status`、`backend_ready`、`ffmpeg_available`、`active_jobs`、`jobs_total`、`jobs_ok`、`jobs_failed`、`uptime_s`。
- `ytdlp.ping`：返回 `{pong:true, ts}`。
- `ytdlp.lookup`：`{url | urls[], flat_playlist?, max_items?, save_blob?, blob_format?}`。
- `ytdlp.formats`：`{url | urls[], video_only?, audio_only?, combined?, min_height?, max_height?, limit?}`。
- `ytdlp.playlist`：`{url | urls[], flat_playlist?, playlist_items?, max_items?}`。
- `ytdlp.download`：`{url, format?, output_name?, max_filesize?, merge_output_format?, write_thumbnail?, write_subtitles?, sub_langs?, sub_format?}`。
- `ytdlp.audio`：`{url, audio_format?, audio_quality?, format?, output_name?}`。
- `ytdlp.thumbnail`：`{url | urls[], max_thumbnails?, download?}`。
- `ytdlp.subtitles`：`{url | urls[] | subtitle_url, langs?, auto?, format?, download?}`。
- `ytdlp.search`：`{query, prefix?, limit?}`。
- `ytdlp.bye`、`ytdlp.shutdown`：客户端告别与服务正常退出。

错误码：`BAD_REQUEST`、`INVALID_URL`、`INVALID_RULE`、`BACKEND_UNAVAILABLE`、`JOB_TIMEOUT`、`JOB_FAILED`、`TOO_MANY_URLS`、`BUSY`、`INTERNAL`。完整字段与示例见 `docs\API.md`。

## 仓库结构

- `ytdlp_lf_service.py`：LingoFuse 服务入口（App `YtDlp`）。
- `src\ytdlplf\`：`config.py`、`proto.py`、`rules.py`、`worker.py`（yt-dlp 子进程）、`engine.py`（任务队列、信号量并发、超时、spool 清理与 blob）、`lfbridge.py`。
- `clients\pascal\`：`YtDlp.Types`、`YtDlp.Json`、`YtDlp.Protocol`、`YtDlp.Client`、`YtDlp.Blob`、`YtDlp.Service.Manager`、`YtDlp.Facade` 与 `lf\` 绑定。
- `demos\pascal\`：12 个 Lazarus/FPC Demo（1519–1526、1585–1588）、1 个 Delphi 兼容示例（1527）、共享 Demo Kit、实跑截图与说明。
- `docs\`：`API.md`、`PASCAL_CLIENT.md`、`BUILD_AND_RUN.md`、`ECOSYSTEM.md`。
- `tests\service_smoke.py`（15 项引擎冒烟）、`tests\lf_client_smoke.py`（16 项 LingoFuse 端到端冒烟）。
- `scripts\start_service.ps1`、`source-data\`、`requirements\`、`LICENSES\`、`THIRD_PARTY_NOTICES.md`、`LICENSE`、`llms.txt`。

## 依赖关系

- Python 运行时依赖：`yt-dlp==2026.12.12`（Unlicense）及其 pip 依赖；不依赖模型权重或 GPU。
- 外部运行时：FFmpeg（用于音视频合并与音频转码，不随仓库分发）。
- LingoFuse：Python 侧从本机已安装的 `lingofuse` 包导入绑定（MIT，不随仓库分发）；原生侧使用 `deploy\` 中四个 DLL（不随 Git 分发）；Pascal 侧使用 `clients\pascal\lf\lingofuse_import.pas` 与 `lingofuse_helper.pas`（MIT，未修改）。
- Pascal 编译依赖：FPC 3.2.2、Lazarus LCL（1520–1526）、Delphi 37 Win64（可选，仅 1527）、Z 核心单元（`Z.Core` 等，来自本机核心库，不随仓库分发）。
- 参考项目：zTrafilatura-LF（服务端骨架、Pascal 客户端单元与 Demo 布局）、zScrapling-LF、zCrawl-LF；上游 yt-dlp 2026.12.12（https://github.com/yt-dlp/yt-dlp）。

## 技术体系构成

- **S07 跨语言 RPC 与分布式系统**：LingoFuse 服务（App `YtDlp`，端点 `ipc:ytdlp`）、JSON envelope v1 协议、Pascal 客户端 7 单元、服务自动拉起管理与零拷贝 Blob 映射。
- **媒体抓取与转码管线**：yt-dlp 子进程 worker、本地临时目录下载/合并后复制到 spool、FFmpeg 音视频处理、多 URL 批量、并发信号量与任务超时、文件 SHA-256 校验。

## 代码量统计

只统计仓库内源码文件（排除 `Binary`、`Temp`、`logs`、`deploy`、`spool`、`__pycache__`、配置文件、文档与图片）。统计口径：物理行数；代码行排除空行与纯注释行。

- 共 54 个代码文件，20,465 物理行，17,454 代码行。
- Pascal：35 个文件，17,948 物理行，15,271 代码行（客户端 7 单元、LingoFuse 绑定 2 单元、Demo 1519–1527、`YtDlpDemo.Kit` 与 `demos\pascal\Common` 库副本）。
- Python：10 个文件，2,412 物理行，2,090 代码行（服务入口、`src\ytdlplf\*`、`tests\*`）。
- PowerShell：2 个文件，105 物理行，93 代码行（`scripts\start_service.ps1`、`demos\pascal\build_demo.ps1`）。
- Lazarus 窗体：7 个文件，1,066 物理行（1520–1526 的 `.lfm`）。

## Demo 与真实截图

Demo 编号沿用 z 系列 Q 盘约定。主力为 8 个 Lazarus/FPC Demo（1519–1526），另附 1 个 Delphi 兼容示例（1527）。全部使用真实 yt-dlp 2026.12.12 + FFmpeg 后端与真实公开媒体运行，日志均出现 `DEMO_OK`。

**1519 zYtDlp CLI**：命令行工作台，`--mode=all` 覆盖 info、health、lookup（直链+B站）、formats、playlist、download、audio、thumbnail、subtitles、零拷贝 Blob 共 11 项，`SUMMARY passed=11/11`。

**1520 zYtDlp Info**：视频元数据检查器，读取 B 站视频标题、时长、格式数量与缩略图信息。

![zYtDlp Info 1520](demos/pascal/screenshots/1520_zYtDlp_Info.png)

**1521 zYtDlp Formats**：格式浏览器，列出 15 个格式（12 视频流 + 3 音频流），推荐 `30080+30280`。

![zYtDlp Formats 1521](demos/pascal/screenshots/1521_zYtDlp_Formats.png)

**1522 zYtDlp Playlist**：播放列表/批量条目展开器，一次提交 3 个 URL，返回 `entries=3 sources=3/3`。

![zYtDlp Playlist 1522](demos/pascal/screenshots/1522_zYtDlp_Playlist.png)

**1523 zYtDlp Downloader**：视频下载台，下载 `mov_bbb.mp4` 788,493 字节并零拷贝 mmap 映射，展示 MP4 `ftyp` 魔数十六进制。

![zYtDlp Downloader 1523](demos/pascal/screenshots/1523_zYtDlp_Downloader.png)

**1524 zYtDlp Audio**：音频提取器，把 `mov_bbb.mp4` 音轨转成 161,108 字节 MP3 并 mmap 映射。

![zYtDlp Audio 1524](demos/pascal/screenshots/1524_zYtDlp_Audio.png)

**1525 zYtDlp Thumbnail**：封面前瞻，抓取 B 站 651,508 字节缩略图并在界面中预览 1920×1080 图像。

![zYtDlp Thumbnail 1525](demos/pascal/screenshots/1525_zYtDlp_Thumbnail.png)

**1526 zYtDlp Subtitle**：字幕/弹幕提取器，读取 B 站弹幕轨道 13,298 字节 XML 并展示文本预览。

![zYtDlp Subtitle 1526](demos/pascal/screenshots/1526_zYtDlp_Subtitle.png)

**1527 zYtDlp DelphiCompat**：Delphi 37 Win64 兼容示例，覆盖 EnsureService、Info、Health、Lookup、Download、Audio 与文件 mmap，输出 `DELPHI_COMPAT_OK`。

## 关于作者

**老张（Lao Zhang）** — 独立开发者，z 系列开源工具。
