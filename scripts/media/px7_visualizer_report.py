#!/usr/bin/env python3
"""Read one owner-authorized, saved PX-7 WAV and emit one bounded report."""
from __future__ import annotations

from array import array
import cmath
import math
import json
import os
from pathlib import Path
import re
import sys
from urllib.parse import unquote, urlsplit
import wave

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from hifi_record_take import TAKE_NAME, is_private_take, private_folder, take_identity


POINTS = 96
MAX_BYTES = 24 * 1024 * 1024
MAX_SECONDS = 120
DIR_FLAGS = os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC | os.O_NOFOLLOW
FILE_FLAGS = os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK


FFT_SIZE = 2048
BAND_EDGES = (31.25, 62.5, 125, 250, 500, 1000, 2000, 4000, 8000, 16000)


def pcm16(data):
    pcm = array("h")
    pcm.frombytes(data)
    if sys.byteorder != "little":
        pcm.byteswap()
    return pcm


def fft_power(samples):
    """Positive-bin power, with coherent Hann scaling against full scale."""
    n = len(samples)
    x = [complex(math.sin(math.pi * i / (n - 1)) ** 2 * value / 32768.0)
         for i, value in enumerate(samples)]
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while bit & j:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            x[i], x[j] = x[j], x[i]
    stride = 2
    while stride <= n:
        rotation = cmath.exp(-2j * math.pi / stride)
        for start in range(0, n, stride):
            factor = 1
            for i in range(start, start + stride // 2):
                j = i + stride // 2
                right = x[j] * factor
                x[i], x[j] = x[i] + right, x[i] - right
                factor *= rotation
        stride *= 2
    return [(abs(value) * 4 / (n - 1)) ** 2 for value in x[:n // 2]]


def frequency_bands(wav, channels, rate, count):
    """Mean of band peak powers across evenly spaced, bounded WAV windows."""
    n = FFT_SIZE
    if count < n:
        return []
    windows = min(16, count // n)
    nyquist = rate / 2
    intervals = [(low, min(nyquist, high)) for low, high in zip(BAND_EDGES, BAND_EDGES[1:])
                 if low < nyquist]
    if nyquist > BAND_EDGES[-1]:
        intervals.append((BAND_EDGES[-1], nyquist))
    ranges = [(max(1, math.ceil(low * n / rate)), min(n // 2, math.ceil(high * n / rate)))
              for low, high in intervals]
    totals = [0.0] * len(intervals)
    for i in range(windows):
        wav.setpos(round(i * (count - n) / max(1, windows - 1)))
        data = wav.readframes(n)
        if len(data) != n * channels * 2:
            raise ValueError("WAV IS TRUNCATED")
        pcm = pcm16(data)
        # Average channel powers, not phase-canceling mono samples.
        channels_power = [fft_power(pcm[c::channels]) for c in range(channels)]
        for k, (start, end) in enumerate(ranges):
            if start < end:
                totals[k] += max(sum(power[j] for power in channels_power) / channels
                                 for j in range(start,end))
    return [{"lowHz": low, "highHz": high,
             "dbfs": round(max(-72, min(0, 10 * math.log10(max(power / windows, 1e-12)))), 2)}
            for (low, high), power in zip(intervals, totals)]


def inspect(directory: Path, uri: str, identity: str) -> dict:
    folder = private_folder(directory, create=False)
    name = Path(unquote(urlsplit(uri).path)).name
    if not TAKE_NAME.fullmatch(name) or (folder / name).as_uri() != uri:
        raise ValueError("NOT A SAVED PX-7 WAV")
    expected = re.fullmatch(r"[0-9]+(?::[0-9]+){4}", identity)
    if expected is None:
        raise ValueError("UNVERIFIED TAKE")
    parent = os.open(folder, DIR_FLAGS)
    try:
        file_fd = os.open(name, FILE_FLAGS, dir_fd=parent)
        with os.fdopen(file_fd, "rb") as stream:
            def exact() -> bool:
                lookup = os.stat(name, dir_fd=parent, follow_symlinks=False)
                mounted = (folder / name).lstat()
                held = os.fstat(stream.fileno())
                return all(is_private_take(node) and take_identity(node) == identity
                           for node in (lookup, mounted, held))

            if not exact() or os.fstat(stream.fileno()).st_size > MAX_BYTES:
                raise ValueError("TAKE CHANGED OR EXCEEDS 24 MIB")
            with wave.open(stream, "rb") as wav:
                channels, rate, count = wav.getnchannels(), wav.getframerate(), wav.getnframes()
                if (wav.getsampwidth() != 2 or channels not in (1, 2) or not 8000 <= rate <= 96000
                        or not 0 < count <= rate * MAX_SECONDS):
                    raise ValueError("USE A MONO OR STEREO PCM16 WAV UP TO TWO MINUTES")
                bins = min(POINTS, count)
                extrema = []
                for i in range(bins):
                    frames = (i + 1) * count // bins - i * count // bins
                    low = high = 0
                    while frames:
                        chunk = min(frames, 8192)
                        data = wav.readframes(chunk)
                        if len(data) != chunk * channels * 2:
                            raise ValueError("WAV IS TRUNCATED")
                        pcm = pcm16(data)
                        low, high = min(low, min(pcm)), max(high, max(pcm))
                        frames -= chunk
                    extrema.append([low, high])
                bands = frequency_bands(wav, channels, rate, count)
            if not exact():
                raise ValueError("TAKE CHANGED")
            return {"state": "waveform", "ref": uri, "identity": identity,
                    "channels": channels, "sampleRate": rate, "frames": count, "peaks": extrema, "bands": bands}
    finally:
        os.close(parent)


def main(args: list[str]) -> int:
    if len(args) != 3:
        return 2
    try:
        result = inspect(Path(args[0]), args[1], args[2])
    except ValueError as error:
        result = {"state": "refused", "reason": str(error)}
    except (OSError, EOFError, RuntimeError, wave.Error):
        result = {"state": "refused", "reason": "SAVED WAV UNAVAILABLE OR INVALID"}
    print(json.dumps(result, ensure_ascii=True))
    return 0 if result["state"] == "waveform" else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
