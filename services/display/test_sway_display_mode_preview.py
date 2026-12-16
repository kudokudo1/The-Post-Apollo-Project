"""Disposable transport contract: no real Wayland or Sway connection."""
import os
import socket
import unittest
from dataclasses import replace

from SwayDisplayModePreview import DecisionSocket, Head, Mode, ModePreviewGuardian, Snapshot


OLD = Mode(1920, 1080, 60000)
NEW = Mode(1920, 1080, 144000)
HEAD = Head(1, "DP-1", True, (OLD, NEW), OLD, (0, 0), 256, 0, False)
OTHER = Head(2, "DP-2", True, (OLD,), OLD, (1920, 0), 320, 1, True)
OFF = Head(3, "DP-3", False, (NEW,), None, (0, 0), 256, 0, False)
BASE = Snapshot("session", 10, (HEAD, OTHER, OFF))


class Fixture:
    def __init__(self):
        self.now = 100
        self.state = BASE
        self.calls = []
        self.ports = []

    def read(self, deadline):
        self.check_deadline(deadline)
        return self.state

    def check_deadline(self, deadline):
        assert self.now <= deadline <= self.now + 3

    def test(self, serial, output, mode, deadline):
        self.check_deadline(deadline)
        self.calls.append(("test", serial, output, mode))
        return serial == self.state.serial

    def apply(self, serial, output, mode, deadline):
        self.check_deadline(deadline)
        self.calls.append(("apply", serial, output, mode))
        if serial != self.state.serial:
            return None
        self.state = replace(self.state, serial=serial + 1, heads=tuple(
            replace(head, current_mode=mode) if head.identity == output else head for head in self.state.heads))
        return self.state

    def wait(self, deadline):
        assert deadline == self.now + 15
        return "keep"

    def run(self, mode=NEW, draft=BASE, decisions=None, output="DP-1"):
        return ModePreviewGuardian(self, lambda: self.now).run(
            draft, output, mode, decisions or self, self.ports.append).state


class GuardianTest(unittest.TestCase):
    def test_keep_only_changes_selected_mode(self):
        fixture = Fixture()
        self.assertEqual(fixture.run(), "kept")
        self.assertEqual(fixture.state.heads, (replace(HEAD, current_mode=NEW), OTHER, OFF))
        self.assertEqual([c[:3] for c in fixture.calls], [("test", 10, 1), ("apply", 10, 1)])
        self.assertEqual(fixture.ports[0].deadline, 115)

    def test_manual_revert_and_timeout(self):
        for choice in ("revert", "timeout", "disconnected", "keep"):
            with self.subTest(choice=choice):
                fixture = Fixture()
                def decide(deadline):
                    fixture.now = deadline if choice in ("timeout", "keep") else 104
                    return choice
                fixture.wait = decide
                self.assertEqual(fixture.run(), "reverted")
                self.assertEqual(fixture.state.layout(), BASE.layout())
                self.assertEqual(fixture.calls[-1], ("apply", 11, 1, OLD))

    def test_ui_process_death_reverts_via_kernel_eof(self):
        import time
        fixture = Fixture()
        fixture.now = time.monotonic()
        guardian, ui = socket.socketpair()
        reader, writer = os.pipe()
        pid = os.fork()
        if not pid:
            guardian.close()
            os.close(writer)
            os.read(reader, 1)
            os._exit(0)
        ui.close()
        os.close(reader)
        try:
            def notify(result):
                self.assertEqual(result.state, "previewing")
                os.write(writer, b"X")
            decision = DecisionSocket(guardian)
            action = ModePreviewGuardian(fixture).run(BASE, "DP-1", NEW, decision, notify)
            self.assertEqual(action.state, "reverted")
            self.assertEqual(fixture.state.layout(), BASE.layout())
        finally:
            guardian.close()
            os.close(writer)
            os.waitpid(pid, 0)

    def test_bad_stale_ambiguous_unsupported_mode_do_not_write(self):
        for draft, output, mode, outcome in (
            (BASE, "DP-1", Mode(1920, 1080, 144), "unsupported-mode"),
            (BASE, "DP-1", Mode(True, 1080, 144), "invalid-request"),
            (BASE, "DP-3", NEW, "unsupported-mode"),
            (BASE, "DP-1", OLD, "unchanged"),
            (replace(BASE, serial=9), "DP-1", NEW, "stale-draft"),
            (replace(BASE, session="rogue"), "DP-1", NEW, "stale-draft"),
        ):
            with self.subTest(outcome=outcome):
                fixture = Fixture()
                self.assertEqual(fixture.run(mode, draft, output=output), outcome)
                self.assertEqual(fixture.calls, [])

    def test_refused_or_changed_between_test_and_apply(self):
        fixture = Fixture()
        fixture.test = lambda *args: False
        self.assertEqual(fixture.run(), "test-refused")
        fixture = Fixture()
        def test(*args):
            fixture.state = replace(BASE, serial=11)
            return True
        fixture.test = test
        self.assertEqual(fixture.run(), "stale-before-apply")
        self.assertEqual(fixture.calls, [])

    def test_compositor_refuses_race_after_read(self):
        fixture = Fixture()
        apply = fixture.apply
        def race(*args):
            fixture.state = replace(BASE, serial=11)
            return apply(*args)
        fixture.apply = race
        self.assertEqual(fixture.run(), "apply-refused")
        self.assertEqual(fixture.state.layout(), BASE.layout())

    def test_failed_or_wrong_apply_is_not_called_success(self):
        fixture = Fixture()
        def timeout(*args):
            raise TimeoutError("unknown apply outcome")
        fixture.apply = timeout
        self.assertEqual(fixture.run(), "apply-unverified")
        self.assertEqual(fixture.ports, [])
        fixture = Fixture()
        apply = fixture.apply
        def wrong(*args):
            apply(*args)
            fixture.state = replace(fixture.state, heads=(fixture.state.heads[0], OFF))
            return fixture.state
        fixture.apply = wrong
        self.assertEqual(fixture.run(), "apply-unverified")
        self.assertEqual(fixture.ports, [])

    def test_external_changes_are_not_undone_even_if_layout_returns(self):
        for event in ("unplug", "external-layout", "same-layout-new-serial", "disconnected-session"):
            with self.subTest(event=event):
                fixture = Fixture()
                def choose(deadline):
                    state = fixture.state
                    changes = {"serial": state.serial + 1}
                    if event == "unplug":
                        changes["heads"] = state.heads[1:]
                    elif event == "external-layout":
                        changes["heads"] = (state.heads[0], replace(OTHER, position=(100, 100)), OFF)
                    elif event == "disconnected-session":
                        changes["session"] = "new-session"
                    fixture.state = replace(state, **changes)
                    return "revert"
                fixture.wait = choose
                self.assertEqual(fixture.run(), "external-change")
                self.assertEqual(len(fixture.calls), 2)

    def test_external_change_during_rollback_test_is_not_undone(self):
        fixture = Fixture()
        fixture.wait = lambda deadline: "revert"
        original = fixture.test
        def test(serial, output, mode, deadline):
            passed = original(serial, output, mode, deadline)
            if mode == OLD:
                fixture.state = replace(fixture.state, serial=serial + 1)
            return passed
        fixture.test = test
        self.assertEqual(fixture.run(), "rollback-stale-before-apply")
        self.assertEqual([c[0] for c in fixture.calls], ["test", "apply", "test"])


if __name__ == "__main__":
    unittest.main()
