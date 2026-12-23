#!/usr/bin/env python3
"""Generate original Post Apollo interface PCM assets. No inputs/downloads."""
from pathlib import Path
import struct
import wave

ROOT = Path(__file__).resolve().parents[2] / "assets/sounds"
SPECS = {
    "interface-press": (1152, 64, 28, 19, 7000),
    "interface-hover": (640, 48, 17, 23, 4200),
}

def trunc(n, d):
    return n // d if n >= 0 else -((-n) // d)

def pcm(spec):
    count, attack, pa, pb, peak = spec
    triangle = lambda n, period: 1024 - 4 * abs((n % period) * 1024 // period - 512)
    frames = bytearray()
    for n in range(count):
        a = min(1024, n * 1024 // attack)
        decay = (count - 1 - n) * 1024 // (count - 1)
        envelope = a * decay * decay // (1024 * 1024)
        tone = 3 * triangle(n, pa) + triangle(n, pb)
        frames.extend(struct.pack("<h", trunc(peak * envelope * tone, 4096 * 1024)))
    return bytes(frames)

def generate():
    for name, spec in SPECS.items():
        with wave.open(str(ROOT / (name + ".wav")), "wb") as out:
            out.setnchannels(1); out.setsampwidth(2); out.setframerate(16000)
            out.writeframes(pcm(spec))

if __name__ == "__main__":
    generate()
