#!/usr/bin/env python3
"""Explicit local Kokoro-82M READ adapter. No download, network, text argv or audio file.

Same private stdin/stdout protocol and audio custody as hypervoice-piper-read.py,
whose helpers it reuses. Runs in its own venv (~/.local/share/cherry-lab/kokoro),
outside the Quickshell process; a crash here is an exit code, never a shell crash.
"""
import contextlib
import importlib.util
import logging
import os
from pathlib import Path
import re
import shutil
import signal
import sys
from types import SimpleNamespace

UNAVAILABLE = 69
HOME = Path.home() / ".local/share/cherry-lab/kokoro"
MODEL = HOME / "kokoro-v1.0.onnx"
VOICES = HOME / "voices-v1.0.bin"
PYTHON = HOME / ".venv/bin/python"
# Optional one-line file naming a preset voice pack (e.g. af_bella).
VOICE_FILE = HOME / "voice"
DEFAULT_VOICE = "af_heart"
LANG = "en-us"


def shared_adapter():
    helper = Path(__file__).resolve().with_name("hypervoice-piper-read.py")
    spec = importlib.util.spec_from_file_location("hypervoice_piper_shared", helper)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


adapter = shared_adapter()


def installed():
    return (PYTHON.is_file() and os.access(PYTHON, os.X_OK)
            and MODEL.is_file() and VOICES.is_file())


def chosen_voice():
    try:
        name = VOICE_FILE.read_text(encoding="ascii").strip()
    except (OSError, UnicodeError):
        return DEFAULT_VOICE
    return name if re.fullmatch(r"[a-z]{2}_[a-z]{1,24}", name) else DEFAULT_VOICE


def load_voice():
    logging.getLogger("kokoro_onnx").setLevel(logging.ERROR)
    try:
        # The control channel is stdout: keep any library output off it.
        with contextlib.redirect_stdout(sys.stderr):
            from kokoro_onnx import Kokoro
            engine = Kokoro(str(MODEL), str(VOICES))
    except ImportError:
        return None
    voice = chosen_voice()
    if voice not in engine.get_voices():
        voice = DEFAULT_VOICE
    return engine, voice


def pcm16(samples):
    import numpy
    clipped = numpy.clip(numpy.asarray(samples, dtype=numpy.float32), -1.0, 1.0)
    return (clipped * 32767.0).astype("<i2").tobytes()


def speak_text(text, engine, voice, player):
    played = False
    for part in adapter.segments(text):
        with contextlib.redirect_stdout(sys.stderr):
            samples, rate = engine.create(part, voice=voice, speed=1.0, lang=LANG)
        if not len(samples):
            continue
        adapter.play_chunk(SimpleNamespace(audio_int16_bytes=pcm16(samples),
            sample_channels=1, sample_width=2, sample_rate=int(rate)), player)
        played = True
    return 0 if played else 65


def session(player):
    pending = bytearray()
    loaded = None
    for seq in range(1, adapter.MAX_REQUESTS + 1):
        frame = adapter.read_frame(0, pending, adapter.time.monotonic() + adapter.IDLE_SECONDS)
        if frame is None:
            return 0
        try:
            text = adapter.parse_frame(frame, seq)
        except (ValueError, UnicodeError, RecursionError):
            return 65
        if text is None:
            return 0
        # Lazy model load: selecting Kokoro or opening Cherry loads nothing.
        if loaded is None:
            loaded = load_voice()
            if loaded is None:
                return UNAVAILABLE
        adapter.emit("STARTED", seq)
        result = speak_text(text, *loaded, player)
        del text, frame
        if result != 0:
            return result
        adapter.emit("COMPLETE", seq)
    return 0


def synthesis_worker():
    """One-shot synthesis to a WAV on stdout, for the seekable reader."""
    import wave
    text = sys.stdin.buffer.read(adapter.MAX_TEXT_BYTES + 1)
    try:
        text = adapter.decode_text(text)
    except (ValueError, UnicodeError):
        return 65
    loaded = load_voice()
    if loaded is None:
        return UNAVAILABLE
    engine, voice = loaded
    data, rate = bytearray(), None
    for part in adapter.segments(text):
        with contextlib.redirect_stdout(sys.stderr):
            samples, current = engine.create(part, voice=voice, speed=1.0, lang=LANG)
        if rate not in (None, int(current)):
            return 65
        rate = int(current)
        data.extend(pcm16(samples))
    if not data:
        return 65
    with wave.open(sys.stdout.buffer, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(rate)
        wav.writeframes(bytes(data))
    return 0


def main():
    signal.signal(signal.SIGTERM, adapter.stop_handler)
    signal.signal(signal.SIGINT, adapter.stop_handler)
    player = shutil.which("pw-play")
    if not installed():
        return UNAVAILABLE
    if sys.argv[1:] == ["--session"]:
        if not player:
            return UNAVAILABLE
        adapter.parent_guard(os.getppid())
        os.execv(str(PYTHON), [str(PYTHON), "-B", str(Path(__file__).resolve()), "--session-worker"])
    if sys.argv[1:] == ["--session-worker"]:
        return session(player)
    if sys.argv[1:] == ["--synthesis"]:
        return synthesis_worker()
    return 64


if __name__ == "__main__":
    try:
        sys.exit(main())
    except SystemExit:
        raise
    except Exception:
        # Never echo private input, model exceptions, or audio bytes.
        sys.exit(70)
