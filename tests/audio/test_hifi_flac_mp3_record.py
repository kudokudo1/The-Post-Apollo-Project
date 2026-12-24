#!/usr/bin/env python3
"""Exact private PX7 FLAC/MP3 encoder and lease with synthetic PCM only."""
import os
from test_hifi_voice_o_graph_record import test,take
encoder=take.OPUS_ENCODER
for codec in ("flac","mp3"):
    assert os.access(encoder,os.X_OK) and take.compressed_available(codec)
    assert test(encoder,mode=codec)==(0,"saved")
    assert test(encoder,mode=codec,channel_mode="mono")== (0,"saved")
    assert test(encoder,mode=codec,channel_mode="stereo")== (0,"saved")
    assert test(encoder,b"cancel\n",mode=codec)==(0,"cancelled")
    assert test(encoder,b"",mode=codec)==(0,"cancelled")
    for fault in ("route-lost","missing-encoder","encoder-failed"):
        assert test(encoder,mode=codec,fault=fault)==(1,"error")
    assert test(encoder,mode=codec,fault="cancel-encoding")== (0,"cancelled")
print("PX7_FLAC_MP3_RECORD_PASS exact private output, FLAC bit equality, MP3 320k, lease, cancellation and route/codec refusal")
