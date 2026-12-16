#!/usr/bin/env python3
"""Real ForestW Runtime child: bounded private stdio; native admission HOLD.

No test peer, model pull, default endpoint, command-line settings, or
automatic launch. The separately reviewed parent owns process lifetime.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import re
import secrets
import select
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass

# A reviewed absolute script under Python -I imports only its siblings.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from first_light_delivery import RealLocalRequestBridge
from development_local_chat import DevelopmentLocalRequestBridge
from first_light_trial_host import MODEL, PROMPT, FOLLOWUP_PROMPTS

INPUT_CAP = 32768
OUTPUT_CAP = 100000
TOTAL_CAP = 512000
# Match the paced parent command ceiling. Byte and lifetime caps remain.
ACTIONS = 1024
LIFETIME = 180
FRAME_SECONDS = 5
MAX_EPOCH = 2**53 - 1
TOKEN = re.compile(r"[0-9a-f]{32}\Z", re.ASCII)
FIELDS = {
    "HELLO": set(),
    "OBSERVE": {"epoch"}, "SUBMIT_BEGIN": {"epoch", "model", "prompt"},
    "SUBMIT_POLL": set(), "SUBMIT_CANCEL": {"epoch"},
    "ATTACH": {"correlation"},
    "TAKE": {"correlation"}, "STOP": {"correlation"},
    "WITHDRAW": {"correlation"}, "STEP_BEGIN": set(),
    "STEP_POLL": set(), "CLOSE": set(),
}
V2_RECONCILE_FIELDS = {
    "SETTLE_BEGIN": {"correlation"},
    "SETTLE_POLL": set(),
    "SUCCESSOR_READY": {"correlation"},
}


class Refusal(ValueError):
    pass


def reject(_):
    raise Refusal()


def pairs(items):
    result = {}
    for key, value in items:
        if key in result or key in ("__proto__", "constructor", "prototype"):
            raise Refusal()
        result[key] = value
    return result


def shape(raw):
    # Depth guard BEFORE JSON allocation; ignore braces inside strings.
    depth = 0
    quoted = escaped = False
    for c in raw:
        if quoted:
            if escaped:
                escaped = False
            elif c == 92:
                escaped = True
            elif c == 34:
                quoted = False
        elif c == 34:
            quoted = True
        elif c in (91, 123):
            depth += 1
            if depth > 4:
                raise Refusal()
        elif c in (93, 125):
            depth -= 1
            if depth < 0:
                raise Refusal()
    if depth or quoted:
        raise Refusal()


def bounded(s, limit):
    if type(s) is not str or not s or len(s) > limit or "\x00" in s:
        return False
    try:
        return len(s.encode("utf-8")) <= limit
    except UnicodeError:
        return False


def epoch(v):
    return type(v) is int and 0 < v <= MAX_EPOCH


def correlation(v):
    return (type(v) is dict and set(v) == {"token"}
            and type(v["token"]) is str and TOKEN.fullmatch(v["token"]) is not None)


def decode(raw, expected, *, protocol=1):
    if (type(raw) is not bytes or not 1 < len(raw) <= INPUT_CAP
            or raw[-1:] != b"\n" or any(c < 32 or c > 126 for c in raw[:-1])):
        raise Refusal()
    shape(raw[:-1])
    try:
        value = json.loads(raw[:-1], object_pairs_hook=pairs,
                           parse_constant=reject, parse_float=reject)
    except (ValueError, UnicodeError, RecursionError):
        raise Refusal() from None
    if (type(value) is not dict or set(value) != {"seq", "op", "data"}
            or type(value["seq"]) is not int or value["seq"] != expected
            or type(value["op"]) is not str
            or (value["op"] not in FIELDS and
                (protocol != 2 or value["op"] not in V2_RECONCILE_FIELDS))
            or type(value["data"]) is not dict):
        raise Refusal()
    op, data = value["op"], value["data"]
    if type(protocol) is not int or protocol not in (1, 2):
        raise Refusal()
    fields = FIELDS[op] if op in FIELDS else V2_RECONCILE_FIELDS[op]
    if op == "HELLO" and expected == 1 and set(data) == {"version"}:
        if type(data["version"]) is not int or data["version"] != 2:
            raise Refusal()
        fields = {"version"}
    elif protocol == 2 and op == "SUBMIT_BEGIN":
        fields = fields | {"expectedRevision", "previousSettlementRef"}
    if set(data) != fields:
        raise Refusal()
    if protocol == 2 and op == "SUBMIT_BEGIN":
        rev, predecessor = data["expectedRevision"], data["previousSettlementRef"]
        if (type(rev) is not int or rev not in (0, 2)
                or data["model"] != MODEL
                or data["prompt"] != (PROMPT if rev == 0 else FOLLOWUP_PROMPTS[0])
                or (rev == 0 and predecessor is not None)
                or (rev == 2 and (type(predecessor) is not str
                                  or TOKEN.fullmatch(predecessor) is None))):
            raise Refusal()
    if op == "OBSERVE" and data["epoch"] is not None and not epoch(data["epoch"]):
        raise Refusal()
    if op == "SUBMIT_CANCEL" and not epoch(data["epoch"]):
        raise Refusal()
    if op == "SUBMIT_BEGIN" and (not epoch(data["epoch"])
            or not bounded(data["model"], 256) or not bounded(data["prompt"], 4096)):
        raise Refusal()
    if "correlation" in data and not correlation(data["correlation"]):
        raise Refusal()
    return op, data


@dataclass(frozen=True, slots=True)
class _BudgetLimit:
    bytes: int
    actions: int
    deadline_ns: int


@dataclass(frozen=True, slots=True)
class _ContinuationReservation:
    turn: _BudgetLimit
    cleanup: _BudgetLimit


class Pipe:
    """No unbounded readline, write, queue, or exception output."""
    def __init__(self):
        self.end_ns = time.monotonic_ns() + LIFETIME * 1_000_000_000
        self.end = self.end_ns / 1_000_000_000
        self.total = 0
        self.actions = 0
        self._reservation = None
        self._cleanup_only = False
        os.set_blocking(0, False)
        os.set_blocking(1, False)

    def wait(self, fd, writing, end):
        limit = self._active_limit()
        if limit is not None:
            end = min(end, limit.deadline_ns / 1_000_000_000)
        remaining = min(end, self.end) - time.monotonic()
        if remaining <= 0:
            raise Refusal()
        ready = select.select([] if writing else [fd],
                              [fd] if writing else [], [], remaining)
        if not ready[1 if writing else 0] or time.monotonic() >= min(end, self.end):
            raise Refusal()

    def charge(self, n):
        if type(n) is not int or n < 0 or n > TOTAL_CAP - self.total:
            raise Refusal()
        self._check_reserved(n, 0)
        self.total += n

    def begin_action(self, seq):
        # Charge each decoded original command once; never reset per turn.
        if type(seq) is not int or seq != self.actions + 1 or seq > ACTIONS:
            raise Refusal()
        self._check_reserved(0, 1)
        self.actions = seq

    def _active_limit(self):
        if self._reservation is None:
            return None
        return self._reservation.cleanup if self._cleanup_only else self._reservation.turn

    def _check_reserved(self, extra_bytes, extra_actions):
        limit = self._active_limit()
        if limit is not None and (
                extra_bytes > limit.bytes - self.total
                or extra_actions > limit.actions - self.actions
                or time.monotonic_ns() >= limit.deadline_ns):
            raise Refusal()

    def reserve_continuation_budget(self, turn, cleanup):
        """Pin original absolute counters; no wire input or grant."""
        if not self.fits_continuation_budget(turn, cleanup):
            return None
        now = time.monotonic_ns()
        turn_limit = _BudgetLimit(self.total + turn["bytes"],
                                  self.actions + turn["actions"],
                                  now + turn["milliseconds"] * 1_000_000)
        cleanup_limit = _BudgetLimit(turn_limit.bytes + cleanup["bytes"],
                                     turn_limit.actions + cleanup["actions"],
                                     turn_limit.deadline_ns + cleanup["milliseconds"] * 1_000_000)
        if cleanup_limit.deadline_ns > self.end_ns:
            return None
        self._reservation = _ContinuationReservation(turn_limit, cleanup_limit)
        return self._reservation

    def begin_reserved_cleanup(self, original):
        """One-way local retirement transition, never successor permission."""
        if self._reservation is None or original is not self._reservation or self._cleanup_only:
            return False
        self._check_reserved(0, 0)
        self._cleanup_only = True
        return True

    def remaining_budget(self):
        """Internal cumulative accounting; no admission or reservation."""
        milliseconds = (self.end_ns - time.monotonic_ns()) // 1_000_000
        if (self._reservation is not None or milliseconds <= 0
                or self.total > TOTAL_CAP or self.actions > ACTIONS):
            return None
        return {"bytes": TOTAL_CAP - self.total, "actions": ACTIONS - self.actions,
                "milliseconds": milliseconds}

    def fits_continuation_budget(self, turn, cleanup):
        remaining = self.remaining_budget()
        keys = {"bytes", "actions", "milliseconds"}
        def valid(value):
            return (type(value) is dict and set(value) == keys
                    and all(type(value[k]) is int and 0 < value[k] <= 2**53 - 1
                            for k in keys))
        return (remaining is not None and valid(turn) and valid(cleanup)
                and all(turn[k] <= remaining[k]
                        and cleanup[k] <= remaining[k] - turn[k] for k in keys))

    def read(self):
        buf = bytearray()
        end = self.end
        while len(buf) < INPUT_CAP:
            self.wait(0, False, end)
            try:
                b = os.read(0, 1)
            except BlockingIOError:
                continue
            if not b:
                if buf:
                    raise Refusal()
                return None
            if not buf:
                end = min(self.end, time.monotonic() + FRAME_SECONDS)
            self.charge(1)
            buf.extend(b)
            if b == b"\n":
                return bytes(buf)
        raise Refusal()

    def write(self, seq, result):
        raw = json.dumps({"seq": seq, "result": result}, ensure_ascii=True,
                         separators=(",", ":"), allow_nan=False).encode("ascii") + b"\n"
        if len(raw) > OUTPUT_CAP:
            raise Refusal()
        self.charge(len(raw))
        end = min(self.end, time.monotonic() + FRAME_SECONDS)
        pending = memoryview(raw)
        while pending:
            self.wait(1, True, end)
            try:
                n = os.write(1, pending)
            except BlockingIOError:
                continue
            if n <= 0:
                raise Refusal()
            pending = pending[n:]


class Worker:
    """Original owner thread only for submit, advance and close."""
    def __init__(self, *, owner_lifetime_deadline_ns, development=False):
        self.development = development is True
        self.owner_id = secrets.token_hex(16)
        self.hello_sent = False
        self.protocol = 1
        self.v2_spent = False
        self.pool = ThreadPoolExecutor(max_workers=1)
        self.bridge = self.pool.submit(
            DevelopmentLocalRequestBridge if self.development else RealLocalRequestBridge,
            owner_lifetime_deadline_ns=owner_lifetime_deadline_ns).result(timeout=5)
        self.pending = None
        self.kind = None
        self.attached = False
        self.observed_epoch = None
        self.submit_epoch = None
        self.cancel_requested = False
        self.closed = False

    def command(self, op, data):
        b = self.bridge
        if op == "HELLO":
            # Opaque child lifetime reference, not a journal ID or authority.
            # No late or repeated handshake can replace original custody.
            if self.hello_sent or self.pending is not None or self.observed_epoch is not None:
                return "REFUSED"
            self.protocol = data.get("version", 1)
            if self.development and self.protocol != 1:
                raise Refusal()
            self.hello_sent = True
            return {"protocol": self.protocol, "ownerId": self.owner_id,
                    "sessionId": None, "admission": ("DEVELOPMENT_LOCAL" if self.development else "HOLD"),
                    "nextTurnAllowed": False}
        if op in V2_RECONCILE_FIELDS:
            # No original v2 acceptance or independently authenticated
            # settlement can currently exist. Refuse without touching
            # the original worker, pending submit or resource custody.
            # No fake pending reconciliation or positive readiness.
            if getattr(self, "protocol", 1) != 2:
                raise Refusal()
            return "REFUSED" if op == "SETTLE_POLL" else "UNKNOWN_HOLD"
        if op == "SUBMIT_CANCEL":
            # Control thread never acquires the potentially held bridge lock.
            # This acknowledges custody of a cancellation, not provider exit.
            if (self.kind != "SUBMIT_BEGIN" or self.pending is None
                    or not epoch(data["epoch"])
                    or data["epoch"] != self.submit_epoch):
                return "REFUSED"
            self.cancel_requested = True
            return "CANCEL_REQUESTED"
        if op in ("SUBMIT_BEGIN", "STEP_BEGIN"):
            if self.pending is not None or (op == "STEP_BEGIN" and not self.attached):
                return "REFUSED"
            if op == "SUBMIT_BEGIN":
                if getattr(self, "protocol", 1) == 2:
                    # The proposed v2 envelope is not a grant. No v2
                    # issuer/reservation binding is available; never call
                    # the v1 native submit path from this version.
                    if (self.v2_spent or data["expectedRevision"] != 0
                            or data["previousSettlementRef"] is not None
                            or data["epoch"] != self.observed_epoch):
                        return "REFUSED"
                    self.v2_spent = True
                    self.submit_epoch = data["epoch"]
                    self.cancel_requested = False
                    self.kind = op
                    self.pending = self.pool.submit(self._held_v2_submission)
                    return "PENDING"
                if data["epoch"] != self.observed_epoch:
                    return "REFUSED"
                self.submit_epoch = data["epoch"]
                self.cancel_requested = False
            self.kind = op
            self.pending = self.pool.submit(
                b.submit, data["model"], data["prompt"], data["epoch"]
            ) if op == "SUBMIT_BEGIN" else self.pool.submit(b.advance)
            return "PENDING"
        if op == "SUBMIT_POLL" and self.kind == "CANCEL_CLOSE":
            if not self.pending.done():
                return "PENDING"
            self.pending.result()
            self.pending = None
            self.kind = None
            self.closed = True
            self.attached = False
            self.observed_epoch = None
            return "UNKNOWN_HOLD"
        if op in ("SUBMIT_POLL", "STEP_POLL"):
            if self.pending is None or self.kind != op.replace("POLL", "BEGIN"):
                return "REFUSED"
            if not self.pending.done():
                return "PENDING"
            if op == "SUBMIT_POLL" and self.cancel_requested:
                # Even a completed acceptance is private until POLL. Retire
                # on the original owner thread; never attach or step it.
                try:
                    self.pending.result()
                except Exception:
                    pass
                self.pending = self.pool.submit(b.close)
                self.kind = "CANCEL_CLOSE"
                return "PENDING"
            future, self.pending = self.pending, None
            self.kind = None
            result = future.result()
            return result if op == "SUBMIT_POLL" else "DONE"
        # A pending submit may hold the bridge lock. Never block control
        # on that lock; parent must retire/reap the exact child on loss.
        if self.kind in ("SUBMIT_BEGIN", "CANCEL_CLOSE"):
            return "PENDING"
        if op == "OBSERVE":
            observed = data["epoch"]
            result = b.observe(observed)
            if result and observed != self.observed_epoch:
                self.attached = False
                self.observed_epoch = observed
            return result
        if op == "ATTACH":
            result = b.attach(data["correlation"])
            if result:
                self.attached = True
            return result
        if op == "TAKE":
            return b.take(data["correlation"])
        if op == "STOP":
            return b.stop(data["correlation"])
        if op == "WITHDRAW":
            result = b.withdraw(data["correlation"])
            if result:
                self.attached = False
                self.observed_epoch = None
            return result
        if op == "CLOSE":
            if self.pending is not None:
                return "PENDING"
            result = self.pool.submit(b.close).result(timeout=5)
            self.closed = True
            return result
        raise Refusal()

    @staticmethod
    def _held_v2_submission():
        # Explicit version-specific refusal, not a simulated acceptance,
        # transport, journal effect or independently authenticated outcome.
        return "HELD"

    def dispose(self):
        # No foreign-thread generator close, no replacement or retry.
        # Current native HOLD has no I/O. A future admitted parent must
        # independently enforce whole-process deadline and provider cleanup.
        if self.development:
            self.bridge.cancel.set()
        if self.pending is not None:
            self.pending.result(timeout=5)
            if self.kind == "CANCEL_CLOSE":
                self.closed = True
        if not self.closed:
            self.pool.submit(self.bridge.close).result(timeout=5)
        self.pool.shutdown(wait=True)


def main():
    if sys.argv[1:] not in ([], ["--development-chat"]):
        return 2
    development = sys.argv[1:] == ["--development-chat"]
    worker = None
    try:
        pipe = Pipe()
        worker = Worker(owner_lifetime_deadline_ns=pipe.end_ns, development=development)
        for seq in range(1, ACTIONS + 1):
            raw = pipe.read()
            if raw is None:
                return 2  # no clean close receipt
            op, data = decode(raw, seq, protocol=worker.protocol)
            # Every actual process must identify itself before any control
            # operation; direct owner unit methods are not the wire entry.
            if (seq == 1) != (op == "HELLO"):
                raise Refusal()
            pipe.begin_action(seq)
            # Future reserved cleanup cannot issue another original SEND.
            if pipe._cleanup_only and op in ("OBSERVE", "SUBMIT_BEGIN", "ATTACH", "STEP_BEGIN"):
                raise Refusal()
            result = worker.command(op, data)
            pipe.write(seq, result)
            if worker.closed:
                return 0
        return 2
    except Exception:
        return 2
    finally:
        if worker is not None:
            try:
                worker.dispose()
            except Exception:
                # Do not pretend an uncertain original is safely retired.
                os._exit(2)


if __name__ == "__main__":
    sys.exit(main())
