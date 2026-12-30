#!/usr/bin/env python3
"""Real shared service, private Quickshell and deliberately disconnected audio."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_SOUND_FEEDBACK_PROOF") != "CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only; never use a running desktop audio session.")
with tempfile.TemporaryDirectory(prefix="semantic-sound-native-") as temp:
    scratch=Path(temp)
    for name in ("services","assets","components"):
        (scratch/name).symlink_to(ROOT/name,target_is_directory=True)
    shutil.copyfile(ROOT/"tests/components/EventEffectSoundNative.qml",scratch/"shell.qml")
    home=scratch/"home";home.mkdir(mode=0o700)
    # Never use the user's audio server or hardware as a test sink.
    alsa=scratch/"alsa.conf"
    alsa.write_text("pcm.!default { type null }\n")
    env={"PATH":os.environ["PATH"],"HOME":str(home),"XDG_RUNTIME_DIR":str(home),
         "XDG_CACHE_HOME":str(home),"XDG_CONFIG_HOME":str(home),"XDG_DATA_HOME":str(home),
         "XDG_STATE_HOME":str(home),"QT_QPA_PLATFORM":"offscreen","QT_QUICK_BACKEND":"software",
         "PIPEWIRE_RUNTIME_DIR":str(home),"PIPEWIRE_REMOTE":"absent-h7-proof",
         "PULSE_SERVER":"unix:"+str(scratch/"absent-pulse"),"PULSE_RUNTIME_PATH":str(home),
         "ALSA_CONFIG_PATH":str(alsa),"LANG":"C.UTF-8"}
    p=subprocess.run(["quickshell","-p",temp,"--no-color"],cwd=scratch,env=env,
                     capture_output=True,text=True,timeout=10)
    log=p.stdout+p.stderr
    print(log)
    assert p.returncode==0 and "EVENT_EFFECT_SOUND_NATIVE_PASS" in log
    assert "EVENT_EFFECT_SOUND_NATIVE_FAIL" not in log
