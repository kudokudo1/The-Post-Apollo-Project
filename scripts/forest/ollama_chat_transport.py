#!/usr/bin/env python3
"""Forest Core B2 // opt-in, local-only Ollama chat streaming.

Transport ONLY: no session database, tool execution, memory access, provider
credentials, model pulls, process start, or connection to Hospital/PX.
Nothing happens on import. Calls must be deliberate. Streaming deltas are
PROVISIONAL until a COMPLETE event; they must not be persisted on failure.
"""
from __future__ import annotations

import argparse
import http.client
import hashlib
import json
import socket
import sys
import threading
import time
from collections.abc import Callable, Iterator
from dataclasses import dataclass, field
from typing import Any

from ollama_inventory import InventoryFailure, VALID_NAME, _target

MAX_HISTORY = 16
MAX_MESSAGE_BYTES = 4096
MAX_TOTAL_PROMPT_BYTES = 16384
MAX_CHUNK_BYTES = 65536
MAX_STREAM_BYTES = 1024 * 1024
MAX_OUTPUT_BYTES = 32768
MAX_OUTPUT_TOKENS = 512
MIN_CONTEXT = 512
MAX_CONTEXT = 8192
CONNECT_TIMEOUT = 6
# Cold model loading can delay the first response beyond TCP connect time.
READ_IDLE_TIMEOUT = 45
TOTAL_SECONDS = 120
CANCEL_POLL_SECONDS = 0.05


class ChatRefusal(Exception):
    """Do not surface prompt, host exception or server response in errors."""

    def __init__(self, code: str):
        super().__init__(code)
        self.code = code


def _model_name(model: object) -> str:
    if type(model) is not str or not VALID_NAME.fullmatch(model):
        raise ChatRefusal("INVALID_MODEL")
    return model


def _messages(value: object) -> list[dict[str, str]]:
    if type(value) is not list or not 1 <= len(value) <= MAX_HISTORY:
        raise ChatRefusal("INVALID_HISTORY")
    result: list[dict[str, str]] = []
    total = 0
    for message in value:
        if type(message) is not dict or set(message) != {"role", "content"}:
            raise ChatRefusal("INVALID_HISTORY")
        role = message["role"]
        content = message["content"]
        if type(role) is not str or role not in ("user", "assistant"):
            raise ChatRefusal("INVALID_ROLE")
        if type(content) is not str or not content or "\x00" in content:
            raise ChatRefusal("INVALID_PROMPT")
        try:
            size = len(content.encode("utf-8"))
        except UnicodeError as exc:
            raise ChatRefusal("INVALID_PROMPT") from exc
        if size > MAX_MESSAGE_BYTES:
            raise ChatRefusal("PROMPT_TOO_LARGE")
        total += size
        if total > MAX_TOTAL_PROMPT_BYTES:
            raise ChatRefusal("PROMPT_TOO_LARGE")
        result.append({"role": role, "content": content})
    if result[-1]["role"] != "user":
        raise ChatRefusal("LAST_MESSAGE_NOT_USER")
    return result


def _number(value: object, *, lower: int, upper: int, code: str) -> int:
    if type(value) is not int or not lower <= value <= upper:
        raise ChatRefusal(code)
    return value


def _no_duplicate_keys(pairs: list[tuple[str, Any]]) -> dict:
    obj: dict = {}
    for key, value in pairs:
        if key in obj:
            raise ChatRefusal("INVALID_STREAM_JSON")
        obj[key] = value
    return obj


def _strict_json(data: bytes) -> object:
    try:
        return json.loads(
            data.decode("utf-8"),
            object_pairs_hook=_no_duplicate_keys,
            parse_constant=lambda _: (_ for _ in ()).throw(
                ChatRefusal("INVALID_STREAM_JSON")),
        )
    except (ValueError, UnicodeError, RecursionError) as exc:
        raise ChatRefusal("INVALID_STREAM_JSON") from exc


@dataclass(frozen=True, slots=True)
class PreparedChatRequest:
    """Exact B2 request bytes, not a grant. Do not log the body or digest."""
    model: str
    host: str
    port: int
    body: bytes = field(repr=False)
    body_sha256: str = field(repr=False)


def prepare_chat_request(
    *,
    model: str,
    messages: list[dict[str, str]],
    endpoint: str = "http://127.0.0.1:11434",
    max_predict: int = 256,
    num_ctx: int = 4096,
) -> PreparedChatRequest:
    """Validate and serialize without opening a connection or storing a turn."""
    model = _model_name(model)
    messages = _messages(messages)
    max_predict = _number(max_predict, lower=1, upper=MAX_OUTPUT_TOKENS,
                          code="INVALID_PREDICT_LIMIT")
    num_ctx = _number(num_ctx, lower=MIN_CONTEXT, upper=MAX_CONTEXT,
                      code="INVALID_CONTEXT")
    try:
        host, port = _target(endpoint)
    except InventoryFailure as exc:
        raise ChatRefusal(exc.reason) from exc
    payload = json.dumps({
        "model": model,
        "messages": messages,
        "stream": True,
        # No tools, format, think, or auto-specified system persona.
        # Default modest context/prediction limits avoid huge cold starts.
        "options": {"num_predict": max_predict, "num_ctx": num_ctx},
    }, ensure_ascii=True, separators=(",", ":")).encode("utf-8")
    return PreparedChatRequest(model, host, port, payload,
                               hashlib.sha256(payload).hexdigest())


def stream_chat(
    *,
    model: str,
    messages: list[dict[str, str]],
    endpoint: str = "http://127.0.0.1:11434",
    max_predict: int = 256,
    num_ctx: int = 4096,
    cancel_event: threading.Event | None = None,
    expected_request: PreparedChatRequest | None = None,
    before_post: Callable[[PreparedChatRequest], None] | None = None,
    owner_deadline_ns: int | None = None,
) -> Iterator[dict[str, object]]:
    """Yields STARTED, DELTA*, COMPLETE. Raises ChatRefusal on any failure.

    COMPLETE is the only signal suitable for later durable journal commit.
    An optional host-owned, single-operation Event may be set from another
    thread; never clear or reuse it. Closing a generator is still supported.
    Cancellation closes only this HTTP exchange, not the Ollama process.
    An optional original prepared request pins exact endpoint and POST bytes
    before connect. Matching bytes do not establish execution authority.
    An optional owner-side before_post recheck can refuse the original
    effect immediately before POST. It is not an admission or grant.
    An owner may supply an earlier absolute monotonic-ns transport deadline
    for the exact prepared request. Never renew or extend the B2 ceiling.
    The caller must use the same monotonic clock domain; this is not a
    whole-provider lifetime bound, containment proof or admission.
    """
    prepared = prepare_chat_request(model=model, messages=messages,
                                    endpoint=endpoint, max_predict=max_predict,
                                    num_ctx=num_ctx)
    model, host, port, payload = (prepared.model, prepared.host,
                                  prepared.port, prepared.body)
    if expected_request is not None:
        if type(expected_request) is not PreparedChatRequest or expected_request != prepared:
            raise ChatRefusal("REQUEST_BINDING_MISMATCH")
    if before_post is not None and (expected_request is None or not callable(before_post)):
        raise ChatRefusal("INVALID_POST_RECHECK")
    if cancel_event is not None and type(cancel_event) is not threading.Event:
        raise ChatRefusal("INVALID_CANCEL_EVENT")
    if owner_deadline_ns is not None and (
            expected_request is None or type(owner_deadline_ns) is not int
            or not 0 < owner_deadline_ns <= 2**63 - 1):
        raise ChatRefusal("INVALID_OWNER_DEADLINE")
    deadline = time.monotonic_ns() + int(TOTAL_SECONDS * 1_000_000_000)
    if owner_deadline_ns is not None:
        deadline = min(deadline, owner_deadline_ns)

    def check_interrupt() -> None:
        if cancel_event is not None and cancel_event.is_set():
            raise ChatRefusal("OLLAMA_CANCELLED")
        if time.monotonic_ns() >= deadline:
            raise ChatRefusal("OLLAMA_STREAM_DEADLINE")

    check_interrupt()
    remaining = (deadline - time.monotonic_ns()) / 1_000_000_000
    if remaining <= 0:
        raise ChatRefusal("OLLAMA_STREAM_DEADLINE")
    connection = http.client.HTTPConnection(
        host, port, timeout=min(CONNECT_TIMEOUT, remaining))
    # Duplicate this exchange's connected socket so HTTPResponse ownership
    # transfers (including Connection: close) cannot invalidate the watchdog.
    # Shutdown interrupts blocked reads/writes on the same TCP connection.
    # Only the generator owner closes response/connection objects.
    stop_watch = threading.Event()
    interrupt_socket = None
    watcher = None
    response = None

    def watch() -> None:
        while not stop_watch.is_set():
            remaining = (deadline - time.monotonic_ns()) / 1_000_000_000
            if ((cancel_event is not None and cancel_event.is_set())
                    or remaining <= 0):
                try:
                    interrupt_socket.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass
                return
            stop_watch.wait(min(CANCEL_POLL_SECONDS, remaining))
    received = 0
    output_bytes = 0
    fragments: list[str] = []
    complete = False
    try:
        try:
            # Literal loopback connect is separately bounded. No request is
            # dispatched if cancellation/deadline was observed during connect.
            check_interrupt()
            # Account for elapsed setup time, rather than granting a fresh
            # connect interval from construction of the HTTPConnection.
            remaining = (deadline - time.monotonic_ns()) / 1_000_000_000
            if remaining <= 0:
                raise ChatRefusal("OLLAMA_STREAM_DEADLINE")
            connection.timeout = min(CONNECT_TIMEOUT, remaining)
            connection.connect()
            check_interrupt()
            original_socket = connection.sock
            if original_socket is None:
                raise ChatRefusal("OLLAMA_CONNECTION_LOST")
            # HTTPConnection.send normally reconnects automatically when
            # sock is None. The watchdog and this original operation must
            # never migrate to a replacement connection.
            connection.auto_open = False
            interrupt_socket = original_socket.dup()
            watcher = threading.Thread(target=watch, name="forest-b2-watch",
                                       daemon=True)
            watcher.start()
            check_interrupt()
            if before_post is not None:
                # Refusal-only hook; no truthy permit or caller-supplied
                # alternate request. Exceptions terminate the exchange.
                if before_post(prepared) is not None:
                    raise ChatRefusal("INVALID_POST_RECHECK_RESULT")
                check_interrupt()
            if connection.sock is not original_socket:
                raise ChatRefusal("OLLAMA_CONNECTION_CHANGED")
            connection.request("POST", "/api/chat", body=payload, headers={
                "Content-Type": "application/json", "Accept": "application/x-ndjson"
            })
            # The connect timeout also limits reads on this socket unless
            # explicitly replaced. Give model loading/stream reads their own
            # idle budget, without renewing the absolute operation deadline.
            check_interrupt()
            if connection.sock is not original_socket:
                raise ChatRefusal("OLLAMA_CONNECTION_CHANGED")
            remaining = (deadline - time.monotonic_ns()) / 1_000_000_000
            if remaining <= 0:
                raise ChatRefusal("OLLAMA_STREAM_DEADLINE")
            original_socket.settimeout(min(READ_IDLE_TIMEOUT, remaining))
            response = connection.getresponse()
            check_interrupt()
            if response.status != 200:
                raise ChatRefusal("OLLAMA_HTTP_ERROR")
            media_type = (response.getheader("Content-Type") or "").lower()
            media_type = media_type.split(";", 1)[0].strip()
            if media_type not in ("application/x-ndjson", "application/json"):
                raise ChatRefusal("OLLAMA_STREAM_CONTENT_TYPE")
            yield {"event": "STARTED", "model": model, "provider": "ollama"}
            while True:
                check_interrupt()
                data = response.readline(MAX_CHUNK_BYTES + 1)
                check_interrupt()
                received += len(data)
                if received > MAX_STREAM_BYTES:
                    raise ChatRefusal("OLLAMA_STREAM_TOO_LARGE")
                if not data:
                    break
                if len(data) > MAX_CHUNK_BYTES or not data.endswith(b"\n"):
                    raise ChatRefusal("OLLAMA_STREAM_LINE_LIMIT")
                packet = _strict_json(data)
                if type(packet) is not dict or type(packet.get("done")) is not bool:
                    raise ChatRefusal("OLLAMA_STREAM_SCHEMA")
                if packet.get("error"):
                    raise ChatRefusal("OLLAMA_STREAM_ERROR")
                # Provider-reported label is not an artifact attestation.
                # Reject a contradictory claim before exposing this packet.
                # Legacy peers may omit it; absence proves no identity.
                if "model" in packet and (type(packet["model"]) is not str
                                          or packet["model"] != model):
                    raise ChatRefusal("OLLAMA_RESPONSE_MODEL_MISMATCH")
                # Reported counts are retrospective consistency checks,
                # not preventive resource or tokenizer enforcement.
                if "eval_count" in packet and (
                        type(packet["eval_count"]) is not int
                        or not 0 <= packet["eval_count"] <= max_predict):
                    raise ChatRefusal("OLLAMA_RESPONSE_OUTPUT_LIMIT")
                if "prompt_eval_count" in packet and (
                        type(packet["prompt_eval_count"]) is not int
                        or not 0 <= packet["prompt_eval_count"] <= num_ctx):
                    raise ChatRefusal("OLLAMA_RESPONSE_CONTEXT_LIMIT")
                message = packet.get("message", {})
                if type(message) is not dict:
                    raise ChatRefusal("OLLAMA_STREAM_SCHEMA")
                if message.get("tool_calls"):
                    raise ChatRefusal("OLLAMA_TOOLS_UNAUTHORIZED")
                if "role" in message and message["role"] != "assistant":
                    raise ChatRefusal("OLLAMA_STREAM_SCHEMA")
                content = message.get("content", "")
                if type(content) is not str:
                    raise ChatRefusal("OLLAMA_STREAM_SCHEMA")
                try:
                    content_bytes = len(content.encode("utf-8"))
                except UnicodeError as exc:
                    raise ChatRefusal("OLLAMA_STREAM_SCHEMA") from exc
                output_bytes += content_bytes
                if output_bytes > MAX_OUTPUT_BYTES:
                    raise ChatRefusal("OLLAMA_OUTPUT_TOO_LARGE")
                if content:
                    check_interrupt()
                    fragments.append(content)
                    yield {"event": "DELTA", "text": content}
                if packet["done"]:
                    check_interrupt()
                    if not fragments:
                        raise ChatRefusal("OLLAMA_EMPTY_RESPONSE")
                    # A done marker is provisional until the HTTP response
                    # body ends. Otherwise B3 could commit while a second
                    # packet or an unfinished HTTP frame is still pending.
                    # Read only one byte: any following body is a refusal.
                    # The original watchdog and deadline remain active.
                    trailing = response.read(1)
                    check_interrupt()
                    if trailing:
                        raise ChatRefusal("OLLAMA_STREAM_AFTER_DONE")
                    # HTTPResponse.read(amt) can return b"" at a premature
                    # EOF without raising IncompleteRead for Content-Length.
                    if response.length not in (None, 0):
                        raise ChatRefusal("OLLAMA_STREAM_TRUNCATED")
                    complete = True
                    yield {
                        "event": "COMPLETE",
                        "provider": "ollama",
                        "model": model,
                        "text": "".join(fragments),
                    }
                    break
            if not complete:
                check_interrupt()
                raise ChatRefusal("OLLAMA_STREAM_TRUNCATED")
        except socket.timeout as exc:
            check_interrupt()
            raise ChatRefusal("OLLAMA_TIMEOUT") from exc
        except (OSError, http.client.HTTPException) as exc:
            check_interrupt()
            raise ChatRefusal("OLLAMA_UNAVAILABLE") from exc
    finally:
        stop_watch.set()
        if watcher is not None and watcher.ident is not None:
            watcher.join()
        try:
            if response is not None:
                response.close()
        finally:
            try:
                connection.close()
            finally:
                if interrupt_socket is not None:
                    interrupt_socket.close()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Forest B2 local chat transport, explicitly invoked"
    )
    parser.add_argument("command", choices=["chat"])
    parser.add_argument("--model", required=True)
    parser.add_argument("--prompt-stdin", action="store_true", required=True,
                        help="read a prompt from standard input, not shell history")
    parser.add_argument("--endpoint", default="http://127.0.0.1:11434")
    parser.add_argument("--max-predict", type=int, default=256)
    parser.add_argument("--num-ctx", type=int, default=4096)
    args = parser.parse_args(argv)
    prompt = sys.stdin.read(MAX_MESSAGE_BYTES + 1)
    try:
        events = stream_chat(
            model=args.model,
            messages=[{"role": "user", "content": prompt}],
            endpoint=args.endpoint, max_predict=args.max_predict,
            num_ctx=args.num_ctx,
        )
        for event in events:
            print(json.dumps(event, separators=(",", ":"), ensure_ascii=True),
                  flush=True)
        return 0
    except ChatRefusal as exc:
        print(json.dumps({"event": "REFUSED", "reason": exc.code},
                         separators=(",", ":")), flush=True)
        return 2


if __name__ == "__main__":
    sys.exit(main())
