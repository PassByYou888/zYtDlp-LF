# -*- coding: utf-8 -*-
"""Job validation and option normalisation for zYtDlp-LF."""

from __future__ import annotations

from typing import Any, Dict, List
from urllib.parse import urlparse

from . import proto

MAX_URLS = 20
MAX_ITEMS_LIMIT = 200
MAX_DOWNLOAD_BYTES = 500 * 1024 * 1024
MIN_DOWNLOAD_BYTES = 100 * 1024
MODES = ("lookup", "playlist", "formats", "download", "audio", "thumbnail", "subtitles", "search")
AUDIO_FORMATS = ("mp3", "m4a", "aac", "opus", "wav", "flac")
SUBTITLE_FORMATS = ("vtt", "srt", "ass", "best", "vtt/best")
SEARCH_PREFIXES = (
    "ytsearch", "ytsearchall", "ytsearchdate", "bilisearch", "bilisearchall", "bilisearchdate",
    "nicosearch", "soundcloudsearch", "bandcampsearch", "archiveorgsearch",
)


def _check_url(u: Any) -> str:
    if not isinstance(u, str):
        raise proto.ProtocolError(proto.E_INVALID_URL, "url must be a string")
    u = u.strip()
    p = urlparse(u)
    if p.scheme not in ("http", "https") or not p.netloc:
        raise proto.ProtocolError(proto.E_INVALID_URL, "only http/https URLs are supported: %s" % u[:200])
    return u


def normalise_urls(params: Dict[str, Any], allow_empty: bool = False) -> List[str]:
    urls: List[str] = []
    raw = params.get("urls")
    if isinstance(raw, str):
        raw = [raw]
    if isinstance(raw, list):
        for u in raw:
            urls.append(_check_url(u))
    if params.get("url"):
        urls.append(_check_url(params.get("url")))
    seen = set()
    out = []
    for u in urls:
        if u not in seen:
            seen.add(u)
            out.append(u)
    if not out and not allow_empty:
        raise proto.ProtocolError(proto.E_INVALID_URL, "at least one url is required (params.url or params.urls)")
    if len(out) > MAX_URLS:
        raise proto.ProtocolError(proto.E_TOO_MANY_URLS, "too many urls: %d (max %d)" % (len(out), MAX_URLS))
    return out


def _bool(params: Dict[str, Any], key: str, default: bool) -> bool:
    v = params.get(key, default)
    if isinstance(v, str):
        return v.strip().lower() in ("1", "true", "yes", "on")
    return bool(v)


def _int(params: Dict[str, Any], key: str, default: int, lo: int, hi: int) -> int:
    try:
        v = int(params.get(key, default))
    except Exception:  # noqa: BLE001
        v = default
    return max(lo, min(hi, v))


def _float(params: Dict[str, Any], key: str, default: float, lo: float, hi: float) -> float:
    try:
        v = float(params.get(key, default))
    except Exception:  # noqa: BLE001
        v = default
    return max(lo, min(hi, v))


def _sub_langs(params: Dict[str, Any], key: str, default: str = "all") -> List[str]:
    raw = params.get(key, default)
    if isinstance(raw, str):
        parts = [p.strip() for p in raw.split(",") if p.strip()]
    elif isinstance(raw, list):
        parts = [str(p).strip() for p in raw if str(p).strip()]
    else:
        parts = []
    return parts or [default]


def build_job(mode: str, params: Dict[str, Any], cfg: Dict[str, Any]) -> Dict[str, Any]:
    if mode not in MODES:
        raise proto.ProtocolError(proto.E_BAD_REQUEST, "unsupported mode: %s" % mode)
    if not isinstance(params, dict):
        raise proto.ProtocolError(proto.E_BAD_REQUEST, "params must be an object")

    timeout_default = 120.0 if mode in ("download", "audio") else 60.0
    timeout = _float(params, "timeout_s", timeout_default, 5.0, 600.0)
    max_items = _int(params, "max_items", 50, 1, MAX_ITEMS_LIMIT)
    blob_format = str(params.get("blob_format") or "json").strip().lower()
    if blob_format not in ("json", "text"):
        raise proto.ProtocolError(proto.E_INVALID_RULE, "blob_format must be json or text")

    job: Dict[str, Any] = {
        "mode": mode,
        "timeout_s": timeout,
        "max_items": max_items,
        "save_blob": _bool(params, "save_blob", False),
        "blob_format": blob_format,
        "user_agent": params.get("user_agent") or cfg.get("user_agent") or "zYtDlp-LF/0.1",
        "proxy": (str(params.get("proxy")).strip() or None) if params.get("proxy") else None,
        "headers": params.get("headers") if isinstance(params.get("headers"), dict) else {},
    }

    if mode == "search":
        query = str(params.get("query") or "").strip()
        if not query:
            raise proto.ProtocolError(proto.E_BAD_REQUEST, "query is required for ytdlp.search")
        prefix = str(params.get("prefix") or "ytsearch").strip().lower()
        if prefix not in SEARCH_PREFIXES:
            raise proto.ProtocolError(proto.E_INVALID_RULE, "unsupported search prefix: %s" % prefix)
        job.update({"query": query, "prefix": prefix, "limit": _int(params, "limit", 5, 1, 50), "flat": True})
        return job

    allow_empty = mode == "subtitles" and bool(params.get("subtitle_url"))
    urls = normalise_urls(params, allow_empty=allow_empty)
    job["urls"] = urls
    job["url"] = urls[0] if urls else str(params.get("subtitle_url") or "").strip()

    if mode in ("lookup", "playlist"):
        job["flat_playlist"] = _bool(params, "flat_playlist", mode == "playlist")
        job["playlist_items"] = str(params.get("playlist_items") or "").strip() or None
        return job

    if mode == "formats":
        job["video_only"] = _bool(params, "video_only", False)
        job["audio_only"] = _bool(params, "audio_only", False)
        job["combined"] = _bool(params, "combined", False)
        job["min_height"] = _int(params, "min_height", 0, 0, 100000)
        job["max_height"] = _int(params, "max_height", 0, 0, 100000)
        job["limit"] = _int(params, "limit", 200, 1, 1000)
        return job

    if mode in ("download", "audio"):
        fmt = str(params.get("format") or ("bestaudio/best" if mode == "audio" else "bv*+ba/b")).strip()
        if not fmt or len(fmt) > 200 or "\n" in fmt or "\r" in fmt:
            raise proto.ProtocolError(proto.E_INVALID_RULE, "invalid format selector")
        audio_format = str(params.get("audio_format") or "mp3").strip().lower()
        if audio_format not in AUDIO_FORMATS:
            raise proto.ProtocolError(proto.E_INVALID_RULE, "unsupported audio_format: %s (use one of %s)" % (audio_format, ", ".join(AUDIO_FORMATS)))
        max_fs = _int(params, "max_filesize", 50 * 1024 * 1024, MIN_DOWNLOAD_BYTES, MAX_DOWNLOAD_BYTES)
        job.update({
            "format": fmt,
            "audio_format": audio_format,
            "audio_quality": str(params.get("audio_quality") or "128"),
            "output_name": str(params.get("output_name") or "").strip()[:120] or None,
            "max_filesize": max_fs,
            "write_thumbnail": _bool(params, "write_thumbnail", False),
            "write_subtitles": _bool(params, "write_subtitles", False),
            "sub_langs": _sub_langs(params, "sub_langs", "all"),
            "sub_format": str(params.get("sub_format") or "vtt").strip().lower() or "vtt",
            "merge_output_format": str(params.get("merge_output_format") or "mp4").strip().lower() or "mp4",
            "ffmpeg_dir": cfg.get("_ffmpeg_dir") or "",
        })
        return job

    if mode == "thumbnail":
        job["max_thumbnails"] = _int(params, "max_thumbnails", 1, 1, 10)
        job["download"] = _bool(params, "download", True)
        return job

    if mode == "subtitles":
        if params.get("subtitle_url"):
            job["subtitle_url"] = _check_url(params.get("subtitle_url"))
            job["direct"] = True
            job["langs"] = _sub_langs(params, "langs", "und")
        else:
            job["direct"] = False
            job["langs"] = _sub_langs(params, "langs", "all")
            job["auto"] = _bool(params, "auto", True)
        job["download"] = _bool(params, "download", True)
        subfmt = str(params.get("format") or "vtt/best").strip().lower()
        if subfmt not in SUBTITLE_FORMATS:
            raise proto.ProtocolError(proto.E_INVALID_RULE, "unsupported subtitle format: %s" % subfmt)
        job["sub_format"] = subfmt
        return job

    raise proto.ProtocolError(proto.E_BAD_REQUEST, "unsupported mode: %s" % mode)