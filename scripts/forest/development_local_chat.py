"""C1 explicit ephemeral local chat adapter for the existing Runtime IPC.

Uses B2, not the protected native admission path. At most four original text-only
Cherry turn, no database, tools, credentials, process launch or remote endpoint.
The operator's existing Ollama service owns its own resource limits.
"""
import secrets
import threading
import time

from ollama_chat_transport import MAX_MESSAGE_BYTES, MAX_TOTAL_PROMPT_BYTES, prepare_chat_request, stream_chat, ChatRefusal

MODEL = "Cherry:Tree"
ENDPOINT = "http://127.0.0.1:11434"
OUTCOME = "DEVELOPMENT_EPHEMERAL"
# Bound a single STEP to available fragments; one fragment is not an IPC
# transaction. Keep first text immediate, then coalesce fast deltas.
MAX_STEP_EVENTS = 32
STEP_WINDOW_NS = 100_000_000
# Fixed transport reason codes only. Never relay prompts, provider bodies or exceptions.
REASONS = frozenset({
    "OLLAMA_TIMEOUT", "OLLAMA_UNAVAILABLE", "OLLAMA_HTTP_ERROR",
    "OLLAMA_CANCELLED", "OLLAMA_STREAM_DEADLINE", "OLLAMA_EMPTY_RESPONSE",
    "OLLAMA_STREAM_CONTENT_TYPE", "OLLAMA_STREAM_SCHEMA", "OLLAMA_STREAM_ERROR",
    "OLLAMA_RESPONSE_MODEL_MISMATCH", "OLLAMA_RESPONSE_OUTPUT_LIMIT",
    "OLLAMA_RESPONSE_CONTEXT_LIMIT", "OLLAMA_TOOLS_UNAUTHORIZED",
    "OLLAMA_STREAM_TOO_LARGE", "OLLAMA_STREAM_LINE_LIMIT", "OLLAMA_OUTPUT_TOO_LARGE",
    "OLLAMA_STREAM_AFTER_DONE", "OLLAMA_STREAM_TRUNCATED", "INVALID_STREAM_JSON",
    "OLLAMA_CONNECTION_LOST", "OLLAMA_CONNECTION_CHANGED",
    "REQUEST_BINDING_MISMATCH", "DEVELOPMENT_RESPONSE_LIMIT",
    "DEVELOPMENT_INCOMPLETE", "DEVELOPMENT_TRANSPORT_FAILURE",
})


class DevelopmentLocalRequestBridge:
    def __init__(self, *, owner_lifetime_deadline_ns):
        self.deadline = owner_lifetime_deadline_ns
        self.lock = threading.Lock()
        self.owner = threading.current_thread()
        self.epoch = None
        self.last_epoch = 0
        self.token = None
        self.used = self.attached = self.terminal = self.closed = False
        self.cancel = threading.Event()
        self.prepared = None
        self.history = []
        self.messages = None
        self.generator = None
        self.text = ""
        self.sequence = 0
        self.mail = None
        self.outcome = "UNKNOWN_HOLD"

    def _owner(self):
        if threading.current_thread() is not self.owner:
            raise RuntimeError("OWNER_ACTION_UNAVAILABLE")

    def _matches(self, correlation):
        return (self.token is not None and type(correlation) is dict
                and set(correlation) == {"token"} and correlation["token"] == self.token)

    def observe(self, epoch):
        with self.lock:
            if self.closed:
                return False
            if epoch is None:
                self.cancel.set()
                self.token = self.epoch = self.mail = None
                self.attached = False
                return True
            if (type(epoch) is not int or epoch != self.last_epoch + 1 or epoch > 4
                    or (epoch > 1 and (not self.terminal or not self.attached
                        or self.cancel.is_set() or self.mail is not None
                        or len(self.history) != 2 * (epoch - 1) or self.outcome != OUTCOME
                        or sum(len(row["content"].encode("utf-8")) for row in self.history)
                           > MAX_TOTAL_PROMPT_BYTES - MAX_MESSAGE_BYTES))):
                return False
            self.token = self.mail = None
            self.attached = self.terminal = self.used = False
            self.cancel = threading.Event()
            self.sequence = 0
            self.text = ""
            self.outcome = "UNKNOWN_HOLD"
            self.epoch = self.last_epoch = epoch
            return True

    def submit(self, model, prompt, epoch):
        self._owner()
        with self.lock:
            if self.closed or self.used or self.epoch is None or epoch != self.epoch:
                return "REFUSED"
            self.used = True
            if model != MODEL:
                return "REFUSED"
            try:
                self.messages = self.history + [{"role": "user", "content": prompt}]
                self.prepared = prepare_chat_request(model=MODEL, messages=self.messages,
                                                     endpoint=ENDPOINT)
                self.token = secrets.token_hex(16)
            except (ChatRefusal, ValueError, OSError):
                return "REFUSED"
            return {"accepted": True, "correlation": {"token": self.token}}

    def attach(self, correlation):
        with self.lock:
            if self.closed or self.attached or self.cancel.is_set() or not self._matches(correlation):
                return False
            self.attached = True
            return True

    def _publish(self, status, text, outcome, provisional, reason=None):
        self.sequence += 1
        self.mail = {"sequence": self.sequence, "status": status, "text": text,
                     "local_outcome": outcome, "provisional": provisional,
                     "native_admitted": False}
        if reason is not None:
            self.mail["reason"] = reason

    def _finish(self, completed, reason="DEVELOPMENT_INCOMPLETE"):
        # Owner thread only; close B2 generator before declaring completion.
        if self.generator is not None:
            self.generator.close()
            self.generator = None
        with self.lock:
            self.terminal = True
            if completed and self.attached and not self.cancel.is_set():
                self.history = self.messages + [{"role": "assistant", "content": self.text}]
                self.outcome = OUTCOME
                self._publish("DEVELOPMENT_COMPLETE", self.text, OUTCOME, False)
            else:
                self.text = ""
                if self.cancel.is_set():
                    reason = "OLLAMA_CANCELLED"
                self._publish("DEVELOPMENT_FAILED", "", "UNKNOWN_HOLD", False,
                              reason if reason in REASONS else "DEVELOPMENT_TRANSPORT_FAILURE")
            self.messages = self.prepared = None

    def advance(self):
        self._owner()
        with self.lock:
            if self.closed or self.terminal or not self.attached:
                return
            cancelled = self.cancel.is_set()
        if cancelled:
            self._finish(False)
            return
        try:
            if self.generator is None:
                self.generator = stream_chat(model=MODEL, messages=self.messages,
                    endpoint=ENDPOINT, expected_request=self.prepared,
                    cancel_event=self.cancel, owner_deadline_ns=self.deadline)
            until = time.monotonic_ns() + STEP_WINDOW_NS
            for _ in range(MAX_STEP_EVENTS):
                event = next(self.generator)
                kind = event["event"]
                if kind == "COMPLETE":
                    self._finish(bool(self.text) and event["text"] == self.text)
                    return
                if kind not in ("STARTED", "DELTA"):
                    self._finish(False)
                    return
                first_text = not self.text and kind == "DELTA"
                if kind == "DELTA":
                    self.text += event["text"]
                if len(self.text.encode("utf-8")) > MAX_MESSAGE_BYTES or "\x00" in self.text:
                    self._finish(False, "DEVELOPMENT_RESPONSE_LIMIT")
                    return
                # STARTED/first text should not wait behind further reads.
                # All subsequent events remain subject to the same B2
                # socket watchdog, cancellation and immutable request.
                if kind == "STARTED" or first_text or self.cancel.is_set() or time.monotonic_ns() >= until:
                    break
            if self.cancel.is_set():
                self._finish(False)
                return
            with self.lock:
                if self.attached and not self.cancel.is_set():
                    self._publish("DEVELOPMENT_GENERATING", self.text,
                                  "UNKNOWN_HOLD", bool(self.text))
        except ChatRefusal as exc:
            self._finish(False, exc.code)
        except (StopIteration, ValueError, OSError):
            self._finish(False, "DEVELOPMENT_TRANSPORT_FAILURE")

    def take(self, correlation):
        with self.lock:
            if not self.attached or not self._matches(correlation) or self.mail is None:
                return None
            snapshot, self.mail = self.mail, None
            if self.cancel.is_set() and snapshot["status"] not in ("UNKNOWN_HOLD", "DEVELOPMENT_FAILED"):
                return None
            return {"epoch": self.epoch, "correlation": {"token": self.token},
                    "snapshot": snapshot}

    def stop(self, correlation):
        with self.lock:
            if not self._matches(correlation) or self.terminal or self.cancel.is_set():
                return False
            self.cancel.set()
            self.mail = None
            return True

    def withdraw(self, correlation):
        with self.lock:
            if not self._matches(correlation):
                return False
            self.cancel.set()
            self.token = self.epoch = self.mail = None
            self.attached = False
            return True

    def close(self):
        self._owner()
        self.cancel.set()
        if self.generator is not None:
            self.generator.close()
            self.generator = None
        with self.lock:
            self.closed = True
            self.attached = False
            self.token = self.epoch = self.mail = self.messages = self.prepared = None
            self.text = ""
            self.history = []
            return self.outcome
