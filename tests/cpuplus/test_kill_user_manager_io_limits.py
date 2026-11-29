"""Strict systemd bandwidth list and unrelated-limit preservation contracts."""
from pathlib import Path
import sys
import unittest
from unittest import mock

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/kill"))
import user_manager_io_limits as io
import user_manager_limits as m

WITNESS={"path":"/sys/devices/test/block/sda","diskseq":"7"}
PEER={"path":"/sys/devices/test/block/sdb","diskseq":"8"}
CONTROL={"kind":"io","device":"8:0"}
UNIT={"bus":":1.7","object":"/org/freedesktop/systemd1/unit/app_2dx_2escope","unit":"app-x.scope"}


class ManagerIoTest(unittest.TestCase):
    def test_bounded_exact_property_list(self):
        with mock.patch.object(io,"node_device",return_value=("8:0",WITNESS)):
            self.assertEqual(io.parse_property(["a(st)","1","/dev/sda","123"]),
                             {"8:0":(123,WITNESS)})
            for raw in (["a(st)","2","/dev/sda","123"],
                        ["a(st)","2","/dev/sda","123","/dev/sda","456"],
                        ["a(st)","33"],["a(st)","1","/dev/sda","0"],
                        ["a(st)","1","/dev/sda",str(m.INFINITY)],
                        ["a(st)","1","/dev/sda","1.5"]):
                with self.assertRaises(ValueError):
                    io.parse_property(raw)
        self.assertEqual(io.parse_property(["a(st)","0"]),{})

    def test_canonical_block_node_only(self):
        import os, stat
        from types import SimpleNamespace
        st=SimpleNamespace(st_mode=stat.S_IFBLK|0o600,st_rdev=os.makedev(8,0))
        with mock.patch.object(io,"device_witness",return_value=WITNESS), \
             mock.patch.object(io.os,"stat",return_value=st):
            self.assertEqual(io.canonical_node("8:0"),("/dev/sda",WITNESS))
            self.assertEqual(io.node_device("/dev/sda"),("8:0",WITNESS))
            for path in ("/dev/disk/by-id/x","/tmp/file","/dev/../sda","/dev/alias"):
                with self.assertRaises(ValueError):
                    io.node_device(path)

    def test_full_snapshot_compares_manager_and_kernel(self):
        limits={"8:0":{"rbps":32,"riops":11},"8:16":{"wbps":64}}
        properties=[["a(st)","1","/dev/sda","32"],["a(st)","1","/dev/sdb","64"],
                    ["a(st)","1","/dev/sda","11"],["a(st)","0"]]
        nodes={"/dev/sda":("8:0",WITNESS),"/dev/sdb":("8:16",PEER)}
        ids={"8:0":WITNESS,"8:16":PEER}
        with mock.patch.object(io,"finite_kernel",return_value=limits), \
             mock.patch.object(m,"command",side_effect=properties), \
             mock.patch.object(io,"node_device",side_effect=nodes.__getitem__), \
             mock.patch.object(io,"device_witness",side_effect=ids.__getitem__):
            self.assertEqual(io.snapshot(UNIT,123),(limits,ids))
        with mock.patch.object(io,"finite_kernel",return_value={}), \
             mock.patch.object(m,"command",side_effect=properties), \
             mock.patch.object(io,"node_device",side_effect=nodes.__getitem__):
            with self.assertRaises(ValueError):
                io.snapshot(UNIT,123)

    def test_one_direction_update_preserves_other_device_and_iops(self):
        before={"value":dict(io.DEFAULT,wbps=64,riops=11),"deviceWitness":WITNESS}
        after={"value":dict(before["value"],rbps=32),"deviceWitness":WITNESS}
        limits={"8:0":{"wbps":64,"riops":11},"8:16":{"wbps":128}}
        result={"8:0":{"wbps":64,"riops":11,"rbps":32},"8:16":{"wbps":128}}
        ids={"8:0":WITNESS,"8:16":PEER}
        with mock.patch.object(io,"verify",side_effect=[(limits,ids),(result,ids)]), \
             mock.patch.object(io,"canonical_node",return_value=("/dev/sda",WITNESS)), \
             mock.patch.object(m,"command",return_value=[]) as call:
            io.write(UNIT,CONTROL,before,after,123)
            call.assert_called_once_with("call",UNIT["bus"],UNIT["object"],m.UNIT,
                 "SetProperties","ba(sv)","true","1","IOReadBandwidthMax","a(st)","1","/dev/sda","32")
        with mock.patch.object(io,"verify",side_effect=[(result,ids),(limits,ids)]), \
             mock.patch.object(io,"canonical_node",return_value=("/dev/sda",WITNESS)), \
             mock.patch.object(m,"command",return_value=[]) as call:
            io.write(UNIT,CONTROL,after,before,123)
            call.assert_called_once_with("call",UNIT["bus"],UNIT["object"],m.UNIT,
                 "SetProperties","ba(sv)","true","1","IOReadBandwidthMax","a(st)","1","/dev/sda",str(m.INFINITY))

    def test_refuse_iops_drift_and_unrelated_postwrite_changes(self):
        before={"value":dict(io.DEFAULT,riops=11),"deviceWitness":WITNESS}
        after={"value":dict(before["value"],rbps=32),"deviceWitness":WITNESS}
        with mock.patch.object(m,"command") as call:
            for target in (dict(after,value=dict(after["value"],riops=12)),
                           dict(after,deviceWitness=dict(WITNESS,diskseq="9")),before):
                with self.assertRaises(ValueError):
                    io.write(UNIT,CONTROL,before,target,123)
            call.assert_not_called()
        with mock.patch.object(io,"verify",side_effect=[
                ({"8:0":{"riops":11},"8:16":{"wbps":128}},{"8:0":WITNESS,"8:16":PEER}),
                ({"8:0":{"riops":11,"rbps":32}},{"8:0":WITNESS})]), \
             mock.patch.object(io,"canonical_node",return_value=("/dev/sda",WITNESS)), \
             mock.patch.object(m,"command",return_value=[]) as call:
            with self.assertRaisesRegex(ValueError,"unrelated"):
                io.write(UNIT,CONTROL,before,after,123)
            call.assert_called_once()

    def test_restore_both_directions_single_nonempty_property_call(self):
        before={"value":dict(io.DEFAULT,rbps=32,wbps=64,wiops=15),"deviceWitness":WITNESS}
        after={"value":dict(io.DEFAULT,wiops=15),"deviceWitness":WITNESS}
        ids={"8:0":WITNESS}
        with mock.patch.object(io,"verify",side_effect=[
                ({"8:0":{"rbps":32,"wbps":64,"wiops":15}},ids),
                ({"8:0":{"wiops":15}},ids)]), \
             mock.patch.object(io,"canonical_node",return_value=("/dev/sda",WITNESS)), \
             mock.patch.object(m,"command",return_value=[]) as call:
            io.write(UNIT,CONTROL,before,after,123)
            call.assert_called_once_with("call",UNIT["bus"],UNIT["object"],m.UNIT,
                "SetProperties","ba(sv)","true","2",
                "IOReadBandwidthMax","a(st)","1","/dev/sda",str(m.INFINITY),
                "IOWriteBandwidthMax","a(st)","1","/dev/sda",str(m.INFINITY))


if __name__=="__main__":
    unittest.main()
