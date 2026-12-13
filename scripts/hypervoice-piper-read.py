#!/usr/bin/env python3
"""Explicit local Piper READ adapter. No download, network, text argv or audio file."""
import ctypes
import io
import json
import select
import time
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

def load_voice(model):
    try:
        from piper_tts import PiperVoice, SynthesisConfig
    except ImportError:
        return None
    return PiperVoice.load(str(model), use_cuda=False), SynthesisConfig(speaker_id=0)

def decode_text(text):
    if len(text) > MAX_TEXT_BYTES:
        raise ValueError("input size")
    text = text.decode("utf-8")
    if not text.strip() or "\x00" in text or len(text) > 65536:
        raise ValueError("invalid input")
    return text

def speak_text(text, voice, config, player):
    played = False
    for part in segments(text):
        for chunk in voice.synthesize(part, syn_config=config):
            play_chunk(chunk, player)
            played = True
    return 0 if played else 65

def worker(model, player):
    try:
        text = decode_text(sys.stdin.buffer.read(MAX_TEXT_BYTES + 1))
    except (ValueError, UnicodeError):
        return 65
    loaded = load_voice(model)
    if loaded is None:
        return UNAVAILABLE
    return speak_text(text, *loaded, player)

# Private stdin/stdout protocol: one outstanding READ, monotonic request IDs.
# No transcript or audio is ever returned on this control channel.
MAX_FRAME = MAX_TEXT_BYTES * 6 + 128
IDLE_SECONDS = 120
MAX_REQUESTS = 256

def read_frame(fd, pending, deadline):
    while True:
        split = pending.find(b"\n")
        if split >= 0:
            frame = bytes(pending[:split])
            del pending[:split + 1]
            return frame
        if len(pending) > MAX_FRAME:
            raise ValueError("frame too large")
        remaining = deadline - time.monotonic()
        if remaining <= 0 or not select.select([fd], [], [], remaining)[0]:
            return None
        data = os.read(fd, min(4096, MAX_FRAME + 1 - len(pending)))
        if not data:
            return None
        pending.extend(data)

def emit(event, seq):
    print(json.dumps({"event": event, "seq": seq}, separators=(",", ":")), flush=True)

def parse_frame(frame, expected):
    if len(frame) > MAX_FRAME:
        raise ValueError("frame too large")
    def unique(pairs):
        obj = {}
        for key, value in pairs:
            if key in obj:
                raise ValueError("duplicate key")
            obj[key] = value
        return obj
    request = json.loads(frame, object_pairs_hook=unique)
    if not isinstance(request, dict) or type(request.get("seq")) is not int or request["seq"] != expected:
        raise ValueError("invalid sequence")
    if request == {"op": "END", "seq": expected}:
        return None
    if set(request) != {"op", "seq", "text"} or request["op"] != "READ" or not isinstance(request["text"], str):
        raise ValueError("invalid request")
    return decode_text(request["text"].encode("utf-8"))

def session(model, player):
    pending = bytearray()
    loaded = None
    for seq in range(1, MAX_REQUESTS + 1):
        frame = read_frame(0, pending, time.monotonic() + IDLE_SECONDS)
        if frame is None:
            return 0
        try:
            text = parse_frame(frame, seq)
        except (ValueError, UnicodeError, RecursionError):
            return 65
        if text is None:
            return 0
        # Lazy model load, no loading on opening Cherry or selecting Piper.
        if loaded is None:
            loaded = load_voice(model)
            if loaded is None:
                return UNAVAILABLE
        emit("STARTED", seq)
        result = speak_text(text, *loaded, player)
        del text, frame
        if result != 0:
            return result
        emit("COMPLETE", seq)
        if seq == MAX_REQUESTS:
            return 0
    return 0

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
    if sys.argv[1:] in ([], ["--session"]):
        if sys.argv[1:]:
            parent_guard(os.getppid())
        mode = "--session-worker" if sys.argv[1:] else "--worker"
        os.execv(str(python), [str(python), str(Path(__file__).resolve()), mode])
    if sys.argv[1:] == ["--session-worker"]:
        return session(model, player)
    if sys.argv[1:] != ["--worker"]:
        return 64
    return worker(model, player)

if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:
        # Never echo private input, model exceptions, or audio bytes.
        sys.exit(70)
