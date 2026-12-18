#!/usr/bin/env python3
"""Render and drive the shared grip palette with isolated Qt input."""
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile


def main():
    here = Path(__file__).resolve().parent
    root = here.parents[1]
    with tempfile.TemporaryDirectory(prefix="post-apollo-grip-") as tmp:
        scratch = Path(tmp)
        plugin = scratch / "GripTest"
        plugin.mkdir()
        (plugin / "qmldir").write_text("module GripTest\nplugin proof\n")
        source = plugin / "Probe.cpp"
        shutil.copyfile(here / "shared_grip_probe.cpp", source)
        libexec = Path(subprocess.check_output(
            ["pkg-config", "--variable=libexecdir", "Qt6Core"], text=True).strip())
        subprocess.run([str(libexec / "moc"), str(source), "-o",
                        str(plugin / "Probe.moc")], check=True)
        flags = shlex.split(subprocess.check_output(
            ["pkg-config", "--cflags", "--libs", "Qt6Test", "Qt6Quick", "Qt6Qml"], text=True))
        subprocess.run(["c++", "-fPIC", "-shared", str(source), "-o",
                        str(plugin / "libproof.so"), *flags], check=True)
        for name in ("components", "services", "widgets", "assets"):
            (scratch / name).symlink_to(root / name, target_is_directory=True)
        shutil.copyfile(here / "fixtures/SharedGripColorsNative.qml", scratch / "shell.qml")
        proc = subprocess.run(["qs", "-v", "-p", str(scratch)], timeout=18,
            capture_output=True, text=True, env={
                "PATH": os.environ["PATH"], "HOME": tmp, "XDG_RUNTIME_DIR": tmp,
                "XDG_CACHE_HOME": tmp, "QML_IMPORT_PATH": tmp, "LANG": "C.UTF-8",
                "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software",
            })
        logs = proc.stdout + proc.stderr
        print(logs)
        assert proc.returncode == 0 and "SHARED_GRIP_COLORS_PASS" in logs


if __name__ == "__main__":
    main()
