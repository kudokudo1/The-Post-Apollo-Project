#!/usr/bin/env python3
"""Run the actual available ATRAC encoder on synthetic PCM, never on PipeWire."""
import contextlib
import io
import json
import os
from pathlib import Path
import signal
import struct
import stat
from types import SimpleNamespace
import subprocess
import sys
import tempfile
import threading
import time
from unittest.mock import patch
from urllib.parse import unquote, urlsplit
import wave

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/audio"))
import hifi_record_take as take


def test(encoder, intent=b"stop\n", *, mode="atrac1", fault=None):
    real_popen = subprocess.Popen
    timeline = []
    verified = []
    launched_encoder = threading.Event()

    def popen(argv, **kwargs):
        timeline.append(argv[0])
        if argv[0] == "/usr/bin/pw-cat":
            return real_popen([sys.executable, "-c",
                               "import os,time\nwhile True: os.write(1,b'\\x00\\x20\\x00\\x10'*960);time.sleep(.02)"],
                              **kwargs)
        if argv[0] == encoder:
            launched_encoder.set()
            if fault == "encoder-failed":
                return real_popen(["/usr/bin/false"], **kwargs)
            if fault == "cancel-encoding":
                return real_popen(["/usr/bin/sleep", "10"], **kwargs)
        return real_popen(argv, **kwargs)

    def linked(*_args, **_kwargs):
        verified.append(True)
        return fault != "route-lost" or len(verified) == 1

    def button(fd):
        time.sleep(.23)
        os.write(fd, intent)
        if fault == "cancel-encoding" and launched_encoder.wait(timeout=4):
            os.kill(os.getpid(), signal.SIGTERM)
        os.close(fd)

    with tempfile.TemporaryDirectory() as directory:
        folder = Path(directory) / "takes"
        rfd, wfd = os.pipe()
        output = io.StringIO()
        signals = [signal.getsignal(s) for s in (signal.SIGINT, signal.SIGTERM)]
        sender = threading.Thread(target=button, args=(wfd,))
        try:
            with os.fdopen(rfd) as control, contextlib.redirect_stdout(output), (
                patch.object(sys, "stdin", control)
            ), patch.object(sys, "argv", ["test", "--serial", "11", "--directory", str(folder)]
                            + (["--format", mode] if mode else [])), (
                patch.object(take, "atrac_encoder_path", return_value=None if fault == "missing-encoder" else encoder)
            ), patch.object(take, "nodes", return_value=[]), (
                patch.object(take, "exact_playback", return_value=7)
            ), patch.object(take, "linked", side_effect=linked), (
                patch.object(subprocess, "Popen", side_effect=popen)
            ):
                if fault != "missing-encoder":
                    sender.start()
                code = take.main()
                if fault == "missing-encoder":
                    os.close(wfd)
        finally:
            if sender.ident is not None:
                sender.join()
            for signum, handler in zip((signal.SIGINT, signal.SIGTERM), signals):
                signal.signal(signum, handler)
        event = [json.loads(row) for row in output.getvalue().splitlines()][-1]
        if fault == "missing-encoder":
            assert not timeline and not folder.exists()
            assert event["reason"] == "ATRAC1 ENCODER NOT AVAILABLE"
            return code, event["state"]
        assert timeline.count("/usr/bin/pw-cat") == 1
        assert not list(folder.glob(".take-*")), "Temporary files leaked"
        if event["state"] != "saved":
            assert not list(folder.iterdir()), "Failed capture published a file"
            return code, event["state"]
        file = Path(unquote(urlsplit(event["take"]).path))
        assert list(folder.iterdir()) == [file] and file.stat().st_mode & 0o077 == 0
        if mode == "atrac1":
            assert file.suffix == ".aea" and event["codec"] == "atrac1" and event["format"] == "aea"
            assert event["path"] == str(file)
            assert event["identity"] == take.take_identity(file.stat())
            assert timeline.count(encoder) == 1 and len(verified) >= 2
            probe = json.loads(subprocess.check_output(
                ["/usr/bin/ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", str(file)]))
            [audio] = probe["streams"]
            assert (probe["format"]["format_name"], audio["codec_name"], audio["sample_rate"], audio["channels"]) == (
                "aea", "atrac1", "44100", 2)
            assert abs(float(probe["format"]["duration"]) - event["seconds"]) < .10
            decoded = subprocess.check_output(["/usr/bin/ffmpeg", "-v", "error", "-i", str(file),
                                               "-c:a", "pcm_s16le", "-f", "s16le", "-"])
            assert abs(len(decoded) / (44100 * 4) - event["seconds"]) < .10
            assert max(abs(s[0]) for s in struct.iter_unpack("<h", decoded)) > 100
            assert take.recent_takes(folder) == ([], {})
        else:
            assert encoder not in timeline and "format" not in event
            with wave.open(str(file), "rb") as raw:
                assert (raw.getframerate(), raw.getnchannels()) == (48000, 2)
            assert take.recent_takes(folder)[0] == [file.as_uri()]
        return code, event["state"]



def test_trusted_encoder_paths():
    """Mock only filesystem metadata; real PCM test still invokes the supplied binary."""
    system = take.ATRAC_ENCODER
    local = take.ATRAC_LOCAL_ENCODER
    actual = "/var/usrlocal/bin/atracdenc"
    regular = SimpleNamespace(st_mode=stat.S_IFREG | 0o755, st_uid=0)
    directory = SimpleNamespace(st_mode=stat.S_IFDIR | 0o755, st_uid=0)
    link = SimpleNamespace(st_mode=stat.S_IFLNK | 0o777, st_uid=0)
    files = {system: regular, local: regular}
    parents = {"/usr/local": link}
    targets = {}
    executable = {system, local}

    def lstat(path):
        name = str(path)
        if name in (system, local):
            if name not in files:
                raise FileNotFoundError(name)
            return files[name]
        return parents.get(name, directory)

    def follow(path):
        return targets.get(str(path), directory)

    with patch.object(take.os, "lstat", side_effect=lstat), \
            patch.object(take.os, "stat", side_effect=follow), \
            patch.object(take.os.path, "realpath", side_effect=lambda path, **_: actual if path == local else path), \
            patch.object(take.os, "access", side_effect=lambda path, _: path in executable):
        assert take.atrac_encoder_path() == system
        del files[system]
        assert take.atrac_encoder_path() == local
        for bad in (
            SimpleNamespace(st_mode=stat.S_IFREG | 0o775, st_uid=0),
            SimpleNamespace(st_mode=stat.S_IFREG | 0o757, st_uid=0),
            SimpleNamespace(st_mode=stat.S_IFREG | 0o4755, st_uid=0),
            SimpleNamespace(st_mode=stat.S_IFREG | 0o555, st_uid=1000),
            SimpleNamespace(st_mode=stat.S_IFLNK | 0o777, st_uid=0),
        ):
            files[local] = bad
            assert take.atrac_encoder_path() is None
        files[local] = regular
        executable.remove(local)
        assert take.atrac_encoder_path() is None
        executable.add(local)
        targets["/var/usrlocal/bin"] = SimpleNamespace(st_mode=stat.S_IFDIR | 0o777, st_uid=0)
        assert take.atrac_encoder_path() is None
        targets.clear()
        parents["/usr/local"] = SimpleNamespace(st_mode=stat.S_IFLNK | 0o777, st_uid=1000)
        assert take.atrac_encoder_path() is None
        parents["/usr/local"] = link
        assert take.atrac_encoder_path() == local

if __name__ == "__main__":
    test_trusted_encoder_paths()
    encoder = str(Path(sys.argv[1]).resolve()) if len(sys.argv) == 2 else take.atrac_encoder_path()
    if not encoder or not os.access(encoder, os.X_OK):
        raise SystemExit("Supply an existing atracdenc executable; the test does not install one.")
    assert test(encoder) == (0, "saved")
    assert test(encoder, mode=None) == (0, "saved")
    assert test(encoder, b"cancel\n") == (0, "cancelled")
    assert test(encoder, b"") == (0, "cancelled")
    assert test(encoder, fault="route-lost") == (1, "error")
    assert test(encoder, fault="missing-encoder") == (1, "error")
    assert test(encoder, fault="encoder-failed") == (1, "error")
    assert test(encoder, fault="cancel-encoding") == (0, "cancelled")
    print("PASS: actual ATRAC1/AeA decode, WAV default, exact link, cancel/EOF/SIGTERM, dependency and encoder failure")
