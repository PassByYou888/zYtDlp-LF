# -*- coding: utf-8 -*-
"""Engine-level smoke test for zYtDlp-LF (no LingoFuse layer).

Run with the worker interpreter from the repository root:
    python tests/service_smoke.py
"""

from __future__ import annotations

import functools
import hashlib
import http.server
import json
import os
import socketserver
import sys
import tempfile
import threading
import time

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "src"))

from ytdlplf import config, proto  # noqa: E402
from ytdlplf.engine import YtDlpEngine  # noqa: E402

URL_DIRECT = "https://www.w3schools.com/html/mov_bbb.mp4"
URL_BBB = "https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/360/Big_Buck_Bunny_360_10s_1MB.mp4"
URL_BILI = "https://www.bilibili.com/video/BV1GJ411x7h7"
URL_BILI_SUB = "https://www.bilibili.com/video/BV1kWUSzSETq"


class _VttHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):  # noqa: A003
        pass


def _start_vtt_server(directory: str):
    handler = functools.partial(_VttHandler, directory=directory)
    httpd = socketserver.TCPServer(("127.0.0.1", 0), handler)
    port = httpd.server_address[1]
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    return httpd, port


def _sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    cfg = config.load_config()
    eng = YtDlpEngine(cfg)
    checks = []

    def check(name, cond, detail=""):
        checks.append((name, bool(cond)))
        print("[%s] %s %s" % ("PASS" if cond else "FAIL", name, detail))

    t0 = time.time()
    # 1 lookup direct
    r = eng.lookup({"url": URL_DIRECT})
    it = (r.get("items") or [{}])[0]
    check("lookup_direct", it.get("ok") and it.get("id") == "mov_bbb" and it.get("ext") == "mp4" and it.get("formats_count") == 1,
          "id=%s extractor=%s ext=%s" % (it.get("id"), it.get("extractor"), it.get("ext")))

    # 2 lookup bilibili
    r = eng.lookup({"url": URL_BILI})
    it = (r.get("items") or [{}])[0]
    check("lookup_bilibili", it.get("ok") and it.get("id") == "BV1GJ411x7h7" and "Never Gonna Give You Up" in (it.get("title") or "") and (it.get("duration") or 0) > 200 and (it.get("formats_count") or 0) >= 10,
          "title=%r duration=%s formats=%s" % (it.get("title"), it.get("duration"), it.get("formats_count")))

    # 3 formats bilibili
    r = eng.formats({"url": URL_BILI})
    check("formats_bilibili", r.get("ok") and r.get("formats_total") == 15 and r.get("video_only_count") == 12 and r.get("audio_only_count") == 3 and bool(r.get("recommended_format")),
          "total=%s video=%s audio=%s default=%s rec=%s" % (r.get("formats_total"), r.get("video_only_count"), r.get("audio_only_count"), r.get("default_format"), r.get("recommended_format")))

    # 4 formats filter audio only
    r = eng.formats({"url": URL_BILI, "audio_only": True, "limit": 5})
    check("formats_filter_audio", r.get("ok") and r.get("formats_count") == 3 and all(f.get("audio_only") for f in (r.get("formats") or [])),
          "count=%s ids=%s" % (r.get("formats_count"), [f.get("format_id") for f in (r.get("formats") or [])]))

    # 5 playlist batch of 3 urls (non-flat rich metadata)
    r = eng.playlist({"urls": [URL_DIRECT, URL_BBB, URL_BILI], "flat_playlist": False, "max_items": 10})
    check("playlist_batch", r.get("ok") and r.get("entries_count") == 3 and r.get("ok_sources") == 3 and r.get("playlists_count") == 0,
          "entries=%s sources=%s titles=%s" % (r.get("entries_count"), r.get("ok_sources"), [e.get("title") for e in (r.get("entries") or [])]))

    # 6 download mp4
    r = eng.download({"url": URL_DIRECT, "format": "best"})
    f = r.get("file") or {}
    p = f.get("path") or ""
    ok = (r.get("ok") and f.get("exists", True) and os.path.isfile(p) and os.path.getsize(p) == f.get("size") and f.get("size", 0) > 700000
          and _sha256(p) == f.get("sha256") and f.get("mime") == "video/mp4")
    check("download_mp4", ok, "path=%s size=%s sha=%s" % (os.path.basename(p), f.get("size"), (f.get("sha256") or "")[:12]))

    # 7 audio mp3
    r = eng.audio({"url": URL_DIRECT, "audio_format": "mp3", "audio_quality": "128"})
    f = r.get("file") or {}
    p = f.get("path") or ""
    ok = (r.get("ok") and os.path.isfile(p) and f.get("ext") == "mp3" and f.get("size", 0) > 80000 and f.get("mime") == "audio/mpeg"
          and _sha256(p) == f.get("sha256"))
    check("audio_mp3", ok, "path=%s size=%s mime=%s" % (os.path.basename(p), f.get("size"), f.get("mime")))

    # 8 audio m4a
    r = eng.audio({"url": URL_DIRECT, "audio_format": "m4a", "audio_quality": "128"})
    f = r.get("file") or {}
    p = f.get("path") or ""
    check("audio_m4a", r.get("ok") and os.path.isfile(p) and f.get("ext") == "m4a" and f.get("size", 0) > 80000,
          "path=%s size=%s" % (os.path.basename(p), f.get("size")))

    # 9 thumbnail bilibili
    r = eng.thumbnail({"url": URL_BILI, "max_thumbnails": 1})
    items = r.get("items") or []
    it = items[0] if items else {}
    p = it.get("path") or ""
    head = b""
    if p and os.path.isfile(p):
        with open(p, "rb") as fh:
            head = fh.read(2)
    check("thumbnail_bilibili", r.get("ok") and it.get("ok") and os.path.isfile(p) and it.get("size", 0) > 10000 and head == b"\xff\xd8",
          "size=%s ext=%s url=%s" % (it.get("size"), it.get("ext"), (it.get("url") or "")[:60]))

    # 10 subtitles bilibili (danmaku track)
    r = eng.subtitles({"url": URL_BILI_SUB, "langs": "all", "auto": True, "sub_format": "vtt/best"})
    it = (r.get("items") or [{}])[0]
    p = it.get("path") or ""
    check("subtitles_bilibili", r.get("ok") and (r.get("items_count") or 0) >= 1 and it.get("ext") == "xml" and it.get("size", 0) > 1000 and os.path.isfile(p),
          "available=%s auto=%s items=%s file=%s size=%s" % (r.get("available"), r.get("automatic"), r.get("items_count"), os.path.basename(p), it.get("size")))

    # 11 subtitles direct URL via local HTTP fixture
    tmp = tempfile.mkdtemp(prefix="zytdlp_vtt_")
    with open(os.path.join(tmp, "sample.vtt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("WEBVTT\n\n00:00:00.000 --> 00:00:02.000\nHello zYtDlp-LF subtitle fixture.\n\n00:00:02.000 --> 00:00:04.000\nSecond cue line.\n")
    httpd, port = _start_vtt_server(tmp)
    try:
        r = eng.subtitles({"subtitle_url": "http://127.0.0.1:%d/sample.vtt" % port, "langs": "en"})
    finally:
        httpd.shutdown()
        httpd.server_close()
    it = (r.get("items") or [{}])[0]
    check("subtitles_direct_vtt", r.get("ok") and it.get("ext") == "vtt" and "WEBVTT" in (it.get("text_head") or "") and it.get("text_chars", 0) > 40,
          "lang=%s chars=%s head=%r" % (it.get("lang"), it.get("text_chars"), (it.get("text_head") or "")[:30]))

    # 12 blob json zero-copy
    r = eng.lookup({"url": URL_BILI, "save_blob": True})
    b = r.get("blob") or {}
    check("blob_json", bool(b.get("path")) and os.path.isfile(b.get("path")) and os.path.getsize(b.get("path")) == b.get("size") and "items" not in r,
          "name=%s size=%s fields=%s" % (b.get("name"), b.get("size"), sorted(k for k in r.keys() if k in ("blob", "mode", "job_id"))))

    # 13 blob text
    r = eng.lookup({"url": URL_BILI, "save_blob": True, "blob_format": "text"})
    b = r.get("blob") or {}
    text = ""
    if b.get("path") and os.path.isfile(b.get("path")):
        with open(b.get("path"), "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read(2000)
    check("blob_text", b.get("name", "").endswith(".txt") and "Never Gonna Give You Up" in text and "items" not in r,
          "name=%s text_chars=%s" % (b.get("name"), r.get("text_chars")))

    # 14 error invalid url
    code = ""
    try:
        eng.lookup({"url": "not-a-url"})
    except proto.ProtocolError as exc:
        code = exc.code
    check("error_invalid_url", code == "INVALID_URL", "code=%s" % code)

    # 15 error invalid audio format
    code = ""
    try:
        eng.audio({"url": URL_DIRECT, "audio_format": "docx"})
    except proto.ProtocolError as exc:
        code = exc.code
    check("error_invalid_option", code == "INVALID_RULE", "code=%s" % code)

    passed = sum(1 for _, c in checks if c)
    elapsed = round(time.time() - t0, 2)
    print("ENGINE_SMOKE %s passed=%d/%d elapsed_s=%s" % ("PASS" if passed == len(checks) else "FAIL", passed, len(checks), elapsed))
    out = {"ok": passed == len(checks), "passed": passed, "total": len(checks), "elapsed_s": elapsed,
           "checks": [{"name": n, "pass": c} for n, c in checks]}
    with open(os.path.join(HERE, "service_smoke_out.json"), "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, indent=2)
    return 0 if passed == len(checks) else 1


if __name__ == "__main__":
    raise SystemExit(main())