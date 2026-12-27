"""CI-only QML positive response witness, disposable loopback peer."""
import json
import os
from pathlib import Path
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

if os.environ.get("FOREST_DEV_CI") != "1" or os.getuid() == 0:
    raise SystemExit("CI_ONLY")
root = Path(__file__).resolve().parent
observed = []


class Peer(BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", "0"))
        if not 0 < n <= 32768:
            self.send_error(400)
            return
        observed.append((self.path, json.loads(self.rfile.read(n))))
        turn = len(observed)
        # Three ordinary replies fragmented at provider packet boundaries.
        # The old one-DELTA-per-STEP parent would exhaust its 1024 wire actions.
        fragments = ["Answer %d" % turn] + (["x"] * 400 if turn > 1 else [])
        body = b"".join((json.dumps({"model":"Cherry:Tree", "message":{"role":"assistant", "content":fragment}, "done":False})+"\n").encode() for fragment in fragments)
        body += b'{"model":"Cherry:Tree","message":{"role":"assistant","content":""},"done":true}\n'
        self.send_response(200)
        self.send_header("Content-Type", "application/x-ndjson")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


with ThreadingHTTPServer(("127.0.0.1", 11434), Peer) as server:
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        result = subprocess.run(
            ["quickshell", "--path", str(root / "shell.qml"), "--no-color"],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            timeout=20, text=True, check=False)
        print(result.stdout, flush=True)
        assert result.returncode == 0
        assert result.stdout.count("CHERRY_DEV_IPC_PASS") == 1
        assert "CHERRY_DEV_IPC_FAIL" not in result.stdout
        assert len(observed) == 4
        history = []
        for turn, (path, request) in enumerate(observed, 1):
            assert path == "/api/chat"
            assert request["model"] == "Cherry:Tree"
            history.append({"role": "user", "content": "Prompt %d" % turn})
            assert request["messages"] == history
            history.append({"role": "assistant", "content": ("Answer %d" % turn) + ("x" * 400 if turn > 1 else "")})
    finally:
        server.shutdown()
        thread.join(2)
