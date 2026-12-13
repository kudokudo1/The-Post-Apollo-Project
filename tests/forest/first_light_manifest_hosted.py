"""R10b: manual-only pinned public metadata diagnostic, no artifact staging."""
import http.client
import json
import os
from pathlib import Path
import re
import signal
import ssl
import stat
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
import first_light_stage1 as stage
import first_light_manifest_evidence as evidence
from first_light_stage1_launcher import close_extra_fds, STAGE_ENV

class DiagnosticHold(ValueError):
    pass

def require(ok, reason):
    if not ok:
        raise DiagnosticHold(reason)

def preflight():
    require(sys.argv[1:] == [] and sys.platform == "linux", "SCOPE")
    require(set(os.environ) == STAGE_ENV and
            os.environ.get("PATH") == "/usr/bin:/bin" and
            os.environ.get("LANG") == "C.UTF-8" and
            os.getuid() != 0 and os.uname().machine == "x86_64" and
            os.environ.get("RUNNER_ENVIRONMENT") == "github-hosted" and
            os.environ.get("RUNNER_ARCH") == "X64" and
            os.environ.get("ImageOS") == "ubuntu24" and
            re.fullmatch(r"[0-9.]+", os.environ.get("ImageVersion", "")) is not None and
            os.environ.get("GITHUB_ACTIONS") == "true" and
            os.environ.get("GITHUB_EVENT_NAME") == "workflow_dispatch" and
            os.environ.get("GITHUB_RUN_ATTEMPT") == "1", "SCOPE")
    info = Path("/etc/os-release").read_text(encoding="utf-8")
    require('VERSION_ID="24.04"' in info and "ID=ubuntu" in info, "SCOPE")
    null, stdin = os.stat("/dev/null"), os.fstat(0)
    require(stat.S_ISCHR(stdin.st_mode) and stdin.st_rdev == null.st_rdev, "STDIN")
    os.fstat(1)
    os.fstat(2)
    close_extra_fds()
    stage.require_closed_fds()

def remaining(deadline):
    left = deadline - time.monotonic()
    require(left > 0, "DEADLINE")
    return left

def read_body(response, deadline):
    require(response.status == 200, "HTTP_REFUSED")
    headers = response.getheaders()
    def values(key):
        return [v for k, v in headers if k.lower() == key]
    encoding, lengths, transfer = (values(k) for k in
                                   ("content-encoding", "content-length", "transfer-encoding"))
    require(encoding in ([], ["identity"]), "CONTENT_ENCODING")
    # Accept only explicit unambiguous fixed-length framing. The raw
    # HTTPResponse buffer is read to EOF (Connection: close); do not let
    # HTTPResponse.read silently hide bytes beyond Content-Length.
    require(not transfer and len(lengths) == 1, "FRAMING")
    value = lengths[0]
    require(re.fullmatch(r"[0-9]{1,5}", value) is not None, "CONTENT_LENGTH")
    size = int(value)
    require(0 < size <= stage.MANIFEST_LIMIT, "CONTENT_LENGTH")
    require(response.fp is not None, "FRAMING")
    body = bytearray()
    while len(body) <= size:
        remaining(deadline)
        chunk = response.fp.read(min(8192, size - len(body) + 1))
        remaining(deadline)
        if not chunk:
            break
        body.extend(chunk)
        require(len(body) <= size, "TRAILING_BYTES")
    require(len(body) == size, "INCOMPLETE")
    return bytes(body)

def diagnostic(deadline):
    """One direct fixed request. No CLI input, file output or retry."""
    target = stage.target(stage.REGISTRY + "manifests/2b", "manifest")
    conn = http.client.HTTPSConnection(target.hostname,
        timeout=min(8, remaining(deadline)), context=ssl.create_default_context())
    response = None
    try:
        conn.connect()
        remaining(deadline)
        conn.sock.settimeout(min(8, remaining(deadline)))
        conn.request("GET", target.path, headers={
            "Accept": "application/vnd.docker.distribution.manifest.v2+json",
            "Accept-Encoding": "identity",
            "Connection": "close",
            "User-Agent": "Forest-R10-public-metadata"})
        response = conn.getresponse()
        raw = read_body(response, deadline)
        remaining(deadline)
        report = evidence.classify(raw)
        remaining(deadline)
        return report
    finally:
        try:
            if response is not None:
                response.close()
        finally:
            conn.close()

def main():
    # SIGALRM also bounds DNS and buffered reads; external GNU timeout
    # remains the independent process retirement boundary.
    def expired(_signum, _frame):
        raise DiagnosticHold("DEADLINE")
    signal.signal(signal.SIGALRM, expired)
    signal.setitimer(signal.ITIMER_REAL, 25)
    deadline = time.monotonic() + 25
    try:
        preflight()
        result = diagnostic(deadline)
        output = json.dumps(result, sort_keys=True, separators=(",", ":"))
        require(len(output) <= 16384, "REPORT_BOUND")
        remaining(deadline)
        print(output, flush=True)
        return 0
    except DiagnosticHold as exc:
        # Only locally defined constant codes reach the log.
        allowed = {"SCOPE", "STDIN", "DEADLINE", "HTTP_REFUSED",
                   "CONTENT_ENCODING", "FRAMING", "CONTENT_LENGTH",
                   "TRAILING_BYTES", "INCOMPLETE", "REPORT_BOUND"}
        code = str(exc) if str(exc) in allowed else "REFUSED"
    except stage.Hold as exc:
        code = str(exc) if str(exc) in {"MANIFEST_DIGEST", "MANIFEST_JSON",
                                      "DUPLICATE_JSON_KEY"} else "REFUSED"
    except Exception:
        code = "DIRECT_TLS_OR_NETWORK_UNAVAILABLE"
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
    print("R10_MANIFEST_HOLD " + code, flush=True)
    return 2

if __name__ == "__main__":
    sys.exit(main())
