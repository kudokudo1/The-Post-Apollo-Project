"""Production-shaped installed entrypoint test, disposable CI container ONLY.

Creates real root-owned deployment pins at fixed locations inside the CI
container. Never run on a workstation or reuse an existing release tree.
"""
import hashlib
import json
import os
from pathlib import Path
import selectors
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tests/tasks/fixtures"))
from test_task_hierarchy_source_backup_r3c3 import legacy
from task_records.migration import plan
from task_records.TaskHierarchySqliteR3c2 import initialize
from task_records.observation import observe,identity
from task_records.custody import write_new

RELEASE=Path("/var/lib/post-apollo/tasks-release")
ADMIN=Path("/etc/post-apollo")
ENTRY="services/projects/TaskProductionHost.py"
UID=65534
def sha(raw):return hashlib.sha256(raw).hexdigest()
def pin(path):
    return {"path":str(path),"sha256":sha(path.read_bytes())}
def encode(x):return json.dumps(x,sort_keys=True).encode("utf-8")

class InstalledHost(unittest.TestCase):
    def test_actual_installed_boundary(self):
        assert os.geteuid()==0 and os.environ.get("GITHUB_ACTIONS")=="true"
        assert os.environ.get("POST_APOLLO_R3P5B_ISOLATED_CONTAINER")=="1"
        assert not RELEASE.parent.exists() and not ADMIN.exists(),"REFUSE_EXISTING_INSTALL"
        RELEASE.mkdir(parents=True,mode=0o755);ADMIN.mkdir(mode=0o755)
        self.addCleanup(shutil.rmtree,ADMIN);self.addCleanup(shutil.rmtree,RELEASE.parent)
        sources=[ENTRY,"services/projects/ExperimentalTaskSqliteRecordsV2.py",
                 "services/projects/ExperimentalTaskSqliteStore.py",
                 "services/hub/ApolloHubTodoPolicy.js","services/projects/UnifiedProjectModelV2.js",
                 "widgets/tasks/TaskTodayPolicy.js","widgets/tasks/TaskPlannerPolicy.js"]
        sources += [x.relative_to(ROOT).as_posix() for x in (ROOT/"services/projects/task_records").iterdir()
                    if x.is_file() and x.suffix in (".py",".cjs")]
        hashes={}
        for relative in sources:
            dest=RELEASE/relative;dest.parent.mkdir(parents=True,exist_ok=True)
            raw=(ROOT/relative).read_bytes();dest.write_bytes(raw);dest.chmod(0o644)
            hashes[relative]=sha(raw)
        manifest={"format":"post-apollo-tasks-release-v1","generation":1,
                  "python":pin(Path(sys.executable).resolve()),"node":pin(Path("/usr/bin/node").resolve()),
                  "files":hashes}
        policy=ADMIN/"tasks-release.json";policy.write_bytes(encode(manifest));policy.chmod(0o644)
        activation_path=ADMIN/("tasks-activation-"+str(UID)+".json")
        with tempfile.TemporaryDirectory(prefix="tasks-production-ci-") as temp:
            data=Path(temp);candidate=data/"tasks-sqlite-v1";candidate.mkdir(mode=0o700)
            base=candidate/"baseline";base.mkdir(mode=0o700)
            raw=legacy(3);write_new(data/"apollo-hub-todo-v1.json",raw)
            write_new(candidate/"source-export.backup",raw)
            state=plan(raw)["state"];db=candidate/"hierarchy-r3c2.db"
            initialize(db,state);initialize(base/"hierarchy-r3c2.db",state)
            origin=identity(observe(db));review={"confirmed":True,"identity":origin}
            for path in [data,*data.rglob("*")]:
                os.chown(path,UID,UID);path.chmod(0o700 if path.is_dir() else 0o600)
            env={"PATH":"/usr/bin","LANG":"C.UTF-8"}
            child_args={"cwd":data,"env":env,"user":UID,"group":UID,"extra_groups":[]}
            def command(review,entry=None):
                return [sys.executable,"-B","-I",str(entry or RELEASE/ENTRY),"--serve",json.dumps(review)]
            def refused(review=review,entry=None):
                p=subprocess.run(command(review,entry),input="",capture_output=True,text=True,timeout=15,**child_args)
                self.assertNotEqual(p.returncode,0);self.assertEqual(p.stdout,"")
            def receive(p):
                with selectors.DefaultSelector() as sel:
                    sel.register(p.stdout,selectors.EVENT_READ)
                    self.assertTrue(sel.select(15),"host reply timeout")
                line=p.stdout.readline();self.assertTrue(line,"host refused");return json.loads(line)
            def stop(p):
                if p.poll() is None:p.kill()
                p.communicate(timeout=5)
            def launch(review):
                p=subprocess.Popen(command(review),stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,
                                   text=True,**child_args)
                self.addCleanup(stop,p)
                return p,receive(p)
            def request(p,first,seq,surface,method,args):
                packet=first["packet"]
                q={"protocol":1,"session":first["session"],"id":seq,"surface":surface,
                   "method":method,"revision":packet["revision"],"digest":packet["digest"],"args":args}
                p.stdin.write(json.dumps(q)+"\n");p.stdin.flush()
                reply=receive(p);self.assertTrue(reply["ok"],reply);return reply
            def read_independent():
                code="import json,sys;from pathlib import Path;sys.path.insert(0,sys.argv[1]);from task_records.observation import observe;print(json.dumps(observe(Path(sys.argv[2]))))"
                q=subprocess.run([sys.executable,"-B","-I","-c",code,str(RELEASE/"services/projects"),str(db)],
                                 capture_output=True,text=True,timeout=10,**child_args)
                self.assertEqual(q.returncode,0,q.stderr);return json.loads(q.stdout)
            refused() # no separately installed activation record
            self.assertFalse((candidate/"writer-owner.sqlite").exists())
            activation={"format":"post-apollo-tasks-activation-v1","uid":UID,"dataDir":str(data),
                        "generation":1,"releaseDigest":sha(policy.read_bytes()),"sourceDigest":sha(raw),"origin":origin}
            activation_path.write_bytes(encode(activation));activation_path.chmod(0o644)
            refused({"confirmed":False,"identity":origin})
            target=RELEASE/"services/hub/ApolloHubTodoPolicy.js"
            saved=target.read_bytes();target.write_bytes(saved+b"\n");refused();target.write_bytes(saved)
            extra=RELEASE/"unreviewed.py";extra.write_bytes(b"pass\n");refused();extra.unlink()
            refused(entry=ROOT/ENTRY)
            self.assertFalse((candidate/"writer-owner.sqlite").exists())
            p,first=launch(review)
            self.assertEqual(first["packet"]["revision"],0)
            refused() # actual competing process, no separate owner
            one=request(p,first,1,"HUB","renameTask",{"id":"t1","title":"Production-shaped edit"})
            two=request(p,one,2,"NOTES","importNoteTasks",{"batch":{"ok":True,"version":1,"noteId":"n2",
                 "revision":1,"items":[{"title":"Imported via production host","done":False,"occurrence":1}]}})
            three=request(p,two,3,"FOLDER","edit",{"projectId":"p1","command":{"action":"create","kind":"folder",
                           "parent":None,"title":"Production-shaped folder"}})
            preview=request(p,three,4,"RECOVERY_REVIEW","undoShared",{})
            self.assertEqual(preview["packet"]["revision"],3)
            four=request(p,preview,5,"RECOVERY","undoShared",{"confirmed":True,"targetDigest":preview["review"]["targetDigest"]})
            self.assertEqual(four["packet"]["revision"],4)
            p.kill();p.wait(timeout=5)
            observed=read_independent();self.assertEqual(identity(observed)["digest"],four["packet"]["digest"])
            self.assertEqual(observed["result"]["state"]["model"]["tasks"][0]["title"],"Production-shaped edit")
            self.assertEqual(len(observed["result"]["state"]["origins"]),2)
            self.assertEqual(observed["result"]["state"]["buckets"],[])
            refused() # no replay or stale admission
            fresh={"confirmed":True,"identity":identity(observed)}
            q,second=launch(fresh);self.assertNotEqual(first["session"],second["session"])
            q.stdin.close();q.stdin=None;q.wait(timeout=5)
            self.assertEqual(q.returncode,0)
            self.assertEqual(read_independent(),observed)
            ledger=candidate/"writer-owner.sqlite"
            with sqlite3.connect(ledger) as con:
                phase,last,pending=con.execute("SELECT phase,last,pending FROM owner").fetchone()
            self.assertEqual(phase,"RECOVERY_REVIEW");self.assertIsNone(pending)
            self.assertEqual(json.loads(last),identity(observed))
            # An admitted request which fails after durable reservation must
            # leave review evidence, never automatically retry the mutation.
            pending_host,pending_first=launch(fresh)
            bad={"protocol":1,"session":pending_first["session"],"id":1,"surface":"HUB",
                 "method":"renameTask","revision":pending_first["packet"]["revision"],
                 "digest":pending_first["packet"]["digest"],"args":{"id":"t9999","title":"Must not replay"}}
            pending_host.stdin.write(json.dumps(bad)+"\n");pending_host.stdin.flush()
            denied=receive(pending_host)
            self.assertFalse(denied["ok"]);self.assertEqual(denied["error"],"WRITE_NOT_CONFIRMED")
            pending_host.wait(timeout=5)
            with sqlite3.connect(ledger) as con:
                phase,last,pending=con.execute("SELECT phase,last,pending FROM owner").fetchone()
            self.assertEqual(phase,"RECOVERY_REVIEW");self.assertEqual(json.loads(last),identity(observed))
            self.assertEqual(json.loads(pending)["baseline"],identity(observed))
            self.assertNotIn("Must not replay",pending)
            self.assertEqual(read_independent(),observed)
            refused({"confirmed":False,"identity":identity(observed)})
            resumed,_=launch(fresh)
            resumed.stdin.close();resumed.stdin=None;resumed.wait(timeout=5)
            self.assertEqual(resumed.returncode,0)
            self.assertEqual(read_independent(),observed)
            with sqlite3.connect(ledger) as con:
                self.assertIsNone(con.execute("SELECT pending FROM owner").fetchone()[0])
            # Revoked policy and changed frozen source must prevent any start.
            (data/"apollo-hub-todo-v1.json").write_bytes(raw+b"\n");refused(fresh)
            (data/"apollo-hub-todo-v1.json").write_bytes(raw)
            activation_path.unlink();refused(fresh)
            self.assertEqual(read_independent(),observed)
            self.assertEqual((data/"apollo-hub-todo-v1.json").read_bytes(),raw)
            self.assertEqual((candidate/"source-export.backup").read_bytes(),raw)
            print("R3P5B_INSTALLED_HOST_PASS: actual unprivileged pinned host, all local routes, lock, exact restart, no fallback")
if __name__=="__main__":unittest.main(verbosity=2)
