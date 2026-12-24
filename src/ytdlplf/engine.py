# -*- coding: utf-8 -*-
"""zYtDlp-LF engine: runs yt-dlp jobs in isolated worker processes."""

from __future__ import annotations

import hashlib
import json
import os
import shutil
import subprocess
import threading
import time
import uuid
from typing import Any, Dict, List

from . import __version__, config, proto, rules


class YtDlpEngine:
    def __init__(self, cfg: Dict[str, Any], logger=None) -> None:
        self.cfg = cfg
        self.root = cfg.get("root") or config._find_root()
        self.spool_dir = cfg.get("spool_dir") or os.path.join(self.root, "spool")
        os.makedirs(self.spool_dir, exist_ok=True)
        self.log = logger or (lambda msg: print(msg, flush=True))
        self.started_at = time.time()
        self._stats_lock = threading.Lock()
        self._job_seq = 0
        self._jobs_total = 0
        self._jobs_ok = 0
        self._jobs_failed = 0
        self._active = 0
        self._sem = threading.BoundedSemaphore(max(1, int(cfg.get("max_parallel", 3))))
        self._python = ""
        self._python_lock = threading.Lock()
        self._backend_ver = ""
        self.cfg["_ffmpeg_dir"] = config.find_ffmpeg_dir(cfg)
        self._ffmpeg_dir = self.cfg["_ffmpeg_dir"]
        self._clean_old_spool()

    # ------------------------------------------------------------- helpers
    def _clean_old_spool(self) -> None:
        try:
            cutoff = time.time() - 24 * 3600
            for name in os.listdir(self.spool_dir):
                p = os.path.join(self.spool_dir, name)
                try:
                    if os.path.isfile(p) and os.path.getmtime(p) < cutoff:
                        os.remove(p)
                except Exception:  # noqa: BLE001
                    pass
        except Exception:  # noqa: BLE001
            pass

    def _worker_python(self) -> str:
        with self._python_lock:
            if not self._python:
                self._python = config.find_worker_python(self.cfg)
            return self._python

    def _backend_version(self) -> str:
        if self._backend_ver:
            return self._backend_ver
        py = self._worker_python()
        if not py:
            self._backend_ver = "unavailable"
            return self._backend_ver
        try:
            r = subprocess.run(
                [py, "-c", "import yt_dlp;print(yt_dlp.version.__version__)"],
                capture_output=True,
                text=True,
                timeout=30,
            )
            self._backend_ver = (r.stdout or "").strip() or "unknown"
        except Exception:  # noqa: BLE001
            self._backend_ver = "unknown"
        return self._backend_ver

    def _next_job_id(self) -> str:
        with self._stats_lock:
            self._job_seq += 1
            return "j%06d_%s" % (self._job_seq, uuid.uuid4().hex[:8])

    def _make_blob(self, data: bytes, suffix: str, mime: str) -> Dict[str, Any]:
        name = "blob_%s%s" % (uuid.uuid4().hex[:12], suffix)
        path = os.path.join(self.spool_dir, name)
        with open(path, "wb") as f:
            f.write(data)
        return {
            "path": path,
            "name": name,
            "size": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
            "mime": mime,
        }

    # ------------------------------------------------------------- public API
    def info(self) -> Dict[str, Any]:
        return {
            "service": "zYtDlp-LF",
            "version": __version__,
            "app": self.cfg.get("app") or config.SERVICE_APP_NAME,
            "endpoint": self.cfg.get("endpoint") or config.DEFAULT_ENDPOINT,
            "backend": "yt-dlp",
            "backend_version": self._backend_version(),
            "python": self._worker_python(),
            "ffmpeg_dir": self._ffmpeg_dir,
            "ffmpeg_available": bool(self._ffmpeg_dir),
            "apis": list(config.ALL_APIS),
            "modes": list(rules.MODES),
            "max_parallel": int(self.cfg.get("max_parallel", 3)),
            "spool_dir": self.spool_dir,
        }

    def health(self) -> Dict[str, Any]:
        with self._stats_lock:
            active = self._active
            total = self._jobs_total
            ok = self._jobs_ok
            failed = self._jobs_failed
        py = self._worker_python()
        return {
            "status": "ready" if py else "degraded",
            "backend_ready": bool(py),
            "ffmpeg_available": bool(self._ffmpeg_dir),
            "active_jobs": active,
            "jobs_total": total,
            "jobs_ok": ok,
            "jobs_failed": failed,
            "uptime_s": round(time.time() - self.started_at, 1),
        }

    def ping(self) -> Dict[str, Any]:
        return {"pong": True, "service": "zYtDlp-LF", "version": __version__}

    def lookup(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("lookup", params)

    def playlist(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("playlist", params)

    def formats(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("formats", params)

    def download(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("download", params)

    def audio(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("audio", params)

    def thumbnail(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("thumbnail", params)

    def subtitles(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("subtitles", params)

    def search(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("search", params)

    # ------------------------------------------------------------- job runner
    def _run(self, mode: str, params: Dict[str, Any]) -> Dict[str, Any]:
        py = self._worker_python()
        if not py:
            raise proto.ProtocolError(
                proto.E_BACKEND_UNAVAILABLE,
                "yt-dlp worker interpreter not found; set YTDLP_LF_PYTHON or install envs/ytdlp",
            )
        if not isinstance(params, dict):
            raise proto.ProtocolError(proto.E_BAD_REQUEST, "params must be an object")
        job = rules.build_job(mode, params, self.cfg)
        job_id = self._next_job_id()
        job["job_id"] = job_id
        job["spool_dir"] = self.spool_dir
        job_dir = os.path.join(self.spool_dir, job_id)
        os.makedirs(job_dir, exist_ok=True)
        job_path = os.path.join(job_dir, "job.json")
        result_path = os.path.join(job_dir, "result.json")
        with open(job_path, "w", encoding="utf-8") as f:
            json.dump(job, f, ensure_ascii=False)

        timeout_s = float(job.get("timeout_s") or self.cfg.get("job_timeout_s", 120))
        proc_timeout = timeout_s + 15.0
        acquired = self._sem.acquire(timeout=min(timeout_s, 30.0))
        if not acquired:
            raise proto.ProtocolError(proto.E_BUSY, "too many concurrent yt-dlp jobs")
        with self._stats_lock:
            self._active += 1
            self._jobs_total += 1
        started = time.perf_counter()
        try:
            env = dict(os.environ)
            src = os.path.join(self.root, "src")
            env["PYTHONPATH"] = src + os.pathsep + env.get("PYTHONPATH", "")
            env["PYTHONIOENCODING"] = "utf-8"
            env["PYTHONUTF8"] = "1"
            r = subprocess.run(
                [py, "-m", "ytdlplf.worker", job_path, result_path],
                cwd=job_dir,
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=proc_timeout,
            )
            if r.returncode != 0 or not os.path.isfile(result_path):
                detail = ((r.stderr or "") + "\n" + (r.stdout or "")).strip()
                with self._stats_lock:
                    self._jobs_failed += 1
                raise proto.ProtocolError(proto.E_JOB_FAILED, "yt-dlp worker failed (exit %s)" % r.returncode, detail)
            with open(result_path, "r", encoding="utf-8") as f:
                data = json.load(f)
            if data.get("fatal") or (mode in ("download", "audio", "thumbnail", "search") and data.get("ok") is False):
                with self._stats_lock:
                    self._jobs_failed += 1
                raise proto.ProtocolError(proto.E_JOB_FAILED, str(data.get("error") or "yt-dlp job failed"))
            with self._stats_lock:
                self._jobs_ok += 1
            data["job_id"] = job_id
            data["mode"] = mode
            data["backend"] = "yt-dlp"
            data["wall_ms"] = round((time.perf_counter() - started) * 1000.0, 1)
            return self._apply_blob(data, params, job)
        except subprocess.TimeoutExpired:
            with self._stats_lock:
                self._jobs_failed += 1
            raise proto.ProtocolError(proto.E_JOB_TIMEOUT, "yt-dlp job timed out after %.0fs" % timeout_s)
        finally:
            with self._stats_lock:
                self._active -= 1
            self._sem.release()
            try:
                shutil.rmtree(job_dir, ignore_errors=True)
            except Exception:  # noqa: BLE001
                pass

    # ------------------------------------------------------------- blobs
    def _blob_text(self, data: Dict[str, Any]) -> str:
        mode = data.get("mode")
        lines: List[str] = []
        if mode == "formats":
            lines.append("# %s - %s" % (data.get("id") or "", data.get("title") or ""))
            lines.append("# url: %s" % (data.get("url") or ""))
            for f in data.get("formats") or []:
                lines.append("%s\t%s\t%s\t%s\t%s" % (
                    f.get("format_id"), f.get("ext"), f.get("resolution") or "-",
                    "combined" if f.get("is_combined") else ("video" if f.get("video_only") else "audio"),
                    f.get("format_note") or "",
                ))
            return "\n".join(lines) + "\n"
        if mode == "playlist":
            for e in data.get("entries") or []:
                lines.append("%s\t%s\t%s\t%s" % (
                    e.get("title") or "", e.get("url") or "",
                    e.get("duration") if e.get("duration") is not None else "-",
                    e.get("extractor") or "",
                ))
            return "\n".join(lines) + "\n"
        if mode == "lookup":
            for it in data.get("items") or []:
                if it.get("ok"):
                    lines.append("%s\t%s\t%s\t%s" % (
                        it.get("title") or "", it.get("webpage_url") or it.get("url") or "",
                        it.get("duration") if it.get("duration") is not None else "-",
                        it.get("extractor") or "",
                    ))
                    for e in it.get("entries") or []:
                        lines.append("  - %s\t%s" % (e.get("title") or "", e.get("url") or ""))
                else:
                    lines.append("ERROR\t%s\t%s" % (it.get("url") or "", it.get("error") or ""))
            return "\n".join(lines) + "\n"
        if mode == "subtitles":
            for it in data.get("items") or []:
                lines.append("# lang=%s ext=%s source=%s" % (it.get("lang"), it.get("ext"), it.get("source")))
                p = it.get("path") or ""
                text = ""
                if p and os.path.isfile(p):
                    try:
                        with open(p, "r", encoding="utf-8-sig", errors="replace") as f:
                            text = f.read()
                    except Exception:  # noqa: BLE001
                        text = ""
                if not text:
                    text = it.get("text_head") or ""
                lines.append(text.rstrip())
                lines.append("")
            return "\n".join(lines) + "\n"
        if mode == "thumbnail":
            for it in data.get("items") or []:
                lines.append("%s\t%s\t%sx%s" % (it.get("url") or "", "ok" if it.get("ok") else "error", it.get("width") or "?", it.get("height") or "?"))
            return "\n".join(lines) + "\n"
        if mode == "search":
            lines.append("# query: %s" % (data.get("query") or ""))
            for e in data.get("entries") or []:
                lines.append("%s\t%s" % (e.get("title") or "", e.get("url") or ""))
            return "\n".join(lines) + "\n"
        if mode in ("download", "audio"):
            lines.append("# %s\t%s" % (data.get("id") or "", data.get("title") or ""))
            lines.append("url: %s" % (data.get("url") or ""))
            for f in data.get("files") or []:
                lines.append("%s\t%s\t%s\t%s" % (f.get("role"), f.get("name"), f.get("size"), f.get("sha256")))
            return "\n".join(lines) + "\n"
        return json.dumps(data, ensure_ascii=False, indent=2) + "\n"

    def _apply_blob(self, data: Dict[str, Any], params: Dict[str, Any], job: Dict[str, Any]) -> Dict[str, Any]:
        """Write large payloads to spool files and return a zero-copy blob ref."""
        if not bool(params.get("save_blob", False)):
            return data
        blob_format = job.get("blob_format") or "json"
        if blob_format == "text":
            text = self._blob_text(data)
            blob = self._make_blob(text.encode("utf-8"), ".txt", "text/plain; charset=utf-8")
        else:
            payload = json.dumps(data, ensure_ascii=False, indent=2).encode("utf-8")
            blob = self._make_blob(payload, ".json", "application/json; charset=utf-8")
            text = ""
        out: Dict[str, Any] = {
            "blob": blob,
            "title": data.get("title"),
            "url": data.get("url"),
            "items_count": data.get("items_count"),
            "ok_count": data.get("ok_count"),
            "error_count": data.get("error_count"),
            "entries_count": data.get("entries_count"),
            "formats_count": data.get("formats_count"),
            "formats_total": data.get("formats_total"),
            "downloaded_count": data.get("downloaded_count"),
            "text_chars": len(text) if blob_format == "text" else None,
            "blob_format": blob_format,
            "job_id": data.get("job_id"),
            "mode": data.get("mode"),
            "backend": data.get("backend"),
            "elapsed_ms": data.get("elapsed_ms"),
            "wall_ms": data.get("wall_ms"),
        }
        return out