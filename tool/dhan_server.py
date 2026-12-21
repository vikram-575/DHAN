"""Dhan Manager local server.

Serves the web app from build/web and keeps all business data in a file on
this computer:  <project>/data/dhan_data.json
A copy is also kept per day in data/backups/ (last 90 days).

Only this computer can reach it (bound to 127.0.0.1).

Run:  python tool/dhan_server.py            (default port 8080)
      python tool/dhan_server.py --port 8090
"""

from __future__ import annotations

import argparse
import datetime as dt
import functools
import http.server
import json
import os
import sys
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB_DIR = ROOT / "build" / "web"
DATA_DIR = ROOT / "data"
DATA_FILE = DATA_DIR / "dhan_data.json"
BACKUP_DIR = DATA_DIR / "backups"
KEEP_BACKUPS = 90
MAX_BODY = 100 * 1024 * 1024  # 100 MB

_lock = threading.Lock()


def _write_atomic(path: Path, text: str) -> None:
    tmp = path.with_suffix(path.suffix + ".tmp")
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def _backup(text: str) -> None:
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    _write_atomic(BACKUP_DIR / f"dhan_data_{dt.date.today().isoformat()}.json", text)
    old = sorted(BACKUP_DIR.glob("dhan_data_*.json"))
    for f in old[:-KEEP_BACKUPS]:
        try:
            f.unlink()
        except OSError:
            pass


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self) -> None:
        # Never let the browser keep an old copy of the app or the data.
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, fmt: str, *args) -> None:  # quieter console
        if self.path.startswith("/api/"):
            sys.stderr.write("%s %s\n" % (self.log_date_time_string(), fmt % args))

    def _json(self, code: int, obj: object) -> None:
        body = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        if self.path.split("?")[0] == "/api/data":
            with _lock:
                if not DATA_FILE.exists():
                    self._json(404, {"error": "no data yet"})
                    return
                body = DATA_FILE.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        if self.path.split("?")[0] == "/api/info":
            self._json(200, {"dataFile": str(DATA_FILE), "backups": str(BACKUP_DIR)})
            return
        super().do_GET()

    def do_PUT(self) -> None:
        if self.path.split("?")[0] != "/api/data":
            self._json(404, {"error": "not found"})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            length = 0
        if length <= 0 or length > MAX_BODY:
            self._json(400, {"error": "bad size"})
            return
        raw = self.rfile.read(length)
        try:
            payload = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            self._json(400, {"error": "invalid json"})
            return
        if not isinstance(payload, dict) or payload.get("app") != "Dhan Manager":
            self._json(400, {"error": "not dhan manager data"})
            return
        text = json.dumps(payload, ensure_ascii=False, indent=1)
        with _lock:
            DATA_DIR.mkdir(parents=True, exist_ok=True)
            _write_atomic(DATA_FILE, text)
            _backup(text)
        self._json(200, {"ok": True})


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8080)
    args = ap.parse_args()
    if not (WEB_DIR / "index.html").exists():
        sys.exit(f"Web app not built. Run: flutter build web --release  (looked in {WEB_DIR})")
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    handler = functools.partial(Handler, directory=str(WEB_DIR))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", args.port), handler)
    print(f"Dhan Manager running at http://localhost:{args.port}")
    print(f"Data file: {DATA_FILE}")
    print("Keep this window open while using the app. Press Ctrl+C to stop.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
