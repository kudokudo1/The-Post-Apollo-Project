"""Encoded and decoded export formats, explicit background and immutable destination."""
import base64
import io
import json
from pathlib import Path
import sys
import tempfile
import xml.etree.ElementTree as ET
import os
from decimal import Decimal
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
        except (e.Refused,FileExistsError,e.FileTarget.Invalid):return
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
                    if fmt in ("jpeg","gif"):assert all(c>220 for c in decoded.convert("RGB").getpixel((1,0)))
                    else:assert decoded.convert("RGBA").tobytes()==rgba
            refusal(lambda:e.write_new(p,m,img));assert p.read_bytes()==exact
        target=root/"repeat.png";_,receipt=e.write_new(target,{**meta,"background":"alpha"},img,True)
        with Image.new("RGBA",(2,2),(30,40,50,128)) as edited:
            updated=e.FileTarget.replace(receipt,lambda out:e.encoded_image(meta,edited,out))
        with Image.open(target) as saved:assert saved.getpixel((0,0))==(30,40,50,128)
        assert updated["path"]==receipt["path"] and updated["format"]==receipt["format"] and updated["sha256"]!=receipt["sha256"]
        before=target.read_bytes();refusal(lambda:e.FileTarget.replace(receipt,lambda out:e.encoded_image(meta,img,out)));assert target.read_bytes()==before
        target.write_bytes(b"changed externally")
        refusal(lambda:e.FileTarget.replace(updated,lambda out:e.encoded_image(meta,img,out)));assert target.read_bytes()==b"changed externally"
        p=root/"paper.png";e.write_new(p,{**meta,"paper":"#123456"},img)
        with Image.open(p) as paper:assert paper.getpixel((1,0))==(18,52,86,255) and paper.getpixel((0,0))[3]==255
        link=root/"link.png";link.symlink_to(root/"missing")
        refusal(lambda:e.write_new(link,meta,img));assert link.is_symlink()
        refusal(lambda:e.write_new(root/"wrong.exe",meta,img));assert not (root/"wrong.exe").exists()
        assert not list(root.glob(".soul-export-*"))
    # Exact selected Shelf file gets a new flattened editable image receipt.
    import canvas_archive as archive
    with tempfile.TemporaryDirectory() as directory:
        root=Path(directory);home=root/"home";home.mkdir();data=home/"data";data.mkdir();os.environ.update(HOME=str(home),XDG_DATA_HOME=str(data))
        for fmt,suffix in e.FORMATS.items():
            path=root/("reopen"+suffix);m={**meta,"format":fmt,"background":"paper" if fmt in ("jpeg","gif") else "alpha"}
            _,written=e.write_new(path,m,img,True)
            st=path.stat();stamp=lambda n:str(Decimal(n)/Decimal(1_000_000_000));request={"operation":"open-local-image","path":str(path),"identity":[str(st.st_dev),str(st.st_ino)],"size":st.st_size,"modified":stamp(st.st_mtime_ns),"change":stamp(st.st_ctime_ns)}
            imported=archive.run({**request,"operation":"import-local-image"});assert imported["ok"] and "fileTarget" not in imported
            opened=archive.run(request);assert opened["ok"] and opened["image"]["width"]==2 and opened["fileTarget"]["sha256"]==written["sha256"]
            assert opened["fileTarget"]["format"]==fmt and opened["fileTarget"]["path"]==str(path)
            with Image.new("RGBA",(2,2),(80,90,100,255)) as changed:
                updated=e.FileTarget.replace(opened["fileTarget"],lambda out:e.encoded_image(m,changed,out))
                assert updated["sha256"]!=written["sha256"]
            try:archive.run(request)
            except archive.Refused:pass
            else:raise AssertionError("stale Shelf row admitted")
    print("SOUL_CANVAS_EXPORT_CODEC_PASS PNG, JPEG, WebP, flattened SVG, paper/alpha, exclusive destination, strict stream")
if __name__=="__main__":run()
