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
        with tempfile.TemporaryDirectory(prefix="tasks-release-bundle-ci-") as bundle_dir:
            bundle=Path(bundle_dir)/"bundle"
            tool=ROOT/"services/projects/TaskReleaseDeployment.py"
            def deploy(action,path,argument):
                return subprocess.run([sys.executable,"-B","-I",str(tool),action,str(path),argument],
                                      capture_output=True,text=True,timeout=20)
            built=deploy("--bundle",bundle,"1")
            self.assertEqual(built.returncode,0,built.stderr)
            pin_result=json.loads(built.stdout)
            self.assertFalse(pin_result["installed"])
            self.assertNotEqual(deploy("--install",bundle,"0"*64).returncode,0)
            self.assertFalse(RELEASE.exists());self.assertFalse(ADMIN.exists())
            altered=bundle/"release/services/hub/ApolloHubTodoPolicy.js"
            saved=altered.read_bytes();altered.write_bytes(saved+b"\n")
            self.assertNotEqual(deploy("--install",bundle,pin_result["releaseDigest"]).returncode,0)
            self.assertFalse(RELEASE.exists());self.assertFalse(ADMIN.exists())
            altered.write_bytes(saved)
            # Actual install only in disposable CI container.
            installed=deploy("--install",bundle,pin_result["releaseDigest"])
            self.assertEqual(installed.returncode,0,installed.stderr)
            self.assertTrue(json.loads(installed.stdout)["installed"])
            self.addCleanup(shutil.rmtree,ADMIN);self.addCleanup(shutil.rmtree,RELEASE.parent)
            self.assertNotEqual(deploy("--install",bundle,pin_result["releaseDigest"]).returncode,0)
        policy=ADMIN/"tasks-release.json"
        self.assertEqual(sha(policy.read_bytes()),pin_result["releaseDigest"])
        activation_path=ADMIN/("tasks-activation-"+str(UID)+".json")
        with tempfile.TemporaryDirectory(prefix="tasks-production-ci-") as temp:
            base=Path(temp)
            data=base
            run_singleton=None
            if os.environ.get("POST_APOLLO_R3P7_NATIVE_CI")=="1":
                # A second native fixture uses the actual application singleton
                # and review pane, not a separately instantiated bridge.
                os.chown(base,UID,UID)
                config=base/"singleton-config";config.mkdir(mode=0o700)
                for rel in ("services/hub","components"):
                    shutil.copytree(ROOT/rel,config/rel)
                for rel in ("TaskProductionSingletonSmokeR3p7.qml",
                            "services/projects/TaskSharedNativeBridgeR3p4.qml",
                            "services/projects/TaskSqliteSnapshotLifecycleM10z.js",
                            "services/projects/TaskStorageRouteR3p4b.qml",
                            "services/projects/TaskProductionStartupGate.qml",
                            "services/projects/TaskProductionStartupProbe.py",
                            "widgets/tasks/TaskProductionReviewPane.qml",
                            "widgets/tasks/TaskGlowText.qml"):
                    destination=config/rel
                    destination.parent.mkdir(parents=True,exist_ok=True)
                    shutil.copyfile(ROOT/rel,destination)
                singleton_env={"PATH":"/usr/bin","LANG":"C.UTF-8",
                    "POST_APOLLO_R3P7_NATIVE_CI":"1","POST_APOLLO_R3P7_ROOT":str(base),
                    "QT_QPA_PLATFORM":"xcb","QT_QUICK_BACKEND":"software","LIBGL_ALWAYS_SOFTWARE":"1"}
                for key,sub in (("HOME","singleton-home"),("XDG_CONFIG_HOME","singleton-settings"),
                                ("XDG_DATA_HOME","singleton-data"),("XDG_STATE_HOME","singleton-state"),
                                ("XDG_CACHE_HOME","singleton-cache"),("XDG_RUNTIME_DIR","singleton-runtime")):
                    target=base/sub;target.mkdir(mode=0o700);singleton_env[key]=str(target)
                for item in base.rglob("*"):
                    os.chown(item,UID,UID);item.chmod(0o700 if item.is_dir() else 0o600)
                qs=shutil.which("qs");self.assertIsNotNone(qs)
                def run_singleton(route):
                    result=subprocess.run(["/usr/bin/xvfb-run","-a","-s",
                        "-screen 0 1024x768x24 -nolisten tcp",qs,"-p",
                        str(config/"TaskProductionSingletonSmokeR3p7.qml"),"--no-color"],
                        cwd=config,env=dict(singleton_env,POST_APOLLO_R3P7_EXPECT=route),
                        user=UID,group=UID,extra_groups=[],capture_output=True,text=True,timeout=40)
                    output=result.stdout+result.stderr
                    self.assertEqual(result.returncode,0,output[-12000:])
                    self.assertIn("R3P7_NATIVE_PASS "+route,output)
                    self.assertNotIn("R3P7_NATIVE_FAIL",output)
                    self.assertIn("R3P7_DATA_DIR|",output)
                    found=Path(output.split("R3P7_DATA_DIR|",1)[1].splitlines()[0].strip())
                    self.assertTrue(found.is_relative_to(base))
                    self.assertEqual(found.name,"tasks-production-singleton-smoke")
                    return found
                data=run_singleton("LEGACY")
                data.mkdir(parents=True,exist_ok=True)
                os.chown(data,UID,UID)
                self.assertFalse((data/"apollo-hub-todo-v1.json").exists())
            candidate=data/"tasks-sqlite-v1";db=candidate/"hierarchy-r3c2.db"
            raw=legacy(3);write_new(data/"apollo-hub-todo-v1.json",raw)
            for path in [data,*data.rglob("*")]:
                os.chown(path,UID,UID);path.chmod(0o700 if path.is_dir() else 0o600)
            env={"PATH":"/usr/bin","LANG":"C.UTF-8"}
            child_args={"cwd":data,"env":env,"user":UID,"group":UID,"extra_groups":[]}
            def prepare(expected):
                return subprocess.run([sys.executable,"-B","-I",str(RELEASE/ENTRY),
                                       "--prepare-offline",str(data),expected],
                                      capture_output=True,text=True,timeout=20,**child_args)
            self.assertNotEqual(prepare("0"*64).returncode,0)
            self.assertFalse(candidate.exists())
            staged=prepare(sha(raw));self.assertEqual(staged.returncode,0,staged.stderr)
            prepared=json.loads(staged.stdout)
            self.assertFalse(prepared["writeReady"]);self.assertFalse(prepared["activationAuthorized"])
            self.assertFalse(activation_path.exists())
            if run_singleton:
                self.assertEqual(run_singleton("BLOCKED"),data)
                self.assertFalse((candidate/"writer-owner.sqlite").exists())
                self.assertEqual((data/"apollo-hub-todo-v1.json").read_bytes(),raw)
            self.assertEqual(prepared["tasks"],1);self.assertEqual(prepared["projects"],1)
            self.assertEqual(prepared["origins"],1)
            self.assertNotEqual(prepare(sha(raw)).returncode,0)
            origin=prepared["proposal"]["origin"];review={"confirmed":True,"identity":origin}
            self.assertEqual(prepared["review"],{"confirmed":False,"identity":origin})
            self.assertEqual((candidate/"source-export.backup").read_bytes(),raw)
            def command(review,entry=None):
                return [sys.executable,"-B","-I",str(entry or RELEASE/ENTRY),"--serve",json.dumps(review)]
            def refused(review=review,entry=None):
                p=subprocess.run(command(review,entry),input="",capture_output=True,text=True,timeout=15,**child_args)
                self.assertNotEqual(p.returncode,0);self.assertEqual(p.stdout,"")
            def inspect(status=None,expected=None):
                p=subprocess.run([sys.executable,"-B","-I",str(RELEASE/ENTRY),"--inspect"],
                                 capture_output=True,text=True,timeout=15,**child_args)
                if status is None:
                    self.assertNotEqual(p.returncode,0);self.assertEqual(p.stdout,"")
                    return
                self.assertEqual(p.returncode,0,p.stderr)
                result=json.loads(p.stdout)
                self.assertEqual(result,{"status":status,"review":{"confirmed":False,"identity":expected},
                    "writeReady":False,"savedAcknowledged":False,"replayAuthorized":False,
                    "attributionProven":False})
                return result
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
            inspect()
            refused() # no separately installed activation record
            self.assertFalse((candidate/"writer-owner.sqlite").exists())
            activation=prepared["proposal"]
            self.assertEqual(activation,{"format":"post-apollo-tasks-activation-v1","uid":UID,"dataDir":str(data),
                        "generation":1,"releaseDigest":sha(policy.read_bytes()),"sourceDigest":sha(raw),"origin":origin})
            # Copy exact proposal into an administrator-controlled staging
            # location. Actual activation is separate from migration.
            proposal=ADMIN/"reviewed-proposal.json"
            proposal.write_bytes(encode(activation));proposal.chmod(0o600)
            proposal_digest=sha(proposal.read_bytes())
            def authorize(expected=proposal_digest,source=proposal):
                return deploy("--activate-initial",source,expected)
            self.assertNotEqual(authorize("0"*64).returncode,0)
            self.assertFalse(activation_path.exists())
            proposal.chmod(0o666)
            self.assertNotEqual(authorize().returncode,0)
            proposal.chmod(0o600)
            for patch in ({"uid":0},{"uid":True},{"generation":2},{"dataDir":"/tmp/../var"},
                          {"origin":dict(origin,revision=1)},{"releaseDigest":"0"*64}):
                proposal.write_bytes(encode(dict(activation,**patch)))
                self.assertNotEqual(authorize(sha(proposal.read_bytes())).returncode,0)
                self.assertFalse(activation_path.exists())
            proposal.write_bytes(encode(activation))
            target=RELEASE/"services/hub/ApolloHubTodoPolicy.js"
            saved=target.read_bytes();target.write_bytes(saved+b"\\n")
            self.assertNotEqual(authorize().returncode,0)
            self.assertFalse(activation_path.exists())
            target.write_bytes(saved)
            published=authorize()
            self.assertEqual(published.returncode,0,published.stderr)
            receipt=json.loads(published.stdout)
            self.assertEqual(receipt["activationDigest"],proposal_digest)
            self.assertTrue(receipt["activationPublished"])
            self.assertFalse(receipt["writerStarted"])
            self.assertFalse(receipt["startupSelected"])
            self.assertEqual(activation_path.read_bytes(),proposal.read_bytes())
            self.assertEqual(activation_path.stat().st_uid,0)
            self.assertFalse(activation_path.stat().st_mode&0o022)
            self.assertNotEqual(authorize().returncode,0)
            self.assertEqual(sha(activation_path.read_bytes()),proposal_digest)
            self.assertFalse((candidate/"writer-owner.sqlite").exists())
            refused({"confirmed":False,"identity":origin})
            target=RELEASE/"services/hub/ApolloHubTodoPolicy.js"
            saved=target.read_bytes();target.write_bytes(saved+b"\n");refused();target.write_bytes(saved)
            extra=RELEASE/"unreviewed.py";extra.write_bytes(b"pass\n");refused();extra.unlink()
            refused(entry=ROOT/ENTRY)
            self.assertFalse((candidate/"writer-owner.sqlite").exists())
            inspect("INITIAL_REVIEW",origin)
            for args in (["--inspect-for",str(data/"baseline")],
                         ["--serve-for",str(data/"baseline"),json.dumps(review)]):
                wrong=subprocess.run([sys.executable,"-B","-I",str(RELEASE/ENTRY),*args],
                                     capture_output=True,text=True,timeout=15,**child_args)
                self.assertNotEqual(wrong.returncode,0);self.assertEqual(wrong.stdout,"")
            bound=subprocess.run([sys.executable,"-B","-I",str(RELEASE/ENTRY),"--inspect-for",str(data)],
                                 capture_output=True,text=True,timeout=15,**child_args)
            self.assertEqual(bound.returncode,0,bound.stderr)
            bound_inspection=json.loads(bound.stdout)
            self.assertEqual(bound_inspection["review"],{"confirmed":False,"identity":origin})
            preview=bound_inspection["preview"]
            self.assertFalse(preview["writable"])
            task_rows=observe(candidate/"hierarchy-r3c2.db")["result"]["state"]["model"]["tasks"]
            self.assertEqual(preview["total"],len(task_rows))
            self.assertEqual(preview["items"],[{"title":t["title"],"done":t["done"]} for t in task_rows])
            self.assertLessEqual(len(bound.stdout),16384)
            self.assertFalse(bound_inspection["writeReady"])
            self.assertFalse((candidate/"writer-owner.lock").exists())
            self.assertFalse((candidate/"writer-owner.sqlite").exists())
            p,first=launch(review)
            self.assertEqual(first["packet"]["revision"],0)
            inspect() # actual active owner blocks inspection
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
            inspect("OWNER_EXIT_REVIEW",identity(observed))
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
            inspect("CLEAN_REVIEW",identity(observed))
            # Model the durable reservation left by a crash after commit but
            # before settlement, using the actual prior/final DB identities.
            prior={k:three["packet"][k] for k in ("revision","digest","historyDigest")}
            with sqlite3.connect(ledger) as con:
                original_last=con.execute("SELECT last FROM owner").fetchone()[0]
                con.execute("UPDATE owner SET last=?,pending=?",
                            (json.dumps(prior),json.dumps({"baseline":prior,"request":"a"*64})))
            inspect("INTERRUPTED_SUCCESSOR_UNATTRIBUTED",identity(observed))
            with sqlite3.connect(ledger) as con:
                self.assertIsNotNone(con.execute("SELECT pending FROM owner").fetchone()[0])
                con.execute("UPDATE owner SET pending=NULL")
            inspect() # unreserved successor refused
            with sqlite3.connect(ledger) as con:
                con.execute("UPDATE owner SET last=?",(original_last,))
            inspect("CLEAN_REVIEW",identity(observed))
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
            inspect("INTERRUPTED_BASELINE",identity(observed))
            with sqlite3.connect(ledger) as con:
                self.assertEqual(con.execute("SELECT pending FROM owner").fetchone()[0],pending)
            self.assertEqual(read_independent(),observed)
            refused({"confirmed":False,"identity":identity(observed)})
            resumed,_=launch(fresh)
            resumed.stdin.close();resumed.stdin=None;resumed.wait(timeout=5)
            self.assertEqual(resumed.returncode,0)
            self.assertEqual(read_independent(),observed)
            with sqlite3.connect(ledger) as con:
                self.assertIsNone(con.execute("SELECT pending FROM owner").fetchone()[0])
            # Real native QML process, installed host and independent database
            # readback. This is not a fixture host or a simulated response.
            if os.environ.get("POST_APOLLO_R3P6D_NATIVE_CI")=="1":
                native=data/"native-smoke"
                native.mkdir(mode=0o700)
                for rel in ("TaskProductionProviderSmokeR3p6d.qml",
                            "services/projects/TaskSharedNativeBridgeR3p4.qml",
                            "services/projects/TaskSqliteSnapshotLifecycleM10z.js"):
                    destination=native/rel
                    destination.parent.mkdir(parents=True,exist_ok=True)
                    shutil.copyfile(ROOT/rel,destination)
                native_env=dict(env,POST_APOLLO_R3P6D_NATIVE_CI="1",
                                POST_APOLLO_R3P6D_DATA=str(data),QT_QPA_PLATFORM="xcb",
                                QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1")
                for key,sub in (("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),
                                ("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
                    target=native/sub;target.mkdir(mode=0o700);native_env[key]=str(target)
                for path in [native,*native.rglob("*")]:
                    os.chown(path,UID,UID);path.chmod(0o700 if path.is_dir() else 0o600)
                qs=shutil.which("qs");self.assertIsNotNone(qs)
                native_run=subprocess.run(["/usr/bin/xvfb-run","-a","-s",
                    "-screen 0 1024x768x24 -nolisten tcp",qs,"-p",
                    str(native/"TaskProductionProviderSmokeR3p6d.qml"),"--no-color"],
                    cwd=native,env=native_env,user=UID,group=UID,extra_groups=[],
                    capture_output=True,text=True,timeout=40)
                output=native_run.stdout+native_run.stderr
                self.assertEqual(native_run.returncode,0,output[-10000:])
                self.assertIn("R3P6D_NATIVE_PASS",output)
                self.assertNotIn("R3P6D_NATIVE_FAIL",output)
                updated=read_independent()
                self.assertEqual(identity(updated)["revision"],identity(observed)["revision"]+1)
                self.assertEqual(updated["result"]["state"]["model"]["tasks"][0]["title"],
                                 "Native installed provider edit")
                observed=updated;fresh={"confirmed":True,"identity":identity(observed)}
                self.assertEqual((candidate/"source-export.backup").read_bytes(),raw)
                print("R3P6D_NATIVE_INSTALLED_PASS: explicit review, real QML request, persisted SQLite edit")
            if run_singleton:
                self.assertEqual(run_singleton("SQLITE"),data)
                updated=read_independent()
                self.assertEqual(identity(updated)["revision"],identity(observed)["revision"]+1)
                self.assertEqual(updated["result"]["state"]["model"]["tasks"][0]["title"],
                                 "Native singleton edit")
                observed=updated;fresh={"confirmed":True,"identity":identity(observed)}
                self.assertEqual((data/"apollo-hub-todo-v1.json").read_bytes(),raw)
            # Revoked policy and changed frozen source must prevent any start.
            (data/"apollo-hub-todo-v1.json").write_bytes(raw+b"\n");refused(fresh);inspect()
            (data/"apollo-hub-todo-v1.json").write_bytes(raw)
            activation_path.unlink();refused(fresh);inspect()
            if run_singleton:
                self.assertEqual(run_singleton("BLOCKED"),data)
                print("R3P7_NATIVE_SINGLETON_PASS: legacy, partial migration blocked, actual review controls, SQLite edit, revoked fallback refused")
            self.assertEqual(read_independent(),observed)
            self.assertEqual((data/"apollo-hub-todo-v1.json").read_bytes(),raw)
            self.assertEqual((candidate/"source-export.backup").read_bytes(),raw)
            print("R3P6B_INSPECTION_PASS: initial, active refusal, owner exit, clean restart, interrupted baseline/successor, no admission")
            print("R3P6A_ACTIVATION_PASS: exact administrator review, release revalidation, exclusive publication, no writer launch")
            print("R3P5C_DEPLOYMENT_PASS: reviewed bundle, exclusive installed release, offline preparation, separate activation")
            print("R3P5B_INSTALLED_HOST_PASS: actual unprivileged pinned host, all local routes, lock, exact restart, no fallback")
if __name__=="__main__":unittest.main(verbosity=2)
