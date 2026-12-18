#!/usr/bin/env python3
"""One explicitly requested local seekable speech session.

No audio device is opened until a valid LOAD has been received. The current
direct eSpeak/Piper/Kokoro reader is independent; this worker is not mounted by QML.
Audio is retained in a sealed anonymous RAM file, not a persistent recording.
Player time and pause state come from the original private mpv IPC endpoint.
"""
import contextlib
import ctypes
import fcntl
import io
import importlib.util
import json
import math
import os
from pathlib import Path
import select
import shutil
import signal
import socket
import subprocess
import sys
import time
import wave

MAX_TEXT = 4096
MAX_PCM = 32 * 1024 * 1024
MAX_FRAME = 32768
SYNTH_SECONDS = 30
# Kokoro-82M runs about 2x real time on CPU: 4096 characters can take minutes.
KOKORO_SYNTH_SECONDS = 150
SESSION_SECONDS = 600
IDLE_SECONDS = 120
SIGNALS = {signal.SIGTERM, signal.SIGINT}
# A cleanup exception must not masquerade as a safely retired audio error.
ORIGINAL_CHILDREN = set()


def stop_handler(*_):
    raise SystemExit(143)


def parent_guard(expected):
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(1, signal.SIGKILL, 0, 0, 0) != 0 or os.getppid() != expected:
        raise RuntimeError("parent lost")


@contextlib.contextmanager
def original_child(argv, *, fds=(), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL):
    """Retain and reap only our original child, including interruption during spawn."""
    old = signal.pthread_sigmask(signal.SIG_BLOCK, SIGNALS)
    child = None
    try:
        child = subprocess.Popen(
            [sys.executable, str(Path(__file__).resolve()), "--child",
             str(os.getpid()), *argv], stdin=stdin, stdout=stdout,
            stderr=subprocess.DEVNULL, pass_fds=fds, close_fds=True)
        ORIGINAL_CHILDREN.add(child)
        signal.pthread_sigmask(signal.SIG_SETMASK, old)
        yield child
    finally:
        signal.pthread_sigmask(signal.SIG_BLOCK, SIGNALS)
        try:
            if child is not None:
                if child.poll() is None:
                    child.terminate()
                    try:
                        child.wait(timeout=0.5)
                    except subprocess.TimeoutExpired:
                        child.kill()
                        child.wait(timeout=2)
                else:
                    child.wait()
                ORIGINAL_CHILDREN.remove(child)
                if child.stdout is not None:
                    child.stdout.close()
        finally:
            signal.pthread_sigmask(signal.SIG_SETMASK, old)


def checked_text(text):
    if (type(text) is not str or not text.strip() or len(text) > MAX_TEXT
            or "\0" in text or len(text.encode("utf-8")) > MAX_TEXT * 4):
        raise ValueError("invalid text")
    return text.encode("utf-8")


class Unavailable(RuntimeError):
    pass


def capture_synthesis(text, argv, seconds=SYNTH_SECONDS):
    """Capture a fixed original synthesizer; bound bytes DURING collection."""
    raw = checked_text(text)
    fd = os.memfd_create("hypervoice-text", os.MFD_CLOEXEC)
    try:
        with os.fdopen(os.dup(fd), "wb") as stream:
            stream.write(raw)
        os.lseek(fd, 0, os.SEEK_SET)
        with original_child(argv, stdin=fd,
                            stdout=subprocess.PIPE) as child:
            deadline = time.monotonic() + seconds
            data = bytearray()
            while True:
                left = deadline - time.monotonic()
                if left <= 0 or not select.select([child.stdout], [], [], left)[0]:
                    raise TimeoutError("synthesis")
                block = os.read(child.stdout.fileno(), min(65536, MAX_PCM + 4097 - len(data)))
                if not block:
                    break
                data.extend(block)
                if len(data) > MAX_PCM + 4096:
                    raise ValueError("audio size")
            code = child.wait(timeout=max(0.01, deadline-time.monotonic()))
            if code == 69:
                raise Unavailable("synthesizer unavailable")
            if code != 0:
                raise RuntimeError("synthesis failed")
        # eSpeak uses a streaming WAV header; normalize to the observed frames.
        with wave.open(io.BytesIO(data), "rb") as audio:
            channels, width, rate = audio.getnchannels(), audio.getsampwidth(), audio.getframerate()
            if channels != 1 or width != 2 or not 8000 <= rate <= 48000:
                raise ValueError("audio format")
            pcm = audio.readframes(MAX_PCM // 2 + 1)
        if not pcm or len(pcm) > MAX_PCM or len(pcm) % 2:
            raise ValueError("audio frames")
        return pcm, rate
    finally:
        os.close(fd)


def synthesize_espeak(text, executable):
    if not executable:
        raise Unavailable("eSpeak unavailable")
    return capture_synthesis(text, [executable, "--stdout", "--stdin"])


def piper_installation():
    lab = Path.home() / ".local/share/cherry-lab"
    model = lab / "fortune-en-multi.onnx"
    python = lab / ".venv/bin/python"
    if not (python.is_file() and os.access(python, os.X_OK)
            and model.is_file() and Path(str(model) + ".json").is_file()):
        raise Unavailable("Piper unavailable")
    return python, model


def collect_piper_pcm(text, voice, config, segments):
    """Retain one consistent PCM timeline, never play chunks during synthesis."""
    checked_text(text)
    data = bytearray()
    rate = None
    for part in segments(text):
        for chunk in voice.synthesize(part, syn_config=config):
            pcm = chunk.audio_int16_bytes
            current_rate = chunk.sample_rate
            if (type(current_rate) is not int or not 8000 <= current_rate <= 48000
                    or chunk.sample_channels != 1 or chunk.sample_width != 2
                    or not isinstance(pcm, bytes) or not pcm or len(pcm) % 2
                    or (rate is not None and rate != current_rate)
                    or len(data) + len(pcm) > MAX_PCM):
                raise ValueError("Piper audio format or size")
            rate = current_rate
            data.extend(pcm)
    if not data:
        raise ValueError("empty Piper audio")
    return data, rate


def piper_synthesis_worker():
    """Run only in the existing local Piper environment, under parent custody."""
    _, model = piper_installation()
    text = sys.stdin.buffer.read(MAX_TEXT * 4 + 1).decode("utf-8")
    checked_text(text)
    # Use the same existing loader, model and segmentation as the direct reader.
    helper = Path(__file__).with_name("hypervoice-piper-read.py")
    spec = importlib.util.spec_from_file_location("hypervoice_existing_piper", helper)
    adapter = importlib.util.module_from_spec(spec)
    with contextlib.redirect_stdout(sys.stderr):
        spec.loader.exec_module(adapter)
        loaded = adapter.load_voice(model)
        if loaded is None:
            raise Unavailable("Piper unavailable")
        pcm, rate = collect_piper_pcm(text, *loaded, adapter.segments)
    # stdout is private binary transport to the original owner, not a log.
    with wave.open(sys.stdout.buffer, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(rate)
        wav.writeframes(pcm)
    return 0


def synthesize_piper(text):
    python, _ = piper_installation()
    return capture_synthesis(text, [str(python), "-B", str(Path(__file__).resolve()),
                                    "--piper-synthesis"])


def synthesize_kokoro(text):
    lab = Path.home() / ".local/share/cherry-lab/kokoro"
    python = lab / ".venv/bin/python"
    if not (python.is_file() and os.access(python, os.X_OK)
            and (lab / "kokoro-v1.0.onnx").is_file() and (lab / "voices-v1.0.bin").is_file()):
        raise Unavailable("Kokoro unavailable")
    helper = Path(__file__).resolve().with_name("hypervoice-kokoro-read.py")
    return capture_synthesis(text, [str(python), "-B", str(helper), "--synthesis"],
                             KOKORO_SYNTH_SECONDS)


@contextlib.contextmanager
def retained_wave(pcm, rate):
    if (not pcm or len(pcm) > MAX_PCM or len(pcm) % 2
            or type(rate) is not int or not 8000 <= rate <= 48000):
        raise ValueError("invalid PCM")
    fd = os.memfd_create("hypervoice-seekable", os.MFD_CLOEXEC | os.MFD_ALLOW_SEALING)
    try:
        with os.fdopen(os.dup(fd), "wb") as stream:
            with wave.open(stream, "wb") as wav:
                wav.setnchannels(1)
                wav.setsampwidth(2)
                wav.setframerate(rate)
                wav.writeframes(pcm)
        os.lseek(fd, 0, os.SEEK_SET)
        fcntl.fcntl(fd, fcntl.F_ADD_SEALS, fcntl.F_SEAL_WRITE | fcntl.F_SEAL_GROW
                    | fcntl.F_SEAL_SHRINK | fcntl.F_SEAL_SEAL)
        yield fd
    finally:
        os.close(fd)


class PlayerError(RuntimeError):
    pass


class Player:
    def __init__(self, channel):
        self.channel = channel
        self.pending = bytearray()
        self.serial = 0

    def command(self, *command):
        self.serial += 1
        ident = self.serial
        deadline = time.monotonic() + 3
        self.channel.settimeout(3)
        self.channel.sendall(json.dumps({"command": command, "request_id": ident},
                                       separators=(",", ":")).encode() + b"\n")
        while True:
            split = self.pending.find(b"\n")
            if split >= 0:
                line = bytes(self.pending[:split])
                del self.pending[:split+1]
                if len(line) > MAX_FRAME:
                    raise PlayerError("IPC frame")
                event = json.loads(line)
                if event.get("request_id") == ident:
                    if event.get("error") != "success":
                        raise PlayerError("player refused")
                    return event.get("data")
                if event.get("event") == "end-file" and event.get("reason") == "error":
                    raise PlayerError("playback failed")
            else:
                left = deadline-time.monotonic()
                if left <= 0 or len(self.pending) >= MAX_FRAME:
                    raise PlayerError("IPC deadline")
                self.channel.settimeout(left)
                data = self.channel.recv(min(4096, MAX_FRAME-len(self.pending)))
                if not data:
                    raise PlayerError("player lost")
                self.pending.extend(data)
            if time.monotonic() >= deadline:
                raise PlayerError("IPC deadline")

    def status(self):
        # At actual EOF mpv can withdraw time-pos before the final poll.
        # Only explicit eof-reached authorizes using the terminal position.
        eof = self.command("get_property", "eof-reached")
        duration = self.command("get_property", "duration")
        paused = self.command("get_property", "pause")
        position = duration if eof is True else self.command("get_property", "time-pos")
        if (type(position) not in (int, float) or type(duration) not in (int, float)
                or not math.isfinite(position) or not math.isfinite(duration)
                or duration <= 0 or not 0 <= position <= duration + 0.25
                or type(paused) is not bool or type(eof) is not bool):
            raise PlayerError("invalid player state")
        return {"position": min(position, duration), "duration": duration,
                "paused": paused, "eof": eof}

    def wait_ready(self):
        deadline = time.monotonic() + 8
        while time.monotonic() < deadline:
            try:
                return self.status()
            except PlayerError as exc:
                if str(exc) != "player refused":
                    raise
                time.sleep(0.05)
        raise PlayerError("player not ready")

    def apply(self, op, seconds=None):
        if op == "PLAY":
            if self.status()["eof"]:
                self.command("seek", 0, "absolute+exact")
            self.command("set_property", "pause", False)
        elif op == "PAUSE":
            self.command("set_property", "pause", True)
        elif op == "SEEK":
            if type(seconds) not in (int, float) or not math.isfinite(seconds):
                raise ValueError("seek")
            duration = self.status()["duration"]
            self.command("seek", max(0, min(seconds, duration)), "absolute+exact")
        elif op != "STATUS":
            raise ValueError("operation")
        return self.status()


@contextlib.contextmanager
def open_player(executable, fd, *, output=None):
    # Socketpair has no filesystem endpoint and cannot accept another client.
    parent, peer = socket.socketpair()
    try:
        argv = [executable, "--no-config", "--load-scripts=no", "--ytdl=no",
                "--terminal=no", "--video=no", "--audio-display=no",
                "--pause=yes", "--keep-open=yes", "--idle=no",
                "--input-ipc-client=fd://" + str(peer.fileno())]
        if output is not None:
            if output != "null":
                raise ValueError("test output")
            argv.append("--ao=null")
        argv.extend(["--", "/proc/self/fd/" + str(fd)])
        with original_child(argv, fds=(fd, peer.fileno())) as child:
            peer.close()
            player = Player(parent)
            player.wait_ready()
            yield player
            if child.poll() not in (None, 0):
                raise PlayerError("player failed")
    finally:
        parent.close()
        peer.close()


def read_frame(pending, deadline):
    while True:
        split = pending.find(b"\n")
        if split >= 0:
            frame = bytes(pending[:split])
            del pending[:split+1]
            if len(frame) > MAX_FRAME:
                raise ValueError("frame")
            def unique(pairs):
                obj = {}
                for key, value in pairs:
                    if key in obj:
                        raise ValueError("duplicate field")
                    obj[key] = value
                return obj
            return json.loads(frame, object_pairs_hook=unique)
        left = deadline-time.monotonic()
        if left <= 0 or not select.select([0], [], [], left)[0]:
            return None
        if len(pending) >= MAX_FRAME:
            raise ValueError("frame")
        data = os.read(0, min(4096, MAX_FRAME-len(pending)))
        if not data:
            return None
        pending.extend(data)


def emit(event, seq, **fields):
    print(json.dumps({"event": event, "seq": seq, **fields},
                     separators=(",", ":"), allow_nan=False), flush=True)


def session(mpv, *, output=None):
    pending = bytearray()
    first = read_frame(pending, time.monotonic()+IDLE_SECONDS)
    if (type(first) is not dict or set(first) not in
            ({"op", "seq", "text"}, {"op", "seq", "text", "engine"})
            or first["op"] != "LOAD" or type(first["seq"]) is not int or first["seq"] != 1):
        return 65
    engine = first.get("engine", "espeak")
    if engine == "espeak":
        pcm, rate = synthesize_espeak(first["text"], shutil.which("espeak-ng"))
    elif engine == "piper":
        pcm, rate = synthesize_piper(first["text"])
    elif engine == "kokoro":
        pcm, rate = synthesize_kokoro(first["text"])
    else:
        return 65
    del first
    deadline = time.monotonic()+SESSION_SECONDS
    with retained_wave(pcm, rate) as fd:
        del pcm
        with open_player(mpv, fd, output=output) as player:
            emit("READY", 1, **player.status())
            for seq in range(2, 4097):
                request = read_frame(pending, min(deadline, time.monotonic()+IDLE_SECONDS))
                if request is None:
                    return 0
                if (type(request) is not dict or type(request.get("seq")) is not int
                        or request["seq"] != seq):
                    return 65
                op = request.get("op")
                if op == "STOP" and set(request) == {"op","seq"}:
                    break
                if op in ("PLAY","PAUSE","STATUS") and set(request) == {"op","seq"}:
                    state = player.apply(op)
                elif op == "SEEK" and set(request) == {"op","seq","seconds"}:
                    state = player.apply(op, request["seconds"])
                else:
                    return 65
                emit("STATE", seq, **state)
            else:
                return 65
    emit("RETIRED", seq)
    return 0


def main():
    if len(sys.argv) >= 4 and sys.argv[1] == "--child":
        parent_guard(int(sys.argv[2]))
        signal.pthread_sigmask(signal.SIG_UNBLOCK, SIGNALS)
        os.execv(sys.argv[3], sys.argv[3:])
    if sys.argv[1:] not in (["--session"], ["--piper-synthesis"]):
        return 64
    parent_guard(os.getppid())
    signal.signal(signal.SIGTERM, stop_handler)
    signal.signal(signal.SIGINT, stop_handler)
    if sys.argv[1:] == ["--piper-synthesis"]:
        return piper_synthesis_worker()
    mpv = shutil.which("mpv")
    if not mpv:
        return 69
    return session(mpv)


def exit_with_custody(operation):
    try:
        code = operation()
    except Unavailable:
        code = 69
    except (ValueError, UnicodeError, RecursionError):
        code = 65
    except SystemExit as exc:
        code = exc.code if type(exc.code) is int else 70
    except Exception:
        # Failure after reaping every original child is retryable.
        code = 71
    return 70 if ORIGINAL_CHILDREN else code


if __name__ == "__main__":
    sys.exit(exit_with_custody(main))
