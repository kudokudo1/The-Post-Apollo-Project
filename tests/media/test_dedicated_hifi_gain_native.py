"""Native optional Hi-Fi volume witness. Run only inside a disposable namespace."""
from pathlib import Path
import os
import socket
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from dedicated_hifi_gain import (CONFIG_NAME, SOCKET_NAME, DedicatedHifiGain,
                                 HifiGainError, dedicated_config)


def refuse(action):
    try:
        action()
    except HifiGainError:
        return
    raise AssertionError("unowned/stale input unexpectedly accepted")


def start(root, target):
    root.mkdir(mode=0o700)
    (root / "music").mkdir()
    (root / "playlists").mkdir()
    path = root / CONFIG_NAME
    path.write_text(dedicated_config(root, target=target), encoding="utf-8")
    path.chmod(0o600)
    return subprocess.Popen(["/usr/bin/mpd", "--no-daemon", str(path)],
                            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL)


def wait_for_socket(root, process):
    for _ in range(100):
        if (root / SOCKET_NAME).is_socket():
            return
        if process.poll() is not None:
            break
        time.sleep(0.02)
    raise AssertionError("disposable MPD Unix socket did not start")


def run():
    if len(sys.argv) != 3 or sys.argv[1] != "--isolated-fixture":
        raise SystemExit("requires explicit disposable invocation")
    if os.path.exists("/dev/snd") or socket.if_nameindex() != [(1, "lo")]:
        raise SystemExit("requires namespace with no audio devices or external interfaces")
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    if runtime.parent != Path("/tmp") or not runtime.name.startswith("hifi-native."):
        raise SystemExit("requires the disposable project's private runtime")
    expected = runtime / "pipewire-0"
    if os.environ.get("PIPEWIRE_REMOTE") != "pipewire-0" or not expected.is_socket():
        raise SystemExit("requires a private PipeWire socket")
    target = sys.argv[2]
    with tempfile.TemporaryDirectory(dir=runtime) as temp:
        a_root, b_root = (Path(temp) / name for name in ("owned", "competing"))
        processes = []
        try:
            a = start(a_root, target)
            processes.append(a)
            b = start(b_root, target)
            processes.append(b)
            wait_for_socket(a_root, a)
            wait_for_socket(b_root, b)
            gain = DedicatedHifiGain(a_root, a, target=target)
            competing = DedicatedHifiGain(b_root, b, target=target)
            prior = gain.read()
            other_before = competing.read()
            assert gain.read() == prior and competing.read() == other_before
            refuse(lambda: gain.set_percent(True))
            refuse(lambda: gain.set_percent(101))
            desired = 35 if prior != 35 else 64
            assert gain.set_percent(desired) == desired
            assert gain.set_percent(desired) == desired
            assert competing.read() == other_before
            # Substitute a different real daemon at the expected socket path.
            # The genuine listener stays active, as does its process handle.
            a_socket = a_root / SOCKET_NAME
            b_socket = b_root / SOCKET_NAME
            displaced = a_root / "displaced.sock"
            a_socket.rename(displaced)
            b_socket.rename(a_socket)
            try:
                refuse(gain.read)
                refuse(lambda: gain.set_percent(9))
            finally:
                a_socket.rename(b_socket)
                displaced.rename(a_socket)
            assert competing.read() == other_before and gain.read() == desired
            a.terminate()
            a.wait(timeout=2)
            refuse(gain.read)
            refuse(lambda: gain.set_percent(71))
            print("HI_FI_GAIN_NATIVE_PASS")
        finally:
            for process in processes:
                if process.poll() is None:
                    process.terminate()
                    try:
                        process.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        process.kill()
                        process.wait()


if __name__ == "__main__":
    run()
