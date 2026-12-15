"""R41a coordinator wiring fixtures. No systemd, provider, or host mutation."""
from contextlib import contextmanager
import os
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

import first_light_hosted_r15 as h
import first_light_coordinator_r21 as c
import first_light_local_launcher as l
import first_light_local_supervisor as s


class LocalLauncherTests(unittest.TestCase):
    def inputs(self):
        return h.LocalUnitInputs("a"*32,31001,31001,10,11,12,13,14,
            os.getpid(),15,16,17,manifest_digest="c"*64,model_size=6146493931)

    def test_local_unit_same_isolation_distinct_entrypoint(self):
        with patch.object(h.os,"fstat"):
            argv=h.local_unit_argv(self.inputs(),reviewed_sha="b"*40)
            hosted=h.unit_argv(h.UnitInputs("a"*32,31001,31001,10,11,12,13,14,
                os.getpid(),15,16,17))
        self.assertEqual([x for x in argv if x.startswith("--property=")],
                         [x for x in hosted if x.startswith("--property=")])
        self.assertIn("--unit=forest-local-first-light-"+"a"*32+".service",argv)
        self.assertIn(str(h.SOURCE/"tests/forest/first_light_local_supervisor.py"),argv)
        self.assertEqual(argv[-3:],("b"*40,"c"*64,"6146493931"))
        with self.assertRaises(ValueError):
            h.unit_argv(self.inputs())

    def test_local_entrypoint_uses_exact_original_and_pin(self):
        inp=object()
        args=["a"*32,"31001","31001","1234",*map(str,range(10,18))]
        with patch.object(s,"retain_local_original_handles") as retain,patch.object(
                s,"prepare_local_original") as prepare:
            retain.return_value.__enter__.return_value=inp
            s.main(args+["b"*40,"c"*64,"6146493931"])
            retain.assert_called_once_with(args,reviewed_sha="b"*40,
                local_pin=l.LocalProviderPin("c"*64,6146493931))
            prepare.assert_called_once_with(inp)
            with self.assertRaises(ValueError):
                s.main(args)

    def test_development_unit_explicit_selection_preserves_all_properties(self):
        from h14d_resource_witness import DEVELOPMENT_PROFILE
        with patch.object(h.os,"fstat"):
            strict=h.local_unit_argv(self.inputs(),reviewed_sha="b"*40)
            dev=h.local_unit_argv(self.inputs(),reviewed_sha="b"*40,
                                  resource_profile=DEVELOPMENT_PROFILE)
            self.assertEqual(dev,strict+(DEVELOPMENT_PROFILE,))
            with self.assertRaises(ValueError):
                h.local_unit_argv(self.inputs(),reviewed_sha="b"*40,resource_profile="auto")
        args=["a"*32,"31001","31001","1234",*map(str,range(10,18)),
              "b"*40,"c"*64,"6146493931"]
        with patch.object(s,"retain_local_original_handles") as retain, patch.object(
                s,"prepare_local_original") as prepare:
            s.main(args+[DEVELOPMENT_PROFILE])
            retain.assert_called_once_with(args[:12],reviewed_sha="b"*40,
                local_pin=l.LocalProviderPin("c"*64,6146493931),
                resource_profile=DEVELOPMENT_PROFILE)
            prepare.assert_called_once()
            with self.assertRaises(ValueError):
                s.main(args+["auto"])

    def test_development_sealed_disposition_cannot_be_read_as_strict(self):
        import first_light_local_authority as a
        from h14d_resource_witness import DEVELOPMENT_PROFILE, LOCAL_PROFILE
        pin=l.LocalProviderPin("c"*64,6146493931)
        kwargs=dict(token="a"*32,reviewed_sha="b"*40,local_pin=pin,
                    uid=31001,gid=31001,coordinator_pidfd=21)
        recipient={"fd":20,"device":1,"inode":2}
        actual_fstat=os.fstat
        def root_stat(fd):
            info=actual_fstat(fd)
            return SimpleNamespace(st_uid=0,st_mode=info.st_mode,
                st_nlink=info.st_nlink,st_size=info.st_size)
        # Real memfd and seals; root identity and tty/coordinator are fixtures.
        with patch.object(a,"_root"),patch.object(a,"_coordinator"),patch.object(
                a,"_boot",return_value="a"*36),patch.object(a,"_direct_recipient",
                return_value=recipient),patch.object(a,"_recipient",return_value=recipient),patch.object(
                a.os,"fstat",side_effect=root_stat):
            fd=a.new_local_disposition(**kwargs,recipient_fd=20,
                                       resource_profile=DEVELOPMENT_PROFILE)
            try:
                dev=a.read_local_disposition(fd,**kwargs,coordinator_pid=os.getpid(),
                    resource_profile=DEVELOPMENT_PROFILE)
                self.assertEqual(dev["disposition"],a.DEVELOPMENT_DISPOSITION)
                self.assertEqual(dev["resource_profile"],DEVELOPMENT_PROFILE)
                with self.assertRaisesRegex(ValueError,"SPIRIT_LOCAL_BINDING"):
                    a.read_local_disposition(fd,**kwargs,coordinator_pid=os.getpid(),
                                             resource_profile=LOCAL_PROFILE)
            finally:
                os.close(fd)

    def test_coordinator_refuses_missing_explicit_disposition(self):
        with patch.object(l.os,"getresuid",return_value=(0,0,0)),patch.object(
                l,"_verify_snapshot") as verify:
            with self.assertRaises(ValueError):
                l.run(["bad","b"*40,"/checkout","1000","1000","c"*64,"6146493931"],
                      snapshot=Path("/unused"))
            verify.assert_not_called()

    def test_local_unit_never_reads_hosted_result(self):
        from test_first_light_coordinator_r21 import CoordinatorTests
        inp=self.inputs()
        unit="forest-local-first-light-"+"a"*32+".service"
        state=CoordinatorTests.unit_state(unit)
        proc=Mock()
        proc.wait.return_value=0
        with patch.object(c.os,"getresuid",return_value=(0,0,0)),patch.object(
                c,"_unit_snapshot",side_effect=[state,state]),patch.object(
                c,"_scope_absent",return_value=True),patch.object(
                c,"_uid_in_use",return_value=False),patch.object(
                c,"_unit_diagnostics"),patch.object(h,"local_unit_argv",return_value=("fixed",)),patch.object(
                c.subprocess,"Popen",return_value=proc),patch(
                "first_light_local_authority.verify_local_recipient") as current,patch(
                "first_light_result_r23.read_local_sealed_result",return_value={"reply":"fixture"}) as read,patch.object(
                c,"read_sealed_result") as hosted:
            receipt=c.invoke_local_unit(inp,reviewed_sha="b"*40,recipient_fd=20,
                                        coordinator_pidfd=21)
            self.assertTrue(receipt.inference_verified)
            read.assert_called_once_with(inp.result_fd,token=inp.token,
                local_pin=l.LocalProviderPin("c"*64,6146493931))
            self.assertGreaterEqual(current.call_count,3)
            hosted.assert_not_called()

    def test_coordinator_sequence_retains_recipient_and_inputs(self):
        self._check_coordinator_sequence(l.DISPOSITION)

    def test_development_coordinator_result_is_explicitly_not_heart_qualified(self):
        self._check_coordinator_sequence(l.DEVELOPMENT_DISPOSITION)

    def _check_coordinator_sequence(self, disposition):
        args=[disposition,"b"*40,"/checkout","1000","1000","c"*64,"6146493931"]
        inp=self.inputs()
        base=Mock()
        events=Mock()
        @contextmanager
        def retain(*a,**kw):
            events.retain(*a,**kw)
            yield inp
            events.closed()
        with patch.object(l.os,"getresuid",return_value=(0,0,0)),patch.object(
                l,"require_fedora_runtime"),patch.object(l,"_verify_snapshot",events.verify),patch.object(
                l.os,"dup",return_value=20),patch.object(l.os,"pidfd_open",return_value=21),patch.object(
                l,"_lock",return_value=22),patch.object(l,"_unused_payload"),patch.object(
                l.secrets,"token_hex",return_value=inp.token),patch.object(
                l,"new_local_disposition",side_effect=lambda *a,**kw:events.disposition(*a,**kw) or 17,
                return_value=17) as approval,patch.object(
                l,"verify_local_recipient",events.current),patch.object(l,"_base",return_value=base),patch.object(
                l,"export_source",events.export),patch.object(l,"_install_dir",return_value=23),patch.object(
                l,"_store_dir",return_value=24),patch.object(l,"retain_local_unit_inputs",retain),patch.object(
                l,"invoke_local_unit",return_value=SimpleNamespace(exit_status=0,empty_observed=True,
                    inference_verified=True,result={"reply":"fixture"})) as invoke,patch.object(
                l.os,"write",side_effect=lambda fd,data:len(data)) as deliver,patch.object(l.os,"close"):
            approval.side_effect=None
            l.run(args,snapshot=Path("/unused"))
            self.assertEqual(invoke.call_args.args[0].disposition_fd,17)
            self.assertEqual(deliver.call_count,2)
            self.assertEqual(deliver.call_args_list[0].args,(20,b"LOCAL_FIRST_LIGHT_ORIGINAL "+inp.token.encode()+b"\n"))
            self.assertEqual(deliver.call_args.args[0],20)
            if disposition == l.DEVELOPMENT_DISPOSITION:
                self.assertEqual(invoke.call_args.kwargs["resource_profile"], l.DEVELOPMENT_PROFILE)
                self.assertEqual(approval.call_args.kwargs["resource_profile"], l.DEVELOPMENT_PROFILE)
                self.assertIn(b"LOCAL_FIRST_LIGHT_DEVELOPMENT_RESULT",deliver.call_args.args[1])
                self.assertIn(b\'"heart_pressure_qualified": false\',deliver.call_args.args[1])
            else:
                self.assertNotIn("resource_profile", invoke.call_args.kwargs)
                self.assertIn(b"LOCAL_FIRST_LIGHT_PUBLIC_RESULT",deliver.call_args.args[1])
            events.export.assert_called_once()
            self.assertEqual(events.mock_calls[-1][0],"closed")


if __name__=="__main__":
    unittest.main()
