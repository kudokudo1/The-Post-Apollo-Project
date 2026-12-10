"""Shared synthetic cases: authority revision and JS/SQLite projection parity."""
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
import TaskHierarchySqliteR3c2 as store
from TaskHierarchyTransactionsR3c2b import mutate as bucket
from TaskLifecycleSqliteR3c2c import mutate as task
from test_task_hierarchy_sqlite_r3c2 import baseline,NOW

def oracle(s):
    p=subprocess.run(["node","tests/tasks/fixtures/hierarchy_r3c2d_oracle.cjs"],input=json.dumps(s),
        text=True,capture_output=True,check=True)
    return json.loads(p.stdout)

def projection(s):
    nodes=store.validate(s)
    tasks={t["id"]:t for t in s["model"]["tasks"]}
    groups={}
    for p in s["placements"]:
        groups.setdefault((nodes[p["id"]][0],p["parentId"]),[]).append(p)
    for rows in groups.values(): rows.sort(key=lambda p:p["position"])
    def progress(d,t):return {"done":d,"total":t,"percent":d*100/t if t else None,"complete":t>0 and d==t}
    rows=[]
    def visit(p,depth):
        ident=p["id"];pid,kind=nodes[ident]
        children=groups.get((pid,ident),[])
        row={"id":ident,"kind":kind,"projectId":pid,"parentId":p["parentId"],"position":p["position"],"depth":depth}
        rows.append(row)
        d=t=0
        if kind=="task" and not children:d=int(tasks[ident]["done"]);t=1
        for child in children:
            cd,ct=visit(child,depth+1);d+=cd;t+=ct
        row["progress"]=progress(d,t)
        return d,t
    d=t=0;projects=[]
    for pid in [None]+[p["id"] for p in s["model"]["projects"]]:
        pd=pt=0
        for root in groups.get((pid,None),[]):
            rd,rt=visit(root,0);pd+=rd;pt+=rt
        projects.append({"id":pid,**progress(pd,pt)});d+=pd;t+=pt
    return {"ok":True,"writeReady":False,"rows":rows,"projects":projects,"overall":progress(d,t)}

class Authority(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.file=Path(self.tmp.name)/"hierarchy-r3c2.db"
    def compare(self,s):
        self.assertEqual(oracle(s),projection(s))
    def test_mixed_transactions_one_revision_and_parity(self):
        old=store.initialize(self.file,baseline());self.compare(old["state"])
        a=bucket(self.file,1,old["digest"],{"action":"move","id":"t2","parentId":"b2","position":0})
        b=task(self.file,2,a["digest"],{"action":"complete","id":"t3","done":True,"nowMs":NOW+1})
        c=bucket(self.file,3,b["digest"],{"action":"createBucket","projectId":"p1","parentId":None,"position":2,"title":"Future"})
        for i,r in enumerate([a,b,c],2):
            self.assertEqual(r["state"]["revision"],i)
            self.assertEqual(r["state"]["model"]["revision"],i)
            self.compare(r["state"])
        self.assertEqual(store.read(self.file),c)
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            task(self.file,2,a["digest"],{"action":"complete","id":"t1","done":True,"nowMs":NOW+2})
    def test_divergent_initial_revision_refused(self):
        s=baseline();s["revision"]=0
        with self.assertRaisesRegex(store.Error,"REVISION_DIVERGENCE"):store.initialize(self.file,s)
        self.assertFalse(self.file.exists())
    def test_depth_boundary(self):
        s=baseline()
        # isolate a synthetic chain in the local project
        s["buckets"]=[{"id":"b"+str(i),"projectId":"p1","title":"B"+str(i)} for i in range(1,10)]
        s["nextBucketId"]=10
        s["placements"]=[{"id":"b"+str(i),"parentId":None if i==1 else "b"+str(i-1),"position":0} for i in range(1,10)]
        s["placements"] += [{"id":"t1","parentId":None,"position":1},{"id":"t2","parentId":None,"position":2},{"id":"t3","parentId":None,"position":3},{"id":"t4","parentId":None,"position":0}]
        self.compare(s)
        s["placements"][9]["parentId"]="b9";s["placements"][9]["position"]=0
        s["placements"][10]["position"]=1;s["placements"][11]["position"]=2
        self.assertFalse(oracle(s)["ok"])
        with self.assertRaisesRegex(store.Error,"CYCLE_OR_DEPTH"):store.validate(s)
    def test_invalid_order_and_cycle_agree(self):
        for kind in ("order","cycle"):
            s=baseline()
            if kind=="order":s["placements"][3]["position"]=0
            else:s["placements"][0]["parentId"]="b1"
            self.assertFalse(oracle(s)["ok"])
            with self.assertRaises(store.Error):store.validate(s)
if __name__=="__main__":unittest.main(verbosity=2)
