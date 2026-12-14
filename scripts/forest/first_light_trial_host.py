"""First Light FL3: single-use owner-side public trial host.

Development-only integration seam. No default native transport authority,
installed host, UI sender or protected authority. Explicit injected transport
is disposable verification only. Hosted admission requires the independently
authorized original supervisor; no actual execution is enabled by this module.
"""
from __future__ import annotations

import hashlib
import os
import re
import select
import socket
import struct
import sys
import json
import sqlite3
import threading
import time
import uuid
from dataclasses import dataclass

from context_first_tree_m2 import SessionContextRef
from local_terminal_outbox_b4f import bootstrap_local_terminal_outbox_synthetic, OutboxRefusal
from recovery_outbox_expectation_b4g import ForestOutboxExpectationInspector
from ollama_chat_transport import (prepare_chat_request, stream_chat, ChatRefusal,
                                   PreparedChatRequest, TOTAL_SECONDS)
from runtime_events_r3 import OperationRef, RuntimeExchange
from session_journal_v0 import ForestSessionJournal, MAX_BODY, bootstrap_synthetic
from shared_context_b6r1 import TaskContext
from turn_bridge_b3 import ForestTurnBridge, bootstrap_attempts_synthetic

# Candidate public trial values, NOT selected/qualified native settings.
PROMPT = "Reply with READY."
# Bounded public continuation witness only; not native admission.
FOLLOWUP_PROMPTS = ("What did you just reply?", "Repeat that reply.")
MODEL = "granite3.3:2b"
ENDPOINT = "http://127.0.0.1:11434"
NUM_CTX = 2048
MAX_PREDICT = 32
# Candidate fixed-public first-light wire profile, not model demand or
# a general conversation limit. See H13 revision 3 for budget derivation.
NATIVE_MAX_DELTAS = 64
NATIVE_MAX_REPLY_BYTES = 512
# Local child retirement allowance, not whole-provider settlement. Existing
# close waits up to 5s; parent fault cleanup allows 4s; retain 1s margin.
NATIVE_CHILD_CLEANUP_NS = 10_000_000_000
OWNER = "first-light-public"
TREE = "cherry"


class FirstLightRefusal(ValueError):
    """Fixed local reason, no input/output or provider diagnostics."""


@dataclass(frozen=True, slots=True)
class _TrialProfile:
    model: str
    num_ctx: int
    max_predict: int


# Original hosted qualification remains byte-for-byte identical. The
# desktop candidate is a separate bounded public test workload, not a
# saved preference change or resource/admission decision.
FIRST_LIGHT_PROFILE = _TrialProfile(MODEL, NUM_CTX, MAX_PREDICT)
CHERRY_DESKTOP_PROFILE = _TrialProfile("Cherry:Tree", 4096, MAX_PREDICT)


def _check_profile(profile):
    if profile is not FIRST_LIGHT_PROFILE and profile is not CHERRY_DESKTOP_PROFILE:
        raise FirstLightRefusal("TRIAL_PROFILE_UNAVAILABLE")
    return profile


@dataclass(frozen=True, slots=True)
class LocalCommitReference:
    """Exact disposable journal evidence; not native settlement or authority.

    Internal owner reference only. No raw body, provider permission or
    successor grant. A later reader must recheck the original journal.
    """

    operation: OperationRef
    attempt_id: str
    reply_turn_id: str
    committed_revision: int
    history_digest: str


@dataclass(frozen=True, slots=True, repr=False)
class _SuccessorPlan:
    """Read-only original predecessor and exact B2 bytes, not admission."""
    predecessor: LocalCommitReference
    messages: tuple[tuple[str, str], ...]
    request: PreparedChatRequest


class _TrialSession:
    """Own the canonical disposable journal independently of a request.

    One owner thread, one session, no filesystem path or provider access.
    An explicit disposable test connection may be supplied by the fixture
    host only; native construction remains in-memory. Construction is lazy
    at the existing submit boundary.
    This slice deliberately preserves the single-input First Light gate.
    """

    def __init__(self, *, test_journal=None, profile=FIRST_LIGHT_PROFILE):
        self._profile = _check_profile(profile)
        self._owner_thread = threading.current_thread()
        self._clock = 0
        self._closed = False
        self._operation = None
        if test_journal is not None and type(test_journal) is not sqlite3.Connection:
            raise FirstLightRefusal("TEST_JOURNAL_INVALID")
        self.db = sqlite3.connect(":memory:") if test_journal is None else test_journal
        try:
            bootstrap_synthetic(self.db)
            bootstrap_attempts_synthetic(self.db)
            self.terminal_outbox = test_journal is not None
            if self.terminal_outbox:
                bootstrap_local_terminal_outbox_synthetic(self.db)
            self.journal = ForestSessionJournal(self.db)
            self.session_id = self.journal.create_session(
                OWNER, TREE, "First Light public trial", now_ms=self.tick()
            )["session_id"]
        except BaseException:
            self.db.close()
            self._closed = True
            raise

    def _owner(self):
        if self._closed or threading.current_thread() is not self._owner_thread:
            raise FirstLightRefusal("OWNER_ACTION_UNAVAILABLE")

    def tick(self):
        self._owner()
        self._clock += 1
        return self._clock

    def begin(self, prompt):
        self._owner()
        if self._operation is not None:
            raise FirstLightRefusal("TRIAL_ALREADY_USED")
        if type(prompt) is not str or prompt != PROMPT:
            raise FirstLightRefusal("PUBLIC_INPUT_MISMATCH")
        # Spend the original slot before any journal mutation. Setup failure
        # cannot authorize another operation in this session.
        return self._append_original(prompt, revision=0)

    def begin_successor(self, previous, attempt, prompt):
        """Explicit fixture successor after exact committed local predecessor.

        No native provider-settlement authority follows from this method.
        The owning host must first retire its stream and verify the original
        committed bytes and history. Never rearm an aborted/unknown attempt.
        """
        self._owner()
        if type(previous) is not OperationRef or previous is not self._operation:
            raise FirstLightRefusal("PREDECESSOR_MISMATCH")
        ref = previous.context_ref
        revision = ref.expected_revision + 1
        index = revision // 2 - 1
        if (revision not in (2, 4) or prompt != FOLLOWUP_PROMPTS[index]
                or ref.session_id != self.session_id):
            raise FirstLightRefusal("CONTINUATION_REFUSED")
        scope = self.db.execute(
            "SELECT state,revision FROM forest_sessions "
            "WHERE owner_key=? AND tree_key=? AND session_id=?",
            (OWNER, TREE, self.session_id)).fetchone()
        terminal = self.db.execute(
            "SELECT a.status,a.reply_turn_id FROM forest_attempts_b3 AS a "
            "JOIN forest_turns AS t ON t.turn_id=a.reply_turn_id "
            "AND t.session_id=a.session_id "
            "WHERE a.attempt_id=? AND a.session_id=? AND a.user_turn_id=? "
            "AND a.owner_key=? AND a.expected_revision=? AND a.model_key=? "
            "AND t.ordinal=? AND t.role='assistant' "
            "AND t.provider_key='ollama' AND t.model_key=?",
            (attempt, self.session_id, ref.user_turn_id, OWNER,
             ref.expected_revision, self._profile.model, revision,
             self._profile.model)).fetchone()
        outstanding = self.db.execute(
            "SELECT 1 FROM forest_attempts_b3 WHERE session_id=? "
            "AND status='RESERVED' LIMIT 1", (self.session_id,)).fetchone()
        if (scope != ("OPEN", revision) or terminal is None
                or terminal[0] != "COMMITTED" or outstanding is not None):
            raise FirstLightRefusal("PREDECESSOR_UNSETTLED")
        return self._append_original(prompt, revision=revision)

    def _append_original(self, prompt, *, revision):
        self._operation = False
        turn = self.journal.append_turn(
            OWNER, self.session_id, expected_revision=revision,
            role="user", body=prompt, now_ms=self.tick())
        nonce = uuid.uuid4().hex
        context = TaskContext(OWNER, TREE, None, "task-" + nonce,
                              "execution-" + nonce, revision // 2 + 1, "INTERACTIVE")
        ref = SessionContextRef(context, self.session_id,
                                turn["revision"], turn["turn_id"])
        self._operation = OperationRef(ref, "first-light-" + nonce)
        return self._operation

    def close(self):
        self._owner()
        self.db.close()
        self._closed = True


class _OwnerStream:
    """Checked iterator, not a transferable Python generator.

    Keep the generator pinned in the original host until explicit owner
    closure/exhaustion. A foreign caller cannot resume or inject close.
    This is thread-lifetime hygiene, not process or security isolation.
    """

    def __init__(self, host, generator):
        self._host = host
        self._generator = generator
        self._closed = False
        self._busy = False

    def __iter__(self):
        return self

    def _check(self):
        if threading.current_thread() is not self._host._owner_thread or self._busy:
            raise FirstLightRefusal("OWNER_ACTION_UNAVAILABLE")

    def _retire(self):
        self._closed = True
        self._generator = None
        self._host._active_stream = None
        self._host._running = False
        if self._host._phase == "RUNNING":
            self._host._phase = "UNKNOWN_HOLD"

    def __next__(self):
        self._check()
        if self._closed:
            raise StopIteration
        self._busy = True
        try:
            return next(self._generator)
        except BaseException:
            # Generator has terminated; never allow another original run.
            self._retire()
            raise
        finally:
            self._busy = False

    def close(self):
        self._check()
        if self._closed:
            return
        self._busy = True
        try:
            self._generator.close()
        finally:
            # Also handles a never-started generator: its finally block
            # has not executed, but this original stream is still spent.
            self._retire()
            self._busy = False


class _SingleInputTrialHost:
    """One fresh journal and one original operation per disposable host.

    Construct, submit, consume and close on the same owner worker thread.
    STOP is the existing independently resolved original R3 control and
    may be called by an owner-side control thread. No raw event may be
    forwarded to UI; actual current recipient/output admission is missing.
    In-memory storage is not crash-resistant original effect custody.
    """

    def __init__(self, *, transport, endpoint, profile=FIRST_LIGHT_PROFILE):
        self._profile = _check_profile(profile)
        if not callable(transport):
            raise FirstLightRefusal("TRANSPORT_REQUIRED")
        self._owner_thread = threading.current_thread()
        self._transport = transport
        self._endpoint = endpoint
        self._session = None
        self._db = None
        self._runtime = None
        self._operation = None
        self._attempt = None
        self._phase = "IDLE"
        self._running = False
        self._active_stream = None
        self._closed = False
        self._local = "UNKNOWN_HOLD"
        self._committed_bytes = None
        self._prefix = []
        self._expected_messages = [{"role": "user", "content": PROMPT}]
        self._successor_request = None

    @property
    def phase(self):
        return self._phase

    def _owner(self):
        if threading.current_thread() is not self._owner_thread or self._closed:
            raise FirstLightRefusal("OWNER_ACTION_UNAVAILABLE")

    def _tick(self):
        self._owner()
        if self._session is None:
            raise FirstLightRefusal("SESSION_UNAVAILABLE")
        return self._session.tick()

    def _new_session(self):
        # Native path cannot receive a caller-supplied connection.
        return _TrialSession(profile=self._profile)

    def submit(self, prompt):
        """Prepare exactly the fixed public input; not dispatch or authority."""
        self._owner()
        if self._phase != "IDLE":
            raise FirstLightRefusal("TRIAL_ALREADY_USED")
        if type(prompt) is not str or prompt != PROMPT:
            raise FirstLightRefusal("PUBLIC_INPUT_MISMATCH")
        # No caller-supplied path, reopen, ATTACH or private store.
        self._phase = "UNKNOWN_HOLD"
        try:
            self._session = self._new_session()
            self._db = self._session.db
            self._operation = self._session.begin(prompt)
            self._prepare_exchange(first_light=True)
        except Exception:
            raise FirstLightRefusal("TRIAL_SETUP_HOLD") from None
        self._phase = "PREPARED"
        return self._operation

    def _successor_plan(self, prompt):
        """Prepare bounded next request from the retired canonical predecessor.

        No append, connection, reset, successor permission or provider
        settlement. Only the original worker may inspect the local journal.
        """
        self._owner()
        if (self._running or self._session is None or self._operation is None
                or self._phase not in ("LOCAL_COMMITTED", "UNKNOWN_HOLD")):
            raise FirstLightRefusal("PREDECESSOR_UNSETTLED")
        previous = self._operation
        revision = previous.context_ref.expected_revision + 1
        if (revision not in (2, 4) or type(prompt) is not str
                or prompt != FOLLOWUP_PROMPTS[revision // 2 - 1]):
            raise FirstLightRefusal("CONTINUATION_REFUSED")
        committed = self.local_commit_reference()
        if (committed is None or committed.operation is not previous
                or committed.attempt_id != self._attempt
                or committed.committed_revision != revision):
            raise FirstLightRefusal("PREDECESSOR_UNSETTLED")
        messages = tuple((item["role"], item["content"])
                         for item in self._expected_messages) + (
            ("assistant", self._committed_bytes.decode("utf-8")),
            ("user", prompt))
        try:
            prepared = prepare_chat_request(
                model=self._profile.model, messages=[{"role": role, "content": content}
                                       for role, content in messages],
                endpoint=self._endpoint, num_ctx=self._profile.num_ctx,
                max_predict=self._profile.max_predict)
        except ChatRefusal:
            raise FirstLightRefusal("CONTINUATION_REQUEST_REFUSED") from None
        return _SuccessorPlan(committed, messages, prepared)

    def _prepare_exchange(self, *, first_light):
        self._resolve_context()
        bridge = ForestTurnBridge(
            self._session.journal, clock_ms=self._tick,
            streamer=self._exact_stream,
            first_light_prompt=PROMPT if first_light else None,
            synthetic_terminal_outbox=self._session.terminal_outbox,
            synthetic_outbox_expectation_b4g=self._session.terminal_outbox)
        self._runtime = RuntimeExchange(
            bridge, self._operation,
            resolve_current_context=self._resolve_context,
            model=self._profile.model, num_ctx=self._profile.num_ctx,
            max_predict=self._profile.max_predict, endpoint=self._endpoint)

    def _resolve_context(self):
        # Read only metadata; M2 still owns full context validation. Check
        # the whole tiny exclusive journal, not just a matching latest row.
        ref = self._operation.context_ref
        sessions = self._db.execute(
            "SELECT session_id,owner_key,tree_key,state,revision "
            "FROM forest_sessions LIMIT 2").fetchall()
        turns = self._db.execute(
            "SELECT turn_id,session_id,ordinal,role,provider_key,model_key "
            "FROM forest_turns ORDER BY ordinal LIMIT 8").fetchall()
        revision = ref.expected_revision
        user = (ref.user_turn_id, ref.session_id, revision, "user", "", "")
        if (sessions != [(ref.session_id, OWNER, TREE, "OPEN", revision)]
                or revision != len(self._prefix) + 1
                or turns != self._prefix + [user]):
            raise FirstLightRefusal("TRIAL_CONTEXT_CHANGED")
        return ref

    def _verify_original_reservation(self):
        """Owner-side consistency check, never an admission decision."""
        self._owner()
        if (not self._running or self._phase != "RUNNING"
                or self._attempt is None or self._operation is None
                or self._session is None or self._db is not self._session.db
                or self._session._operation is not self._operation
                or self._db.in_transaction):
            raise FirstLightRefusal("ORIGINAL_RESERVATION_UNAVAILABLE")
        ref = self._resolve_context()
        rows = self._db.execute(
            "SELECT attempt_id,session_id,user_turn_id,owner_key,"
            "expected_revision,model_key,status,reply_turn_id "
            "FROM forest_attempts_b3 WHERE status='RESERVED' LIMIT 2"
        ).fetchall()
        if rows != [(self._attempt, ref.session_id, ref.user_turn_id, OWNER,
                     ref.expected_revision, self._profile.model, "RESERVED", None)]:
            raise FirstLightRefusal("ORIGINAL_RESERVATION_CHANGED")

    def _exact_stream(self, **options):
        # B3 now uses Mind's canonical exact-input helper inside the
        # reservation transaction. This separate check binds the actual
        # transport parameters to the original fixed public trial.
        if (set(options) != {"model", "messages", "endpoint", "num_ctx",
                             "max_predict", "cancel_event"}
                or options["model"] != self._profile.model
                or options["endpoint"] != self._endpoint
                or options["num_ctx"] != self._profile.num_ctx
                or options["max_predict"] != self._profile.max_predict
                or options["messages"] != self._expected_messages
                or type(options["cancel_event"]) is not threading.Event):
            raise FirstLightRefusal("TRIAL_INPUT_CHANGED")
        self._verify_original_reservation()
        if self._successor_request is not None:
            candidate = prepare_chat_request(
                model=options["model"], messages=options["messages"],
                endpoint=options["endpoint"], num_ctx=options["num_ctx"],
                max_predict=options["max_predict"])
            if candidate != self._successor_request:
                raise FirstLightRefusal("CONTINUATION_REQUEST_CHANGED")
        yield from self._transport(**options)

    def run_internal(self):
        """One R3 stream for the owner worker ONLY; never a UI envelope."""
        self._owner()
        if self._phase != "PREPARED" or self._running:
            raise FirstLightRefusal("TRIAL_ALREADY_USED")
        self._running = True
        self._phase = "RUNNING"
        self._active_stream = _OwnerStream(self, self._run_frames())
        return self._active_stream

    def _run_frames(self):
        stream = self._runtime.run()
        try:
            for frame in stream:
                self._attempt = frame.attempt_id
                event = frame.payload["event"]
                if event == "COMMITTED":
                    body = frame.payload.get("text")
                    if type(body) is not str:
                        raise FirstLightRefusal("TERMINAL_BODY_INVALID")
                    encoded = body.encode("utf-8")
                    if not 0 < len(encoded) <= MAX_BODY:
                        raise FirstLightRefusal("TERMINAL_BODY_INVALID")
                    self._committed_bytes = encoded
                    self._phase = "LOCAL_COMMITTED"
                elif event == "UNKNOWN_HOLD":
                    self._phase = "UNKNOWN_HOLD"
                yield frame
        finally:
            stream.close()

    def request_stop(self, operation, attempt):
        """Owner resolves exact original references; no inferred terminal."""
        if self._closed or self._runtime is None:
            raise FirstLightRefusal("STOP_UNAVAILABLE")
        return self._runtime.request_stop(operation, attempt)

    def local_outcome(self):
        """Exact local journal evidence only; never provider settlement."""
        return self._local_evidence()[0]

    def local_commit_reference(self):
        """Current original local revision, after stream retirement only."""
        return self._local_evidence()[1]

    def _local_evidence(self):
        self._owner()
        if self._running:
            raise FirstLightRefusal("ORIGINAL_ACTIVE")
        if (self._db is None or self._attempt is None or self._session is None
                or self._operation is None or self._db is not self._session.db
                or self._operation is not self._session._operation
                or self._db.in_transaction):
            return "UNKNOWN_HOLD", None
        ref = self._operation.context_ref
        if self._session.terminal_outbox:
            try:
                evidence = ForestOutboxExpectationInspector(self._session.journal).inspect(
                    owner=OWNER, session_id=ref.session_id, attempt_id=self._attempt)
            except OutboxRefusal:
                return "UNKNOWN_HOLD", None
            if evidence["recoveryClassification"] != "EXPECTED_EVENT_OBSERVED_LOCAL_ONLY":
                return "UNKNOWN_HOLD", None
        row = self._db.execute(
            "SELECT status,reply_turn_id FROM forest_attempts_b3 "
            "WHERE attempt_id=? AND session_id=? AND user_turn_id=? "
            "AND owner_key=? AND expected_revision=? AND model_key=?",
            (self._attempt, ref.session_id, ref.user_turn_id, OWNER,
             ref.expected_revision, self._profile.model),
        ).fetchone()
        session = self._db.execute(
            "SELECT session_id,owner_key,tree_key,state,revision "
            "FROM forest_sessions LIMIT 2").fetchall()
        turns = self._db.execute(
            "SELECT turn_id,session_id,ordinal,role,provider_key,model_key "
            "FROM forest_turns ORDER BY ordinal LIMIT 8").fetchall()
        revision = ref.expected_revision
        user = (ref.user_turn_id, ref.session_id, revision, "user", "", "")
        expected_turns = self._prefix + [user]
        if (row == ("ABORTED", None)
                and session == [(ref.session_id, OWNER, TREE, "OPEN", revision)]
                and turns == expected_turns):
            return "ABORTED_LOCAL", None
        if (row is not None and row[0] == "COMMITTED" and row[1] is not None
                and session == [(ref.session_id, OWNER, TREE, "OPEN", revision + 1)]
                and turns == expected_turns + [
                    (row[1], ref.session_id, revision + 1, "assistant", "ollama",
                     self._profile.model)]):
            # Only after exact original metadata linkage and worker
            # retirement: independently compare bounded persisted bytes.
            # Do not return/read a body from a foreign or aborted row.
            expected = self._committed_bytes
            if expected is None:
                return "UNKNOWN_HOLD", None
            body = self._db.execute(
                "SELECT CASE WHEN typeof(body)='text' "
                "AND length(CAST(body AS BLOB)) BETWEEN 1 AND ? "
                "THEN CAST(body AS BLOB) ELSE NULL END "
                "FROM forest_turns WHERE turn_id=? AND session_id=? "
                "AND ordinal=? AND role='assistant' "
                "AND provider_key='ollama' AND model_key=?",
                (MAX_BODY, row[1], ref.session_id, revision + 1, self._profile.model),
            ).fetchone()
            if body == (expected,):
                # Exact reply alone cannot establish the committed revision
                # if earlier user or assistant history was modified in place.
                # Read bodies only after all original metadata checks above.
                messages = self._expected_messages + [
                    {"role": "assistant", "content": expected.decode("utf-8")}]
                bodies = self._db.execute(
                    "SELECT role, CASE WHEN typeof(body)='text' "
                    "AND length(CAST(body AS BLOB)) BETWEEN 1 AND ? "
                    "THEN body ELSE NULL END FROM forest_turns "
                    "ORDER BY ordinal LIMIT 8", (MAX_BODY,)).fetchall()
                if bodies != [(m["role"], m["content"]) for m in messages]:
                    return "UNKNOWN_HOLD", None
                if self._db.execute(
                        "SELECT 1 FROM forest_attempts_b3 WHERE status='RESERVED' LIMIT 1"
                ).fetchone() is not None:
                    return "UNKNOWN_HOLD", None
                digest = hashlib.sha256(json.dumps(
                    messages, ensure_ascii=True, separators=(",", ":")
                ).encode("ascii")).hexdigest()
                return "COMMITTED_LOCAL", LocalCommitReference(
                    self._operation, self._attempt, row[1], revision + 1, digest)
        return "UNKNOWN_HOLD", None

    def close(self):
        """Dispose offline journal; no claim of erasure or physical release."""
        self._owner()
        if self._running:
            raise FirstLightRefusal("ORIGINAL_ACTIVE")
        # Retain the original phase and local result in this owner object.
        # Unknown cannot be converted into a new dispatch by disposal.
        self._local = self.local_outcome()
        if self._session is not None:
            self._session.close()
            self._session = None
            self._db = None
        self._committed_bytes = None
        self._closed = True
        return self._local


class FirstLightTrialHost(_SingleInputTrialHost):
    """Public test host; explicit bounded continuation for injected transport.

    This is the existing disposable test seam. The actual native host does
    not inherit submit_next and its admission gate remains unchanged.
    """
    def __init__(self, *, test_transport, test_journal=None,
                 profile=FIRST_LIGHT_PROFILE):
        super().__init__(transport=test_transport, endpoint=ENDPOINT, profile=profile)
        # Only a fresh, caller-owned disposable connection, never a path or
        # an existing session. Transfer custody at the first actual setup.
        if test_journal is not None and type(test_journal) is not sqlite3.Connection:
            raise FirstLightRefusal("TEST_JOURNAL_INVALID")
        self._test_journal = test_journal

    def _new_session(self):
        db, self._test_journal = self._test_journal, None
        return _TrialSession(test_journal=db, profile=self._profile)

    def submit_next(self, prompt):
        self._owner()
        if (self._running or self._phase != "LOCAL_COMMITTED"
                or self._session is None or self._operation is None):
            raise FirstLightRefusal("PREDECESSOR_UNSETTLED")
        previous = self._operation
        revision = previous.context_ref.expected_revision + 1
        if revision not in (2, 4) or prompt != FOLLOWUP_PROMPTS[revision // 2 - 1]:
            raise FirstLightRefusal("CONTINUATION_REFUSED")
        # Fence any ambiguous failure before a successor can mutate the
        # journal. This includes a commit whose persisted body changed.
        self._phase = "UNKNOWN_HOLD"
        try:
            plan = self._successor_plan(prompt)
            prefix = self._db.execute(
                "SELECT turn_id,session_id,ordinal,role,provider_key,model_key "
                "FROM forest_turns ORDER BY ordinal LIMIT 8").fetchall()
            self._operation = self._session.begin_successor(
                previous, self._attempt, prompt)
            self._prefix = prefix
            self._expected_messages = [{"role": role, "content": content}
                                       for role, content in plan.messages]
            self._successor_request = plan.request
            self._attempt = None
            self._committed_bytes = None
            self._prepare_exchange(first_light=False)
        except Exception:
            raise FirstLightRefusal("CONTINUATION_HOLD") from None
        self._phase = "PREPARED"
        return self._operation


def _bounded_native_reply(stream):
    """Refuse excessive first-light fragmentation before B3 can commit.

    Only the held native host uses this candidate profile. The normal B2
    transport and disposable continuation remain unchanged. No truncation,
    fabricated COMPLETE, admission or evidence of actual token accounting.
    """
    count = size = 0
    try:
        for event in stream:
            if type(event) is dict and event.get("event") == "DELTA":
                text = event.get("text")
                if type(text) is not str or not text or "\x00" in text:
                    raise FirstLightRefusal("NATIVE_REPLY_WIRE_LIMIT")
                try:
                    size += len(text.encode("utf-8"))
                except UnicodeError:
                    raise FirstLightRefusal("NATIVE_REPLY_WIRE_LIMIT") from None
                count += 1
                if count > NATIVE_MAX_DELTAS or size > NATIVE_MAX_REPLY_BYTES:
                    raise FirstLightRefusal("NATIVE_REPLY_WIRE_LIMIT")
            yield event
    finally:
        stream.close()


# Hosted First Light only. A private SOCK_SEQPACKET pair belongs to the
# trusted root supervisor and its original nonprivileged B2 child.
# No ambient token, UI flag, caller callback, or generic permission issuer.
# The supervisor must separately verify actual isolation, Heart's original
# prefix/watchdog, operator dispatch authority and original recipient.
# The frame is internal; never log it or forward it to the provider/UI.
_HOSTED_FRAME = struct.Struct("!4s16s32sQ16s16s")
_HOSTED_CRED = struct.Struct("=iII")
_HOSTED_ARM = b"FLA1"
_HOSTED_POST = b"FLP1"
_HOSTED_GRANT = b"FLG1"
_LOCAL_ARM = b"CLA1"
_LOCAL_POST = b"CLP1"
_LOCAL_GRANT = b"CLG1"


def _hosted_nonce(value, prefix):
    if type(value) is not str or re.fullmatch(prefix + r"[0-9a-f]{32}", value) is None:
        raise FirstLightRefusal("HOSTED_ORIGINAL_REFERENCE")
    return bytes.fromhex(value[len(prefix):])


def _hosted_receive(control, deadline_ns, sender):
    # Linux supplies per-message sender credentials. The creation-time
    # SO_PEERCRED alone cannot identify a post-fork sender.
    left = (deadline_ns - time.monotonic_ns()) / 1e9
    if left <= 0:
        raise FirstLightRefusal("HOSTED_ADMISSION_EXPIRED")
    try:
        control.settimeout(left)
        data, ancillary, flags, _ = control.recvmsg(
            _HOSTED_FRAME.size, socket.CMSG_SPACE(_HOSTED_CRED.size)
            + socket.CMSG_SPACE(8 * struct.calcsize("i")), socket.MSG_CMSG_CLOEXEC)
    except OSError:
        raise FirstLightRefusal("HOSTED_ADMISSION_CHANNEL_REFUSED") from None
    # Reject and close unexpected descriptor transfers, even on bad frames.
    credentials = []
    unexpected = False
    for level, kind, value in ancillary:
        if level == socket.SOL_SOCKET and kind == socket.SCM_CREDENTIALS:
            if len(value) == _HOSTED_CRED.size:
                credentials.append(_HOSTED_CRED.unpack(value))
            else:
                unexpected = True
        else:
            unexpected = True
            if level == socket.SOL_SOCKET and kind == socket.SCM_RIGHTS:
                size = struct.calcsize("i")
                for offset in range(0, len(value) - size + 1, size):
                    os.close(struct.unpack_from("=i", value, offset)[0])
    if (flags & (socket.MSG_TRUNC | socket.MSG_CTRUNC) or unexpected
            or credentials != [sender] or len(data) != _HOSTED_FRAME.size
            or time.monotonic_ns() >= deadline_ns):
        raise FirstLightRefusal("HOSTED_ADMISSION_CHANNEL_REFUSED")
    return data


def _hosted_peer_name(name):
    # Linux SO_PASSCRED may autobind the supervisor on its queued ARM send.
    # This name shape is transport compatibility only, never authority.
    # The client's own endpoint must still be unnamed at construction;
    # root direct-parent SO_PEERCRED and every SCM_CREDENTIALS check remain.
    return name == "" or (type(name) is bytes
                          and re.fullmatch(rb"\x00[0-9a-f]{5}", name) is not None)


class HostedOriginalAdmission:
    """Consume permission only from the original trusted supervisor.

    The supervisor creates the connected AF_UNIX pair before forking, enables
    SO_PASSCRED on both ends and retains its own endpoint. The B2 child is
    nonroot and keeps only its exact endpoint, CLOEXEC; Ollama must never
    inherit it. The supervisor sends ARM only for the approved original
    fixed-public trial, then grants the exact POST once after independent
    current-provider, scope, recipient and resource checks. This class is
    the client half, not an issuer or proof that those checks occurred.
    Absent integration, default RealLocalTrialHost remains HOLD.
    """
    _arm_marker, _post_marker, _grant_marker = _HOSTED_ARM, _HOSTED_POST, _HOSTED_GRANT
    _model = MODEL

    def __init__(self, *, control, original_token, owner_deadline_ns):
        if (sys.platform != "linux" or type(control) is not socket.socket
                or control.family != socket.AF_UNIX
                or control.getsockopt(socket.SOL_SOCKET, socket.SO_TYPE) != socket.SOCK_SEQPACKET
                or not control.getsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED)
                or control.get_inheritable()
                or control.getsockname() != ""
                or not _hosted_peer_name(control.getpeername())
                or type(owner_deadline_ns) is not int
                or not time.monotonic_ns() < owner_deadline_ns <= 2**63 - 1
                or not 1000 <= os.getuid() == os.geteuid() <= 60000
                or os.getresuid() != (os.getuid(),)*3
                or not 1000 <= os.getgid() <= 60000
                or os.getresgid() != (os.getgid(),)*3 or os.getgroups()):
            raise FirstLightRefusal("HOSTED_ADMISSION_CHANNEL_REFUSED")
        parent = os.getppid()
        sender = (parent, 0, 0)
        if parent <= 1 or _HOSTED_CRED.unpack(control.getsockopt(
                socket.SOL_SOCKET, socket.SO_PEERCRED, _HOSTED_CRED.size)) != sender:
            raise FirstLightRefusal("HOSTED_ADMISSION_SUPERVISOR_REFUSED")
        self._control = control
        self._sender = sender
        self._thread = threading.current_thread()
        self._token = _hosted_nonce(original_token, "")
        self._deadline = owner_deadline_ns
        self._state = "FRESH"
        self._digest = None

    def _current(self):
        if (self._thread is not threading.current_thread()
                or os.getppid() != self._sender[0]
                or time.monotonic_ns() >= self._deadline
                or self._control.fileno() < 0):
            raise FirstLightRefusal("HOSTED_ADMISSION_ORIGINAL_LOST")

    def _frame(self, marker, operation=b"\0"*16, attempt=b"\0"*16):
        return _HOSTED_FRAME.pack(marker, self._token, self._digest,
                                  self._deadline, operation, attempt)

    def arm(self, prepared, owner_deadline_ns):
        self._current()
        if (self._state != "FRESH" or owner_deadline_ns != self._deadline
                or type(prepared) is not PreparedChatRequest
                or prepared.host != "127.0.0.1" or prepared.port != 11434
                or prepared.model != self._model
                or prepared.body_sha256 != hashlib.sha256(prepared.body).hexdigest()):
            raise FirstLightRefusal("HOSTED_ADMISSION_REQUEST_REFUSED")
        self._state = "SPENT"
        self._digest = bytes.fromhex(prepared.body_sha256)
        try:
            if _hosted_receive(self._control, self._deadline, self._sender) != self._frame(self._arm_marker):
                raise FirstLightRefusal("HOSTED_ADMISSION_ARM_REFUSED")
            self._current()
            self._state = "ARMED"
        except BaseException:
            self.close()
            raise

    def require_current(self):
        try:
            self._current()
            if self._state != "ARMED" or select.select([self._control], [], [], 0)[0]:
                raise FirstLightRefusal("HOSTED_ADMISSION_NOT_CURRENT")
        except BaseException:
            self.close()
            raise

    def before_post(self, prepared, operation, attempt, deadline_ns):
        self.require_current()
        # Spend on entry; no second request even if acknowledgement is lost.
        self._state = "SPENT"
        try:
            if (type(prepared) is not PreparedChatRequest
                    or prepared.host != "127.0.0.1" or prepared.port != 11434
                    or prepared.model != self._model
                    or hashlib.sha256(prepared.body).digest() != self._digest
                    or type(operation) is not OperationRef
                    or type(deadline_ns) is not int or deadline_ns > self._deadline
                    or deadline_ns <= time.monotonic_ns()):
                raise FirstLightRefusal("HOSTED_ADMISSION_POST_REFUSED")
            op = _hosted_nonce(operation.operation_id, "first-light-")
            attempt_id = _hosted_nonce(attempt, "a_")
            left = (deadline_ns - time.monotonic_ns()) / 1e9
            if left <= 0:
                raise FirstLightRefusal("HOSTED_ADMISSION_EXPIRED")
            self._control.settimeout(left)
            request = self._frame(self._post_marker, op, attempt_id)
            if self._control.send(request) != len(request):
                raise FirstLightRefusal("HOSTED_ADMISSION_POST_REFUSED")
            if (_hosted_receive(self._control, deadline_ns, self._sender)
                    != self._frame(self._grant_marker, op, attempt_id)):
                raise FirstLightRefusal("HOSTED_ADMISSION_GRANT_REFUSED")
            self._current()
            if time.monotonic_ns() >= deadline_ns:
                raise FirstLightRefusal("HOSTED_ADMISSION_EXPIRED")
        except OSError:
            raise FirstLightRefusal("HOSTED_ADMISSION_CHANNEL_REFUSED") from None
        finally:
            # The channel carries no second authorization or model data.
            self.close()

    def close(self):
        self._state = "SPENT"
        self._control.close()


class LocalOriginalAdmission(HostedOriginalAdmission):
    """Desktop recipient of the original credentialed one-use exchange.

    Distinct wire markers and fixed selected request. This is not a grant
    issuer, an operator disposition or evidence of Heart/Spirit checks.
    Only the separately authorized local supervisor may send these frames.
    """
    _arm_marker, _post_marker, _grant_marker = _LOCAL_ARM, _LOCAL_POST, _LOCAL_GRANT
    _model = CHERRY_DESKTOP_PROFILE.model

    def arm(self, prepared, owner_deadline_ns):
        # Pin the exact public candidate, not any request for this model.
        expected = prepare_chat_request(model=self._model,
            messages=[{"role": "user", "content": PROMPT}], endpoint=ENDPOINT,
            num_ctx=CHERRY_DESKTOP_PROFILE.num_ctx,
            max_predict=CHERRY_DESKTOP_PROFILE.max_predict)
        if type(prepared) is not PreparedChatRequest or prepared != expected:
            self.close()
            raise FirstLightRefusal("HOSTED_ADMISSION_REQUEST_REFUSED")
        super().arm(prepared, owner_deadline_ns)


_NATIVE_TRANSPORT_CODES = frozenset((
    "OLLAMA_HTTP_ERROR", "OLLAMA_TIMEOUT", "OLLAMA_UNAVAILABLE",
    "OLLAMA_STREAM_DEADLINE", "OLLAMA_CANCELLED",
    "OLLAMA_STREAM_CONTENT_TYPE", "OLLAMA_STREAM_SCHEMA",
    "OLLAMA_STREAM_ERROR", "OLLAMA_STREAM_LINE_LIMIT",
    "OLLAMA_STREAM_TOO_LARGE", "OLLAMA_STREAM_TRUNCATED",
    "OLLAMA_STREAM_AFTER_DONE", "OLLAMA_EMPTY_RESPONSE",
    "OLLAMA_RESPONSE_MODEL_MISMATCH", "OLLAMA_RESPONSE_OUTPUT_LIMIT",
    "OLLAMA_RESPONSE_CONTEXT_LIMIT", "OLLAMA_TOOLS_UNAUTHORIZED",
    "OLLAMA_OUTPUT_TOO_LARGE", "INVALID_STREAM_JSON",
    "REQUEST_BINDING_MISMATCH", "OLLAMA_CONNECTION_LOST",
    "OLLAMA_CONNECTION_CHANGED",
))


class RealLocalTrialHost(_SingleInputTrialHost):
    """Real B2 path; default HOLD, exact original supervisor channels only.

    The endpoint is supplied by the independently reviewed host owner,
    never by the composer; no default shared-service endpoint or injected
    test transport. Fixed first-trial candidates are not approved settings.
    No UI flag, environment variable or callback lifts native HOLD. Only
    the matching original supervisor channel can provide admission; its
    independent enforcement and authorization remain mandatory.
    """
    def __init__(self, *, endpoint=None, owner_lifetime_deadline_ns=None,
                 hosted_admission=None, profile=FIRST_LIGHT_PROFILE,
                 local_admission=None):
        _check_profile(profile)
        if hosted_admission is not None and (
                type(hosted_admission) is not HostedOriginalAdmission
                or profile is not FIRST_LIGHT_PROFILE or local_admission is not None):
            raise FirstLightRefusal("HOSTED_ADMISSION_CHANNEL_REFUSED")
        if local_admission is not None and (
                type(local_admission) is not LocalOriginalAdmission
                or profile is not CHERRY_DESKTOP_PROFILE):
            raise FirstLightRefusal("HOSTED_ADMISSION_CHANNEL_REFUSED")
        self._admission = hosted_admission if local_admission is None else local_admission
        self._prepared = None
        self._post_spent = False
        self._native_failure = "R14_BEFORE_STREAM"
        self._owner_lifetime_deadline_ns = owner_lifetime_deadline_ns
        self._transport_deadline_ns = None
        super().__init__(transport=self._native_stream, endpoint=endpoint,
                         profile=profile)

    def _require_native_admission(self):
        if self._admission is None:
            raise FirstLightRefusal("NATIVE_ADMISSION_HOLD")
        self._admission.require_current()

    def _bind_original_transport_deadline(self):
        """One absolute local time fence, never a native grant.

        Charge from staging, not first HTTP read. The original child
        deadline is independently retained; no clock renewal on POST.
        """
        self._owner()
        if self._transport_deadline_ns is not None:
            raise FirstLightRefusal("ORIGINAL_DEADLINE_ALREADY_BOUND")
        end = self._owner_lifetime_deadline_ns
        now = time.monotonic_ns()
        if type(end) is not int or not 0 < end <= 2**63 - 1:
            raise FirstLightRefusal("OWNER_DEADLINE_UNAVAILABLE")
        deadline = min(now + TOTAL_SECONDS * 1_000_000_000,
                       end - NATIVE_CHILD_CLEANUP_NS)
        if deadline <= now:
            raise FirstLightRefusal("OWNER_DEADLINE_UNAVAILABLE")
        self._transport_deadline_ns = deadline

    def _check_original_transport_deadline(self):
        self._owner()
        deadline = self._transport_deadline_ns
        if (type(deadline) is not int or deadline <= time.monotonic_ns()):
            raise FirstLightRefusal("ORIGINAL_DEADLINE_UNAVAILABLE")
        return deadline

    def stage_submission(self, model, prompt):
        self._owner()
        if self._phase != "IDLE" or self._prepared is not None:
            raise FirstLightRefusal("TRIAL_ALREADY_USED")
        if type(model) is not str or model != self._profile.model:
            raise FirstLightRefusal("PUBLIC_MODEL_MISMATCH")
        if type(prompt) is not str or prompt != PROMPT:
            raise FirstLightRefusal("PUBLIC_INPUT_MISMATCH")
        if self._endpoint is None:
            raise FirstLightRefusal("NATIVE_ADMISSION_HOLD")
        try:
            prepared = prepare_chat_request(model=model,
                messages=[{"role": "user", "content": prompt}],
                endpoint=self._endpoint, num_ctx=self._profile.num_ctx,
                max_predict=self._profile.max_predict)
        except ChatRefusal:
            raise FirstLightRefusal("NATIVE_REQUEST_REFUSED") from None
        if self._admission is None:
            raise FirstLightRefusal("NATIVE_ADMISSION_HOLD")
        self._admission.arm(prepared, self._owner_lifetime_deadline_ns)
        self._require_native_admission()
        try:
            self._bind_original_transport_deadline()
            self._prepared = prepared
        except BaseException:
            self._admission.close()
            raise

    def submit(self, prompt):
        self._owner()
        self._require_native_admission()
        if self._prepared is None:
            raise FirstLightRefusal("NATIVE_ADMISSION_HOLD")
        self._check_original_transport_deadline()
        return super().submit(prompt)

    def stage_successor(self, model, prompt):
        """Native candidate preflight; no path to append or rearm today.

        A local plan cannot prove provider settlement. Preserve the
        original POST-spent latch and the existing one-use native gate.
        """
        self._owner()
        if type(model) is not str or model != self._profile.model:
            raise FirstLightRefusal("PUBLIC_MODEL_MISMATCH")
        if self._phase != "LOCAL_COMMITTED":
            raise FirstLightRefusal("PREDECESSOR_UNSETTLED")
        self._successor_plan(prompt)
        # Independently authenticated original settlement and reviewed
        # next-turn budget reservation do not exist yet. Never infer
        # them from the local plan or an owner-supplied boolean.
        raise FirstLightRefusal("NATIVE_SUCCESSOR_HOLD")

    def _before_original_post(self, prepared):
        # Original one-use supervisor decision at the actual B2 POST
        # boundary. Never infer authority from request equality.
        self._owner()
        self._require_native_admission()
        if (self._post_spent or self._prepared is None
                or prepared != self._prepared):
            raise FirstLightRefusal("ORIGINAL_POST_UNAVAILABLE")
        self._verify_original_reservation()
        deadline = self._check_original_transport_deadline()
        # Spend before seeking final approval or possible network effect.
        self._post_spent = True
        self._native_failure = "R14_ADMISSION_NOT_CONFIRMED"
        self._admission.before_post(prepared, self._operation,
                                           self._attempt, deadline)
        self._native_failure = "R14_POST_NOT_CONFIRMED"

    def _native_stream(self, **options):
        # Never reconstruct the original commitment from the later B3 input.
        # B2 checks exact bytes and destination again before connecting.
        self._require_native_admission()
        if self._prepared is None or self._post_spent:
            raise FirstLightRefusal("NATIVE_ADMISSION_HOLD")
        self._verify_original_reservation()
        self._native_failure = "R14_TRANSPORT_NOT_STARTED"
        stream = _bounded_native_reply(stream_chat(
            **options, expected_request=self._prepared,
            before_post=self._before_original_post,
            owner_deadline_ns=self._check_original_transport_deadline()))
        try:
            for event in stream:
                if type(event) is dict and event.get("event") == "STARTED":
                    self._native_failure = "R14_STREAM_NOT_COMPLETE"
                yield event
            self._native_failure = "R14_STREAM_EXHAUSTED_NO_COMMIT"
        except ChatRefusal as exc:
            # Exact finite labels only; never return the exception or provider body.
            code = exc.code
            if type(code) is str and code in _NATIVE_TRANSPORT_CODES:
                self._native_failure = "R14_" + code
            else:
                self._native_failure = "R14_TRANSPORT_REFUSED"
            raise
        except FirstLightRefusal as exc:
            if exc.args == ("NATIVE_REPLY_WIRE_LIMIT",):
                self._native_failure = "R14_NATIVE_REPLY_WIRE_LIMIT"
            raise
        finally:
            stream.close()

    def native_failure_code(self):
        """Fixed owner-only observation after retirement, not settlement."""
        self._owner()
        if self._running:
            raise FirstLightRefusal("ORIGINAL_ACTIVE")
        return self._native_failure

    def close(self):
        result = super().close()
        self._prepared = None
        if self._admission is not None:
            self._admission.close()
        return result
