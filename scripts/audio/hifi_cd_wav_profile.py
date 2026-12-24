#!/usr/bin/env python3
"""Exact PCM profile for virtual Data/Mini CD-R; this does not burn a disc."""

import re
import wave
from pathlib import Path

# Distinct basename from the legacy WAV take inventory: a backed CD-R
# may not simultaneously be advertised as a fresh ordinary loose take.
CD_WAV_MODES = {
    "data-cdr-wav": ("data-cdr.wav", "px7-data-cdr-recorded"),
    "mini-cdr-wav": ("mini-cdr.wav", "px7-mini-cdr-recorded"),
}
CD_WAV_NAME = re.compile(r"Hi-Fi Take [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{6} [0-9a-f]{8}[.](?:data|mini)-cdr[.]wav")


def valid_name(path, mode):
    name = Path(path).name
    return mode in CD_WAV_MODES and name.endswith("." + CD_WAV_MODES[mode][0]) and CD_WAV_NAME.fullmatch(name) is not None


def verify_pcm(file, frames=None):
    """Validate finalized 48k stereo signed-16 PCM without another encoder."""
    try:
        with wave.open(file, "rb") as source:
            count = source.getnframes()
            if (source.getcomptype() != "NONE" or source.getnchannels() != 2
                    or source.getsampwidth() != 2 or source.getframerate() != 48000
                    or not count or (frames is not None and frames != count)):
                return False
            # A forged/truncated data chunk cannot pass just by its header.
            source.setpos(count - 1)
            return len(source.readframes(1)) == 4
    except (OSError, ValueError, EOFError, wave.Error):
        return False
