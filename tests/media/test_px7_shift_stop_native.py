#!/usr/bin/env python3
"""Disposable native recorder key entry, synthetic saved-take owner; no filesystem Trash."""
import os
from pathlib import Path
import shutil
import shlex
import wave
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix="px7-shift-stop-") as temp:
    scratch = Path(temp)
    for directory in ("components", "widgets", "assets", "services"):
        (scratch / directory).symlink_to(ROOT / directory, target_is_directory=True)
    shutil.copyfile(ROOT / "tests/media/Px7ShiftStopNative.qml", scratch / "shell.qml")
    home = scratch / "home"
    home.mkdir(mode=0o700)
    module = scratch / "Px7Proof"
    module.mkdir()
    (module / "qmldir").write_text("module Px7Proof\nplugin proof\n")
    source = module / "Probe.cpp"
    shutil.copyfile(ROOT / "tests/media/px7_shift_stop_probe.cpp", source)
    libexec = Path(subprocess.check_output(["pkg-config", "--variable=libexecdir", "Qt6Core"], text=True).strip())
    subprocess.run([str(libexec / "moc"), str(source), "-o", str(module / "Probe.moc")], check=True)
    flags = shlex.split(subprocess.check_output(["pkg-config", "--cflags", "--libs", "Qt6Test", "Qt6Quick", "Qt6Qml"], text=True))
    subprocess.run(["c++", "-fPIC", "-shared", str(source), "-o", str(module / "libproof.so"), *flags], check=True)
    for name in ("a.wav", "b.wav"):
        with wave.open(str(scratch/name), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(8000)
            w.writeframes(b"\x00\x00" * 800)
    env = {"PATH": os.environ["PATH"], "HOME": str(home), "XDG_RUNTIME_DIR": str(home),
           "XDG_CACHE_HOME": str(home), "XDG_CONFIG_HOME": str(home), "XDG_STATE_HOME": str(home),
           "XDG_DATA_HOME": str(home), "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software",
           "LANG": "C.UTF-8", "QML_IMPORT_PATH": temp,
           "PX7_TEST_A": (scratch/"a.wav").as_uri(), "PX7_TEST_B": (scratch/"b.wav").as_uri()}
    p = subprocess.run(["quickshell", "-p", temp, "--no-color", "--log-rules", "qml.debug=true"], cwd=scratch, env=env,
                       capture_output=True, text=True, timeout=20)
    logs = p.stdout + p.stderr
    print(logs)
    print('Native exit:', p.returncode)
    assert p.returncode == 0 and "PX7_SHIFT_STOP_NATIVE_PASS" in logs
    assert "PX7_SHIFT_STOP_NATIVE_FAIL" not in logs
