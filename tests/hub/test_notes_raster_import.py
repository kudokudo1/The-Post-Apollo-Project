"""Production raster import and native Qt rendering in disposable storage."""
import base64,importlib.util,io,json,os,subprocess,sys,tempfile
from pathlib import Path
from PIL import Image,features
os.environ["QT_QPA_PLATFORM"]="offscreen"
from PySide6.QtGui import QGuiApplication,QImage
ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/notes/json_writer_authority.py"
spec=importlib.util.spec_from_file_location("gate",SCRIPT)
gate=importlib.util.module_from_spec(spec);spec.loader.exec_module(gate)
assert features.check("webp"),"CI must provide WebP decoder"
app=QGuiApplication([])
def encode(fmt,mode="RGB",size=(32,24),**kw):
    image=Image.new(mode,size,(40,120,200,128) if mode=="RGBA" else (40,120,200))
    buf=io.BytesIO();image.save(buf,format=fmt,**kw);return buf.getvalue()
def call(root,op,expected=None,source=None):
    frame={"id":"1","op":op,"expected":expected,"source":source}
    proc=subprocess.run([sys.executable,"-I","-B",str(SCRIPT),str(root)],input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True,timeout=15)
    result=json.loads(proc.stdout);assert result["id"]=="1" and result["op"]==op
    return result
with tempfile.TemporaryDirectory() as d:
    base=Path(d);root=base/"notes"
    assert call(root,"load")["data"]["attachmentPolicy"]=="legacy"
    jpeg=encode("JPEG",quality=95);webp=encode("WEBP","RGBA",lossless=True)
    selected=base/"photo.JPG";selected.write_bytes(jpeg)
    assert call(root,"attachment_select","ABSENT",selected.as_uri())["error"]=="ATTACHMENT_NOT_ACTIVATED"
    backup=call(root,"attachment_backup","ABSENT")["data"]
    assert call(root,"attachment_activate","ABSENT",backup["backupHash"])["ok"]
    refs=[]
    for name,raw in (("photo.JPG",jpeg),("photo.jpeg",jpeg),("alpha.webp",webp)):
        selected=base/name;selected.write_bytes(raw)
        receipt=call(root,"attachment_select","ABSENT",selected.as_uri())
        assert receipt["ok"],receipt
        ref=receipt["data"]["ref"];refs.append(ref)
        assert ref.endswith(".png")
        assert selected.read_bytes()==raw
        resolved=call(root,"attachment_resolve",None,ref)["data"]
        png=base64.b64decode(resolved["base64"])
        assert resolved["bytes"]==len(png)
        gate.attachment_media.validate("png",png)
        decoded=QImage.fromData(png,"PNG")
        assert not decoded.isNull() and decoded.width()==32 and decoded.height()==24
        color=decoded.pixelColor(0,0)
        if name.endswith("webp"):
            assert color.alpha()==128 and abs(color.blue()-200)<=1
        else:
            assert color.alpha()==255 and abs(color.blue()-200)<=4
    assert refs[0]==refs[1]
    animated=io.BytesIO()
    Image.new("RGB",(8,8),"red").save(animated,format="WEBP",save_all=True,append_images=[Image.new("RGB",(8,8),"blue")],duration=100)
    for name,raw in (("wrong.jpg",webp),("broken.jpeg",b"not jpeg"),
                     ("oversized.jpg",encode("JPEG",size=(4097,1))),("animated.webp",animated.getvalue())):
        selected=base/name;selected.write_bytes(raw)
        result=call(root,"attachment_select","ABSENT",selected.as_uri())
        assert result["error"]=="MEDIA_REJECTED",result
    assert call(root,"load")["data"]["sourceHash"]=="ABSENT"
    assert len(list((root/"assets").iterdir()))==2
    # Verify missing optional decoder without uninstalling anything.
    import builtins
    original=builtins.__import__
    def without_pil(name,*args,**kwargs):
        if name=="PIL":raise ImportError("fixture unavailable")
        return original(name,*args,**kwargs)
    builtins.__import__=without_pil
    try:
        try:gate.attachment_media.normalize_raster("jpeg",jpeg)
        except gate.attachment_media.MediaRejected as e:assert str(e)=="IMAGE_DECODER_UNAVAILABLE"
        else:raise AssertionError("decoder failure not reported")
    finally:builtins.__import__=original
print("R2c raster import: actual CLI JPEG/WebP normalization, native Qt pixels, dedup, original source preservation and malformed/animated/oversized/missing-decoder rejection PASS")
