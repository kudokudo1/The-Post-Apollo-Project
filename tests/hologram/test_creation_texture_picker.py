#!/usr/bin/env python3
"""Bounded exact-byte local raster texture source and preview, no mesh authority."""
import base64
import hashlib
import io
from pathlib import Path
import sys
import tempfile
import unittest
from PIL import Image
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_texture_picker as picker
import picture_palette_candidate as owner


class TexturePicker(unittest.TestCase):
    def test_exact_formats_and_preview(self):
        with tempfile.TemporaryDirectory() as folder:
            for fmt in ("PNG","JPEG","WEBP"):
                path=Path(folder)/(fmt.lower()+".image")
                source=Image.new("RGB",(31,18),"#DF4020");source.paste("#1248E0",(15,0,31,18));source.save(path,format=fmt)
                raw=path.read_bytes();result=picker.candidate(str(path))
                assert result["source"]=={"sha256":hashlib.sha256(raw).hexdigest(),"format":fmt,"width":31,"height":18}
                pixels=base64.b64decode(result["png"],validate=True)
                assert result["preview"]=={"sha256":hashlib.sha256(pixels).hexdigest(),"width":31,"height":18}
                with Image.open(io.BytesIO(raw)) as decoded,Image.open(io.BytesIO(pixels)) as preview:
                    assert decoded.convert("RGBA").tobytes()==preview.convert("RGBA").tobytes()
                assert path.read_bytes()==raw and str(path) not in str(result)
                assert set(result)=={"version","kind","source","preview","png"}
    def test_bounded_resize_and_invalid_sources(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder);path=root/"large.png"
            Image.new("RGBA",(1024,512),"#123456").save(path)
            receipt=picker.candidate(str(path))
            assert (receipt["preview"]["width"],receipt["preview"]["height"])==(256,128)
            assert len(receipt["png"])<=400000
            link=root/"link.png";link.symlink_to(path)
            mesh=root/"mesh.obj";mesh.write_text("v 0 0 0\n")
            bad=root/"bad.png";bad.write_bytes(b"invalid")
            animation=root/"animated.webp";Image.new("RGB",(8,8),"red").save(animation,format="WEBP",save_all=True,append_images=[Image.new("RGB",(8,8),"blue")],duration=40,loop=0)
            giant=root/"huge.png";Image.new("RGB",(8193,1)).save(giant)
            for rejected in (link,mesh,bad,animation,giant):
                with self.assertRaises(owner.Rejected):picker.candidate(str(rejected))


if __name__=="__main__":unittest.main()
