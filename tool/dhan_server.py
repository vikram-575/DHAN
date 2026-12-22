"""Dhan Manager local server.

Serves the web app from build/web and keeps all business data in a file on
this computer:  <project>/data/dhan_data.json
A copy is also kept per day in data/backups/ (last 90 days).

Modes:
  python tool/dhan_server.py                     this computer only (127.0.0.1)
  python tool/dhan_server.py --wifi --pin 4321   also phones/tablets on the same
                                                  WiFi, after entering the PIN

Every save carries the revision it was based on. If another device saved in
between, the save is refused (HTTP 409) so nobody's entry is silently lost.
"""

from __future__ import annotations

import argparse
import datetime as dt
import functools
import hashlib
import hmac
import http.server
import json
import os
import socket
import sys
import threading
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB_DIR = ROOT / "build" / "web"
DATA_DIR = ROOT / "data"
DATA_FILE = DATA_DIR / "dhan_data.json"
BACKUP_DIR = DATA_DIR / "backups"
KEEP_BACKUPS = 90
MAX_BODY = 100 * 1024 * 1024  # 100 MB
COOKIE = "dhan_pin"

_lock = threading.Lock()
_pin_token: str | None = None  # sha256 of the PIN, set in --wifi mode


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


def _rev() -> str:
    """Revision of the data file: changes on every save."""
    try:
        return str(DATA_FILE.stat().st_mtime_ns)
    except FileNotFoundError:
        return ""


def _lan_ips() -> list[str]:
    ips: set[str] = set()
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))  # no packet is sent; picks the WiFi/LAN address
        ips.add(s.getsockname()[0])
        s.close()
    except OSError:
        pass
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ips.add(info[4][0])
    except OSError:
        pass
    return sorted(ip for ip in ips if not ip.startswith("127."))


LOGIN_PAGE = """<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Dhan Manager</title>
<style>body{font-family:system-ui,sans-serif;background:#f4f5f0;display:flex;min-height:100vh;
align-items:center;justify-content:center;margin:0}form{background:#fff;padding:28px;border-radius:16px;
box-shadow:0 2px 12px #0001;width:280px;text-align:center}h1{color:#1d5c3a;font-size:22px;margin:0 0 6px}
p{color:#666;font-size:14px;margin:0 0 18px}input{font-size:22px;letter-spacing:6px;text-align:center;
width:100%;box-sizing:border-box;padding:10px;border:1px solid #ccc;border-radius:10px}
button{margin-top:14px;width:100%;padding:12px;font-size:16px;border:0;border-radius:10px;
background:#1d5c3a;color:#fff}.err{color:#b3261e;margin-top:10px;font-size:14px}</style></head>
<body><form method="post" action="/login"><h1>Dhan Manager</h1><p>Enter PIN to open</p>
<input name="pin" type="password" inputmode="numeric" autofocus required>
<button type="submit">Open</button>%ERR%</form></body></html>"""


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self) -> None:
        # Never let the browser keep an old copy of the app or the data.
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, fmt: str, *args) -> None:  # quieter console
        if self.path.startswith("/api/") or self.path.startswith("/login"):
            sys.stderr.write("%s %s %s\n" % (self.log_date_time_string(), self.client_address[0], fmt % args))

    # --- helpers -----------------------------------------------------------
    def _route(self) -> str:
        return self.path.split("?")[0]

    def _is_local(self) -> bool:
        return self.client_address[0] in ("127.0.0.1", "::1")

    def _authorized(self) -> bool:
        if _pin_token is None or self._is_local():
            return True
        for part in (self.headers.get("Cookie") or "").split(";"):
            k, _, v = part.strip().partition("=")
            if k == COOKIE and hmac.compare_digest(v, _pin_token):
                return True
        return False

    def _json(self, code: int, obj: object, extra: dict[str, str] | None = None) -> None:
        body = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def _login_page(self, error: bool = False) -> None:
        body = LOGIN_PAGE.replace("%ERR%", '<div class="err">Wrong PIN</div>' if error else "").encode("utf-8")
        self.send_response(401 if error else 200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    # --- routes ------------------------------------------------------------
    def do_GET(self) -> None:
        route = self._route()
        if not self._authorized():
            if route.startswith("/api/"):
                self._json(401, {"error": "PIN required"})
            else:
                self._login_page()
            return
        if route == "/api/data":
            with _lock:
                if not DATA_FILE.exists():
                    self._json(404, {"error": "no data yet"})
                    return
                body = DATA_FILE.read_bytes()
                rev = _rev()
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("X-Dhan-Rev", rev)
            self.end_headers()
            self.wfile.write(body)
            return
        if route == "/api/info":
            self._json(200, {"dataFile": str(DATA_FILE), "backups": str(BACKUP_DIR), "rev": _rev()})
            return
        super().do_GET()

    def do_POST(self) -> None:
        if self._route() != "/login" or _pin_token is None:
            self._json(404, {"error": "not found"})
            return
        length = min(int(self.headers.get("Content-Length", "0") or 0), 4096)
        form = urllib.parse.parse_qs(self.rfile.read(length).decode("utf-8", "replace"))
        pin = (form.get("pin") or [""])[0].strip()
        if not hmac.compare_digest(hashlib.sha256(pin.encode()).hexdigest(), _pin_token):
            self._login_page(error=True)
            return
        self.send_response(303)
        self.send_header("Location", "/")
        self.send_header(
            "Set-Cookie", f"{COOKIE}={_pin_token}; Path=/; Max-Age={60 * 60 * 24 * 30}; HttpOnly; SameSite=Strict"
        )
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_PUT(self) -> None:
        if self._route() != "/api/data":
            self._json(404, {"error": "not found"})
            return
        if not self._authorized():
            self._json(401, {"error": "PIN required"})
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
        base = self.headers.get("X-Dhan-Rev")
        with _lock:
            current = _rev()
            # Another device saved since this one loaded: refuse, so its entry is not wiped.
            if base is not None and base != current:
                self._json(409, {"error": "changed on another device", "rev": current})
                return
            DATA_DIR.mkdir(parents=True, exist_ok=True)
            _write_atomic(DATA_FILE, text)
            _backup(text)
            new_rev = _rev()
        self._json(200, {"ok": True, "rev": new_rev}, {"X-Dhan-Rev": new_rev})


def main() -> None:
    global _pin_token
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--wifi", action="store_true", help="also allow phones/tablets on the same WiFi")
    ap.add_argument("--pin", default="", help="PIN other devices must enter (required with --wifi)")
    args = ap.parse_args()
    if not (WEB_DIR / "index.html").exists():
        sys.exit(f"Web app not built. Run: flutter build web --release -O1  (looked in {WEB_DIR})")
    if args.wifi:
        pin = args.pin.strip()
        if len(pin) < 4:
            sys.exit("WiFi mode needs a PIN of at least 4 digits, e.g. --pin 4321")
        _pin_token = hashlib.sha256(pin.encode()).hexdigest()
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    handler = functools.partial(Handler, directory=str(WEB_DIR))
    host = "0.0.0.0" if args.wifi else "127.0.0.1"
    server = http.server.ThreadingHTTPServer((host, args.port), handler)
    print(f"Dhan Manager running at http://localhost:{args.port}")
    if args.wifi:
        ips = _lan_ips()
        if ips:
            print("On phones/tablets connected to the same WiFi, open:")
            for ip in ips:
                print(f"    http://{ip}:{args.port}")
        print("They will be asked for the PIN once.")
    print(f"Data file: {DATA_FILE}")
    print("Keep this window open while using the app. Press Ctrl+C to stop.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
