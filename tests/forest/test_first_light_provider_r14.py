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
        from contextlib import contextmanager
        @contextmanager
        def fixture(**kwargs):
            yield MagicMock()
        with patch.object(p, "original_provider", fixture):
            with self.assertRaisesRegex(ValueError, "NATIVE_ADMISSION_HOLD"):
                p.run_public_turn(deadline_ns=time.monotonic_ns()+50*10**9)
