#!/usr/bin/env python3
"""Exact PCM profile for virtual Data/Mini CD-R; this does not burn a disc."""

import re
import wave
from pathlib import Path

# Distinct basename from the legacy WAV take inventory: a backed CD-R
# may not simultaneously be advertised as a fresh ordinary loose take.
CD_WAV_SUFFIX = "cdr.wav"
CD_WAV_NAME = re.compile(r"Hi-Fi Take [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{6} [0-9a-f]{8}[.]cdr[.]wav")


def valid_name(path):
    return CD_WAV_NAME.fullmatch(Path(path).name) is not None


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
