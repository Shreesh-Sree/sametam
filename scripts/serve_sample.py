"""Local sample-only static web server. Never run it as a public internet server."""
import argparse
import http.client
import os
import re
import socket
import subprocess
import time
import json
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
UUID = r"[0-9a-fA-F-]{36}"
RULES = (
    ("GET", r"/health"),
    ("POST", r"/sessions"),
    ("GET", rf"/sessions/{UUID}"),
    ("DELETE", rf"/sessions/{UUID}"),
    ("POST", rf"/sessions/{UUID}/events"),
    ("GET", rf"/sessions/{UUID}/turns/{UUID}/audio/(question|evidence)"),
)


def allowed(method, path):
    return any(method == verb and re.fullmatch(pattern, path) for verb, pattern in RULES)


EXPECTED_CLIPS = {f"{i}-{kind}.wav" for i in (1, 2, 3) for kind in ("question", "evidence")}


def fixture_audio_directory(directory):
    """Zero clips is an intentional text-only distribution, never a live fallback."""
    entries = [p for p in directory.iterdir() if p.suffix.lower() == ".wav"] if directory.exists() else []
    present = {p.name for p in entries}
    if not present:
        return None
    if present != EXPECTED_CLIPS:
        raise ValueError("Sample audio incomplete: include all six expected WAV clips or none.")
    if any(p.is_symlink() or not p.is_file() or p.stat().st_size == 0 for p in entries):
        raise ValueError("Sample audio invalid: expected WAV clips must be nonempty regular files.")
    return directory


class SampleHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT / "mobile/build/web"), **kwargs)

    def log_message(self, *_):
        pass  # URLs include ephemeral session identifiers.

    def end_headers(self):
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def proxy(self):
        host = self.headers.get("Host", "")
        if host not in {f"127.0.0.1:{self.server.server_port}", f"localhost:{self.server.server_port}"}:
            self.send_error(403)
            return
        if self.headers.get("Origin") not in {None, f"http://{host}"}:
            self.send_error(403)
            return
        path = urlsplit(self.path)
        upstream = path.path.removeprefix("/api")
        if not path.path.startswith("/api/") or path.query or not allowed(self.command, upstream):
            self.send_error(404)
            return
        if self.headers.get("Transfer-Encoding"):
            self.send_error(400)
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self.send_error(400)
            return
        if not 0 <= length <= 8192:
            self.send_error(413)
            return
        body = self.rfile.read(length) if length else None
        conn = http.client.HTTPConnection("127.0.0.1", self.server.gateway_port, timeout=15)
        try:
            conn.request(self.command, upstream, body=body,
                         headers={"Content-Type": "application/json"} if body else {})
            res = conn.getresponse()
            data = res.read(8_000_001)
            if len(data) > 8_000_000:
                self.send_error(502)
                return
            self.send_response(res.status)
            self.send_header("Content-Type", res.getheader("Content-Type", "application/octet-stream"))
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        except (OSError, http.client.HTTPException):
            self.send_error(502)
        finally:
            conn.close()

    def do_GET(self):
        if urlsplit(self.path).path.startswith("/api"):
            self.proxy()
        else:
            super().do_GET()

    def do_POST(self):
        self.proxy()

    do_DELETE = do_POST

    def do_HEAD(self):
        if urlsplit(self.path).path.startswith("/api"):
            self.send_error(405)
        else:
            super().do_HEAD()

    def list_directory(self, _):
        self.send_error(404)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--gateway-port", type=int, default=8080)
    args = parser.parse_args()
    if not (ROOT / "mobile/build/web/index.html").is_file():
        parser.error("build the Flutter web client first")
    gateway = ROOT / "gateway/target/debug/sametam-gateway"
    try:
        audio_dir = fixture_audio_directory(ROOT / "fixtures/audio")
    except ValueError as exc:
        raise SystemExit(str(exc)) from None
    # Explicit allowlist; never inherit a paid provider key or worker configuration.
    env = {"PATH": os.environ.get("PATH", ""), "SAMETAM_BIND": f"127.0.0.1:{args.gateway_port}",
           "SAMETAM_SAMPLE_ONLY": "1"}
    if audio_dir is not None:
        env["FIXTURE_AUDIO_DIR"] = str(audio_dir)
    # Refuse an occupied upstream port rather than forwarding to an unrelated service.
    with socket.socket() as probe:
        try:
            probe.bind(("127.0.0.1", args.gateway_port))
        except OSError:
            parser.error("gateway port already occupied")
    with ThreadingHTTPServer(("127.0.0.1", args.port), SampleHandler) as server:
        server.gateway_port = args.gateway_port
        with subprocess.Popen([str(gateway)], env=env) as proc:
            try:
                deadline = time.monotonic() + 10
                while True:
                    if proc.poll() is not None or time.monotonic() > deadline:
                        raise RuntimeError("Sample gateway failed to start")
                    try:
                        conn = http.client.HTTPConnection("127.0.0.1", args.gateway_port, timeout=1)
                        conn.request("GET", "/health")
                        response = conn.getresponse()
                        health = json.loads(response.read())
                        conn.close()
                        if response.status == 200 and health.get("mode") == "fixture" and health.get("photo_enabled") is False and health.get("fixture_audio_available") is (audio_dir is not None):
                            if proc.poll() is None:
                                break
                    except (OSError, ValueError, http.client.HTTPException):
                        pass
                    time.sleep(.1)
                print(f"Sample only ({'local audio' if audio_dir else 'text-only'}): http://127.0.0.1:{args.port}", flush=True)
                server.serve_forever()
            except KeyboardInterrupt:
                pass
            finally:
                proc.terminate()


if __name__ == "__main__":
    main()
