"""Independent CMYK device-density proof and actual output transform witness."""
import base64,hashlib,io,os,sys,tempfile
from pathlib import Path
from PIL import Image,ImageCms
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_archive as Archive
import canvas_export as Export
import color_profile_store as Store
from color_profile_proof import atlas,checked_profile,INTENTS
from color_profile_tone import valid
raw=next(p for p in [Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/ghostscript/iccprofiles/default_cmyk.icc")),Path("/usr/share/color/icc/ghostscript/default_cmyk.icc")] if p.is_file()).read_bytes()
source=ImageCms.createProfile("sRGB");target=checked_profile(raw)
tone={"C":{"version":2,"kind":"curves","points":[0,32,64,96,128]},"K":{"version":2,"kind":"levels","inputBlack":0,"inputWhite":255,"gamma":100,"outputBlack":10,"outputWhite":210}}
assert valid(tone) and not valid({"RGB":tone["C"]})
rgb=Image.new("RGB",(1,1),(0,255,0))
for intent in ("relative","absolute"):
    enter=ImageCms.buildTransform(source,target,"RGB","CMYK",renderingIntent=INTENTS[intent])
    c,m,y,k=ImageCms.applyTransform(rgb,enter).getpixel((0,0))
    # Independent mathematical witness: actual curve halves C, only K
    # levels remap 0..255 to 10..210. M/Y are bit-exact unmodified.
    mapped=(int(c*128/255+0.5),m,y,int(10+200*k/255+0.5))
    # Fixed knots at 0/64/128/192/255 have slopes .5 except final 32/63.
    mapped=(int((c/2 if c<=192 else 96+(c-192)*32/63)+0.5),m,y,mapped[3])
    corrected=Image.new("CMYK",(1,1),mapped)
    leave=ImageCms.buildTransform(target,source,"CMYK","RGB",renderingIntent=INTENTS["absolute" if intent=="absolute" else "relative"])
    expected=ImageCms.applyTransform(corrected,leave).getpixel((0,0))
    data=atlas(raw,intent,tone=tone)
    assert data["tone"]==tone
    im=Image.open(io.BytesIO(base64.b64decode(data["lut"].split(",",1)[1])))
    assert im.getpixel((0,64))==expected,(intent,im.getpixel((0,64)),expected)
    with tempfile.TemporaryDirectory() as root:
        old=os.environ.get("XDG_DATA_HOME");os.environ["XDG_DATA_HOME"]=root
        try:
            assets=Archive.asset_folder(Archive.folder(True),True)
            q,path=Store.admit_proof_bytes(assets,raw,intent,hashlib.sha256(raw).hexdigest(),tone)
            assert Store.verify(assets,q)==path and q["tone"]==tone
            header={"format":"tiff","width":1,"height":1,"dpi":96,"paper":"#ffffff","name":"Tone","background":"paper","target":None,"outputProfile":q,"embedIcc":True}
            Export.header(header);out=io.BytesIO();Export.encoded_image(header,rgb.convert("RGBA"),out);out.seek(0)
            im=Image.open(out)
            assert im.mode=="CMYK" and im.getpixel((0,0))==mapped and im.info["icc_profile"]==raw
        finally:
            if old is None:os.environ.pop("XDG_DATA_HOME",None)
            else:os.environ["XDG_DATA_HOME"]=old
    print("CMYK_TONE_WITNESS",intent,(c,m,y,k),mapped,expected)
print("CMYK_TONE_PASS exact device-channel map, independent display proof and actual output TIFF")
