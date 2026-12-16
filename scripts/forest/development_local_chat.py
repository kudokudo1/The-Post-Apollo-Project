"""C1 explicit ephemeral local chat adapter for the existing Runtime IPC.

Uses B2, not the protected native admission path. One original text-only
Cherry turn, no database, tools, credentials, process launch or remote endpoint.
The operator's existing Ollama service owns its own resource limits.
"""
import secrets
import threading

from ollama_chat_transport import prepare_chat_request, stream_chat, ChatRefusal

MODEL = "Cherry:Tree"
ENDPOINT = "http://127.0.0.1:11434"
OUTCOME = "DEVELOPMENT_EPHEMERAL"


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
            if type(epoch) is not int or not self.last_epoch < epoch <= 2**53-1 or self.used:
                return False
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
                self.messages = [{"role": "user", "content": prompt}]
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

    def _publish(self, status, text, outcome, provisional):
        self.sequence += 1
        self.mail = {"sequence": self.sequence, "status": status, "text": text,
                     "local_outcome": outcome, "provisional": provisional,
                     "native_admitted": False}

    def _finish(self, completed):
        # Owner thread only; close B2 generator before declaring completion.
        if self.generator is not None:
            self.generator.close()
            self.generator = None
        with self.lock:
            self.terminal = True
            if completed and self.attached and not self.cancel.is_set():
                self.outcome = OUTCOME
                self._publish("DEVELOPMENT_COMPLETE", self.text, OUTCOME, False)
            else:
                self.text = ""
                self._publish("UNKNOWN_HOLD", "", "UNKNOWN_HOLD", False)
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
            event = next(self.generator)
            kind = event["event"]
            if kind == "COMPLETE":
                self._finish(bool(self.text) and event["text"] == self.text)
            elif kind in ("STARTED", "DELTA"):
                if kind == "DELTA":
                    self.text += event["text"]
                if len(self.text.encode("utf-8")) > 16000 or "\x00" in self.text:
                    self._finish(False)
                    return
                with self.lock:
                    if self.attached and not self.cancel.is_set():
                        self._publish("DEVELOPMENT_GENERATING", self.text,
                                      "UNKNOWN_HOLD", bool(self.text))
            else:
                self._finish(False)
        except (ChatRefusal, StopIteration, ValueError, OSError):
            self._finish(False)

    def take(self, correlation):
        with self.lock:
            if not self.attached or not self._matches(correlation) or self.mail is None:
                return None
            snapshot, self.mail = self.mail, None
            if self.cancel.is_set() and snapshot["status"] != "UNKNOWN_HOLD":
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
            return self.outcome
