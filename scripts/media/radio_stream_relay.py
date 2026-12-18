"""Session-bound public-HTTPS-to-loopback relay for MPD radio playback.

This module is only started by the existing media-controller service after an
explicit LOAD. Untrusted directory URLs are never supplied directly to MPD.
Outbound TLS is pinned to an independently checked public IP; HTTP redirects
are never followed. The relay is a transport, not a new audio player.
"""
from __future__ import annotations

import http.client
import ipaddress
import secrets
import select
import socket
import ssl
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

from direct_stream_source import validate_https_audio_url
from headless_mpd import MediaBackendError

_MAX_ACTIVE_STREAMS = 2
_MAX_REGISTERED_STATIONS = 256
_TOKEN_LIFETIME_SECONDS = 12 * 60 * 60
_ALLOWED_MIME = {"audio/mpeg", "audio/mp3", "audio/x-mpeg"}
_RETRY_BACKOFF = (.35, .8, 1.6)
_RETRY_RESET_SECONDS = 60


class _TemporaryUpstreamHTTP(MediaBackendError):
    pass


def _transient(exc):
    if isinstance(exc, _TemporaryUpstreamHTTP):
        return True
    return isinstance(exc, (OSError, http.client.HTTPException)) and not isinstance(
        exc, (ssl.SSLError, http.client.InvalidURL))


def public_endpoint(hostname: str, resolve=socket.getaddrinfo) -> str:
    """Refuse DNS answers containing ANY non-global address; pin the chosen IP."""
    try:
        answers = resolve(hostname, 443, type=socket.SOCK_STREAM)
    except (OSError, UnicodeError, ValueError):
        raise MediaBackendError("STREAM_DNS", "Station DNS lookup failed") from None
    addresses: list[str] = []
    for family, _, _, _, sockaddr in answers:
        if family not in (socket.AF_INET, socket.AF_INET6):
            continue
        try:
            address = ipaddress.ip_address(sockaddr[0])
        except ValueError:
            raise MediaBackendError("STREAM_DNS", "Invalid station DNS answer") from None
        # ipaddress.is_global alone counts multicast destinations as global.
        # Public unicast is the only permissible remote audio endpoint.
        if (not address.is_global or address.is_multicast
                or address.is_unspecified or address.is_reserved):
            raise MediaBackendError("STREAM_DNS_BLOCKED",
                                    "Station DNS resolved to a restricted address")
        addresses.append(str(address))
    if not addresses:
        raise MediaBackendError("STREAM_DNS", "No public station address found")
    return addresses[0]


class _PinnedHTTPSConnection(http.client.HTTPSConnection):
    def __init__(self, hostname: str, pinned_ip: str, timeout: float = 6.0):
        super().__init__(hostname, 443, timeout=timeout, context=ssl.create_default_context())
        self._pinned_ip = pinned_ip

    def connect(self):
        # Using the numeric destination here prevents a second DNS resolution
        # between validation and TLS. SNI and certificate validation retain
        # the original hostname, NOT the numeric address.
        raw = socket.create_connection((self._pinned_ip, 443), timeout=self.timeout)
        try:
            self.sock = self._context.wrap_socket(raw, server_hostname=self.host)
        except BaseException:
            raw.close()
            raise


def open_public_mp3_stream(uri: str, resolver=public_endpoint):
    """Create a single TLS-pinned MP3 response. Never honor redirects."""
    uri = validate_https_audio_url(uri)
    parsed = urlsplit(uri)
    hostname = parsed.hostname
    if not hostname:
        raise MediaBackendError("INVALID_REF", "Stream hostname absent")
    destination = resolver(hostname)
    connection = _PinnedHTTPSConnection(hostname, destination)
    try:
        target = parsed.path or "/"
        connection.request("GET", target,
                           headers={"Host": hostname, "Accept": "audio/mpeg",
                                    "Icy-MetaData": "0", "User-Agent": "Post-Apollo-HiFi/0.1"})
        response = connection.getresponse()
        if response.status != 200:
            error = _TemporaryUpstreamHTTP if response.status in (502, 503, 504) else MediaBackendError
            raise error("STREAM_HTTP", "Station did not return an HTTP 200 audio stream")
        media_type = response.getheader("Content-Type", "").split(";", 1)[0].strip().lower()
        if media_type not in _ALLOWED_MIME:
            raise MediaBackendError("STREAM_FORMAT", "Station did not return MP3 audio")
        return connection, response
    except BaseException:
        connection.close()
        raise


class RadioStreamRelay:
    """One existing controller-owned loopback relay, started lazily on LOAD."""

    def __init__(self, opener=open_public_mp3_stream, now=time.monotonic, *, retry=False):
        self._opener = opener
        self._now = now
        self._retry = retry
        self._readers: dict[str, set[threading.Event]] = {}
        self._entries: dict[str, tuple[str, float]] = {}
        # Token-scoped observations only: never expose origin URLs or tokens.
        self._health: dict[str, dict] = {}
        self._lock = threading.RLock()
        self._capacity = threading.BoundedSemaphore(_MAX_ACTIVE_STREAMS)
        self._server: ThreadingHTTPServer | None = None
        self._thread: threading.Thread | None = None

    def _start(self):
        if self._server is not None:
            return
        relay = self

        class Handler(BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.0"

            def log_message(self, fmt, *args):
                # Never log token or stream URL.
                return

            def _client_open(self):
                # A disconnected local decoder is not a reason to contact an origin again.
                try:
                    ready, _, _ = select.select([self.connection], [], [], 0)
                    return not ready or bool(self.connection.recv(1, socket.MSG_PEEK | socket.MSG_DONTWAIT))
                except OSError:
                    return False

            def _wait_retry(self, path, uri, cancellation, seconds):
                deadline = time.monotonic() + seconds
                while True:
                    if cancellation.is_set() or not self._client_open() or relay._resolve(path) != uri:
                        return False
                    left = deadline - time.monotonic()
                    if left <= 0:
                        return True
                    if cancellation.wait(min(.05, left)):
                        return False

            def do_GET(self):
                if not relay._capacity.acquire(blocking=False):
                    self.send_error(503, "Audio relay busy")
                    return
                token_path = self.path
                cancellation = threading.Event()
                bytes_received = 0
                headers_sent = False
                attempts = 0

                def fail(code):
                    relay._record(token_path, "failed", code, bytes_received=bytes_received)
                    if not headers_sent and self._client_open():
                        try:
                            self.send_error(502, "Audio stream unavailable")
                        except OSError:
                            pass

                try:
                    with relay._lock:
                        uri = relay._resolve(token_path)
                        if uri is not None:
                            relay._readers.setdefault(token_path, set()).add(cancellation)
                    if uri is None:
                        self.send_error(404, "Unknown or expired audio token")
                        return
                    relay._record(token_path, "connecting")
                    while not cancellation.is_set():
                        connection = None
                        healthy_since = None
                        try:
                            connection, response = relay._opener(uri)
                            if cancellation.is_set() or not self._client_open():
                                return
                            if not headers_sent:
                                self.send_response(200)
                                self.send_header("Content-Type", "audio/mpeg")
                                self.send_header("Cache-Control", "no-store")
                                self.end_headers()
                                headers_sent = True
                                relay._record(token_path, "connected")
                            reader = getattr(response, "read1", response.read) if relay._retry else response.read
                            while not cancellation.is_set():
                                frame = reader(16_384)
                                if cancellation.is_set() or not self._client_open():
                                    return
                                if not frame:
                                    break
                                try:
                                    self.wfile.write(frame)
                                except OSError:
                                    return
                                bytes_received += len(frame)
                                relay._record(token_path, "streaming", bytes_received=bytes_received)
                                if healthy_since is None:
                                    healthy_since = relay._now()
                                elif relay._now() - healthy_since >= _RETRY_RESET_SECONDS:
                                    attempts = 0
                        except (OSError, MediaBackendError, http.client.HTTPException) as exc:
                            if cancellation.is_set() or not self._client_open():
                                return
                            code = (exc.code if isinstance(exc, MediaBackendError)
                                    else "STREAM_INTERRUPTED" if bytes_received else "STREAM_CONNECTION")
                            if not relay._retry or not bytes_received or not _transient(exc):
                                fail(code)
                                return
                        else:
                            if cancellation.is_set():
                                return
                            if not relay._retry or not bytes_received:
                                relay._record(token_path, "ended" if bytes_received else "empty",
                                              "STREAM_EMPTY" if not bytes_received else None)
                                return
                        finally:
                            if connection is not None:
                                connection.close()
                        if attempts >= len(_RETRY_BACKOFF):
                            fail("STREAM_RETRY_EXHAUSTED")
                            return
                        relay._record(token_path, "reconnecting", "STREAM_INTERRUPTED",
                                      bytes_received=bytes_received)
                        delay = _RETRY_BACKOFF[attempts]
                        attempts += 1
                        if not self._wait_retry(token_path, uri, cancellation, delay):
                            return
                except OSError:
                    # Decoder closed during request setup or local response headers.
                    return
                finally:
                    with relay._lock:
                        readers = relay._readers.get(token_path)
                        if readers is not None:
                            readers.discard(cancellation)
                            if not readers:
                                relay._readers.pop(token_path, None)
                    relay._capacity.release()

        class Server(ThreadingHTTPServer):
            daemon_threads = True
            allow_reuse_address = False

        self._server = Server(("127.0.0.1", 0), Handler)
        self._thread = threading.Thread(target=self._server.serve_forever,
                                        name="post-apollo-radio-relay", daemon=True)
        self._thread.start()

    def _resolve(self, path: str) -> str | None:
        if not path.startswith("/radio/"):
            return None
        token = path[len("/radio/"):]
        if len(token) != 64 or any(c not in "0123456789abcdef" for c in token):
            return None
        with self._lock:
            item = self._entries.get(token)
            if item is None or self._now() - item[1] > _TOKEN_LIFETIME_SECONDS:
                self._entries.pop(token, None)
                self._health.pop(token, None)
                return None
            return item[0]

    def _record(self, path: str, state: str, error_code=None, bytes_received=None):
        token = path[len("/radio/"):] if path.startswith("/radio/") else ""
        with self._lock:
            if token not in self._entries:
                return
            record = self._health.setdefault(token, {"state": "queued",
                                                       "bytesReceived": 0,
                                                       "errorCode": None})
            record["state"] = state
            record["errorCode"] = error_code
            if bytes_received is not None:
                record["bytesReceived"] = bytes_received
            if state == "streaming" and bytes_received and bytes_received > 0:
                # An idle registration remains bounded; renew only on
                # successful delivery to MPD, never merely on a probe or GET.
                uri, _ = self._entries[token]
                self._entries[token] = (uri, self._now())

    def health(self, uri: str) -> dict | None:
        """Sanitized evidence for a registered local relay URI; no URL/token."""
        with self._lock:
            if not self.owns(uri):
                return None
            token = uri.rsplit("/", 1)[-1]
            return self._health.get(token, {"state": "queued",
                                            "bytesReceived": 0,
                                            "errorCode": None}).copy()

    def register(self, uri: str) -> str:
        uri = validate_https_audio_url(uri)
        with self._lock:
            # Bounded in-memory capabilities. Expired entries never persist.
            self._entries = {
                token: item for token, item in self._entries.items()
                if self._now() - item[1] <= _TOKEN_LIFETIME_SECONDS
            }
            self._health = {token: value for token, value in self._health.items()
                            if token in self._entries}
            if len(self._entries) >= _MAX_REGISTERED_STATIONS:
                raise MediaBackendError("RELAY_FULL", "Radio relay requires cleanup")
            self._start()
            token = secrets.token_hex(32)
            self._entries[token] = (uri, self._now())
            self._health[token] = {"state": "queued", "bytesReceived": 0,
                                   "errorCode": None}
            assert self._server is not None
            return f"http://127.0.0.1:{self._server.server_port}/radio/{token}"

    def owns(self, uri: str) -> bool:
        with self._lock:
            if self._server is None or not isinstance(uri, str):
                return False
            prefix = f"http://127.0.0.1:{self._server.server_port}"
            if not uri.startswith(prefix + "/radio/"):
                return False
            return self._resolve(uri[len(prefix):]) is not None

    def cancel_delivery(self, uri: str):
        """Cancel active delivery/retries without preventing explicit replay."""
        with self._lock:
            if not self.owns(uri):
                return
            path = "/radio/" + uri.rsplit("/", 1)[-1]
            for event in self._readers.get(path, ()):
                event.set()

    def revoke(self, uri: str):
        """Release an unused token if MPD rejected its queue addition."""
        with self._lock:
            if not isinstance(uri, str) or not self.owns(uri):
                return
            self.cancel_delivery(uri)
            token = uri.rsplit("/", 1)[-1]
            self._entries.pop(token, None)
            self._health.pop(token, None)

    def close(self):
        with self._lock:
            server, thread = self._server, self._thread
            self._server = None
            self._thread = None
            for readers in self._readers.values():
                for event in readers:
                    event.set()
            self._entries.clear()
            self._health.clear()
        if server is not None:
            server.shutdown()
            server.server_close()
        if thread is not None:
            thread.join(timeout=2)
