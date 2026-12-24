#!/usr/bin/env python3
"""Exercise exact typed dual CD-R WAV transactions on synthetic PCM only."""
from test_hifi_voice_o_graph_record import test
for mode in ('data-cdr-wav', 'mini-cdr-wav'):
    encoder='/nonexistent/ffmpeg'  # no encoder needed, even when unavailable
    assert test(encoder, mode=mode)==(0,'saved')
    assert test(encoder, mode=mode, channel_mode='mono')==(0,'saved')
    assert test(encoder, mode=mode, channel_mode='stereo')==(0,'saved')
    assert test(encoder, b'cancel\n', mode=mode)==(0,'cancelled')
    assert test(encoder, b'', mode=mode)==(0,'cancelled')
    assert test(encoder, mode=mode, fault='route-lost')==(1,'error')
print('PX7_CD_WAV_RECORD_PASS typed private PCM, route/cancel, distinct exact replay')
