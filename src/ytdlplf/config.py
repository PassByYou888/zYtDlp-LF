# -*- coding: utf-8 -*-
"""Configuration for the zYtDlp-LF service (App "YtDlp", endpoint ipc:ytdlp)."""

from __future__ import annotations

import json
import os
import shutil
import sys
from typing import Any, Dict, List, Optional

SERVICE_APP_NAME = "YtDlp"
SERVICE_DESCRIPTION = "zYtDlp-LF media extraction and download service (yt-dlp backend)"
DEFAULT_ENDPOINT = "ipc:ytdlp"
DEFAULT_VERSION = "0.1.0"

API_INFO = "ytdlp.info"
API_HEALTH = "ytdlp.health"
API_PING = "ytdlp.ping"
API_BYE = "ytdlp.bye"
API_SHUTDOWN = "ytdlp.shutdown"
API_LOOKUP = "ytdlp.lookup"
API_FORMATS = "ytdlp.formats"
API_PLAYLIST = "ytdlp.playlist"
API_DOWNLOAD = "ytdlp.download"
API_AUDIO = "ytdlp.audio"
API_THUMBNAIL = "ytdlp.thumbnail"
API_SUBTITLES = "ytdlp.subtitles"
API_SEARCH = "ytdlp.search"

ALL_APIS = (
    API_INFO,
    API_HEALTH,
    API_PING,
    API_BYE,
    API_SHUTDOWN,
    API_LOOKUP,
    API_FORMATS,
    API_PLAYLIST,
    API_DOWNLOAD,
    API_AUDIO,
    API_THUMBNAIL,
    API_SUBTITLES,
    API_SEARCH,
)


def _find_root() -> str:
    """Repository root = directory that contains this src/ package."""
    here = os.path.dirname(os.path.abspath(__file__))
    return os.path.dirname(os.path.dirname(here))


def default_config() -> Dict[str, Any]:
    return {
        "app": SERVICE_APP_NAME,
        "endpoint": DEFAULT_ENDPOINT,
        "version": DEFAULT_VERSION,
        "spool_dir": "",
        "max_parallel": 3,
        "job_timeout_s": 120,
        "user_agent": "zYtDlp-LF/0.1 (+https://github.com/PassByYou888/zYtDlp-LF)",
        "ffmpeg_dir": "",
        "log_dir": "",
        "python_candidates": [],
    }


def load_config(path: Optional[str] = None) -> Dict[str, Any]:
    cfg = default_config()
    root = _find_root()
    cfg["root"] = root
    cand = path or os.environ.get("YTDLP_LF_CONFIG") or os.path.join(root, "config", "service.json")
    if cand and os.path.isfile(cand):
        with open(cand, "r", encoding="utf-8-sig") as f:
            data = json.load(f)
        if isinstance(data, dict):
            cfg.update(data)
    # Local untracked override (machine-specific paths never enter the repository).
    local = os.path.join(root, "config", "service.local.json")
    if os.path.isfile(local):
        try:
            with open(local, "r", encoding="utf-8-sig") as f:
                data = json.load(f)
            if isinstance(data, dict):
                cfg.update(data)
        except Exception:  # noqa: BLE001
            pass
    log_dir = cfg.get("log_dir") or os.path.join(root, "logs")
    cfg["log_dir"] = log_dir
    spool = cfg.get("spool_dir") or os.path.join(root, "spool")
    cfg["spool_dir"] = spool
    return cfg


def ensure_lingofuse_importable() -> str:
    """Put deploy/ on the DLL search path and return the directory used."""
    root = _find_root()
    deploy = os.path.join(root, "deploy")
    if os.name == "nt" and os.path.isdir(deploy):
        try:
            os.add_dll_directory(deploy)
        except Exception:  # noqa: BLE001
            pass
        os.environ["PATH"] = deploy + os.pathsep + os.environ.get("PATH", "")
    return deploy


def find_worker_python(cfg: Dict[str, Any]) -> str:
    """Locate a Python interpreter that can import yt_dlp.

    Priority: YTDLP_LF_PYTHON env -> configured candidates -> repo envs ->
    current interpreter.
    """
    def works(exe: str) -> bool:
        if not exe or not os.path.isfile(exe):
            return False
        try:
            import subprocess

            r = subprocess.run(
                [exe, "-c", "import yt_dlp,sys;sys.stdout.write(yt_dlp.version.__version__)"],
                capture_output=True,
                text=True,
                timeout=25,
                env=dict(os.environ, PYTHONIOENCODING="utf-8"),
            )
            return r.returncode == 0 and bool(r.stdout.strip())
        except Exception:  # noqa: BLE001
            return False

    env_exe = os.environ.get("YTDLP_LF_PYTHON", "").strip()
    candidates: List[str] = []
    if env_exe:
        candidates.append(env_exe)
    for extra in cfg.get("python_candidates") or []:
        if isinstance(extra, str) and extra:
            candidates.append(extra if os.path.isabs(extra) else os.path.join(cfg.get("root") or _find_root(), extra))
    root = cfg.get("root") or _find_root()
    for rel in ("envs/ytdlp/Scripts/python.exe", "envs/ytdlp/bin/python", "envs/ytdlp/bin/python3"):
        candidates.append(os.path.join(root, rel))
    candidates.append(sys.executable)
    for exe in candidates:
        if works(exe):
            return exe
    return ""


def _is_ffmpeg_dir(d: str) -> bool:
    if not d or not os.path.isdir(d):
        return False
    exe = "ffmpeg.exe" if os.name == "nt" else "ffmpeg"
    return os.path.isfile(os.path.join(d, exe))


def find_ffmpeg_dir(cfg: Dict[str, Any]) -> str:
    """Locate a directory containing ffmpeg/ffprobe; empty string when unavailable."""
    env_dir = os.environ.get("YTDLP_LF_FFMPEG", "").strip()
    if env_dir:
        if _is_ffmpeg_dir(env_dir):
            return env_dir
        exe = shutil.which("ffmpeg", path=env_dir)
        if exe:
            return os.path.dirname(exe)
    cfg_dir = str(cfg.get("ffmpeg_dir") or "").strip()
    if cfg_dir and _is_ffmpeg_dir(cfg_dir):
        return cfg_dir
    exe = shutil.which("ffmpeg")
    if exe:
        return os.path.dirname(exe)
    root = cfg.get("root") or _find_root()
    for rel in ("tools/ffmpeg", "deploy/ffmpeg"):
        p = os.path.join(root, rel)
        if _is_ffmpeg_dir(p):
            return p
    return ""