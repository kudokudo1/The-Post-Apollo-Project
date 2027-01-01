"""Bounded transfer protocol proof with synthetic files and no device or network."""
import hashlib
import json
import os
from pathlib import Path
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "scripts/media"
HELPER = SCRIPTS / "credenza_optical_usb.py"


def message(process, expected):
    # Read only this record from the file descriptor. Buffered readline
    # can consume STAGED while reading RECEIVING, leaving the next select
    # blocked until the helper's commit deadline expires.
    deadline = time.monotonic() + 6
    line = bytearray()
    while not line.endswith(b"\n"):
        assert select.select([process.stdout], [], [], max(0, deadline - time.monotonic()))[0], expected
        byte = os.read(process.stdout.fileno(), 1)
        assert byte, process.poll()
        line.extend(byte)
    result = json.loads(line)
    assert result["state"] == expected, result
    return result


def command(process, line):
    process.stdin.write((line + "\n").encode())
    process.stdin.flush()


def pin(path):
    s = path.stat()
    seconds, nanos = divmod(s.st_mtime_ns, 10**9)
    return str(s.st_size), f"{seconds}.{nanos:09}0", str(s.st_dev), str(s.st_ino)


def worker(env, source, token, meta=None):
    return subprocess.Popen([sys.executable, "-B", str(HELPER), str(source), str(source.parent),
                             *(meta or pin(source)), str(token)], env=env,
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE)


def finish(process, code=0):
    assert process.wait(6) == code


def entries(runtime):
    return list(runtime.glob("post-apollo-optical-usb-*"))


def main():
    with tempfile.TemporaryDirectory(prefix="shelf-optical-usb-proof-") as temporary:
        root = Path(temporary)
        home, runtime = root/"home", root/"private-receiver"
        media_1,media_2 = home/"Music", home/"Videos"
        for folder in (home, runtime, media_1, media_2):
            folder.mkdir(mode=0o700)
        env = dict(os.environ, HOME=str(home), XDG_RUNTIME_DIR=str(runtime))
        mp4 = root/"fixture.mp4"
        subprocess.run(["/usr/bin/ffmpeg","-loglevel","error","-f","lavfi","-i","color=c=purple:s=32x32:r=10:d=0.3",
                        "-an","-c:v","mpeg4",str(mp4)],check=True,timeout=8)
        source = media_1/"Synthetic clip.mp4"
        other = media_2/source.name
        shutil.copyfile(mp4,source)
        shutil.copyfile(mp4,other)
        original = mp4.read_bytes()
        jobs = []
        try:
            job = worker(env,source,1); jobs.append(job)
            message(job,"receiving"); message(job,"staged")
            assert not list(runtime.glob("*/received.mp4"))
            assert len(list(runtime.glob("*/receiver.partial"))) == 1
            command(job,"commit 1")
            completed = message(job,"received")
            received = Path(completed["receipt"]["path"])
            assert completed["sourceName"] == source.name and received.read_bytes() == original
            assert completed["sha256"] == hashlib.sha256(original).hexdigest()
            assert source.read_bytes() == original and other.read_bytes() == original
            verifier = subprocess.run([sys.executable,"-B",str(SCRIPTS/"hifi_choose_video.py"),"--verify",
                str(received),completed["receipt"]["identity"]],env=env,capture_output=True,check=True,timeout=6)
            assert json.loads(verifier.stdout)["fileSizeBytes"] == len(original)

            another = worker(env,other,2); jobs.append(another)
            message(another,"receiving"); message(another,"staged")
            command(another,"commit 2")
            second = Path(message(another,"received")["receipt"]["path"])
            assert second != received and second.read_bytes() == received.read_bytes()
            command(another,"clear 2");finish(another)
            assert not second.exists() and received.exists()
            command(job,"clear 1");finish(job)
            assert not entries(runtime)

            cancelled=worker(env,source,3);jobs.append(cancelled)
            message(cancelled,"receiving");message(cancelled,"staged")
            command(cancelled,"cancel");finish(cancelled)
            assert not entries(runtime)
            stale=worker(env,source,4);jobs.append(stale)
            message(stale,"receiving");message(stale,"staged")
            stale_meta=pin(source)
            replacement=media_1/"replacement.mp4"
            shutil.copy2(source,replacement)
            replacement.replace(source)  # Same bytes and timestamp, different inode.
            command(stale,"commit 4")
            assert message(stale,"failed")["reason"]=="SOURCE CHANGED"
            finish(stale,1);assert not entries(runtime)
            rejected=worker(env,source,5,stale_meta);jobs.append(rejected)
            assert message(rejected,"failed")["reason"]=="SELECTED MP4 CHANGED"
            finish(rejected,1);assert not entries(runtime)

            linked=media_2/"Not ordinary.mp4"
            linked.symlink_to(source)
            bad=worker(env,linked,6);jobs.append(bad)
            message(bad,"failed");finish(bad,1);assert not entries(runtime)
            too_big=media_2/"Oversized.mp4"
            with too_big.open("wb") as f:
                f.truncate(256*1024*1024+1)
            bad=worker(env,too_big,7);jobs.append(bad)
            message(bad,"failed");finish(bad,1);assert not entries(runtime)
            unsafe=worker(env,other,8);jobs.append(unsafe)
            message(unsafe,"receiving");message(unsafe,"staged")
            command(unsafe,"commit 9")
            assert "INTENT CHANGED" in message(unsafe,"failed")["reason"]
            finish(unsafe,1);assert not entries(runtime)

            gone=worker(env,other,9);jobs.append(gone)
            message(gone,"receiving");message(gone,"staged")
            gone.send_signal(signal.SIGTERM);finish(gone)
            assert not entries(runtime)
        finally:
            for job in jobs:
                if job.poll() is None:
                    job.terminate()
                    job.wait(6)
    print("SHELF_OPTICAL_USB_RECEIPT_PASS")


if __name__ == "__main__":
    main()
