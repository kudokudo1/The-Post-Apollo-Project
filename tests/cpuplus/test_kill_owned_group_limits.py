"""Controller-family contracts: no real controller writes in unit tests."""
import os
from pathlib import Path
import sys
import tempfile
import unittest
from threading import Lock
from unittest import mock

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/kill"))
import owned_group_limits as g
from group_quota_journal import QuotaJournal

DEFAULT_IO={name:"max" for name in g.IO_FIELDS}


class GroupLimitsTest(unittest.TestCase):
    def fixture(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        leaf=mock.Mock()
        leaf.fd=123
        leaf.phase="observed"
        leaf.operation_lock=Lock()
        leaf.target=(123,456,"child")
        leaf.group=dict(name="post-apollo-quota-"+"a"*32,mountId=30,device="1",inode="2")
        leaf.current={"quota":"max","periodUs":100000}
        leaf.snapshot.return_value=leaf.current
        leaf.journal=QuotaJournal(tmp.name)
        return leaf,g.OwnedGroupLimits(leaf)

    def test_exact_values_and_distinct_zero_max(self):
        swap=g.control_key("swap")
        tasks=g.control_key("tasks")
        io=g.control_key("io","8:0")
        self.assertEqual(g.requested_value(swap,"max",0),0)
        self.assertEqual(g.requested_value(swap,0,"max"),"max")
        self.assertEqual(g.requested_value(swap,"max",128),128*g.MIB)
        self.assertEqual(g.requested_value(tasks,"max",16),16)
        self.assertEqual(g.requested_value(io,DEFAULT_IO,50,"read")["rbps"],50*g.MIB)
        for kind,amount,direction in ((swap,-1,None),(swap,8193,None),(tasks,0,None),
                (tasks,513,None),(tasks,True,None),(io,0,"read"),(io,513,"write"),(io,40,"both")):
            with self.assertRaises(ValueError):
                g.requested_value(kind,"max" if kind!=io else DEFAULT_IO,amount,direction)

    def test_device_and_io_parsing(self):
        self.assertEqual(g.parse_io("8:0 rbps=123 wbps=max riops=5 wiops=max\n")["8:0"],
                         dict(DEFAULT_IO,rbps=123,riops=5))
        for raw in ("8:0 rbps=0","8:0 rbps=1 rbps=2","8:0 xyz=4","8:0 rbps=1\n8:0 rbps=2",
                    "08:0 rbps=3","8:0 rbps=-2","8:0"):
            with self.assertRaises(ValueError):
                g.parse_io(raw)
        for dev in ("../8:0","0:0","8:00","8:","8:1048576"):
            with self.assertRaises(ValueError):
                g.control_key("io",dev)

    def test_roundtrip_and_independent_originals(self):
        leaf,limits=self.fixture()
        before={"value":"max","deviceWitness":None}
        after={"value":0,"deviceWitness":None}
        with mock.patch.object(g,"observe",side_effect=[before,before,before,after,after,after,before]), \
             mock.patch.object(g,"write_limit") as write:
            captured=limits.capture("swap")
            captured["current"]["value"]=777
            result=limits.change("swap","apply",before,0)
            self.assertEqual(result["current"],after)
            recovered=g.GroupLimitJournal(leaf.journal.directory).inspect(leaf.group,g.control_key("swap"))
            self.assertEqual(recovered["original"],before)
            self.assertEqual(recovered["phase"],"managed")
            result=limits.change("swap","restore",after)
            self.assertEqual(result["current"],before)
            self.assertEqual(result["phase"],"observed")
        self.assertEqual(write.call_args_list,[mock.call(123,g.control_key("swap"),"max",0),
                                               mock.call(123,g.control_key("swap"),0,"max")])
        self.assertEqual(leaf.phase,"observed")

    def test_io_direction_preserves_other_fields(self):
        leaf,limits=self.fixture()
        witness={"path":"/sys/devices/test/block/sda","diskseq":"7"}
        before={"value":dict(DEFAULT_IO,wiops=33),"deviceWitness":witness}
        read={"value":dict(before["value"],rbps=32*g.MIB),"deviceWitness":witness}
        both={"value":dict(read["value"],wbps=64*g.MIB),"deviceWitness":witness}
        with mock.patch.object(g,"observe",side_effect=[before,before,before,read,read,read,both,
                 both,both,before]),mock.patch.object(g,"write_limit") as write:
            limits.capture("io","8:0")
            self.assertEqual(limits.change("io","apply",before,32,"read","8:0")["current"],read)
            self.assertEqual(limits.change("io","apply",read,64,"write","8:0")["current"],both)
            self.assertEqual(limits.change("io","restore",both,device="8:0")["current"],before)
        self.assertEqual(write.call_count,3)

    def test_pending_failure_blocks_other_controller_and_quota(self):
        leaf,limits=self.fixture()
        before={"value":"max","deviceWitness":None}
        with mock.patch.object(g,"observe",return_value=before), \
             mock.patch.object(g,"write_limit",side_effect=OSError("write failed")) as write:
            limits.capture("swap")
            with self.assertRaises(OSError):
                limits.change("swap","apply",before,0)
            self.assertEqual(leaf.phase,"pending_unknown")
            with self.assertRaises(ValueError):
                limits.capture("tasks")
            with self.assertRaises(ValueError):
                limits.change("swap","apply",before,0)
            self.assertEqual(write.call_count,1)
        record=limits.journal.inspect(leaf.group,g.control_key("swap"))
        self.assertEqual(record["phase"],"pending_unknown")
        with self.assertRaises(ValueError):
            limits.journal.bind(leaf.group,g.control_key("swap"),leaf.target,before)

    def test_task_count_refusal_and_drift(self):
        leaf,limits=self.fixture()
        before={"value":"max","deviceWitness":None}
        with mock.patch.object(g,"observe",return_value=before), \
             mock.patch.object(g,"group_fd_read",return_value="3"), \
             mock.patch.object(g,"write_limit") as write:
            limits.capture("tasks")
            with self.assertRaises(ValueError):
                limits.change("tasks","apply",before,2)
            write.assert_not_called()
        self.assertEqual(leaf.phase,"unknown")

    def test_post_mark_device_change_never_writes(self):
        leaf,limits=self.fixture()
        before={"value":dict(DEFAULT_IO),"deviceWitness":{"path":"/sys/devices/test/block/sda","diskseq":"7"}}
        drift=dict(before,deviceWitness={"path":"/sys/devices/test/block/sda","diskseq":"8"})
        with mock.patch.object(g,"observe",side_effect=[before,before,drift]), \
             mock.patch.object(g,"write_limit") as write:
            limits.capture("io","8:0")
            with self.assertRaises(ValueError):
                limits.change("io","apply",before,10,"read","8:0")
            write.assert_not_called()
        self.assertEqual(leaf.phase,"pending_unknown")

    def test_shared_lock_rejects_overlapping_controller_operations(self):
        leaf,limits=self.fixture()
        with leaf.operation_lock, mock.patch.object(g,"observe") as observe:
            with self.assertRaises(ValueError):
                limits.capture("swap")
            with self.assertRaises(ValueError):
                limits.change("tasks","apply",{},16)
            observe.assert_not_called()
        self.assertEqual(leaf.phase,"observed")

    def test_finish_failure_and_no_adoption(self):
        leaf,limits=self.fixture()
        before={"value":"max","deviceWitness":None}
        after={"value":16,"deviceWitness":None}
        with mock.patch.object(g,"observe",side_effect=[before,before,before,after]), \
             mock.patch.object(g,"group_fd_read",return_value="1"), \
             mock.patch.object(g,"write_limit") as write, \
             mock.patch.object(limits.journal,"finish",side_effect=OSError("disk failed")):
            limits.capture("tasks")
            with self.assertRaises(OSError):
                limits.change("tasks","apply",before,16)
            self.assertEqual(write.call_count,1)
        self.assertEqual(leaf.phase,"pending_unknown")
        self.assertEqual(limits.journal.inspect(leaf.group,g.control_key("tasks"))["phase"],"pending_unknown")


if __name__=="__main__":
    unittest.main()
