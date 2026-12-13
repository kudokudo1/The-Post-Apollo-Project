#!/usr/bin/env python3
"""Explicit local Piper READ adapter. No download, network, text argv or audio file."""
import ctypes
import io
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import wave

MAX_TEXT_BYTES = 262144
MAX_AUDIO_BYTES = 32 * 1024 * 1024
UNAVAILABLE = 69

def parent_guard(expected):
    # Linux: even forced termination of the owner must terminate playback.
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(1, signal.SIGKILL, 0, 0, 0) != 0 or os.getppid() != expected:
        raise RuntimeError("parent guard unavailable")

def stop_handler(_signum, _frame):
    raise SystemExit(143)

def play_chunk(chunk, player):
    pcm = chunk.audio_int16_bytes
    if not pcm or len(pcm) > MAX_AUDIO_BYTES:
        raise ValueError("invalid audio chunk")
    with io.BytesIO() as output:
        with wave.open(output, "wb") as wav:
            wav.setnchannels(chunk.sample_channels)
            wav.setsampwidth(chunk.sample_width)
            wav.setframerate(chunk.sample_rate)
            wav.writeframes(pcm)
        data = output.getvalue()
    fd = os.memfd_create("hypervoice-audio", os.MFD_CLOEXEC)
    child = None
    # Do not allow a termination signal between spawn and acquiring child custody.
    old_mask = signal.pthread_sigmask(signal.SIG_BLOCK, {signal.SIGTERM, signal.SIGINT})
    try:
        with os.fdopen(os.dup(fd), "wb") as stream:
            stream.write(data)
        os.lseek(fd, 0, os.SEEK_SET)
        child = subprocess.Popen(
            [sys.executable, str(Path(__file__).resolve()), "--play",
             str(os.getpid()), player, str(fd)],
            pass_fds=(fd,), stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        signal.pthread_sigmask(signal.SIG_SETMASK, old_mask)
        if child.wait(timeout=300) != 0:
            raise RuntimeError("playback failed")
    finally:
        signal.pthread_sigmask(signal.SIG_BLOCK, {signal.SIGTERM, signal.SIGINT})
        try:
            if child is not None and child.poll() is None:
                child.terminate()
                try:
                    child.wait(timeout=0.5)
                except subprocess.TimeoutExpired:
                    child.kill()
                    child.wait()
        finally:
            os.close(fd)
            signal.pthread_sigmask(signal.SIG_SETMASK, old_mask)

def segments(text):
    # Bound each inference input. Prefer whitespace; never silently discard text.
    while text:
        end = min(500, len(text))
        if end < len(text):
            split = max(text.rfind(" ", 0, end), text.rfind("\n", 0, end))
            if split > 0:
                end = split + 1
        part, text = text[:end], text[end:]
        if part.strip():
            yield part

def worker(model, player):
    try:
        from piper_tts import PiperVoice, SynthesisConfig
    except ImportError:
        return UNAVAILABLE
    text = sys.stdin.buffer.read(MAX_TEXT_BYTES + 1)
    if len(text) > MAX_TEXT_BYTES:
        return 65
    text = text.decode("utf-8")
    if not text.strip() or "\x00" in text or len(text) > 65536:
        return 65
    voice = PiperVoice.load(str(model), use_cuda=False)
    config = SynthesisConfig(speaker_id=0)
    played = False
    for part in segments(text):
        for chunk in voice.synthesize(part, syn_config=config):
            play_chunk(chunk, player)
            played = True
    return 0 if played else 65

def main():
    if len(sys.argv) == 5 and sys.argv[1] == "--play":
        parent_guard(int(sys.argv[2]))
        signal.pthread_sigmask(signal.SIG_UNBLOCK, {signal.SIGTERM, signal.SIGINT})
        os.execv(sys.argv[3], [sys.argv[3], "/proc/self/fd/" + sys.argv[4]])
    signal.signal(signal.SIGTERM, stop_handler)
    signal.signal(signal.SIGINT, stop_handler)
    lab = Path.home() / ".local/share/cherry-lab"
    model = lab / "fortune-en-multi.onnx"
    python = lab / ".venv/bin/python"
    player = shutil.which("pw-play")
    if not (player and python.is_file() and os.access(python, os.X_OK)
            and model.is_file() and Path(str(model) + ".json").is_file()):
        return UNAVAILABLE
    if sys.argv[1:] == []:
        os.execv(str(python), [str(python), str(Path(__file__).resolve()), "--worker"])
    if sys.argv[1:] != ["--worker"]:
        return 64
    return worker(model, player)

if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:
        # Never echo private input, model exceptions, or audio bytes.
        sys.exit(70)
