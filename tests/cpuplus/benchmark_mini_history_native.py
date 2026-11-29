"""Isolated native history benchmark: no real process probes or widget rendering."""
from pathlib import Path
import json
import math
import os
import shutil
import statistics
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_CPU_KILL_SMOKE") != "CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable benchmark only")
modes = ("legacy-hidden", "legacy-visible", "ring-visible")
results = {mode: [] for mode in modes}
with tempfile.TemporaryDirectory(prefix="mini-history-bench-") as tmp:
    base = Path(tmp)
    scene = base / "scene"
    scene.mkdir()
    # Use actual source components, but never load the full shell.
    for name in ("services", "components", "assets"):
        shutil.copytree(ROOT / name, scene / name)
    shutil.copy2(ROOT / "tests/cpuplus/fixtures/MiniHistoryBenchmarkNative.qml", scene / "smoke.qml")
    for trial in range(3):
        for offset in range(3):
            mode = modes[(trial + offset) % 3]
            env = os.environ.copy()
            run = base / f"{trial}-{mode}"
            run.mkdir()
            for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME",
                        "XDG_DATA_HOME", "XDG_RUNTIME_DIR"):
                directory = run / key
                directory.mkdir(mode=0o700)
                env[key] = str(directory)
            env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                       LIBGL_ALWAYS_SOFTWARE="1", QS_DISABLE_FILE_WATCHER="1",
                       WAYLAND_DISPLAY="", DISPLAY="", POST_APOLLO_HISTORY_BENCH_MODE=mode)
            proc = subprocess.run(["qs", "-p", str(scene / "smoke.qml"), "--no-color"],
                                  cwd=scene, env=env, text=True, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, timeout=45, check=False)
            marker = "MINI_HISTORY_BENCH_RESULT "
            lines = [line.split(marker, 1)[1] for line in proc.stdout.splitlines() if marker in line]
            if proc.returncode or len(lines) != 1 or "MINI_HISTORY_BENCH_FAIL" in proc.stdout:
                print(proc.stdout)
                raise SystemExit(f"Native benchmark failed: {mode}")
            result = json.loads(lines[0])
            if result["mode"] != mode or result["count"] != 600 or result["rounds"] != 80:
                raise SystemExit("Invalid benchmark result")
            results[mode].append(result)
        hidden, visible, ring = (results[mode][-1] for mode in modes)
        def same(a, b):
            return len(a) == len(b) == 48 and all(
                math.isclose(x, y, rel_tol=1e-9, abs_tol=1e-9) for x, y in zip(a, b))
        for other in (hidden, ring):
            for key, values in visible["histories"].items():
                if not same(values, other["histories"][key]):
                    raise SystemExit(f"History parity failed: {key}")
            if not same(visible["favorite"], other["favorite"]):
                raise SystemExit("Favorite parity failed")
        for key in ("scoreSum", "checksum"):
            if not math.isclose(visible[key], ring[key], rel_tol=1e-9, abs_tol=1e-9):
                raise SystemExit(f"Visible read parity failed: {key}")
print(json.dumps({"scope": "native QML isolated history, not desktop",
                  "parity": "PASS", "results": {
                      mode: {key: [r[key] for r in rows] for key in ("writeMs", "readMs")}
                      | {"medianWriteMs": statistics.median(r["writeMs"] for r in rows),
                         "medianReadMs": statistics.median(r["readMs"] for r in rows)}
                      for mode, rows in results.items()}}, indent=2))
