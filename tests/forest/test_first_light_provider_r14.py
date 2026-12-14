"""Offline fixed provider lifecycle tests; no actual Ollama or network."""
from pathlib import Path
import sys
import time
import unittest
from unittest.mock import patch, MagicMock

import first_light_provider_r14 as p


class ProviderTests(unittest.TestCase):
    def test_exact_settings_and_metadata(self):
        env = p._environment()
        self.assertEqual(env["OLLAMA_HOST"], "127.0.0.1:11434")
        self.assertEqual(env["OLLAMA_MODELS"], str(p.MODELS))
        self.assertEqual(env["OLLAMA_NOPRUNE"], "true")
        self.assertNotIn("OPENAI_API_KEY", env)
        tags = {"models": [{"name": p.MODEL, "digest": p.MANIFEST_SHA}]}
        p._check_metadata({"version": p.VERSION}, tags)
        for bad in ([], [{"name": p.MODEL, "digest": "0"*64}],
                    tags["models"] * 2):
            with self.assertRaises(p.ProviderHold):
                p._check_metadata({"version": p.VERSION}, {"models": bad})

    def test_runner_preflight_refuses_wrong_mode_or_identity(self):
        import stat
        from types import SimpleNamespace
        info = SimpleNamespace(st_mode=stat.S_IFREG | 0o550,
                                st_uid=0, st_gid=31001, st_nlink=1)
        with patch.object(p, "RUNNER") as runner, patch.object(
                p.os, "getegid", return_value=31001), patch.object(
                p.os, "access", return_value=True) as access:
            runner.lstat.return_value = info
            p._check_runner()
            access.assert_called_once_with(runner, p.os.X_OK, effective_ids=True)
            for change in (dict(st_mode=stat.S_IFREG | 0o440),
                           dict(st_mode=stat.S_IFLNK | 0o550),
                           dict(st_uid=31001), dict(st_gid=31002),
                           dict(st_nlink=2)):
                runner.lstat.return_value = SimpleNamespace(
                    **dict(vars(info), **change))
                with self.assertRaisesRegex(p.ProviderHold, "^R14_RUNNER_UNAVAILABLE$"):
                    p._check_runner()
            runner.lstat.return_value = info
            access.return_value = False
            with self.assertRaisesRegex(p.ProviderHold, "^R14_RUNNER_UNAVAILABLE$"):
                p._check_runner()
            runner.lstat.side_effect = FileNotFoundError()
            with self.assertRaisesRegex(p.ProviderHold, "^R14_RUNNER_UNAVAILABLE$"):
                p._check_runner()

    def test_original_provider_fixed_argv_and_retirement(self):
        proc = MagicMock()
        proc.pid = 123
        proc.poll.return_value = None
        with patch.object(p, "_provider_preflight"), patch.object(
                p.subprocess, "Popen", return_value=proc) as launch, patch.object(
                p.os, "pidfd_open", return_value=99), patch.object(
                p, "_await_ready"), patch.object(
                p.signal, "pidfd_send_signal") as kill, patch.object(p.os, "close"):
            with p.original_provider(deadline_ns=time.monotonic_ns()+10**9) as got:
                self.assertIs(got, proc)
            launch.assert_called_once()
            self.assertEqual(launch.call_args.args[0], [str(p.BINARY), "serve"])
            self.assertTrue(launch.call_args.kwargs["close_fds"])
            self.assertFalse(launch.call_args.kwargs["shell"])
            kill.assert_called_once_with(99, p.signal.SIGKILL)
            proc.wait.assert_called_once_with(timeout=2)

    def test_readiness_failure_still_retires_original(self):
        proc = MagicMock(pid=123)
        proc.poll.return_value = None
        with patch.object(p, "_provider_preflight"), patch.object(
                p.subprocess, "Popen", return_value=proc), patch.object(
                p.os, "pidfd_open", return_value=99), patch.object(
                p, "_await_ready", side_effect=p.ProviderHold("fixture")), patch.object(
                p.signal, "pidfd_send_signal") as kill, patch.object(p.os, "close"):
            with self.assertRaises(p.ProviderHold):
                with p.original_provider(deadline_ns=time.monotonic_ns()+10**9):
                    self.fail("readiness failure yielded")
            kill.assert_called_once()
            proc.wait.assert_called_once()

    def test_real_native_host_hold_preserved(self):
        with patch.object(p, "original_provider") as launch:
            with self.assertRaisesRegex(ValueError, "NATIVE_ADMISSION_HOLD"):
                p.run_public_turn(deadline_ns=time.monotonic_ns()+50*10**9)
            launch.assert_not_called()

    def test_rejected_original_channel_never_starts_provider(self):
        import socket
        first, second = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        with first, second, patch.object(p, "original_provider") as launch:
            # No passcred and no independently dropped credentials: actual
            # Spirit constructor refuses before provider startup.
            fd = first.detach()
            with self.assertRaisesRegex(ValueError, "HOSTED_ADMISSION_CHANNEL_REFUSED"):
                p.run_public_turn(deadline_ns=time.monotonic_ns()+50*10**9,
                                  control_fd=fd, original_token="a"*32)
            launch.assert_not_called()

    def test_existing_host_receives_same_original_admission_and_deadline(self):
        deadline = time.monotonic_ns()+50*10**9
        admission = MagicMock()
        provider = MagicMock()
        provider.poll.return_value = None
        with patch.object(p, "original_provider") as launch, patch.object(
                p, "RealLocalTrialHost") as factory:
            launch.return_value.__enter__.return_value = provider
            host = factory.return_value
            host.stage_submission.side_effect = ValueError("fixture refusal")
            with self.assertRaisesRegex(ValueError, "fixture refusal"):
                p._run_admitted_turn(deadline_ns=deadline, admission=admission)
            factory.assert_called_once_with(endpoint=p.ENDPOINT,
                owner_lifetime_deadline_ns=deadline, hosted_admission=admission)
            host.stage_submission.assert_called_once_with(p.MODEL, p.PROMPT)
            host.submit.assert_not_called()
            host.close.assert_called_once()

    def test_missing_commit_preserves_owner_diagnostic(self):
        provider = MagicMock()
        provider.poll.return_value = None
        with patch.object(p, "original_provider") as launch, patch.object(
                p, "RealLocalTrialHost") as factory:
            launch.return_value.__enter__.return_value = provider
            host = factory.return_value
            # A closeable iterator matches the original owner contract.
            host.run_internal.return_value = (frame for frame in ())
            host.local_commit_reference.return_value = None
            host.native_failure_code.return_value = "R14_OLLAMA_HTTP_ERROR"
            with self.assertRaisesRegex(p.ProviderHold, "R14_OLLAMA_HTTP_ERROR"):
                p._run_admitted_turn(deadline_ns=time.monotonic_ns()+10**9,
                                     admission=MagicMock())
            host.close.assert_called_once()

    def test_commit_frame_without_local_evidence_still_holds(self):
        provider = MagicMock()
        provider.poll.return_value = None
        frame = MagicMock()
        frame.payload = {"event": "COMMITTED", "text": "READY"}
        with patch.object(p, "original_provider") as launch, patch.object(
                p, "RealLocalTrialHost") as factory:
            launch.return_value.__enter__.return_value = provider
            host = factory.return_value
            host.run_internal.return_value = (item for item in (frame,))
            host.local_commit_reference.return_value = None
            with self.assertRaisesRegex(p.ProviderHold, "R14_COMMIT_EVIDENCE"):
                p._run_admitted_turn(deadline_ns=time.monotonic_ns()+10**9,
                                     admission=MagicMock())
            host.close.assert_called_once()
