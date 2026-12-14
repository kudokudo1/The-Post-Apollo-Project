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
        args=[l.DISPOSITION,"b"*40,"/checkout","1000","1000","c"*64,"6146493931"]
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
            self.assertIn(b"LOCAL_FIRST_LIGHT_PUBLIC_RESULT",deliver.call_args.args[1])
            events.export.assert_called_once()
            self.assertEqual(events.mock_calls[-1][0],"closed")


if __name__=="__main__":
    unittest.main()
