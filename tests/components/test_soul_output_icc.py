"""Actual one-way RGB/CMYK output conversion; selected format and exact ICC."""
import base64
from decimal import Decimal
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from PIL import Image, ImageCms
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_archive as Archive
import canvas_export as Export
import color_profile_store as Store
from color_profile_proof import checked_profile,INTENTS
source_path=next(p for p in [Path(os.environ.get("PA_TEST_WORKING_ICC","/usr/share/color/icc/colord/AdobeRGB1998.icc")),Path("/usr/share/ghostscript/iccprofiles/a98.icc"),Path("/usr/share/color/icc/ghostscript/a98.icc")] if p.is_file())
cmyk_path=next(p for p in [Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/ghostscript/iccprofiles/default_cmyk.icc")),Path("/usr/share/color/icc/ghostscript/default_cmyk.icc")] if p.is_file())
raw=source_path.read_bytes();cm=cmyk_path.read_bytes()
srgb=ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
source_rgb=Image.new("RGBA",(16,16),(80,160,120,173))
with tempfile.TemporaryDirectory() as temp:
    env=dict(os.environ,XDG_DATA_HOME=temp)
    old=os.environ.get("XDG_DATA_HOME");os.environ["XDG_DATA_HOME"]=temp
    try:
        assets=Archive.asset_folder(Archive.folder(True),True)
        source,_=Store.admit_working_bytes(assets,raw)
        rgb_out,_=Store.admit_proof_bytes(assets,srgb,"relative",hashlib.sha256(srgb).hexdigest())
        cmyk_out,_=Store.admit_proof_bytes(assets,cm,"absolute",hashlib.sha256(cm).hexdigest())
        def render(fmt,profile,alpha=True,embed=True):
            paper=None if alpha else "#ffffff"
            meta={"format":fmt,"width":16,"height":16,"dpi":300,"paper":paper,"name":"Proof output","background":"alpha" if alpha else "paper","target":None,"workingProfile":source,"outputProfile":profile,"embedIcc":embed}
            Export.header(meta)
            out=io.BytesIO();Export.encoded_image(meta,source_rgb,out);out.seek(0)
            return meta,out
        src=checked_profile(raw);target=checked_profile(srgb)
        transform=ImageCms.buildTransform(src,target,"RGB","RGB",renderingIntent=INTENTS["relative"])
        expected=ImageCms.applyTransform(source_rgb.convert("RGB"),transform).getpixel((0,0))
        for fmt in ("png","webp","tiff","svg"):
            _,out=render(fmt,rgb_out)
            if fmt=="svg":
                import re
                out=io.BytesIO(base64.b64decode(re.search(rb"base64,([A-Za-z0-9+/=]+)",out.getvalue()).group(1)))
            with Image.open(out) as decoded:assert decoded.info["icc_profile"]==srgb and decoded.convert("RGBA").getpixel((0,0))==expected+(173,),fmt
        _,out=render("png",rgb_out,embed=False)
        with Image.open(out) as im:assert not im.info.get("icc_profile") and im.getpixel((0,0))==expected+(173,)
        # Actual RGB artwork+paper flatten enters CMYK profile via chosen
        # output intent, compared to an independent direct transform.
        flat=Image.new("RGBA",source_rgb.size,"white");flat.alpha_composite(source_rgb)
        transform=ImageCms.buildTransform(src,checked_profile(cm),"RGB","CMYK",renderingIntent=INTENTS["absolute"])
        expected_cmyk=ImageCms.applyTransform(flat.convert("RGB"),transform).getpixel((0,0))
        for fmt in ("jpeg","tiff"):
            meta,out=render(fmt,cmyk_out,alpha=False)
            with Image.open(out) as im:
                assert im.mode=="CMYK" and im.info["icc_profile"]==cm
                assert all(abs(a-b)<=(2 if fmt=="jpeg" else 0) for a,b in zip(im.getpixel((8,8)),expected_cmyk)),(fmt,im.getpixel((8,8)),expected_cmyk)
        for fmt in ("png","webp","svg","gif"):
            try:render(fmt,cmyk_out,alpha=False)
            except ValueError:pass
            else:raise AssertionError(fmt)
        try:render("tiff",cmyk_out,alpha=True)
        except ValueError:pass
        else:raise AssertionError("CMYK alpha falsely admitted")
        # Actual streamed TIFF encoder, exact first-party folder receipt and
        # subsequent local Open preserve the existing output profile identity.
        folder=Path(temp);st=folder.stat()
        meta,out=render("tiff",cmyk_out,alpha=False)
        meta["destination"]={"folder":str(folder),"parent":[str(st.st_dev),str(st.st_ino)],"name":"CMYK.tiff"}
        frames=[meta,{"x":0,"y":0,"width":16,"height":16,"rgba":base64.b64encode(source_rgb.tobytes()).decode("ascii")},{"end":True}]
        proc=subprocess.run([sys.executable,"-B",str(ROOT/"scripts/soul/canvas_export.py")],input="".join(json.dumps(x)+"\n" for x in frames),text=True,capture_output=True,env=env,check=True)
        assert json.loads(proc.stdout)["ok"]
        path=folder/"CMYK.tiff";st=path.stat()
        with Image.open(path) as im:assert im.mode=="CMYK" and im.info["icc_profile"]==cm and im.getpixel((8,8))==expected_cmyk
        request={"operation":"open-local-image","path":str(path),"identity":[str(st.st_dev),str(st.st_ino)],"size":st.st_size,"modified":str(Decimal(st.st_mtime_ns)/1000000000),"change":str(Decimal(st.st_ctime_ns)/1000000000)}
        reopened=Archive.run(request)
        assert reopened["openedOutputProfile"]["digest"]==cmyk_out["digest"] and reopened["openedOutputProfile"]["space"]=="CMYK" and reopened["fileTarget"]["background"]=="paper"
        assert "working" not in reopened and not reopened.get("requiresSaveAs")
        print("OUTPUT_ICC_CMYK",expected_cmyk,"RGB",expected)
    finally:
        if old is None:os.environ.pop("XDG_DATA_HOME",None)
        else:os.environ["XDG_DATA_HOME"]=old
print("OUTPUT_ICC_PASS: actual direct RGB/CMYK conversion, exact ICC embedding, alpha/format constraints, streamed CMYK TIFF/reopen")
