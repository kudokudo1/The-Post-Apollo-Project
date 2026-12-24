#!/usr/bin/env python3
"""Pure synthetic PCM; no microphone, player, or disc burning."""
import io
import sys
import wave
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts/audio'))
from hifi_cd_wav_profile import verify_pcm, valid_name


def sample(channels=2, rate=48000, width=2, count=8):
    out = io.BytesIO()
    with wave.open(out, 'wb') as wav:
        wav.setnchannels(channels)
        wav.setsampwidth(width)
        wav.setframerate(rate)
        wav.writeframes(bytes(count * channels * width))
    return out.getvalue()


assert verify_pcm(io.BytesIO(sample()), 8)
assert verify_pcm(io.BytesIO(sample()))
assert not verify_pcm(io.BytesIO(sample()), 9)
assert not verify_pcm(io.BytesIO(sample()[:-1]))
assert not verify_pcm(io.BytesIO(sample(channels=1)))
assert not verify_pcm(io.BytesIO(sample(rate=44100)))
assert not verify_pcm(io.BytesIO(sample(width=1)))
assert not verify_pcm(io.BytesIO(sample(count=0)))
for media in ('data', 'mini'):
    mode = media + '-cdr-wav'
    assert valid_name('Hi-Fi Take 2026-12-24 120000 1234abcd.'+media+'-cdr.wav', mode)
    assert not valid_name('Hi-Fi Take 2026-12-24 120000 1234abcd.wav', mode)
    assert not valid_name('arbitrary.'+media+'-cdr.wav', mode)
assert not valid_name('Hi-Fi Take 2026-12-24 120000 1234abcd.mini-cdr.wav', 'data-cdr-wav')
print('PX7_CD_WAV_PROFILE_PASS exact fixed PCM, length and dedicated filename')
