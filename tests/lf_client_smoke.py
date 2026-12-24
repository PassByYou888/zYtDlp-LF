# -*- coding: utf-8 -*-
"""End-to-end smoke test: talk to a running zYtDlp-LF service over LingoFuse.

Run with a Python that has the LingoFuse binding (e.g. the system Python):
    python tests/lf_client_smoke.py [endpoint] [--shutdown-server]
"""

from __future__ import annotations

import functools
import http.server
import json
import os
import socketserver
import sys
import tempfile
import threading

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "src"))
if os.name == "nt":
    try:
        os.add_dll_directory(os.path.join(HERE, "deploy"))
    except Exception:  # noqa: BLE001
        pass
    os.environ["PATH"] = os.path.join(HERE, "deploy") + os.pathsep + os.environ.get("PATH", "")

from ytdlplf import config  # noqa: E402

config.ensure_lingofuse_importable()
from lingofuse import C4  # noqa: E402

URL_DIRECT = "https://www.w3schools.com/html/mov_bbb.mp4"
URL_BBB = "https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/360/Big_Buck_Bunny_360_10s_1MB.mp4"
URL_BILI = "https://www.bilibili.com/video/BV1GJ411x7h7"
URL_BILI_SUB = "https://www.bilibili.com/video/BV1kWUSzSETq"


class _VttHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):  # noqa: A003
        pass


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    endpoint = args[0] if args else "ipc:ytdlp"
    shutdown = "--shutdown-server" in sys.argv
    client = C4("YtDlp", endpoint, timeout=240000)
    checks = []

    def check(name, cond, detail=""):
        checks.append((name, bool(cond)))
        print("[%s] %s %s" % ("PASS" if cond else "FAIL", name, detail))

    info = client.json_call("ytdlp.info", {})
    idata = info.get("data", {})
    check("info", info.get("ok") and idata.get("backend") == "yt-dlp" and idata.get("backend_version") == "2026.12.12",
          "version=%s backend=%s ffmpeg=%s" % (idata.get("version"), idata.get("backend_version"), idata.get("ffmpeg_available")))

    health = client.json_call("ytdlp.health", {})
    hdata = health.get("data", {})
    check("health", health.get("ok") and hdata.get("backend_ready") is True and hdata.get("ffmpeg_available") is True,
          "status=%s" % hdata.get("status"))

    ping = client.json_call("ytdlp.ping", {"note": "smoke"})
    check("ping", ping.get("ok") and ping.get("data", {}).get("pong") is True)

    lk = client.json_call("ytdlp.lookup", {"url": URL_DIRECT})
    it = ((lk.get("data", {}).get("items")) or [{}])[0]
    check("lookup_direct", lk.get("ok") and it.get("ok") and it.get("id") == "mov_bbb" and it.get("extractors_count", it.get("formats_count")) == 1,
          "id=%s extractor=%s ext=%s" % (it.get("id"), it.get("extractor"), it.get("ext")))

    lkb = client.json_call("ytdlp.lookup", {"url": URL_BILI})
    itb = ((lkb.get("data", {}).get("items")) or [{}])[0]
    check("lookup_bilibili", lkb.get("ok") and itb.get("ok") and "Never Gonna Give You Up" in (itb.get("title") or "") and (itb.get("duration") or 0) > 200 and (itb.get("formats_count") or 0) >= 10,
          "title=%r duration=%s formats=%s" % (itb.get("title"), itb.get("duration"), itb.get("formats_count")))

    fm = client.json_call("ytdlp.formats", {"url": URL_BILI})
    fd = fm.get("data", {})
    check("formats_bilibili", fm.get("ok") and fd.get("formats_total") == 15 and fd.get("video_only_count") == 12 and fd.get("audio_only_count") == 3 and bool(fd.get("recommended_format")),
          "total=%s video=%s audio=%s rec=%s" % (fd.get("formats_total"), fd.get("video_only_count"), fd.get("audio_only_count"), fd.get("recommended_format")))

    pl = client.json_call("ytdlp.playlist", {"urls": [URL_DIRECT, URL_BBB, URL_BILI], "flat_playlist": False, "max_items": 10})
    pd = pl.get("data", {})
    check("playlist_batch", pl.get("ok") and pd.get("entries_count") == 3 and pd.get("ok_sources") == 3,
          "entries=%s sources=%s" % (pd.get("entries_count"), pd.get("ok_sources")))

    dl = client.json_call("ytdlp.download", {"url": URL_DIRECT, "format": "best"})
    dd = dl.get("data", {})
    f = dd.get("file") or {}
    check("download_mp4", dl.get("ok") and os.path.isfile(f.get("path", "")) and f.get("size", 0) == 788493 and f.get("ext") == "mp4",
          "file=%s size=%s sha=%s" % (f.get("name"), f.get("size"), (f.get("sha256") or "")[:12]))

    au = client.json_call("ytdlp.audio", {"url": URL_DIRECT, "audio_format": "mp3", "audio_quality": "128"})
    ad = au.get("data", {})
    f = ad.get("file") or {}
    check("audio_mp3", au.get("ok") and os.path.isfile(f.get("path", "")) and f.get("ext") == "mp3" and f.get("size", 0) > 80000 and f.get("mime") == "audio/mpeg",
          "file=%s size=%s" % (f.get("name"), f.get("size")))

    th = client.json_call("ytdlp.thumbnail", {"url": URL_BILI, "max_thumbnails": 1})
    td = th.get("data", {})
    item = (td.get("items") or [{}])[0]
    jpg_head = b""
    if item.get("path") and os.path.isfile(item.get("path")):
        with open(item.get("path"), "rb") as fh:
            jpg_head = fh.read(2)
    check("thumbnail_bilibili", th.get("ok") and item.get("ok") and jpg_head == b"\xff\xd8" and item.get("size", 0) > 10000,
          "file=%s size=%s" % (item.get("name"), item.get("size")))

    sub = client.json_call("ytdlp.subtitles", {"url": URL_BILI_SUB, "langs": "all", "auto": True})
    sd = sub.get("data", {})
    sitem = (sd.get("items") or [{}])[0]
    check("subtitles_bilibili", sub.get("ok") and (sd.get("items_count") or 0) >= 1 and sitem.get("ext") == "xml" and sitem.get("size", 0) > 1000 and os.path.isfile(sitem.get("path", "")),
          "available=%s items=%s file=%s size=%s" % (sd.get("available"), sd.get("items_count"), sitem.get("name"), sitem.get("size")))

    tmp = tempfile.mkdtemp(prefix="zytdlp_vtt_")
    with open(os.path.join(tmp, "sample.vtt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("WEBVTT\n\n00:00:00.000 --> 00:00:02.000\nHello zYtDlp-LF subtitle fixture.\n")
    handler = functools.partial(_VttHandler, directory=tmp)
    httpd = socketserver.TCPServer(("127.0.0.1", 0), handler)
    port = httpd.server_address[1]
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    try:
        sub2 = client.json_call("ytdlp.subtitles", {"subtitle_url": "http://127.0.0.1:%d/sample.vtt" % port, "langs": "en"})
    finally:
        httpd.shutdown()
        httpd.server_close()
    sd2 = sub2.get("data", {})
    sitem2 = (sd2.get("items") or [{}])[0]
    check("subtitles_direct_vtt", sub2.get("ok") and sitem2.get("ext") == "vtt" and "WEBVTT" in (sitem2.get("text_head") or ""),
          "lang=%s chars=%s" % (sitem2.get("lang"), sitem2.get("text_chars")))

    bj = client.json_call("ytdlp.lookup", {"url": URL_BILI, "save_blob": True})
    bjd = bj.get("data", {})
    b = bjd.get("blob") or {}
    check("blob_json", bj.get("ok") and bool(b.get("path")) and os.path.isfile(b.get("path", "")) and os.path.getsize(b.get("path")) == b.get("size") and "items" not in bjd,
          "name=%s size=%s" % (b.get("name"), b.get("size")))

    bt = client.json_call("ytdlp.lookup", {"url": URL_BILI, "save_blob": True, "blob_format": "text"})
    btd = bt.get("data", {})
    b = btd.get("blob") or {}
    text = ""
    if b.get("path") and os.path.isfile(b.get("path")):
        with open(b.get("path"), "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read(4000)
    check("blob_text", bt.get("ok") and b.get("name", "").endswith(".txt") and "Never Gonna Give You Up" in text and "items" not in btd,
          "name=%s chars=%s" % (b.get("name"), btd.get("text_chars")))

    bad = client.json_call("ytdlp.lookup", {"url": "not-a-url"})
    check("error_invalid_url", bad.get("ok") is False and bad.get("error", {}).get("code") == "INVALID_URL", "code=%s" % bad.get("error", {}).get("code"))

    badfmt = client.json_call("ytdlp.audio", {"url": URL_DIRECT, "audio_format": "docx"})
    check("error_invalid_option", badfmt.get("ok") is False and badfmt.get("error", {}).get("code") == "INVALID_RULE", "code=%s" % badfmt.get("error", {}).get("code"))

    passed = sum(1 for _, c in checks if c)
    print("LF_SMOKE %s passed=%d/%d" % ("PASS" if passed == len(checks) else "FAIL", passed, len(checks)))
    if shutdown:
        try:
            client.json_call("ytdlp.shutdown", {"reason": "smoke"})
            print("shutdown requested")
        except Exception as exc:  # noqa: BLE001
            print("shutdown call error (expected on teardown):", exc)
    else:
        try:
            client.json_call("ytdlp.bye", {"reason": "smoke"})
        except Exception as exc:  # noqa: BLE001
            print("bye call error:", exc)
    try:
        C4.full_cleanup()
    except Exception as exc:  # noqa: BLE001
        print("full_cleanup error:", exc)
    return 0 if passed == len(checks) else 1


if __name__ == "__main__":
    try:
        code = main()
    except Exception as exc:  # noqa: BLE001
        print("LF_SMOKE FAIL:", type(exc).__name__, exc)
        code = 1
    sys.stdout.flush()
    sys.stderr.flush()
    os._exit(code)