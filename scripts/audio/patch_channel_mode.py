"""Pure interleaved signed-16 stereo channel mode stage (no device access)."""
from __future__ import annotations

import argparse
import struct
import sys

FRAME = struct.Struct("<hh")


def apply_mode(frames: bytes, mode: str) -> bytes:
    if mode not in ("stereo", "mono"):
        raise ValueError("channel mode must be stereo or mono")
    if len(frames) % FRAME.size:
        raise ValueError("partial stereo frame")
    if mode == "stereo":
        return frames
    output = bytearray(len(frames))
    for index, (left, right) in enumerate(FRAME.iter_unpack(frames)):
        # Python arithmetic is wider than either sample; averaging never clips.
        mono = (left + right) // 2
        FRAME.pack_into(output, index * FRAME.size, mono, mono)
    return bytes(output)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("stereo", "mono"))
    args = parser.parse_args()
    remaining = b""
    while chunk := sys.stdin.buffer.read1(1024):
        available = remaining + chunk
        complete = len(available) // FRAME.size * FRAME.size
        sys.stdout.buffer.write(apply_mode(available[:complete], args.mode))
        sys.stdout.buffer.flush()
        remaining = available[complete:]
    if remaining:
        parser.error("truncated stereo frame")


if __name__ == "__main__":
    main()
