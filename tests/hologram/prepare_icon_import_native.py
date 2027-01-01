#!/usr/bin/env python3
"""Generate synthetic icon bytes for the isolated Credenza selection fixture."""
from pathlib import Path
import sys
from PIL import Image
root,work=map(Path,sys.argv[1:])
valid=work/"selected.png";invalid=work/"invalid.png";marker=work/"selection-count"
image=Image.new("RGBA",(64,64),(0,0,0,0))
image.paste("#FF981F",(10,10,28,54));image.paste("#00D7EB",(36,10,54,54));image.save(valid)
invalid.write_bytes(b"not a PNG")
(work/"candidate/scripts/hologram/creation_picture_picker.py").write_text((root/"scripts/hologram/creation_picture_picker.py").read_text())
