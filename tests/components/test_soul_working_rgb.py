"""Real working RGB assignment, embedded image open and source-tagged exports."""
import base64
import io
import json
import os
from pathlib import Path
import sys
import tempfile
import subprocess
from decimal import Decimal
from PIL import Image, ImageCms
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_archive as Archive
import canvas_export as Export
import color_profile_proof as Proof
from color_profile_store import working_receipt

paths=[Path(os.environ.get("PA_TEST_WORKING_ICC","/usr/share/color/icc/colord/AdobeRGB1998.icc")),Path("/usr/share/ghostscript/iccprofiles/a98.icc"),Path("/usr/share/color/icc/ghostscript/a98.icc")]
raw=next(p for p in paths if p.is_file()).read_bytes()
profile=working_receipt(raw)
fixture=os.environ.get("PA_SOUL_WORKING_TEST_OUTPUT")
if fixture:
    r=Proof.atlas(raw,"relative",source_only=True)
    Path(fixture).write_bytes(base64.b64decode(r["lut"].split(",",1)[1]))
with tempfile.TemporaryDirectory() as temp:
    old=os.environ.get("XDG_DATA_HOME");os.environ["XDG_DATA_HOME"]=temp
    try:
        img=Image.new("RGBA",(4,4),(80,160,120,173))
        stream=io.BytesIO();img.save(stream,format="PNG",icc_profile=raw)
        result=Archive.admit_picture(stream.getvalue(),"png",retain_rgb_source=True)
        assert result["working"]["profile"]==profile
        internal=Archive.read_asset(Archive.folder(False),result["image"])
        with Image.open(internal) as pixels:
            assert pixels.getpixel((0,0))==(80,160,120,173) and not pixels.info.get("icc_profile")
        # A file object imported into a different working space must actually
        # convert, not simply relabel its original numeric pixels.
        imported=Archive.admit_picture(stream.getvalue(),"png",convert_for_target=True)
        expected=ImageCms.applyTransform(img.convert("RGB"),Proof.working_profile(raw)[1]).getpixel((0,0))
        with Image.open(Archive.read_asset(Archive.folder(False),imported["image"])) as pixels:
            assert pixels.getpixel((0,0))==expected+(173,)
        untagged=io.BytesIO();img.save(untagged,format="PNG")
        into_working=Archive.admit_picture(untagged.getvalue(),"png",convert_for_target=True,target_working=profile)
        source=ImageCms.createProfile("sRGB");target=Proof.checked_profile(raw)
        expected2=ImageCms.applyTransform(img.convert("RGB"),ImageCms.buildTransform(source,target,"RGB","RGB",renderingIntent=1)).getpixel((0,0))
        with Image.open(Archive.read_asset(Archive.folder(False),into_working["image"])) as pixels:
            assert pixels.getpixel((0,0))==expected2+(173,)
        for fmt in ("png","jpeg","webp","svg","gif"):
            background="paper" if fmt in ("jpeg","gif") else "alpha"
            meta={"format":fmt,"width":4,"height":4,"dpi":96,"paper":"#ffffff" if background=="paper" else None,"name":"Working","background":background,"target":None,"workingProfile":profile}
            Export.header(meta)
            out=io.BytesIO();Export.encoded_image(meta,img,out)
            if fmt=="svg":
                import base64,re
                blob=re.search(rb"data:image/png;base64,([A-Za-z0-9+/=]+)",out.getvalue()).group(1)
                out=io.BytesIO(base64.b64decode(blob))
            out.seek(0)
            with Image.open(out) as pixels:
                if fmt=="gif":
                    flat=Image.new("RGBA",img.size,"white"); flat.alpha_composite(img)
                    direct=ImageCms.applyTransform(flat.convert("RGB"),Proof.working_profile(raw)[1])
                    assert pixels.convert("RGB").getpixel((0,0))==direct.getpixel((0,0))
                else:
                    assert pixels.info.get("icc_profile")==raw,(fmt,len(pixels.info.get("icc_profile",b"")))
                    if fmt in ("png","webp","svg"):assert pixels.convert("RGBA").getpixel((0,0))==(80,160,120,173)
        # Actual streamed export and exact Credenza folder receipt, followed
        # by a real open-local-image receipt from that tagged output.
        folder=Path(temp);st=folder.stat()
        meta={"format":"png","width":4,"height":4,"dpi":96,"paper":None,"name":"Working","background":"alpha","target":None,"workingProfile":profile,
              "destination":{"folder":str(folder),"parent":[str(st.st_dev),str(st.st_ino)],"name":"Working.png"}}
        lines=[meta,{"x":0,"y":0,"width":4,"height":4,"rgba":base64.b64encode(img.tobytes()).decode("ascii")},{"end":True}]
        proc=subprocess.run([sys.executable,"-B",str(ROOT/"scripts/soul/canvas_export.py")],input="".join(json.dumps(x)+"\n" for x in lines),text=True,capture_output=True,check=True)
        assert json.loads(proc.stdout)["ok"]
        local=folder/"Working.png";st=local.stat()
        with Image.open(local) as pixels:assert pixels.info["icc_profile"]==raw and pixels.getpixel((0,0))==(80,160,120,173)
        receipt={"operation":"open-local-image","path":str(local),"identity":[str(st.st_dev),str(st.st_ino)],"size":st.st_size,"modified":str(Decimal(st.st_mtime_ns)/1000000000),"change":str(Decimal(st.st_ctime_ns)/1000000000)}
        opened_local=Archive.run(receipt);assert opened_local["working"]["profile"]==profile
        mark={"kind":"stroke","tool":"pencil","color":"#50a078","width":3,"opacity":100,"points":[[10,10],[20,20]]}
        layer={"id":"layer-1","name":"Paint","visible":True,"opacity":100,"content":[mark]}
        board={"version":1,"name":"Working profile","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"workingProfile":profile}
        entry=Archive.run({"operation":"save","source":None,"document":board})["entry"]
        opened=Archive.run({"operation":"open","ref":entry["ref"]})
        assert opened["entry"]["document"]==board and opened["assetSources"][profile["digest"]]==result["working"]["source"]
    finally:
        if old is None:os.environ.pop("XDG_DATA_HOME",None)
        else:os.environ["XDG_DATA_HOME"]=old
native=os.environ.get("PA_SOUL_WORKING_NATIVE_DIR")
if native:
    source_pixel=(80,160,120)
    cmyk_paths=[Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/ghostscript/iccprofiles/default_cmyk.icc")),Path("/usr/share/color/icc/ghostscript/default_cmyk.icc")]
    cmyk=next(p for p in cmyk_paths if p.is_file()).read_bytes()
    for name,t in (("display",Proof.working_profile(raw)[1]),("proof",Proof.transform(cmyk,"relative",raw)[0])):
        expected=ImageCms.applyTransform(Image.new("RGB",(1,1),source_pixel),t).getpixel((0,0))
        with Image.open(Path(native)/("working-"+name+".png")) as shot:actual=shot.getpixel((150,75))
        assert all(abs(v-e)<=3 for v,e in zip(actual,expected+(255,))),(name,actual,expected)
        print("WORKING_NATIVE_PIXEL",name,actual,expected)
print("WORKING_RGB_PASS: embedded RGB source retained, exact raw samples, independent source ICC export, GIF real sRGB conversion, cold source receipt")
