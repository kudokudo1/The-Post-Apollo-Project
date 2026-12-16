#!/usr/bin/env python3
"""Actual QML singleton and Python snapshot reader; disposable public fixtures."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_KNOWLEDGE_SMOKE") != "CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable qualification only")
SCENE = r'''
import QtQuick
import Quickshell
import "services/knowledge" as Knowledge
import "services/tomograph" as Reports
ShellRoot {
    id: host
    property var service: Knowledge.KnowledgeExecution
    property int stage: 0
    property int checks: 0
    property string token: ""
    property var doc: null
    property var asset: null
    function check(ok, name) {
        if (!ok) { console.error("KNOWLEDGE_NATIVE_FAIL "+name); Qt.exit(1); return false }
        checks++; console.warn("KNOWLEDGE_NATIVE_STEP "+name); return true
    }
    function next(client, op, args) {
        token = service.request(client,op,args)
        return check(token !== "", "admit "+stage)
    }
    function begin() {
        if (!check(!service.busy && !service.workerPresent && service.launches===0,"idle")) return
        if (!check(Reports.OwnerReports.knowledgeOutcome===null,"no startup report")) return
        stage=1
        if (!next("rules-reader","list",{})) return
        if (!check(service.request("soul-reader","list",{})==="","single flight")) return
        if (!check(!service.cancel("soul-reader",token),"wrong client refused")) return
    }
    Connections {
        target: host.service
        function onCompleted(client, requestId, receipt) {
            if (!host.check(requestId===host.token && !host.service.busy && !host.service.workerPresent && host.service.parameters===null && host.service.launchArgs.length===0,"settled and unloaded "+host.stage)) return
            if (!host.check(Reports.OwnerReports.knowledgeOutcome===receipt.status,"scalar report "+host.stage)) return
            const account=Reports.OwnerReports.readKnowledgeAccounting()
            if (!host.check(account && account.admitted===host.stage && account.settled===host.stage && account.launchAttempts===host.service.launches,"accounting report "+host.stage)) return
            const data=receipt.data
            switch(host.stage) {
            case 1:
                if (!host.check(client==="rules-reader" && receipt.status==="READY" && data.rows.length===1,"rules index")) return
                host.doc=data.rows[0]
                host.stage=2
                host.next("rules-reader","read",{id:host.doc.id,revision:host.doc.revision,blob:host.doc.blob})
                return
            case 2:
                if (!host.check(receipt.status==="READY" && data.body==="Fixture π\nmatch\n" && receipt.bytes===17,"exact body")) return
                host.stage=3
                host.next("rules-reader","search",{query:"match"})
                return
            case 3:
                if (!host.check(receipt.status==="READY" && data.search.results.length===1 && data.search.results[0].line===2,"search")) return
                host.stage=4
                host.next("rules-reader","assets",{})
                return
            case 4:
                if (!host.check(receipt.status==="READY" && data.rows.length===1,"asset index")) return
                host.asset=data.rows[0]
                host.stage=5
                host.next("rules-reader","asset",{id:host.asset.id,revision:host.asset.revision,blob:host.asset.blob})
                return
            case 5:
                if (!host.check(receipt.status==="READY" && data.asset.width===20 && data.asset.height===20,"asset")) return
                host.stage=6
                if (!host.next("soul-reader","list",{})) return
                host.check(host.service.cancel("soul-reader",host.token),"cancel before launch")
                return
            case 6:
                if (!host.check(receipt.status==="CANCELLED" && data===null && receipt.bytes===0 && host.service.launches===5,"prelaunch no data")) return
                host.stage=7
                host.next("rules-reader","read",{id:host.doc.id,revision:host.doc.revision,blob:"0".repeat(40)})
                return
            case 7:
                if (!host.check(receipt.status==="FAILED" && data===null && receipt.exitCode!==0,"wrong blob refused")) return
                host.stage=8
                host.next("soul-reader","list",{})
                return
            case 8:
                if (!host.check(receipt.status==="READY" && data.rows.length===1 && data.rows[0].id==="Meta-Apollo-Logos/README.md","soul isolated")) return
                host.stage=9
                host.next("rules-reader","search",{query:"slow"})
                return
            case 9:
                if (!host.check(receipt.status==="CANCELLED" && data===null && receipt.bytes===0,"active cancellation drained")) return
                host.stage=10
                host.next("rules-reader","search",{query:"timeout"})
                return
            case 10:
                if (!host.check(receipt.status==="TIMED_OUT" && data===null && receipt.bytes===0,"deadline drained")) return
                host.stage=11
                host.next("rules-reader","list",{})
                return
            case 11:
                if (!host.check(receipt.status==="READY" && host.service.launches===10 && host.service.settlements===11,"reuse after drain")) return
                console.warn("KNOWLEDGE_NATIVE_PASS checks="+host.checks)
                Qt.quit()
                return
            }
        }
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (host.stage===0) host.begin()
            if (host.stage===9 && host.service.workerPresent && host.service.requestState && !host.service.requestState.cancel)
                host.check(host.service.cancel("rules-reader",host.token),"cancel live worker")
        }
    }
    Timer { interval: 22000; repeat: false; running: true; onTriggered: { console.error("KNOWLEDGE_NATIVE_FAIL watchdog stage "+host.stage); Qt.exit(1) } }
}
'''
def blob(raw):
    return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()

with tempfile.TemporaryDirectory(prefix="knowledge-native-") as temp:
    base = Path(temp)
    source = base/"services/knowledge"
    shutil.copytree(ROOT/"services/knowledge", source)
    (base/"services/tomograph").mkdir()
    shutil.copyfile(ROOT/"services/tomograph/OwnerReports.qml",base/"services/tomograph/OwnerReports.qml")
    shutil.copyfile(ROOT/"services/tomograph/KnowledgeAccountingView.js",base/"services/tomograph/KnowledgeAccountingView.js")
    (base/"services/tomograph/qmldir").write_text("module qs.services.tomograph\nsingleton OwnerReports 1.0 OwnerReports.qml\n")
    env = os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory = base/key
        directory.mkdir(mode=0o700)
        env[key] = str(directory)
    env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", QS_DISABLE_FILE_WATCHER="1",
               WAYLAND_DISPLAY="", DISPLAY="")
    snapshot = Path(env["XDG_DATA_HOME"])/"quickshell/knowledge-snapshot"
    collections = []
    for repo, files in [
        ("Meta-Apollo-Logos-Syntagma",[
            ("AGENTS.md","Fixture π\nmatch\n".encode(),"document","shared-rules-source"),
            ("rail.svg",b'<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20"><path d="M 0 0 L 20 20" fill="none" stroke="#FFFFFF"/></svg>',"asset","presentation")]),
        ("Meta-Apollo-Logos",[("README.md",b"Excluded soul\n","document","family-philosophy-source")])]:
        rows = []
        for name, raw, kind, classification in files:
            target = snapshot/repo/name
            target.parent.mkdir(parents=True,exist_ok=True)
            target.write_bytes(raw)
            rows.append(dict(path=name,blob=blob(raw),kind=kind,classification=classification))
        collections.append(dict(repository="kudokudo1/"+repo,revision="a"*40,files=rows))
    (source/"manifest.json").write_text(json.dumps(dict(schema=1,kind="read-only-source-snapshot",collections=collections)))
    # Keep real helper for normal requests; fixture-only delay before real search
    # tests cancellation/deadline without adding a production fault-injection API.
    helper = source/"snapshot.py"
    original = helper.read_text()
    anchor = '    args = parser.parse_args()'
    assert original.count(anchor)==1
    helper.write_text(original.replace(anchor,anchor+'\n    if args.operation == "search" and args.query in ("slow", "timeout"):\n        import time\n        time.sleep(30)'))
    qml = base/"smoke.qml"
    qml.write_text(SCENE)
    result = subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,
                            text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=30)
    print("Quickshell return code:", result.returncode, flush=True)
    print(result.stdout,flush=True)
    expected = ("idle", "no startup report", "single flight", "wrong client refused", "rules index", "exact body",
                "search", "asset index", "asset", "cancel before launch", "prelaunch no data",
                "wrong blob refused", "soul isolated", "cancel live worker", "active cancellation drained",
                "deadline drained", "reuse after drain")
    markers = result.stdout.splitlines()
    missing = [step for step in expected if not any(line.rstrip().endswith("KNOWLEDGE_NATIVE_STEP "+step) for line in markers)]
    missing += [f"settled and unloaded {i}" for i in range(1,12)
                if not any(line.rstrip().endswith(f"KNOWLEDGE_NATIVE_STEP settled and unloaded {i}") for line in markers)]
    missing += [f"scalar report {i}" for i in range(1,12)
                if not any(line.rstrip().endswith(f"KNOWLEDGE_NATIVE_STEP scalar report {i}") for line in markers)]
    missing += [f"accounting report {i}" for i in range(1,12)
                if not any(line.rstrip().endswith(f"KNOWLEDGE_NATIVE_STEP accounting report {i}") for line in markers)]
    if missing:
        print("Missing witness steps:", missing, flush=True)
    if result.returncode or missing or "KNOWLEDGE_NATIVE_PASS" not in result.stdout or "KNOWLEDGE_NATIVE_FAIL" in result.stdout:
        raise SystemExit("Native knowledge execution witness failed")
