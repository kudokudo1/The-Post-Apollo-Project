"""Bounded, read-only GitHub notification observation over the existing gh CLI.

Never extracts credentials, writes remote state, logs raw gh output or follows
response-provided URLs. Only the fixed public GitHub host is admitted.
"""
import datetime
import email.utils
import json
import os
import re
import selectors
import subprocess
import sys
import time

MAX_RESPONSE = 2_000_000
MAX_PAGE = 50
MIN_INTERVAL = 60
DEFAULT_FAILURE = 300
ID = re.compile(r"[1-9][0-9]{0,19}\Z")
SLUG = re.compile(r"[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_.-]{1,100}\Z")
STAMP = re.compile(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\Z")
REASON = re.compile(r"[a-z][a-z_]{0,63}\Z")


def http_date(value):
    if not isinstance(value, str) or not 20 <= len(value) <= 40 or '\r' in value or '\n' in value:
        return ""
    try:
        stamp = email.utils.parsedate_to_datetime(value)
        if stamp.tzinfo is None:
            return ""
        # Preserve an admitted server date EXACTLY for the conditional request.
        if email.utils.format_datetime(stamp.astimezone(datetime.timezone.utc), usegmt=True) != value:
            return ""
        return value
    except (TypeError, ValueError, OverflowError):
        return ""


def run_gh(args):
    env = dict(os.environ)
    env.pop("GH_DEBUG", None)
    env.pop("DEBUG", None)
    env["GH_PROMPT_DISABLED"] = "1"
    env["GH_PAGER"] = "cat"
    env["NO_COLOR"] = "1"
    # No stderr/raw body ever crosses this helper's output boundary on failure.
    argv = ["gh", "api", "--hostname", "github.com", "--method", "GET", *args]
    with subprocess.Popen(argv, env=env, stdin=subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as child:
        deadline = time.monotonic() + 12
        output = bytearray()
        try:
            with selectors.DefaultSelector() as selector:
                selector.register(child.stdout, selectors.EVENT_READ)
                while True:
                    remain = deadline - time.monotonic()
                    if remain <= 0 or not selector.select(remain):
                        raise subprocess.TimeoutExpired(argv, 12)
                    chunk = os.read(child.stdout.fileno(), 65536)
                    if not chunk:
                        break
                    output.extend(chunk)
                    if len(output) > MAX_RESPONSE:
                        raise ValueError("response too large")
            return subprocess.CompletedProcess(argv, child.wait(timeout=max(.01,deadline-time.monotonic())), bytes(output))
        except BaseException:
            child.kill()
            child.wait()
            raise


def account(run):
    result = run(["user", "--jq", ".id"])
    value = result.stdout.decode("ascii", errors="ignore").strip() if len(result.stdout) <= 32 else ""
    return value if result.returncode == 0 and ID.fullmatch(value) else ""


def parse_http(raw):
    if len(raw) > MAX_RESPONSE:
        raise ValueError("oversize")
    # gh --include emits CRLF or LF depending on the installed version.
    match = re.match(rb"HTTP/[0-9.]+ ([0-9]{3})[^\r\n]*\r?\n", raw)
    if not match:
        raise ValueError("status")
    separator = re.search(rb"\r?\n\r?\n", raw)
    if not separator or separator.start() > 16384:
        raise ValueError("headers")
    headers = {}
    for line in raw[match.end():separator.start()].splitlines():
        key, sep, value = line.partition(b":")
        if sep:
            headers[key.decode("ascii", errors="ignore").lower()] = value.decode("ascii", errors="ignore").strip()
    return int(match.group(1)), headers, raw[separator.end():]


def number(value, default=0):
    try:
        n = int(value)
        return n if 0 <= n < 10**12 else default
    except (ValueError, TypeError):
        return default


def interval(headers, status, now):
    seconds = max(MIN_INTERVAL, number(headers.get("x-poll-interval"), MIN_INTERVAL))
    retry = headers.get("retry-after", "")
    retry_seconds = number(retry)
    if http_date(retry):
        retry_seconds = max(0, int(email.utils.parsedate_to_datetime(retry).timestamp() - now) + 1)
    seconds = max(seconds, retry_seconds)
    if status in (403, 429) and headers.get("x-ratelimit-remaining") == "0":
        seconds = max(seconds, number(headers.get("x-ratelimit-reset")) - int(now) + 1)
    if status not in (200, 304):
        seconds = max(seconds, DEFAULT_FAILURE)
    return seconds


def normalize(row):
    if not isinstance(row, dict) or row.get("unread") is not True:
        return None
    tid = row.get("id", "")
    updated = row.get("updated_at", "")
    repo = row.get("repository", {})
    subject = row.get("subject", {})
    if not isinstance(repo, dict) or not isinstance(subject, dict):
        return None
    slug, title, kind, url = (repo.get("full_name", ""), subject.get("title", ""),
                              subject.get("type", ""), subject.get("url", ""))
    reason = row.get("reason", "")
    if not all(isinstance(v, str) for v in (tid, updated, slug, title, kind, url, reason)):
        return None
    if not ID.fullmatch(tid) or not STAMP.fullmatch(updated) or not SLUG.fullmatch(slug):
        return None
    if any(p in (".", "..") for p in slug.split("/")):
        return None
    try:
        datetime.datetime.strptime(updated, "%Y-%m-%dT%H:%M:%SZ")
    except ValueError:
        return None
    if not title.strip() or len(title) > 1024 or any(ord(c) < 32 for c in title):
        return None
    # Only issue/PR have a proven exact browser route in this slice.
    resource = {"Issue": "issues", "PullRequest": "pulls"}.get(kind)
    if not resource:
        return None
    match = re.fullmatch(r"https://api\.github\.com/repos/" + re.escape(slug) +
                         "/" + resource + r"/([1-9][0-9]{0,14})", url, flags=re.IGNORECASE)
    if not match or not REASON.fullmatch(reason):
        return None
    return dict(thread=tid, updated=updated, repository=slug, title=title,
                kind=kind, number=int(match.group(1)), reason=reason)


def observe(expected_account, last_modified, run=run_gh, now=None):
    now = time.time() if now is None else now
    result = dict(status="UNAVAILABLE", account="", modified="", seconds=DEFAULT_FAILURE,
                  items=[], limited=False, unsupported=0)
    try:
        observed = account(run)
        if not observed:
            result["status"] = "AUTH REQUIRED"
            return result
        # Initial explicit user opt-in binds to one existing gh account. A
        # later account switch requires disable/re-enable rather than reading it.
        if expected_account and expected_account != observed:
            result["status"] = "ACCOUNT CHANGED // RE-ENABLE"
            result["seconds"] = 900
            return result
        args = ["--include", "-H", "Accept: application/vnd.github+json",
                "notifications?all=false&per_page=50"]
        conditional = http_date(last_modified) if expected_account == observed else ""
        if conditional:
            args.extend(["-H", "If-Modified-Since: " + conditional])
        reply = run(args)
        status, headers, body = parse_http(reply.stdout)
        result["seconds"] = interval(headers, status, now)
        result["status"] = {401:"AUTH REQUIRED",403:"FORBIDDEN // CHECK GH SCOPE",
                            429:"RATE LIMITED",422:"BACKOFF // VALIDATION"}.get(status,"UNAVAILABLE")
        if status not in (200, 304):
            return result
        if account(run) != observed:
            result["status"] = "ACCOUNT CHANGED // RE-ENABLE"
            result["seconds"] = max(result["seconds"], 900)
            return result
        result["account"] = observed
        if status == 304:
            result["status"] = "NOT MODIFIED"
            result["modified"] = http_date(headers.get("last-modified")) or conditional
            return result
        if reply.returncode != 0:
            raise ValueError("transport")
        rows = json.loads(body)
        if not isinstance(rows, list) or len(rows) > MAX_PAGE:
            raise ValueError("page")
        normalized = [item for row in rows if (item := normalize(row)) is not None]
        result.update(status="READY", items=normalized,
                      modified=http_date(headers.get("last-modified")),
                      limited='rel="next"' in headers.get("link", "") or len(rows) == MAX_PAGE,
                      unsupported=len(rows)-len(normalized))
    except FileNotFoundError:
        result["status"] = "GH UNAVAILABLE"
    except (OSError, subprocess.SubprocessError, ValueError, UnicodeError):
        result["status"] = "UNAVAILABLE"
        result["items"] = []
        result["seconds"] = max(result["seconds"], DEFAULT_FAILURE)
    return result


if __name__ == "__main__":
    # Fixed argv from the opt-in QML owner; no token, title or message arguments.
    expected = sys.argv[1] if len(sys.argv) == 3 else ""
    modified = sys.argv[2] if len(sys.argv) == 3 else ""
    if expected and not ID.fullmatch(expected):
        raise SystemExit(2)
    print(json.dumps(observe(expected, modified), ensure_ascii=True, separators=(",", ":")))
