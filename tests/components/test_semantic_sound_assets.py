#!/usr/bin/env python3
"""Check exact original feedback PCM, not a downloaded or alarm asset."""
import importlib.util
from pathlib import Path
import struct
import wave

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("generate", ROOT/"scripts/sounds/generate_semantic_feedback.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
for name, shape in module.SPECS.items():
    with wave.open(str(ROOT/"assets/sounds"/(name+".wav")), "rb") as sound:
        assert (sound.getnchannels(),sound.getsampwidth(),sound.getframerate()) == (1,2,16000)
        assert sound.getnframes()==shape[0] and sound.getnframes()<=1200
        raw=sound.readframes(sound.getnframes())
        assert raw==module.pcm(shape)
        values=struct.unpack("<"+"h"*shape[0],raw)
        assert values[0]==values[-1]==0
        assert 0 < max(map(abs,values)) <= shape[-1] <= 7000
print("SEMANTIC_SOUND_ORIGINAL_PCM_PASS")
