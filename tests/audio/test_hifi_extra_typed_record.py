#!/usr/bin/env python3
"""Extra exact typed file profiles; uses synthetic nonmusical PCM only."""
import os
from test_hifi_voice_o_graph_record import test,take
encoder=take.OPUS_ENCODER
for mode in ("aiff","alac","wma2"):
    assert os.access(encoder,os.X_OK) and take.compressed_available(mode)
    assert test(encoder,mode=mode)== (0,"saved"),mode
    assert test(encoder,mode=mode,channel_mode="mono")== (0,"saved"),mode
    assert test(encoder,mode=mode,channel_mode="stereo")== (0,"saved"),mode
    assert test(encoder,b"cancel\n",mode=mode)== (0,"cancelled"),mode
    assert test(encoder,b"",mode=mode)== (0,"cancelled"),mode
    for fault in ("route-lost","missing-encoder","encoder-failed"):
        assert test(encoder,mode=mode,fault=fault)== (1,"error"),(mode,fault)
    assert test(encoder,mode=mode,fault="cancel-encoding")== (0,"cancelled"),mode
    print("EXTRA_TYPED_PROFILE_PASS",mode)
