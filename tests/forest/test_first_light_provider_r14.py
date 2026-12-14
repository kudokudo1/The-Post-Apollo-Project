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

    def test_local_profile_exact_identity_context_and_metadata(self):
        pin = p.LocalProviderPin("f"*64, 6146493931)
        env = p._environment(local_pin=pin)
        self.assertEqual(env["OLLAMA_CONTEXT_LENGTH"], "4096")
        self.assertEqual(env["OLLAMA_MODELS"], str(p.MODELS))
        self.assertEqual(env["OLLAMA_KEEP_ALIVE"], "0")
        self.assertEqual(p._environment()["OLLAMA_CONTEXT_LENGTH"], "2048")
        row = {"name": "Cherry:Tree", "model": "Cherry:Tree",
               "digest": pin.manifest_digest, "size": pin.model_size}
        version = {"version": p.VERSION}
        p._check_metadata(version, {"models":[row]}, local_pin=pin)
        p._check_metadata(version, {"models":[dict(row,
            digest="sha256:"+pin.manifest_digest)]}, local_pin=pin)
        for bad in (dict(row,name=p.MODEL),dict(row,model=p.MODEL),
                    dict(row,digest=p.MANIFEST_SHA),dict(row,size=pin.model_size+1),
                    dict(row,size=True),dict(row,size=None)):
            with self.assertRaisesRegex(p.ProviderHold,"R14_PROVIDER_MODEL"):
                p._check_metadata(version,{"models":[bad]},local_pin=pin)
        with self.assertRaises(p.ProviderHold):
            p._check_metadata(version,{"models":[row,row]},local_pin=pin)
        with self.assertRaises(p.ProviderHold):
            p._check_metadata(version,{"models":[row]})
        for digest,size in (("f"*12,1),("f"*64,True),("f"*64,0),
                            ("f"*64,p.MAX_MODEL_BYTES+1)):
            with self.assertRaisesRegex(p.ProviderHold,"R37_LOCAL_PIN"):
                p.LocalProviderPin(digest,size)

    def test_local_preflight_checks_selected_manifest_not_granite(self):
        pin = p.LocalProviderPin("f"*64, 6146493931)
        deadline = time.monotonic_ns()+10**9
        from types import SimpleNamespace
        with patch.object(p.os,"getuid",return_value=31001), patch.object(
                p.os,"geteuid",return_value=31001), patch.object(
                p.os,"getgid",return_value=31001), patch.object(
                p.os,"getegid",return_value=31001), patch.object(
                p.os,"getgroups",return_value=[]), patch.object(
                p.os,"statvfs",side_effect=[SimpleNamespace(f_flag=p.os.ST_RDONLY),
                    SimpleNamespace(f_flag=p.os.ST_RDONLY),SimpleNamespace(f_flag=0)]), patch.object(
                p,"SCRATCH") as scratch, patch.object(p,"_check_runner"), patch.object(
                p,"_hash_file") as digest, patch.object(p,"_check_no_listener") as listener:
            scratch.is_dir.return_value=True
            scratch.iterdir.return_value=iter(())
            p._provider_preflight(deadline,local_pin=pin)
            self.assertEqual(digest.call_args_list[0].args,
                (p.BINARY,p.BINARY_SHA,512*1024*1024,deadline))
            self.assertEqual(digest.call_args_list[1].args,
                (p.MODELS.joinpath(*p.MANIFEST_PARTS),pin.manifest_digest,p.MANIFEST_LIMIT,deadline))
            listener.assert_called_once_with(deadline)

    def test_local_lifetime_retires_original_on_metadata_refusal(self):
        pin = p.LocalProviderPin("f"*64, 6146493931)
        deadline = time.monotonic_ns()+10**9
        proc = MagicMock(pid=123)
        proc.poll.return_value=None
        with patch.object(p,"_provider_preflight") as preflight, patch.object(
                p.subprocess,"Popen",return_value=proc) as launch, patch.object(
                p.os,"pidfd_open",return_value=99), patch.object(
                p,"_await_ready",side_effect=p.ProviderHold("R14_PROVIDER_MODEL")) as ready, patch.object(
                p.signal,"pidfd_send_signal") as kill, patch.object(p.os,"close"):
            with self.assertRaisesRegex(p.ProviderHold,"R14_PROVIDER_MODEL"):
                with p._provider_lifetime(deadline_ns=deadline,local_pin=pin):
                    self.fail("wrong provider identity yielded")
            preflight.assert_called_once_with(deadline,local_pin=pin)
            ready.assert_called_once_with(proc,deadline,local_pin=pin)
            self.assertEqual(launch.call_args.args[0],[str(p.BINARY),"serve"])
            self.assertEqual(launch.call_args.kwargs["env"]["OLLAMA_CONTEXT_LENGTH"],"4096")
            kill.assert_called_once_with(99,p.signal.SIGKILL)
            proc.wait.assert_called_once_with(timeout=2)

    def test_local_pin_is_not_an_admission(self):
        with patch.object(p.subprocess,"Popen") as launch:
            with self.assertRaisesRegex(p.ProviderHold,"R37_LOCAL_PIN"):
                with p._provider_lifetime(deadline_ns=time.monotonic_ns()+10**9,
                                          local_pin=True):
                    self.fail("untyped local pin accepted")
            launch.assert_not_called()
        with patch.object(p,"original_provider") as launch:
            with self.assertRaisesRegex(ValueError,"NATIVE_ADMISSION_HOLD"):
                p.run_public_turn(deadline_ns=time.monotonic_ns()+10**9)
            launch.assert_not_called()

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

    def test_local_child_refuses_missing_channel_before_provider(self):
        pin = p.LocalProviderPin("f"*64,6146493931)
        with patch.object(p,"_provider_lifetime") as launch:
            with self.assertRaisesRegex(p.ProviderHold,"NATIVE_ADMISSION_HOLD"):
                p.run_local_public_turn(deadline_ns=time.monotonic_ns()+10**9,local_pin=pin)
            launch.assert_not_called()

    def test_local_child_requires_arm_before_provider_and_uses_same_owner(self):
        import socket
        pin = p.LocalProviderPin("f"*64,6146493931)
        deadline = time.monotonic_ns()+10**9
        for refuse in (True,False):
            first,second = socket.socketpair(socket.AF_UNIX,socket.SOCK_SEQPACKET)
            with first,second,patch.object(p,"LocalOriginalAdmission") as admit,patch.object(
                p,"RealLocalTrialHost") as factory,patch.object(
                p,"_provider_lifetime") as launch,patch.object(
                p,"_consume_turn",return_value=("fixture",None)) as consume:
                host = factory.return_value
                host.stage_submission.side_effect = ValueError("ARM refused") if refuse else None
                kwargs = dict(deadline_ns=deadline,local_pin=pin,
                              control_fd=first.detach(),original_token="a"*32)
                if refuse:
                    with self.assertRaisesRegex(ValueError,"ARM refused"):
                        p.run_local_public_turn(**kwargs)
                    launch.assert_not_called()
                    consume.assert_not_called()
                else:
                    self.assertEqual(p.run_local_public_turn(**kwargs),("fixture",None))
                    launch.assert_called_once_with(deadline_ns=deadline,local_pin=pin)
                    consume.assert_called_once_with(host,launch.return_value.__enter__.return_value)
                factory.assert_called_once_with(endpoint=p.ENDPOINT,
                    owner_lifetime_deadline_ns=deadline,profile=p.CHERRY_DESKTOP_PROFILE,
                    local_admission=admit.return_value)
                host.stage_submission.assert_called_once_with("Cherry:Tree",p.PROMPT)
                host.close.assert_called_once()
                admit.return_value.close.assert_called_once()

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
