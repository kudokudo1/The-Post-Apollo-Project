#!/usr/bin/env python3
"""Real exact lower DataPlay AAC/M4A capture with synthetic PCM only."""
import os
from test_hifi_voice_o_graph_record import test,take
encoder=take.OPUS_ENCODER
assert os.access(encoder,os.X_OK) and take.compressed_available("aac")
assert test(encoder,mode="aac")== (0,"saved")
assert test(encoder,mode="aac",channel_mode="mono")== (0,"saved")
assert test(encoder,b"cancel\n",mode="aac")== (0,"cancelled")
assert test(encoder,b"",mode="aac")== (0,"cancelled")
for fault in ("route-lost","missing-encoder","encoder-failed"):
    assert test(encoder,mode="aac",fault=fault)== (1,"error")
assert test(encoder,mode="aac",fault="cancel-encoding")== (0,"cancelled")
print("DATAPLAY_AAC_RECORD_PASS")
