"""Exact review, persistent originals, and failure fences for existing groups."""
import contextlib
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/kill"))
import existing_group_control as g


class ExistingGroupTest(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.journal=g.ExistingGroupJournal(self.tmp.name)
        self.target={"pid":123,"startTicks":456,"comm":"child"}
        self.scope={"path":"/delegated/workload","mountId":30,"device":"1","inode":"2",
                    "members":[self.target,{"pid":124,"startTicks":457,"comm":"peer"}]}
        self.current={"quota":"max","periodUs":100000}

    @contextlib.contextmanager
    def fake_group(self,target,control):
        yield 123,lambda:self.scope

    def test_review_is_read_only_and_includes_all_members(self):
        with mock.patch.object(g,"group_for",side_effect=self.fake_group), \
             mock.patch.object(g,"read_value",return_value=self.current), \
             mock.patch.object(g,"write_cpu_max") as write:
            review=g.review(self.target,"cpu","apply",75000,journal=self.journal)
            self.assertEqual(review["scope"]["members"],self.scope["members"])
            self.assertEqual(review["requested"],{"quota":75000,"periodUs":100000})
            self.assertEqual(list(Path(self.tmp.name).iterdir()),[])
            write.assert_not_called()

    def test_apply_and_restart_restore(self):
        desired={"quota":75000,"periodUs":100000}
        with mock.patch.object(g,"group_for",side_effect=self.fake_group), \
             mock.patch.object(g,"read_value",side_effect=[self.current]*3+[desired]*4+[self.current]), \
             mock.patch.object(g,"write_cpu_max") as write:
            reviewed=g.review(self.target,"cpu","apply",75000,journal=self.journal)
            self.assertEqual(g.confirm(reviewed,self.journal)["state"],"applied")
            recovered=g.ExistingGroupJournal(self.tmp.name)
            restore=g.review(self.target,"cpu","restore",journal=recovered)
            self.assertEqual(restore["original"],self.current)
            self.assertEqual(g.confirm(restore,recovered)["state"],"restored")
        self.assertEqual(write.call_args_list,[mock.call(123,desired),mock.call(123,self.current)])

    def test_changed_membership_refuses_before_write(self):
        with mock.patch.object(g,"group_for",side_effect=self.fake_group), \
             mock.patch.object(g,"read_value",return_value=self.current), \
             mock.patch.object(g,"write_cpu_max") as write:
            reviewed=g.review(self.target,"cpu","apply",75000,journal=self.journal)
            self.scope=dict(self.scope,members=[self.target])
            with self.assertRaises(ValueError):
                g.confirm(reviewed,self.journal)
            write.assert_not_called()
        self.assertEqual(list(Path(self.tmp.name).iterdir()),[])

    def test_pending_blocks_other_controllers(self):
        with mock.patch.object(g,"group_for",side_effect=self.fake_group), \
             mock.patch.object(g,"read_value",return_value=self.current), \
             mock.patch.object(g,"write_cpu_max",side_effect=OSError("uncertain")) as write:
            reviewed=g.review(self.target,"cpu","apply",75000,journal=self.journal)
            with self.assertRaises(OSError):
                g.confirm(reviewed,self.journal)
            with self.assertRaises(ValueError):
                g.review(self.target,"tasks","apply",16,journal=self.journal)
            with self.assertRaises(ValueError):
                g.confirm(reviewed,self.journal)
            self.assertEqual(write.call_count,1)

    def test_post_mark_scope_change_prevents_write(self):
        reviewed=dict(target=self.target,scope=self.scope,control={"kind":"cpu","device":None},
                      operation="apply",original=self.current,current=self.current,
                      requested={"quota":75000,"periodUs":100000})
        @contextlib.contextmanager
        def drift(target,control):
            yield 123,mock.Mock(side_effect=[self.scope,dict(self.scope,members=[self.target])])
        with mock.patch.object(g,"group_for",side_effect=drift), \
             mock.patch.object(g,"read_value",return_value=self.current), \
             mock.patch.object(g,"write_cpu_max") as write:
            with self.assertRaises(ValueError):
                g.confirm(reviewed,self.journal)
            write.assert_not_called()
        with self.journal._locked() as fd:
            rec=self.journal._read(fd,g.context(),g.key_of(self.scope))
        self.assertIsNotNone(rec["pending"])

    def test_protected_and_foreign_members(self):
        with mock.patch.object(g,"birth_identity",return_value=("observed",("sway",456))):
            with self.assertRaises(ValueError):
                g.member(123,"/x",1000,{},set())
        with mock.patch.object(g,"birth_identity",return_value=("observed",("child",456))), \
             mock.patch.object(g,"fields",return_value={"Uid":["0"]*4,"Tgid":["123"]}):
            with self.assertRaises(ValueError):
                g.member(123,"/x",1000,{},set())
        with self.assertRaises(ValueError):
            g.member(123,"/x",1000,{}, {123})

    def test_invalid_raw_bandwidth_never_reaches_group(self):
        before={"value":{"rbps":"max","wbps":"max","riops":"max","wiops":"max"},
                "deviceWitness":{"path":"/sys/devices/test","diskseq":"1"}}
        after=dict(before,value=dict(before["value"],riops=15))
        reviewed=dict(target=self.target,scope=self.scope,control={"kind":"io","device":"8:0"},
                      operation="apply",original=before,current=before,requested=after)
        with mock.patch.object(g,"group_for") as group:
            with self.assertRaises(ValueError):
                g.confirm(reviewed,self.journal)
            group.assert_not_called()


    def test_transport_review_never_dispatches_confirm(self):
        req=dict(self.target,serial=1,resource="groupLimit",operation="review",
                 kind="cpu",change="apply",amount=75000,direction=None,device=None)
        plan=dict(target=self.target,scope=self.scope,control={"kind":"cpu","device":None},
                  operation="apply",original=self.current,current=self.current,
                  requested={"quota":75000,"periodUs":100000})
        with mock.patch.object(g,"review",return_value=plan) as review, \
             mock.patch.object(g,"confirm") as confirm:
            result=g.transport(req)
            self.assertEqual(result["state"],"reviewed")
            self.assertEqual(result["plan"],plan)
            self.assertEqual(result["serial"],1)
            review.assert_called_once_with(self.target,"cpu","apply",75000,None,None)
            confirm.assert_not_called()

    def test_transport_confirmation_correlates_target_and_fails_unknown(self):
        plan=dict(target=self.target,scope=self.scope,control={"kind":"cpu","device":None},
                  operation="apply",original=self.current,current=self.current,
                  requested={"quota":75000,"periodUs":100000})
        req=dict(self.target,serial=2,resource="groupLimit",operation="confirm",plan=plan)
        with mock.patch.object(g,"confirm",side_effect=OSError("uncertain")) as confirm:
            self.assertEqual(g.transport(dict(req,pid=124))["state"],"unknown")
            confirm.assert_not_called()
            self.assertEqual(g.transport(req)["state"],"unknown")
            confirm.assert_called_once_with(plan)
        self.assertFalse(g.json_safe({"quota":2**53}))
        self.assertTrue(g.json_safe({"quota":2**53-1}))

if __name__=="__main__":
    unittest.main()
