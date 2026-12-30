"""Encoded and decoded export formats, explicit background and immutable destination."""
import base64
import io
import json
from pathlib import Path
import sys
import tempfile
import xml.etree.ElementTree as ET
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_export as e

def run():
    base={"format":"png","width":2,"height":2,"dpi":300,"paper":None,"name":"Fixture"}
    rgba=bytes([255,0,0,128,0,0,0,0,0,255,0,255,0,0,255,255])
    tile={"x":0,"y":0,"width":2,"height":2,"rgba":base64.b64encode(rgba).decode()}
    def stream(meta,records):
        return io.BytesIO(("\n".join(json.dumps(v) for v in [meta,*records])+"\n").encode())
    meta,img=e.receive(stream(base,[tile,{"end":True}]))
    assert img.tobytes()==rgba and len(list(e.rows(2480,3508)))==35
    def refusal(fn):
        try:fn()
        except (e.Refused,FileExistsError):return
        raise AssertionError("expected refusal")
    refusal(lambda:e.receive(stream(base,[{**tile,"x":1},{"end":True}])))
    refusal(lambda:e.receive(stream(base,[{**tile,"rgba":"!"*len(tile["rgba"])},{"end":True}])))
    refusal(lambda:e.receive(stream(base,[tile])))
    refusal(lambda:e.header({**base,"width":1000000}))
    with tempfile.TemporaryDirectory() as directory:
        root=Path(directory)
        for fmt,suffix in e.FORMATS.items():
            p=root/("art"+suffix);m={**meta,"format":fmt}
            e.write_new(p,m,img)
            exact=p.read_bytes()
            if fmt=="svg":
                svg=ET.fromstring(exact);assert svg.attrib["viewBox"]=="0 0 2 2"
                image=svg.find("{http://www.w3.org/2000/svg}image")
                b64=image.attrib["{http://www.w3.org/1999/xlink}href"]
                assert b64.startswith("data:image/png;base64,")
                with Image.open(io.BytesIO(base64.b64decode(b64.split(",")[1]))) as flat:assert flat.tobytes()==rgba
            else:
                with Image.open(p) as decoded:
                    assert decoded.size==(2,2)
                    if fmt=="jpeg":assert decoded.mode=="RGB" and all(c>220 for c in decoded.getpixel((1,0)))
                    else:assert decoded.convert("RGBA").tobytes()==rgba
            refusal(lambda:e.write_new(p,m,img));assert p.read_bytes()==exact
        p=root/"paper.png";e.write_new(p,{**meta,"paper":"#123456"},img)
        with Image.open(p) as paper:assert paper.getpixel((1,0))==(18,52,86,255) and paper.getpixel((0,0))[3]==255
        link=root/"link.png";link.symlink_to(root/"missing")
        refusal(lambda:e.write_new(link,meta,img));assert link.is_symlink()
        refusal(lambda:e.write_new(root/"wrong.exe",meta,img));assert not (root/"wrong.exe").exists()
        assert not list(root.glob(".soul-export-*"))
    print("SOUL_CANVAS_EXPORT_CODEC_PASS PNG, JPEG, WebP, flattened SVG, paper/alpha, exclusive destination, strict stream")
if __name__=="__main__":run()
