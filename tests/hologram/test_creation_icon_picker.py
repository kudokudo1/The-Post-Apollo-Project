#!/usr/bin/env python3
"""Exact trusted local PNG receipt; reject imported SVG and mislabeled media."""
import base64,hashlib,io,sys,tempfile,unittest
from pathlib import Path
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/hologram"))
import creation_icon_picker as picker
import picture_palette_candidate as owner

class IconPicker(unittest.TestCase):
    def test_exact_transparent_png(self):
        with tempfile.TemporaryDirectory() as temp:
            p=Path(temp)/"input.png"
            image=Image.new("RGBA",(32,24),(0,0,0,0))
            image.paste("#ff981f",(6,6,20,18));image.save(p)
            raw=p.read_bytes();r=picker.candidate(str(p))
            assert r["kind"]=="hologram-local-icon-preview-v1"
            assert r["source"]==dict(format="PNG",width=32,height=24,sha256=hashlib.sha256(raw).hexdigest())
            data=base64.b64decode(r["png"],validate=True)
            assert r["preview"]==dict(width=32,height=24,sha256=hashlib.sha256(data).hexdigest())
            with Image.open(io.BytesIO(data)) as actual:assert image.tobytes()==actual.convert("RGBA").tobytes()
            assert str(p) not in str(r) and p.read_bytes()==raw
    def test_refuse_non_png_and_unsafe(self):
        with tempfile.TemporaryDirectory() as temp:
            d=Path(temp)
            invalid=d/"invalid.png";invalid.write_bytes(b"broken")
            svg=d/"unsafe.svg";svg.write_text('<!DOCTYPE svg [<!ENTITY e SYSTEM "file:///etc/passwd">]><svg xmlns="http://www.w3.org/2000/svg"><script>evil()</script>&e;</svg>')
            jpg=d/"false.png";Image.new("RGB",(8,8)).save(jpg,"JPEG")
            large=d/"large.png";Image.new("RGB",(8193,1)).save(large)
            real=d/"real.png";Image.new("RGBA",(20,20)).save(real)
            link=d/"link.png";link.symlink_to(real)
            animation=d/"anim.png";Image.new("RGBA",(8,8)).save(animation,save_all=True,append_images=[Image.new("RGBA",(8,8),"red")],duration=40)
            for path in (invalid,svg,jpg,large,link,animation):
                with self.assertRaises(owner.Rejected):picker.candidate(str(path))

if __name__=="__main__":unittest.main()
