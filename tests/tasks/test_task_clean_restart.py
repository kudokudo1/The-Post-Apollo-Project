"""Read-only inspection of disposable SQLite metadata plus real QML pane gating.

No installed host, writer launch, live task data, or changes to deployment.
"""
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/projects"))
from task_records.custody import write_new
from task_records.production_prepare import prepare_offline
from task_records.production_session import inspect_session
from task_records.observation import observe, identity
from task_records.TaskLifecycleSqliteR3c2c import mutate

def fixtures(data):
    raw=json.dumps({"version":1,"nextId":2,"tasks":[{"id":"t1","title":"Fixture only",
        "done":False,"createdAtMs":1800000000000,"updatedAtMs":1800000000000}]}).encode()
    write_new(data/"apollo-hub-todo-v1.json",raw)
    report=prepare_offline(data,hashlib.sha256(raw).hexdigest(),1,"0"*64)
    activation=report["proposal"]; anchor="fixture-anchor"
    root=data/"tasks-sqlite-v1"; db=root/"hierarchy-r3c2.db"; baseline=observe(db)
    output={}
    def read(name,status,expected=None):
        p=inspect_session(activation,lambda:None,anchor,include_preview=True)
        assert p["status"]==status and p["review"]["identity"]==(expected or activation["origin"])
        assert p["writeReady"] is p["savedAcknowledged"] is p["replayAuthorized"] is p["attributionProven"] is False
        output[name]=p
    read("initial","INITIAL_REVIEW")
    # Emulate a completed shutdown ledger within the isolated fixture;
    # no actual writer session is opened even here.
    write_new(root/"writer-owner.lock",b"")
    ledger=root/"writer-owner.sqlite"
    fd=os.open(ledger,os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600);os.close(fd)
    with sqlite3.connect(ledger) as c:
        c.execute("CREATE TABLE owner(singleton INTEGER PRIMARY KEY,activation TEXT,epoch INTEGER,owner TEXT,phase TEXT,last TEXT,pending TEXT)")
        c.execute("PRAGMA user_version=1")
        c.execute("INSERT INTO owner VALUES(1,?,3,'fixture','RECOVERY_REVIEW',?,NULL)",(anchor,json.dumps(activation["origin"])))
    read("clean","CLEAN_REVIEW")
    with sqlite3.connect(ledger) as c:c.execute("UPDATE owner SET phase='ACTIVE'")
    read("exit","OWNER_EXIT_REVIEW")
    with sqlite3.connect(ledger) as c:
        c.execute("UPDATE owner SET pending=?",(json.dumps({"baseline":activation["origin"],"request":"a"*64}),))
    read("interrupted","INTERRUPTED_BASELINE")
    assert observe(db)==baseline
    # Emulate a committed fixture edit after the durable reservation; only
    # this disposable database is modified. Read-only inspection must now
    # distinguish an unattributed successor and leave it untouched.
    origin=activation["origin"]
    mutate(db,origin["revision"],origin["digest"],
           {"action":"renameTask","id":"t1","title":"Fixture successor","nowMs":1800000000001},
           record_history=True)
    changed=observe(db)
    read("successor","INTERRUPTED_SUCCESSOR_UNATTRIBUTED",identity(changed))
    assert observe(db)==changed
    with sqlite3.connect(ledger) as c:
        assert c.execute("SELECT pending FROM owner").fetchone()[0] is not None
    return output

def main():
    with tempfile.TemporaryDirectory(prefix="tasks-clean-restart-fixture-",dir="/var/tmp") as temp:
        path=Path(temp); data=path/"database"; data.mkdir(mode=0o700)
        packets=fixtures(data)
        # Native pane under a private home and no real display, bus or writer.
        for rel in ("widgets","components","services","assets"):
            (path/rel).symlink_to(ROOT/rel,target_is_directory=True)
        (path/"shell.qml").write_bytes((ROOT/"tests/tasks/fixtures/TaskCleanRestartPaneNative.qml").read_bytes())
        runtime=path/"runtime"; runtime.mkdir(mode=0o700)
        env={"PATH":"/usr/bin","HOME":str(path),"XDG_RUNTIME_DIR":str(runtime),
             "XDG_DATA_HOME":str(path/"xdg-data"),"XDG_CONFIG_HOME":str(path/"xdg-config"),
             "XDG_CACHE_HOME":str(path/"xdg-cache"),"DBUS_SESSION_BUS_ADDRESS":"unix:path=/tmp/no-bus",
             "QT_QPA_PLATFORM":"offscreen","QT_QUICK_BACKEND":"software",
             "PA_TASK_CLEAN_RESTART_FIXTURES":json.dumps(packets)}
        p=subprocess.run(["/usr/bin/qs","--no-color","-p",str(path/"shell.qml")],cwd=path,env=env,
                         capture_output=True,text=True,timeout=25)
        combined=p.stdout+p.stderr
        assert p.returncode==0 and "TASK_CLEAN_RESTART_PANE_NATIVE_PASS" in combined,combined
        print("TASK_CLEAN_RESTART_SQLITE_AND_NATIVE_PASS")

if __name__=="__main__":main()
