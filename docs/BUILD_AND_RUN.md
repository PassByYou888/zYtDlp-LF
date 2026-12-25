# Build and Run

## 1. Python worker environment

Create a virtual environment and install yt-dlp 2026.12.12:

```powershell
python -m venv <env-dir>
<env-dir>\Scripts\python.exe -m pip install -r requirements\worker-ytdlp.txt
```

FFmpeg is required for merging video+audio and for audio extraction. Install FFmpeg separately and point the service at its folder in `config\service.local.json`:

```json
{
  "ffmpeg_dir": "<ffmpeg-bin-directory>",
  "python_candidates": ["<env-dir>\Scripts\python.exe"]
}
```

`config\service.local.json` is local-only and not committed. The service process uses the system Python (with the `lingofuse` Python package available); worker jobs are spawned with the worker interpreter found from `YTDLP_LF_PYTHON`, `service.local.json` candidates, a repo-local venv, or `sys.executable`. `YTDLP_LF_FFMPEG` overrides the FFmpeg directory.

## 2. Start the service

```powershell
python ytdlp_lf_service.py
python ytdlp_lf_service.py --info
```

Optional background start on Windows:

```powershell
.\scripts\start_service.ps1 -Python "<python-exe>"
```

The service prints its App `YtDlp`, endpoint `ipc:ytdlp`, backend version and spool directory in `--info` mode. Logs are written under `logs\`.

## 3. Smoke tests

Engine-level smoke (spawns the U-drive worker interpreter directly):

```powershell
python tests\service_smoke.py
```

Expected: `ENGINE_SMOKE PASS passed=15/15`.

LingoFuse end-to-end smoke:

```powershell
python tests\lf_client_smoke.py ipc:ytdlp
```

Expected: `LF_SMOKE PASS passed=16/16`.

## 4. Build the Pascal demos

Requirements: FPC 3.2.2 and Lazarus with LCL. The complete Z core library is bundled in the repository at `demos\pascal\zcore`. For the optional Delphi demo, Delphi 37 Win64 (`dcc64`) must be installed.

```powershell
powershell -File demos\pascal\build_demo.ps1
```

The script builds eight Lazarus/FPC projects (1519-1526) with `lazbuild`, then builds the Delphi compatibility demo (1527) when `dcc64` is found. Output executables go to `demos\pascal\Binary\`; DLLs from `deploy\` are copied there too.

## 5. Run the demos

CLI:

```powershell
demos\pascal\Binary\_1519_zYtDlp_CLI.exe --mode=all --json=result.json --log=run.log
```

GUI auto mode (the `--base` option points at the service repo if executables are elsewhere):

```powershell
demos\pascal\Binary\_1520_zYtDlp_Info.exe --auto --base=<repo-dir>
demos\pascal\Binary\_1521_zYtDlp_Formats.exe --auto --base=<repo-dir> --filter=0
demos\pascal\Binary\_1522_zYtDlp_Playlist.exe --auto --base=<repo-dir>
demos\pascal\Binary\_1523_zYtDlp_Downloader.exe --auto --base=<repo-dir>
demos\pascal\Binary\_1524_zYtDlp_Audio.exe --auto --base=<repo-dir>
demos\pascal\Binary\_1525_zYtDlp_Thumbnail.exe --auto --base=<repo-dir>
demos\pascal\Binary\_1526_zYtDlp_Subtitle.exe --auto --base=<repo-dir>
```

Delphi compatibility:

```powershell
demos\pascal\Binary\zYtDlp_Compat.exe <repo-dir>
```

Common options: `--base=<repo-dir>`, `--json=<result.json>`, `--log=<run.log>`, `--shot=<screen.png>`, `--url=<url>`, `--filter=<0-4>`, `--name=<output-base>`, `--afmt=<0-5>`, `--quality=<kbps>`, `--max=<0-2>`, `--lang=<all|zh|en>`.

## Notes

- The Pascal service manager can start `ytdlp_lf_service.py` automatically; pass `--base=<repo-dir>` if the executable is far from the repository.
- Downloaded media and summaries live under `spool\`; the service removes stale files after 24 hours. Smoke/demo runs write real media files there.
- Running new GUI executables directly from a network share can trigger Windows security prompts; copy `Binary\` to a local folder first if needed.
- Only public test media is used in smoke and demos (see `source-data\README.md`).