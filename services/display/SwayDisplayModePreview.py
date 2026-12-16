"""Guarded one-head mode transaction. No live transport is registered.

Transport is a dedicated output-management session, not Sway shell commands.
read() must synchronize through manager.done; test/apply atomically use its
serial (never auto-retry). An apply success includes synchronized readback.
All calls honor their absolute CLOCK_MONOTONIC deadline.
"""
from dataclasses import dataclass, replace
import re
import selectors
import socket
import time
from typing import Protocol


@dataclass(frozen=True)
class Mode:
    width: int
    height: int
    refresh: int  # mHz


@dataclass(frozen=True)
class Head:
    identity: int  # session-local protocol object/generation, not connector name
    name: str
    enabled: bool
    modes: tuple[Mode, ...]
    current_mode: Mode | None
    position: tuple[int, int]
    scale_fixed: int
    transform: int
    adaptive_sync: bool


@dataclass(frozen=True)
class Snapshot:
    session: str  # same connection throughout; no reconnect across previews
    serial: int
    heads: tuple[Head, ...]

    def layout(self):
        return self.session, tuple(sorted(self.heads, key=lambda head: head.identity))


@dataclass(frozen=True)
class Result:
    state: str
    deadline: float | None = None


class Transport(Protocol):
    def read(self, deadline: float) -> Snapshot: ...
    def test(self, serial: int, output: int, mode: Mode, deadline: float) -> bool: ...
    def apply(self, serial: int, output: int, mode: Mode, deadline: float) -> Snapshot | None: ...


class Decisions(Protocol):
    def wait(self, deadline: float) -> str:
        """Return keep, revert, disconnected or timeout; never extend deadline."""
        ...


class DecisionSocket:
    """Guardian end of a private socketpair inherited at process spawn.

    The UI owns its end only. OS EOF after UI death is a revert; there is no
    reconnect, global named socket, request interpretation or shell command.
    A separate launcher must ensure the guardian is not in UI kill custody.
    """
    def __init__(self, channel: socket.socket, clock=time.monotonic):
        self.channel = channel
        self.clock = clock
        self.channel.setblocking(False)

    def wait(self, deadline):
        with selectors.DefaultSelector() as selector:
            selector.register(self.channel, selectors.EVENT_READ)
            data = bytearray()
            while len(data) < 2:
                remaining = deadline - self.clock()
                if remaining <= 0 or not selector.select(remaining):
                    return "timeout"
                try:
                    byte = self.channel.recv(1)
                except BlockingIOError:
                    continue
                if not byte:
                    return "disconnected"
                data.extend(byte)
                if byte == b"\n":
                    return {b"K\n": "keep", b"R\n": "revert"}.get(bytes(data), "revert")
            return "revert"


class ModePreviewGuardian:
    """Runs in the guardian, never owned by a Quickshell Process lifecycle.

    apply returns None only for a known atomic refusal. Ambiguous completion
    must raise, never imply that the display is still at its original mode.
    """
    def __init__(self, transport, clock=time.monotonic):
        self.transport = transport
        self.clock = clock

    def _deadline(self):
        return self.clock() + 2.0

    @staticmethod
    def _same(left, right):
        return left.serial == right.serial and left.layout() == right.layout()

    def _phase(self, before, head, mode):
        if not self.transport.test(before.serial, head.identity, mode, self._deadline()):
            return Result("test-refused"), None
        after_test = self.transport.read(self._deadline())
        if not self._same(before, after_test):
            return Result("stale-before-apply"), None
        try:
            applied = self.transport.apply(before.serial, head.identity, mode, self._deadline())
        except (OSError, TimeoutError, ValueError):
            return Result("apply-unverified"), None
        if applied is None:
            return Result("apply-refused"), None
        expected = replace(before, heads=tuple(
            replace(candidate, current_mode=mode) if candidate.identity == head.identity else candidate
            for candidate in before.heads))
        if applied.layout() != expected.layout() or applied.serial == before.serial:
            return Result("apply-unverified"), None
        return Result("applied"), applied

    @staticmethod
    def _valid_mode(mode):
        return isinstance(mode, Mode) and all(
            type(value) is int and 0 < value <= limit
            for value, limit in zip((mode.width, mode.height, mode.refresh),
                                    (32768, 32768, 10000000))
        )

    def run(self, draft, output_name, mode, decisions, notify):
        if (type(output_name) is not str or not re.fullmatch(r"[A-Za-z0-9_.-]{1,128}", output_name)
                or not self._valid_mode(mode)):
            return Result("invalid-request")
        try:
            return self._run(draft, output_name, mode, decisions, notify)
        except (OSError, TimeoutError, ValueError):
            return Result("transport-failed")

    def _run(self, draft, output_name, mode, decisions, notify):
        before = self.transport.read(self._deadline())
        # A preflight snapshot belongs to this same guardian/session. An
        # ordinary Sway GET_OUTPUTS refresh is not a transaction token.
        if not self._same(draft, before):
            return Result("stale-draft")
        heads = tuple(head for head in before.heads if head.name == output_name)
        if len(heads) != 1:
            return Result("unsupported-output")
        head = heads[0]
        if (not head.enabled or not self._valid_mode(head.current_mode)
                or head.modes.count(head.current_mode) != 1 or head.modes.count(mode) != 1):
            return Result("unsupported-mode")
        if mode == head.current_mode:
            return Result("unchanged")
        result, preview = self._phase(before, head, mode)
        if not preview:
            return result

        deadline = self.clock() + 15.0
        try:
            notify(Result("previewing", deadline))
            choice = decisions.wait(deadline)
        except (OSError, ValueError):
            # Closed or broken UI does not own the preview timer.
            choice = "disconnected"
        try:
            current = self.transport.read(self._deadline())
        except (OSError, ValueError):
            return Result("rollback-unverified")
        # Even an intervening change away and back (ABA) invalidates ownership.
        # Never adopt a new preview serial or retry against a newer snapshot.
        if not self._same(preview, current):
            return Result("external-change")
        if choice == "keep" and self.clock() < deadline:
            return Result("kept")

        try:
            result, restored = self._phase(preview, head, head.current_mode)
        except (OSError, ValueError):
            return Result("rollback-unverified")
        if restored is not None and restored.layout() == before.layout():
            return Result("reverted")
        return Result("rollback-" + result.state)
