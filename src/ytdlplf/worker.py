# -*- coding: utf-8 -*-
"""yt-dlp worker process for zYtDlp-LF.

Runs one job in an isolated process. All downloads happen in a local temporary
directory and only final artefacts are copied into the service spool, because
ffmpeg's ``file:`` paths on mapped network drives can silently lose output on
Windows.

Usage::

    python -m ytdlplf.worker <job.json> <result.json>
"""

from __future__ import annotations

import hashlib
import json
import mimetypes
import os
import re
import shutil
import sys
import tempfile
import time
import urllib.request
from typing import Any, Dict, List, Optional, Tuple
from urllib.parse import urlparse

import yt_dlp

IMAGE_EXTS = {"jpg", "jpeg", "png", "webp", "gif", "bmp"}
SUBTITLE_EXTS = {"vtt", "srt", "ass", "ssa", "lrc", "xml", "json3"}
AUDIO_EXTS = {"m4a", "mp3", "aac", "opus", "wav", "flac", "ogg"}
VIDEO_EXTS = {"mp4", "mkv", "webm", "mov", "flv", "avi", "ts", "3gp"}
MEDIA_EXTS = AUDIO_EXTS | VIDEO_EXTS


class SilentLogger:
    def debug(self, msg: Any) -> None:
        pass

    def info(self, msg: Any) -> None:
        pass

    def warning(self, msg: Any) -> None:
        pass

    def error(self, msg: Any) -> None:
        pass


def _s(v: Any, limit: int = 0) -> str:
    if v is None:
        return ""
    if isinstance(v, (list, tuple, set)):
        s = ", ".join(str(x) for x in v if x is not None)
    else:
        s = str(v)
    if limit and len(s) > limit:
        return s[:limit]
    return s


def _i(v: Any) -> int:
    try:
        if isinstance(v, bool):
            return int(v)
        return int(v) if v is not None else 0
    except Exception:  # noqa: BLE001
        return 0


def _f(v: Any) -> float:
    try:
        if isinstance(v, bool):
            return float(v)
        return float(v) if v is not None else 0.0
    except Exception:  # noqa: BLE001
        return 0.0


def _num(v: Any) -> Any:
    if v is None:
        return None
    if isinstance(v, bool):
        return int(v)
    if isinstance(v, (int, float)):
        return v
    try:
        return float(v)
    except Exception:  # noqa: BLE001
        return None


def _safe_filename(name: str, fallback: str = "file") -> str:
    s = re.sub(r'[\\/:*?"<>|\x00-\x1f]+', "_", name or "").strip(" .")
    s = re.sub(r"\s+", " ", s)
    if not s:
        s = fallback
    return s[:120]


def _ext_of(path: str) -> str:
    return os.path.splitext(path)[1].lstrip(".").lower()


def _mime_of(path: str) -> str:
    ext = _ext_of(path)
    if ext in ("mp4", "m4v"):
        return "video/mp4"
    if ext == "m4a":
        return "audio/mp4"
    if ext == "mp3":
        return "audio/mpeg"
    if ext in ("webm",):
        return "video/webm"
    if ext in ("jpg", "jpeg"):
        return "image/jpeg"
    if ext == "png":
        return "image/png"
    if ext == "webp":
        return "image/webp"
    if ext == "vtt":
        return "text/vtt; charset=utf-8"
    if ext == "srt":
        return "application/x-subrip; charset=utf-8"
    if ext in ("json", "json3"):
        return "application/json; charset=utf-8"
    if ext in ("xml",):
        return "application/xml; charset=utf-8"
    if ext in ("txt", "ass"):
        return "text/plain; charset=utf-8"
    mt, _enc = mimetypes.guess_type(path)
    return mt or "application/octet-stream"


def _sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def _base_opts(job: Dict[str, Any]) -> Dict[str, Any]:
    opts: Dict[str, Any] = {
        "quiet": True,
        "no_warnings": True,
        "noprogress": True,
        "logger": SilentLogger(),
        "socket_timeout": float(job.get("timeout_s") or 60),
        "retries": 2,
        "fragment_retries": 2,
        "cachedir": False,
        "noplaylist": False,
    }
    if job.get("proxy"):
        opts["proxy"] = job["proxy"]
    headers = dict(job.get("headers") or {})
    if headers:
        opts["http_headers"] = {str(k): str(v) for k, v in headers.items()}
    return opts


def _err_text(exc: BaseException) -> str:
    text = str(exc) or type(exc).__name__
    text = re.sub(r"\x1b\[[0-9;]*m", "", text)
    return text.strip()[:800]


def _thumbnail_url(d: Dict[str, Any]) -> str:
    t = d.get("thumbnail") or ""
    if t:
        return _s(t)
    for th in d.get("thumbnails") or []:
        if isinstance(th, dict) and th.get("url"):
            return _s(th.get("url"))
    return ""


def _entry_summary(e: Dict[str, Any]) -> Dict[str, Any]:
    url = e.get("webpage_url") or e.get("url") or e.get("original_url") or ""
    return {
        "id": _s(e.get("id")),
        "title": _s(e.get("title")),
        "url": _s(url),
        "webpage_url": _s(e.get("webpage_url") or url),
        "duration": _num(e.get("duration")),
        "uploader": _s(e.get("uploader") or e.get("channel")),
        "extractor": _s(e.get("extractor_key") or e.get("extractor")),
        "thumbnail": _thumbnail_url(e),
        "view_count": e.get("view_count"),
    }


def _norm_playlist_item(d: Dict[str, Any], url: str, max_items: int) -> Dict[str, Any]:
    entries: List[Dict[str, Any]] = []
    raw_entries = d.get("entries")
    if raw_entries is not None:
        try:
            for e in raw_entries:
                if isinstance(e, dict):
                    entries.append(_entry_summary(e))
                if len(entries) >= max_items:
                    break
        except Exception:  # noqa: BLE001
            pass
    return {
        "url": url,
        "ok": True,
        "error": "",
        "type": "playlist",
        "_type": "playlist",
        "id": _s(d.get("id")),
        "title": _s(d.get("title")),
        "extractor": _s(d.get("extractor_key") or d.get("extractor")),
        "extractor_key": _s(d.get("extractor_key") or d.get("extractor")),
        "uploader": _s(d.get("uploader") or d.get("channel")),
        "webpage_url": _s(d.get("webpage_url") or url),
        "original_url": _s(d.get("original_url") or url),
        "description": _s(d.get("description"), 2000),
        "entries_count": len(entries),
        "entries": entries,
        "subtitles_available": sorted((d.get("subtitles") or {}).keys()),
        "automatic_captions_available": sorted((d.get("automatic_captions") or {}).keys()),
        "formats_count": len(d.get("formats") or []),
        "thumbnail": _thumbnail_url(d),
    }


def _norm_video_item(d: Dict[str, Any], url: str) -> Dict[str, Any]:
    desc = _s(d.get("description"), 4000)
    return {
        "url": url,
        "ok": True,
        "error": "",
        "type": "video",
        "_type": "video",
        "id": _s(d.get("id")),
        "title": _s(d.get("title") or d.get("fulltitle")),
        "fulltitle": _s(d.get("fulltitle")),
        "extractor": _s(d.get("extractor_key") or d.get("extractor")),
        "extractor_key": _s(d.get("extractor_key") or d.get("extractor")),
        "webpage_url": _s(d.get("webpage_url") or url),
        "original_url": _s(d.get("original_url") or url),
        "thumbnail": _thumbnail_url(d),
        "duration": _num(d.get("duration")),
        "uploader": _s(d.get("uploader") or d.get("channel")),
        "channel": _s(d.get("channel")),
        "upload_date": _s(d.get("upload_date")),
        "timestamp": d.get("timestamp"),
        "view_count": d.get("view_count"),
        "like_count": d.get("like_count"),
        "comment_count": d.get("comment_count"),
        "age_limit": d.get("age_limit"),
        "live_status": _s(d.get("live_status")),
        "description": desc,
        "description_chars": len(_s(d.get("description"))),
        "format_id": _s(d.get("format_id")),
        "ext": _s(d.get("ext")),
        "resolution": _s(d.get("resolution")),
        "width": d.get("width"),
        "height": d.get("height"),
        "fps": d.get("fps"),
        "filesize": d.get("filesize"),
        "filesize_approx": d.get("filesize_approx"),
        "formats_count": len(d.get("formats") or []),
        "subtitles_available": sorted((d.get("subtitles") or {}).keys()),
        "automatic_captions_available": sorted((d.get("automatic_captions") or {}).keys()),
        "thumbnails_count": len(d.get("thumbnails") or []),
        "chapters_count": len(d.get("chapters") or []),
        "playlist_count": d.get("playlist_count"),
        "playlist_id": _s(d.get("playlist_id")),
        "playlist_title": _s(d.get("playlist_title")),
    }


def _norm_info(d: Dict[str, Any], url: str, max_items: int) -> Dict[str, Any]:
    if not isinstance(d, dict):
        return {"url": url, "ok": False, "error": "empty_info", "error_type": "EmptyInfo"}
    if d.get("_type") == "playlist":
        return _norm_playlist_item(d, url, max_items)
    return _norm_video_item(d, url)


def _extract_info(url: str, job: Dict[str, Any], **extra: Any) -> Dict[str, Any]:
    opts = _base_opts(job)
    opts["skip_download"] = True
    opts.update(extra)
    with yt_dlp.YoutubeDL(opts) as ydl:
        return ydl.extract_info(url, download=False)


def mode_lookup(job: Dict[str, Any]) -> Dict[str, Any]:
    started = time.perf_counter()
    items: List[Dict[str, Any]] = []
    max_items = int(job.get("max_items") or 50)
    flat = bool(job.get("flat_playlist"))
    for url in job.get("urls") or []:
        try:
            extra: Dict[str, Any] = {"playlistend": max_items}
            if job.get("playlist_items"):
                extra["playlist_items"] = job["playlist_items"]
            if flat:
                extra["extract_flat"] = True
            d = _extract_info(url, job, **extra)
            items.append(_norm_info(d, url, max_items))
        except Exception as exc:  # noqa: BLE001
            items.append({"url": url, "ok": False, "error": _err_text(exc), "error_type": type(exc).__name__})
    ok_count = sum(1 for x in items if x.get("ok"))
    return {
        "ok": ok_count > 0 or not items,
        "items": items,
        "items_count": len(items),
        "ok_count": ok_count,
        "error_count": len(items) - ok_count,
        "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
    }


def mode_playlist(job: Dict[str, Any]) -> Dict[str, Any]:
    """Expand a playlist URL, or collect entries for a batch of URLs."""
    started = time.perf_counter()
    entries: List[Dict[str, Any]] = []
    sources: List[Dict[str, Any]] = []
    max_items = int(job.get("max_items") or 50)
    flat = bool(job.get("flat_playlist"))
    errors: List[str] = []
    playlist_count = 0
    for url in job.get("urls") or []:
        if len(entries) >= max_items:
            break
        try:
            extra: Dict[str, Any] = {"playlistend": max_items}
            if job.get("playlist_items"):
                extra["playlist_items"] = job["playlist_items"]
            if flat:
                d = _extract_info(url, job, extract_flat=True, **extra)
            else:
                d = _extract_info(url, job, **extra)
            if d.get("_type") == "playlist":
                playlist_count += 1
                raw = list(d.get("entries") or [])
                count = 0
                for e in raw:
                    if not isinstance(e, dict):
                        continue
                    s = _entry_summary(e)
                    s["source_url"] = url
                    entries.append(s)
                    count += 1
                    if len(entries) >= max_items:
                        break
                sources.append({"url": url, "ok": True, "type": "playlist", "title": _s(d.get("title")), "entries": count})
            else:
                # A single video URL: when flat extraction lacks details, re-read full metadata.
                if not d.get("duration") and not d.get("uploader"):
                    try:
                        d = _extract_info(url, job)
                    except Exception:  # noqa: BLE001
                        pass
                s = _entry_summary(d)
                s["source_url"] = url
                s.setdefault("extractor", _s(d.get("extractor_key") or d.get("extractor")))
                entries.append(s)
                sources.append({"url": url, "ok": True, "type": "video", "title": _s(d.get("title")), "entries": 1})
        except Exception as exc:  # noqa: BLE001
            msg = _err_text(exc)
            errors.append("%s: %s" % (url, msg))
            sources.append({"url": url, "ok": False, "type": "error", "title": "", "entries": 0, "error": msg})
    entries = entries[:max_items]
    ok_sources = sum(1 for s in sources if s.get("ok"))
    return {
        "ok": ok_sources > 0,
        "entries": entries,
        "entries_count": len(entries),
        "sources": sources,
        "sources_count": len(sources),
        "playlists_count": playlist_count,
        "ok_sources": ok_sources,
        "error_sources": len(sources) - ok_sources,
        "errors": errors[:10],
        "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
    }


def _fmt_row(f: Dict[str, Any], idx: int) -> Dict[str, Any]:
    vcodec = _s(f.get("vcodec"))
    acodec = _s(f.get("acodec"))
    has_video = vcodec not in ("", "none")
    has_audio = acodec not in ("", "none")
    height = f.get("height")
    width = f.get("width")
    res = _s(f.get("resolution"))
    if not res and (width or height):
        res = "%sx%s" % (width or "?", height or "?")
    return {
        "index": idx,
        "format_id": _s(f.get("format_id")),
        "format_note": _s(f.get("format_note")),
        "ext": _s(f.get("ext")),
        "protocol": _s(f.get("protocol")),
        "width": width,
        "height": height,
        "fps": f.get("fps"),
        "resolution": res,
        "vcodec": vcodec,
        "acodec": acodec,
        "tbr": _num(f.get("tbr")),
        "abr": _num(f.get("abr")),
        "vbr": _num(f.get("vbr")),
        "filesize": f.get("filesize"),
        "filesize_approx": f.get("filesize_approx"),
        "language": _s(f.get("language")),
        "dynamic_range": _s(f.get("dynamic_range")),
        "container": _s(f.get("container")),
        "has_video": has_video,
        "has_audio": has_audio,
        "is_combined": has_video and has_audio,
        "video_only": has_video and not has_audio,
        "audio_only": (not has_video) and has_audio,
    }


def mode_formats(job: Dict[str, Any]) -> Dict[str, Any]:
    started = time.perf_counter()
    url = job["url"]
    d = _extract_info(url, job)
    rows = [_fmt_row(f, i) for i, f in enumerate(d.get("formats") or []) if isinstance(f, dict)]
    only_v = bool(job.get("video_only"))
    only_a = bool(job.get("audio_only"))
    only_c = bool(job.get("combined"))
    min_h = int(job.get("min_height") or 0)
    max_h = int(job.get("max_height") or 0)
    filtered = []
    for r in rows:
        if only_v or only_a or only_c:
            if only_v and not r["video_only"]:
                continue
            if only_a and not r["audio_only"]:
                continue
            if only_c and not r["is_combined"]:
                continue
        h = _i(r.get("height"))
        if min_h and h and h < min_h:
            continue
        if max_h and h and h > max_h:
            continue
        if (min_h or max_h) and not h and not r["audio_only"]:
            continue
        filtered.append(r)
    limit = int(job.get("limit") or 200)
    filtered = filtered[:limit]

    # Recommended pair: best combined if present, else highest video-only + best audio-only.
    combined = [r for r in rows if r["is_combined"]]
    video_only = [r for r in rows if r["video_only"]]
    audio_only = [r for r in rows if r["audio_only"]]
    recommended = ""
    if combined:
        recommended = combined[-1]["format_id"]
    elif video_only and audio_only:
        best_v = max(video_only, key=lambda r: (_i(r.get("height")), _f(r.get("tbr")), _i(r.get("filesize"))))
        best_a = max(audio_only, key=lambda r: (_f(r.get("abr")), _f(r.get("tbr")), _i(r.get("filesize"))))
        recommended = "%s+%s" % (best_v["format_id"], best_a["format_id"])
    elif video_only:
        recommended = max(video_only, key=lambda r: (_i(r.get("height")), _f(r.get("tbr"))))["format_id"]
    elif audio_only:
        recommended = max(audio_only, key=lambda r: (_f(r.get("abr")), _f(r.get("tbr"))))["format_id"]

    return {
        "ok": True,
        "url": url,
        "id": _s(d.get("id")),
        "title": _s(d.get("title")),
        "extractor": _s(d.get("extractor_key") or d.get("extractor")),
        "duration": _num(d.get("duration")),
        "webpage_url": _s(d.get("webpage_url") or url),
        "default_format": _s(d.get("format_id")),
        "recommended_format": recommended,
        "formats_total": len(rows),
        "formats_count": len(filtered),
        "video_only_count": len(video_only),
        "audio_only_count": len(audio_only),
        "combined_count": len(combined),
        "formats": filtered,
        "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
    }


def _spool_copy(src: str, spool_dir: str, job_id: str, name: str) -> Dict[str, Any]:
    os.makedirs(spool_dir, exist_ok=True)
    safe = _safe_filename(name)
    dest = os.path.join(spool_dir, "dl_%s_%s" % (job_id, safe))
    if os.path.abspath(src) != os.path.abspath(dest):
        shutil.copy2(src, dest)
    return {
        "path": dest,
        "name": os.path.basename(dest),
        "size": os.path.getsize(dest),
        "sha256": _sha256(dest),
        "mime": _mime_of(dest),
        "ext": _ext_of(dest),
    }


def _collect_files(workdir: str) -> List[str]:
    out = []
    for name in os.listdir(workdir):
        p = os.path.join(workdir, name)
        if not os.path.isfile(p):
            continue
        if name.endswith((".part", ".ytdl", ".temp", ".tmp")):
            continue
        out.append(p)
    out.sort(key=lambda p: (-os.path.getsize(p), os.path.basename(p)))
    return out


def mode_download(job: Dict[str, Any], mode: str) -> Dict[str, Any]:
    started = time.perf_counter()
    url = job["url"]
    spool_dir = job.get("spool_dir") or "."
    job_id = job.get("job_id") or ("j%d" % int(time.time() * 1000))
    workdir = tempfile.mkdtemp(prefix="zytdlp_")
    try:
        opts = _base_opts(job)
        opts.update({
            "skip_download": False,
            "noplaylist": True,
            "outtmpl": os.path.join(workdir, "media_%(id)s.%(ext)s"),
            "max_filesize": int(job.get("max_filesize") or 50 * 1024 * 1024),
        })
        ffmpeg_dir = job.get("ffmpeg_dir") or ""
        if ffmpeg_dir:
            opts["ffmpeg_location"] = ffmpeg_dir
        audio_only = mode == "audio"
        if audio_only:
            fmt = job.get("format") or "bestaudio/best"
            if ffmpeg_dir:
                opts["format"] = fmt
                opts["postprocessors"] = [{
                    "key": "FFmpegExtractAudio",
                    "preferredcodec": job.get("audio_format") or "mp3",
                    "preferredquality": str(job.get("audio_quality") or "128"),
                }]
            else:
                opts["format"] = "bestaudio[ext=m4a]/bestaudio/best" if fmt == "bestaudio/best" else fmt
        else:
            opts["format"] = job.get("format") or "bv*+ba/b"
            if job.get("merge_output_format"):
                opts["merge_output_format"] = job["merge_output_format"]
            if job.get("write_thumbnail"):
                opts["writethumbnail"] = True
            if job.get("write_subtitles"):
                opts["writesubtitles"] = True
                opts["writeautomaticsub"] = True
                opts["subtitleslangs"] = list(job.get("sub_langs") or ["all"])
                opts["subtitlesformat"] = job.get("sub_format") or "vtt"
        with yt_dlp.YoutubeDL(opts) as ydl:
            info = ydl.extract_info(url, download=True) or {}
        files = _collect_files(workdir)
        if not files:
            return {"ok": False, "url": url, "error": "download produced no files", "mode": mode, "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1)}
        records: List[Dict[str, Any]] = []
        media_record: Optional[Dict[str, Any]] = None
        output_name = job.get("output_name") or ""
        for p in files:
            ext = _ext_of(p)
            base = os.path.basename(p)
            role = "other"
            if ext in IMAGE_EXTS:
                role = "thumbnail"
            elif ext in SUBTITLE_EXTS:
                role = "subtitle"
            elif ext in MEDIA_EXTS:
                role = "media"
            name = base
            if role == "media" and output_name and media_record is None:
                name = "%s.%s" % (_safe_filename(output_name, _s(info.get("id")) or "media"), ext)
            rec = _spool_copy(p, spool_dir, job_id, name)
            rec["role"] = role
            rec["orig_name"] = base
            records.append(rec)
            if role == "media" and media_record is None:
                media_record = rec
        if media_record is None:
            media_record = max(records, key=lambda r: r.get("size", 0))
            media_record["role"] = "media"
        return {
            "ok": True,
            "url": url,
            "id": _s(info.get("id")),
            "title": _s(info.get("title")),
            "extractor": _s(info.get("extractor_key") or info.get("extractor")),
            "duration": _num(info.get("duration")),
            "webpage_url": _s(info.get("webpage_url") or url),
            "uploader": _s(info.get("uploader") or info.get("channel")),
            "format_id": _s(info.get("format_id")),
            "ext": _s(info.get("ext")),
            "resolution": _s(info.get("resolution")),
            "requested_format": job.get("format"),
            "mode": mode,
            "audio_only": audio_only,
            "audio_format": (job.get("audio_format") if audio_only else ""),
            "file": media_record,
            "files": records,
            "files_count": len(records),
            "bytes": media_record.get("size", 0),
            "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
        }
    finally:
        shutil.rmtree(workdir, ignore_errors=True)


def _fetch_bytes(url: str, referer: str = "", timeout: float = 30.0) -> bytes:
    headers = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/155 Safari/537.36"}
    if referer:
        headers["Referer"] = referer
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def mode_thumbnail(job: Dict[str, Any]) -> Dict[str, Any]:
    started = time.perf_counter()
    url = job["url"]
    spool_dir = job.get("spool_dir") or "."
    job_id = job.get("job_id") or ("j%d" % int(time.time() * 1000))
    d = _extract_info(url, job)
    raw_thumbs = [t for t in (d.get("thumbnails") or []) if isinstance(t, dict) and t.get("url")]
    if not raw_thumbs and d.get("thumbnail"):
        raw_thumbs = [{"url": d.get("thumbnail")}]
    seen = set()
    uniq = []
    for t in raw_thumbs:
        u = _s(t.get("url"))
        if u and u not in seen:
            seen.add(u)
            uniq.append(t)
    uniq.sort(key=lambda t: (_i(t.get("width")) * _i(t.get("height")), _i(t.get("width")), _i(t.get("height"))), reverse=True)
    max_n = int(job.get("max_thumbnails") or 1)
    chosen = uniq[:max_n]
    do_download = bool(job.get("download", True))
    items: List[Dict[str, Any]] = []
    for idx, t in enumerate(chosen):
        item: Dict[str, Any] = {
            "ok": True,
            "error": "",
            "url": _s(t.get("url")),
            "width": t.get("width"),
            "height": t.get("height"),
            "preference": t.get("preference"),
            "thumb_id": _s(t.get("id")),
        }
        if not do_download:
            items.append(item)
            continue
        u = item["url"]
        data = b""
        err = ""
        last_exc: Optional[BaseException] = None
        candidates = [u]
        if u.startswith("http://"):
            candidates.append("https://" + u[len("http://"):])
        for cand in candidates:
            try:
                data = _fetch_bytes(cand, referer=d.get("webpage_url") or url, timeout=float(job.get("timeout_s") or 60))
                item["url"] = cand
                break
            except Exception as exc:  # noqa: BLE001
                last_exc = exc
        if not data:
            item["ok"] = False
            item["error"] = _err_text(last_exc) if last_exc else "empty thumbnail"
            items.append(item)
            continue
        ext = _ext_of(urlparse(item["url"]).path)
        if ext not in IMAGE_EXTS:
            if data[:2] == b"\xff\xd8":
                ext = "jpg"
            elif data[:8] == b"\x89PNG\r\n\x1a\n":
                ext = "png"
            elif data[:4] == b"RIFF" and data[8:12] == b"WEBP":
                ext = "webp"
            else:
                ext = "jpg"
        name = "thumb_%d.%s" % (idx + 1, ext)
        path = os.path.join(spool_dir, "dl_%s_%s" % (job_id, name))
        os.makedirs(spool_dir, exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
        item.update({
            "size": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
            "ext": ext,
            "mime": _mime_of(path),
            "path": path,
            "name": os.path.basename(path),
        })
        items.append(item)
    ok_count = sum(1 for x in items if x.get("ok"))
    return {
        "ok": ok_count > 0 or not items,
        "url": url,
        "id": _s(d.get("id")),
        "title": _s(d.get("title")),
        "extractor": _s(d.get("extractor_key") or d.get("extractor")),
        "webpage_url": _s(d.get("webpage_url") or url),
        "thumbnails_total": len(uniq),
        "items": items,
        "items_count": len(items),
        "downloaded_count": sum(1 for x in items if x.get("path")),
        "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
    }


def _detect_sub_ext(url: str, data: bytes) -> str:
    ext = _ext_of(urlparse(url).path)
    if ext in SUBTITLE_EXTS:
        return ext
    head = data[:400].decode("utf-8", "replace")
    if "WEBVTT" in head:
        return "vtt"
    if "[Script Info]" in head:
        return "ass"
    if re.search(r"^\d+\s*\r?\n\d{2}:\d{2}:\d{2}", head, re.M):
        return "srt"
    return "txt"


def _lang_from_sub_name(name: str, known: List[str]) -> str:
    # yt-dlp names: sub_<id>.<lang>.<ext> or media_<id>.<lang>.<ext>
    low = name.lower()
    for lang in sorted(known, key=len, reverse=True):
        if ("." + lang.lower() + ".") in low or low.endswith("." + lang.lower()):
            return lang
    parts = name.split(".")
    if len(parts) >= 3:
        return parts[-2]
    return "und"


def mode_subtitles(job: Dict[str, Any]) -> Dict[str, Any]:
    started = time.perf_counter()
    spool_dir = job.get("spool_dir") or "."
    job_id = job.get("job_id") or ("j%d" % int(time.time() * 1000))
    if job.get("direct"):
        u = job["subtitle_url"]
        data = _fetch_bytes(u, timeout=float(job.get("timeout_s") or 60))
        ext = _detect_sub_ext(u, data)
        text = data.decode("utf-8-sig", "replace")
        lang = (job.get("langs") or ["und"])[0]
        path = os.path.join(spool_dir, "dl_%s_sub.%s" % (job_id, ext))
        os.makedirs(spool_dir, exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
        item = {
            "ok": True,
            "error": "",
            "lang": lang,
            "source": "url",
            "ext": ext,
            "size": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
            "text_chars": len(text),
            "text_head": text[:600],
            "path": path,
            "name": os.path.basename(path),
            "mime": _mime_of(path),
        }
        return {
            "ok": True,
            "url": u,
            "direct": True,
            "available": [lang],
            "automatic": [],
            "items": [item],
            "items_count": 1,
            "downloaded_count": 1,
            "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
        }

    url = job["url"]
    workdir = tempfile.mkdtemp(prefix="zytdlp_sub_")
    try:
        opts = _base_opts(job)
        opts.update({
            "skip_download": True,
            "noplaylist": True,
            "outtmpl": os.path.join(workdir, "sub_%(id)s.%(ext)s"),
            "writesubtitles": True,
            "writeautomaticsub": bool(job.get("auto", True)),
            "subtitleslangs": list(job.get("langs") or ["all"]),
            "subtitlesformat": job.get("sub_format") or "vtt/best",
        })
        if job.get("ffmpeg_dir"):
            opts["ffmpeg_location"] = job["ffmpeg_dir"]
        with yt_dlp.YoutubeDL(opts) as ydl:
            info = ydl.extract_info(url, download=False) or {}
            subs = info.get("subtitles") or {}
            auto = info.get("automatic_captions") or {}
            known = sorted(set(list(subs.keys()) + list(auto.keys())))
            if job.get("download", True) and known:
                # yt-dlp writes subtitle tracks when download=True and skip_download=True.
                ydl.params["skip_download"] = True
                ydl.download([url])
        files = _collect_files(workdir)
        items: List[Dict[str, Any]] = []
        for p in files:
            base = os.path.basename(p)
            ext = _ext_of(p)
            if ext not in SUBTITLE_EXTS:
                continue
            try:
                with open(p, "rb") as f:
                    raw = f.read()
            except Exception:  # noqa: BLE001
                continue
            text = raw.decode("utf-8-sig", "replace")
            rec = _spool_copy(p, spool_dir, job_id, base)
            items.append({
                "ok": True,
                "error": "",
                "lang": _lang_from_sub_name(base, known),
                "source": "yt-dlp",
                "ext": ext,
                "size": rec["size"],
                "sha256": rec["sha256"],
                "text_chars": len(text),
                "text_head": text[:600],
                "path": rec["path"],
                "name": rec["name"],
                "mime": rec["mime"],
            })
        return {
            "ok": True,
            "url": url,
            "id": _s(info.get("id")),
            "title": _s(info.get("title")),
            "extractor": _s(info.get("extractor_key") or info.get("extractor")),
            "direct": False,
            "available": sorted(subs.keys()),
            "automatic": sorted(auto.keys()),
            "items": items,
            "items_count": len(items),
            "downloaded_count": len(items),
            "note": "" if items else "no subtitle tracks downloaded",
            "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
        }
    finally:
        shutil.rmtree(workdir, ignore_errors=True)


def mode_search(job: Dict[str, Any]) -> Dict[str, Any]:
    started = time.perf_counter()
    q = "%s%d:%s" % (job.get("prefix") or "ytsearch", int(job.get("limit") or 5), job.get("query") or "")
    try:
        d = _extract_info(q, job, extract_flat=True, playlistend=int(job.get("limit") or 5), skip_download=True)
        entries = [_entry_summary(e) for e in list(d.get("entries") or []) if isinstance(e, dict)]
        return {
            "ok": True,
            "query": job.get("query"),
            "search": q,
            "entries": entries,
            "entries_count": len(entries),
            "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1),
        }
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "query": job.get("query"), "search": q, "error": _err_text(exc), "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 1)}


def run_job(job: Dict[str, Any], result_path: str) -> int:
    started = time.time()
    mode = job.get("mode") or "lookup"
    try:
        if mode == "lookup":
            data = mode_lookup(job)
        elif mode == "playlist":
            data = mode_playlist(job)
        elif mode == "formats":
            data = mode_formats(job)
        elif mode in ("download", "audio"):
            data = mode_download(job, mode)
        elif mode == "thumbnail":
            data = mode_thumbnail(job)
        elif mode == "subtitles":
            data = mode_subtitles(job)
        elif mode == "search":
            data = mode_search(job)
        else:
            data = {"ok": False, "fatal": True, "error": "unsupported mode: %s" % mode}
    except Exception as exc:  # noqa: BLE001
        data = {"ok": False, "fatal": True, "error": "%s: %s" % (type(exc).__name__, _err_text(exc))}
    data["mode"] = mode
    data["elapsed_ms"] = round((time.time() - started) * 1000.0, 1)
    with open(result_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.stderr.write("usage: python -m ytdlplf.worker <job.json> <result.json>\n")
        raise SystemExit(2)
    with open(sys.argv[1], "r", encoding="utf-8-sig") as fh:
        _job = json.load(fh)
    os.environ.setdefault("PYTHONIOENCODING", "utf-8")
    raise SystemExit(run_job(_job, sys.argv[2]))