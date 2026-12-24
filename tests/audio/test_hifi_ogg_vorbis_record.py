#!/usr/bin/env python3
"""Actual typed Vorbis capture, private codec verification and lease; fake PCM, never a microphone."""
import os
from test_hifi_voice_o_graph_record import test,take
encoder=take.OPUS_ENCODER
assert os.access(encoder,os.X_OK) and take.vorbis_available()
assert test(encoder,mode="vorbis")== (0,"saved")
assert test(encoder,mode="vorbis",channel_mode="mono")== (0,"saved")
assert test(encoder,mode="vorbis",channel_mode="stereo")== (0,"saved")
assert test(encoder,b"cancel\n",mode="vorbis")== (0,"cancelled")
assert test(encoder,b"",mode="vorbis")== (0,"cancelled")
for fault in ("route-lost","missing-encoder","encoder-failed"):
    assert test(encoder,mode="vorbis",fault=fault)==(1,"error")
assert test(encoder,mode="vorbis",fault="cancel-encoding")== (0,"cancelled")
print("PX7_VORBIS_RECORD_PASS exact private output, lease, cancel/route/codec refusal")
