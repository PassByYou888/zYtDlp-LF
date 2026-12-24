# -*- coding: utf-8 -*-
"""Command line entry point for the zYtDlp-LF service (App "YtDlp", endpoint ipc:ytdlp).

    python ytdlp_lf_service.py                 # bind ipc:ytdlp and serve
    python ytdlp_lf_service.py --endpoint ipc:ytdlp_dev
    python ytdlp_lf_service.py --info
    python ytdlp_lf_service.py --health
    python ytdlp_lf_service.py --selftest --url https://www.w3schools.com/html/mov_bbb.mp4
"""

from __future__ import annotations

import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src")
if SRC not in sys.path:
    sys.path.insert(0, SRC)

DEPLOY = os.path.join(HERE, "deploy")
if os.name == "nt":
    try:
        os.add_dll_directory(DEPLOY)
    except Exception:  # noqa: BLE001
        pass
    os.environ["PATH"] = DEPLOY + os.pathsep + os.environ.get("PATH", "")


class _Tee:
    def __init__(self, path):
        os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
        self._fh = open(path, "a", encoding="utf-8", buffering=1)
        self._lock = __import__("threading").Lock()

    def log(self, msg):
        import time

        line = "%s %s" % (time.strftime("%Y-%m-%d %H:%M:%S"), msg)
        with self._lock:
            try:
                print(msg, flush=True)
            except Exception:  # noqa: BLE001
                pass
            try:
                self._fh.write(line + "\n")
                self._fh.flush()
            except Exception:  # noqa: BLE001
                pass


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(prog="ytdlp_lf_service", description="zYtDlp-LF media extraction and download service over LingoFuse (yt-dlp backend)")
    ap.add_argument("--config", default=None)
    ap.add_argument("--endpoint", default=None)
    ap.add_argument("--info", action="store_true")
    ap.add_argument("--health", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--url", default="https://www.w3schools.com/html/mov_bbb.mp4")
    ap.add_argument("--verbose", action="store_true")
    args = ap.parse_args(argv)

    from ytdlplf import config
    from ytdlplf.engine import YtDlpEngine

    cfg = config.load_config(args.config)
    if args.info or args.health or args.selftest:
        eng = YtDlpEngine(cfg)
        try:
            if args.info:
                print(json.dumps(eng.info(), ensure_ascii=False, indent=2))
                return 0
            if args.health:
                print(json.dumps(eng.health(), ensure_ascii=False, indent=2))
                return 0
            res = eng.lookup({"url": args.url})
            item = (res.get("items") or [{}])[0]
            print(json.dumps({
                "ok": bool(item.get("ok")),
                "id": item.get("id"),
                "title": item.get("title"),
                "extractor": item.get("extractor"),
                "duration": item.get("duration"),
                "formats_count": item.get("formats_count"),
                "error": item.get("error"),
                "elapsed_ms": res.get("elapsed_ms"),
            }, ensure_ascii=False, indent=2))
            return 0 if item.get("ok") else 1
        except Exception as exc:  # noqa: BLE001
            code = getattr(exc, "code", type(exc).__name__)
            print(json.dumps({"ok": False, "error": code, "message": str(exc)}, ensure_ascii=False))
            return 1

    from ytdlplf.lfbridge import YtDlpService

    log_path = os.path.join(cfg.get("log_dir") or os.path.join(HERE, "logs"), "ytdlp_service.log")
    tee = _Tee(log_path)
    svc = YtDlpService(cfg, endpoint=args.endpoint, logger=tee.log, verbose=args.verbose)
    try:
        svc.start()
    except Exception as exc:  # noqa: BLE001
        tee.log("[ytdlp.service] failed to start: %s: %s" % (type(exc).__name__, exc))
        return 2
    try:
        while True:
            import time

            time.sleep(0.5)
    except KeyboardInterrupt:
        svc.stop()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())