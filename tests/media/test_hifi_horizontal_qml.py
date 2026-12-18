#!/usr/bin/env python3
"""Mount the real Hi-Fi slider adapters in private Qt offscreen.

The fake MPRIS owner records seek only; owned gain is not connected to audio.
The QTest plugin can deliver events only into its own offscreen QQuickWindow.
"""
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

def main():
    with tempfile.TemporaryDirectory(prefix="hifi-qtest-native-") as temp:
        scratch = Path(temp)
        home = scratch / "home"
        home.mkdir(mode=0o700)
        module = scratch / "HifiProof"
        module.mkdir()
        (module / "qmldir").write_text("module HifiProof\nplugin proof\n", encoding="utf-8")
        source = module / "Probe.cpp"
        shutil.copyfile(HERE / "hifi_horizontal_probe.cpp", source)
        libexec = Path(subprocess.check_output(
            ["pkg-config", "--variable=libexecdir", "Qt6Core"], text=True).strip())
        subprocess.run([str(libexec / "moc"), str(source), "-o",
                        str(module / "Probe.moc")], check=True)
        flags = shlex.split(subprocess.check_output(
            ["pkg-config", "--cflags", "--libs", "Qt6Test", "Qt6Quick", "Qt6Qml"], text=True))
        subprocess.run(["c++", "-fPIC", "-shared", str(source), "-o",
                        str(module / "libproof.so"), *flags], check=True)
        for directory in ("components", "widgets", "assets", "services"):
            (scratch / directory).symlink_to(ROOT / directory, target_is_directory=True)
        shutil.copyfile(HERE / "MediaDeckHorizontalSliderNative.qml", scratch / "shell.qml")
        env = {"PATH": os.environ["PATH"], "HOME": str(home), "XDG_RUNTIME_DIR": str(home),
               "XDG_CACHE_HOME": str(home), "XDG_CONFIG_HOME": str(home),
               "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software",
               "QML_IMPORT_PATH": temp, "LANG": "C.UTF-8", "HIFI_INSET_PIXELS":temp}
        proc = subprocess.run(["quickshell", "-p", temp], env=env, cwd=scratch,
                              capture_output=True, text=True, timeout=20)
        logs = proc.stdout + proc.stderr
        print(logs)
        assert proc.returncode == 0 and "HIFI_HORIZONTAL_NATIVE_PASS" in logs
        assert "HIFI_HORIZONTAL_FAIL" not in logs
        if os.environ.get("HIFI_INSET_PIXEL_TEST") == "1":
            from PIL import Image
            before = Image.open(scratch / "before.png").convert("RGB")
            after = Image.open(scratch / "after.png").convert("RGB")
            assert before.size == after.size == (550,400)
            # Only these two control faces opted in between captures.
            changed = sum(before.getpixel((x,y)) != after.getpixel((x,y))
                          for y in range(45,82) for x in range(30,420))
            assert changed > 100, changed
            assert before.crop((445,25,505,350)).tobytes() == after.crop((445,25,505,350)).tobytes()
            cyan = sum(g > r + 14 and b > r + 14 for r,g,b in after.crop((32,48,418,77)).getdata())
            assert cyan > 35, cyan
            print(f"HIFI_INSET_PIXELS_PASS changed={changed} cyan={cyan}")


if __name__ == "__main__":
    main()
