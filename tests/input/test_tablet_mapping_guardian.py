import importlib.util
from pathlib import Path
import sys,unittest
from dataclasses import replace
p=Path(__file__).resolve().parents[2]/"services/input/TabletMappingGuardian.py"
spec=importlib.util.spec_from_file_location("TabletMappingGuardian",p)
g=importlib.util.module_from_spec(spec);sys.modules[spec.name]=g;spec.loader.exec_module(g)
old=g.Mapping("output","A")
new=g.Mapping("output","B")
identity=(1,0,0,0,1,0)
corrected=(.95,0,.02,0,1.05,-.01)
base=g.Snapshot("private", (g.Output("A",1,(0,0,100,100),"normal"),g.Output("B",2,(100,0,200,100),"90")),g.Device("tablet",13,1,old,identity))
class Transport:
    def __init__(self,start=base):self.s=start;self.calls=[]
    def read(self,identifier,deadline):return self.s
    def apply(self,prior,mapping,matrix,deadline):
        self.calls.append((mapping,matrix))
        assert self.s==prior
        self.s=replace(prior,device=replace(prior.device,generation=prior.device.generation+1,mapping=mapping,matrix=matrix))
        return self.s
class Decision:
    def __init__(self,kind,t=None):self.kind=kind;self.t=t
    def wait(self,deadline):
        if self.t:self.t.s=replace(self.t.s,device=replace(self.t.s.device,incarnation=14))
        return self.kind
class Test(unittest.TestCase):
    def test_keep_and_exact_rollback(self):
        for choice,state in [("keep","kept"),("revert","reverted"),("timeout","reverted"),("disconnected","reverted")]:
            t=Transport();result=g.Guardian(t).run(base,new,corrected,Decision(choice),lambda r:None)
            self.assertEqual(result.state,state)
            self.assertEqual(t.s.device.mapping,new if choice=="keep" else old)
            self.assertEqual(t.s.device.matrix,corrected if choice=="keep" else identity)
            self.assertEqual(len(t.calls),1 if choice=="keep" else 2)
    def test_stale_and_external_change(self):
        t=Transport(replace(base,device=replace(base.device,generation=2)))
        self.assertEqual(g.Guardian(t).run(base,new,corrected,Decision("keep"),lambda r:None).state,"stale-draft")
        self.assertEqual(t.calls,[])
        t=Transport();self.assertEqual(g.Guardian(t).run(base,new,corrected,Decision("revert",t),lambda r:None).state,"external-change");self.assertEqual(len(t.calls),1)
    def test_unverified_default_and_unsupported_matrix_fail_closed(self):
        t=Transport();draft=replace(base,device=replace(base.device,mapping=g.Mapping("default")))
        self.assertEqual(g.Guardian(t).run(draft,new,corrected,Decision("keep"),lambda r:None).state,"invalid-or-unverified-draft")
        draft=replace(base,device=replace(base.device,matrix=None))
        self.assertEqual(g.Guardian(t).run(draft,new,corrected,Decision("keep"),lambda r:None).state,"calibration-unsupported")
        self.assertEqual(t.calls,[])
    def test_region_bounds(self):
        self.assertTrue(g.valid_mapping(g.Mapping("region",region=(110,5,50,50)),base.outputs))
        self.assertFalse(g.valid_mapping(g.Mapping("region",region=(90,5,50,50)),base.outputs))
if __name__=="__main__":unittest.main()
