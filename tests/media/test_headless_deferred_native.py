"""Mounted Quickshell fixture: disposable CLI only; no player, socket, or audio."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
FAKE = r'''import fcntl, json, os, pathlib, time, sys
dir=pathlib.Path(os.environ["PA_DEFERRED_DATA"])
lock=(dir/"lock").open("w")
fcntl.flock(lock,fcntl.LOCK_EX | fcntl.LOCK_NB)
journal=dir/"calls"
args=sys.argv[1:]
trial=os.environ["PA_DEFERRED_TEST"]
actions=("snapshot","select","load","play","stop")
op=next(a for a in args if a in actions)
old=[json.loads(x) for x in journal.read_text().splitlines()] if journal.exists() else []
with journal.open("a") as out: out.write(json.dumps([op,args])+"\n")
attempt=sum(x[0]==op for x in old)+1
epoch="f"*32
stage="c"*32
ref={"source":"radio-browser","kind":"station","id":"station-A"}
session={"observed": True, "state": "stop"}
entry={"ref":ref,"queueId":"20"}
if trial in ("stage", "stage-peer", "shared-stage"):
    entry.update({"stageId":stage,"queueId":None})
generation=7
ok=True
error=None
if op=="snapshot":
    time.sleep(.16)
    if trial=="bad" and attempt==2:
        print("incomplete"); sys.exit(2)
    if trial=="stale" and attempt==2: generation+=1
    if trial=="stale-play" and attempt==2: entry["queueId"]="21"
    result={"ownerEpoch":epoch,"generation":generation,"session":session,"loaded":entry}
else:
    time.sleep(.05)
    if op=="select": result={"selection":ref}
    elif op=="load": result={"loaded":entry,"commandIssued": True,"session":session}
    elif op=="play": result={"commandIssued": True,"session":session}
    else: result={}
    generation+=1
    if trial=="receiver-refused":
        ok=False; error={"code":"STALE_CONTROLLER","reason":"test"}; result=None
print(json.dumps({"version":1,"ownerEpoch":epoch,"generation":generation,"ok":ok,"result":result,"error":error}))
sys.exit(0 if ok else 1)
'''


class DeferredNative(unittest.TestCase):
    @unittest.skipUnless(shutil.which("qs"), "requires native Quickshell")
    def test_mounted_process_and_qml_contract(self):
        mutations = {"select": "select", "load": "load", "active-load": "load", "play": "play",
                     "stage": "play", "receiver-refused": "load"}
        scenarios = (*mutations, "stale", "stale-play", "switch", "selection", "close", "route",
                     "stop", "bad", "legacy", "stage-peer", "shared-stage")
        for scenario in scenarios:
            with self.subTest(scenario=scenario), tempfile.TemporaryDirectory(prefix="mq-") as temp:
                d = Path(temp)
                for rel in ("services/media", "scripts/media", "components", "runtime", "home", "data", "cache", "state"):
                    (d / rel).mkdir(mode=0o700, parents=True, exist_ok=True)
                shutil.copy2(ROOT / "services/media/HeadlessMediaController.qml", d / "services/media")
                # The mounted controller imports this shared production artwork helper.
                shutil.copy2(ROOT / "components/MediaFormatArtwork.js", d / "components")
                shutil.copy2(ROOT / "tests/media/fixtures/HeadlessMediaDeferredNative.qml", d / "shell.qml")
                (d / "scripts/media/media_controller_cli.py").write_text(FAKE)
                env = dict(os.environ, HOME=str(d/"home"), XDG_RUNTIME_DIR=str(d/"runtime"),
                           XDG_CONFIG_HOME=str(d/"home"), XDG_DATA_HOME=str(d/"data"),
                           XDG_CACHE_HOME=str(d/"cache"), XDG_STATE_HOME=str(d/"state"),
                           QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                           PA_DEFERRED_TEST=scenario, PA_DEFERRED_DATA=str(d),
                           DISPLAY="", WAYLAND_DISPLAY="")
                run = subprocess.run(["qs", "--no-color", "-p", str(d/"shell.qml")], env=env,
                                     text=True, capture_output=True, timeout=10, check=False)
                combined = run.stderr + run.stdout
                self.assertEqual(run.returncode, 0, combined)
                self.assertIn("DEFERRED_NATIVE_PASS", combined)
                calls = [json.loads(row) for row in (d/"calls").read_text().splitlines()]
                want = ["snapshot", "snapshot"] + ([mutations[scenario]] if scenario in mutations else [])
                self.assertEqual([row[0] for row in calls], want)
                if scenario in mutations:
                    args = calls[-1][1]
                    self.assertNotIn("--autoplay", args)
                    self.assertEqual(args[args.index("--expect-owner-epoch")+1], "f"*32)
                    self.assertEqual(args[args.index("--expect-generation")+1], "7")
                    if scenario == "play":
                        self.assertEqual(args[args.index("--expect-queue-id")+1], "20")
                        self.assertIn("--expect-media-id=station-A", args)
                    if scenario == "stage":
                        self.assertNotIn("--expect-queue-id", args)
                        self.assertEqual(args[args.index("--expect-stage-id")+1], "c"*32)
                        self.assertIn("--expect-media-id=station-A", args)
                    if scenario == "load":
                        self.assertEqual(args[args.index("--uri")+1], "station-A")


if __name__ == "__main__":
    unittest.main()
