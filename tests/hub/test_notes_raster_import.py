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

# R2d.2: original SVG bytes through production selection and native rendering.
paint_svg=b'''<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100">
<defs><linearGradient id="linear"><stop offset="0%" stop-color="#FF00AA"/><stop offset="100%" stop-color="#00D8D8"/></linearGradient><radialGradient id="radial"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#FF9900"/></radialGradient></defs>
<rect x="0" y="0" width="160" height="100" fill="#101018"/>
<rect x="10" y="10" width="60" height="30" fill="url(#linear)"/>
<circle cx="120" cy="25" r="20" fill="url(#radial)"/>
<g transform="translate(60,50)"><rect x="0" y="0" width="20" height="20" fill="#00D8D8"/></g>
<rect x="110" y="60" width="20" height="20" fill="#FF00AA" transform="rotate(45 120 70)"/>
</svg>'''
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtCore import QByteArray
from PySide6.QtGui import QPainter,QColor
with tempfile.TemporaryDirectory() as d:
    base=Path(d);root=base/"notes"
    assert call(root,"load")["ok"]
    backup=call(root,"attachment_backup","ABSENT")["data"]
    assert call(root,"attachment_activate","ABSENT",backup["backupHash"])["ok"]
    selected=base/"paint.svg";selected.write_bytes(paint_svg)
    result=call(root,"attachment_select","ABSENT",selected.as_uri())
    assert result["ok"],result
    ref=result["data"]["ref"]
    assert ref.endswith(".svg")
    resolved=call(root,"attachment_resolve",None,ref)["data"]
    assert base64.b64decode(resolved["base64"])==paint_svg
    renderer=QSvgRenderer(QByteArray(paint_svg))
    assert renderer.isValid()
    canvas=QImage(160,100,QImage.Format.Format_ARGB32);canvas.fill(0)
    painter=QPainter(canvas);renderer.render(painter);painter.end()
    assert canvas.pixelColor(12,25).red()>220
    assert canvas.pixelColor(67,25).green()>190
    assert canvas.pixelColor(120,25).blue()>220
    assert canvas.pixelColor(70,60)==QColor("#00D8D8")
    assert canvas.pixelColor(120,70)==QColor("#FF00AA")
    assert canvas.pixelColor(111,61)==QColor("#101018")
    for bad in (
        paint_svg.replace(b"url(#linear)",b"url(https://example.com/a)"),
        paint_svg.replace(b"url(#linear)",b"url(#missing)"),
        paint_svg.replace(b'id="radial"',b'id="linear"'),
        paint_svg.replace(b'id="linear"',b'id="linear" href="#radial"'),
        paint_svg.replace(b'offset="100%"',b'offset="110%"'),
        paint_svg.replace(b'<stop offset="0%"',b'<stop offset="90%"').replace(b'offset="100%"',b'offset="10%"'),
        paint_svg.replace(b'translate(60,50)',b'scale(100)'),
        paint_svg.replace(b'translate(60,50)',b'translate(60,50) rotate(2) rotate(3)'),
        paint_svg.replace(b'<rect x="0" y="0" width="20"',b'<rect transform="rotate(2)" x="0" y="0" width="20"'),
        paint_svg.replace(b'<defs>',b'<defs><script/>'),
    ):
        selected.write_bytes(bad)
        result=call(root,"attachment_select","ABSENT",selected.as_uri())
        assert result["error"]=="MEDIA_REJECTED",result
    assert len(list((root/"assets").iterdir()))==1
    assert base64.b64decode(call(root,"attachment_resolve",None,ref)["data"]["base64"])==paint_svg
    assert call(root,"load")["data"]["sourceHash"]=="ABSENT"
print("R2d.2 local gradient/rigid transform production custody, native Qt pixels, external and nested reference rejection PASS")

# R2d.4: combined transforms preserve native rendering and refuse repeated scale.
combined=paint_svg.replace(b'translate(60,50)',b'translate(60,50) rotate(90) scale(2)')
gate.attachment_media.validate("svg",combined)
renderer=QSvgRenderer(QByteArray(combined));assert renderer.isValid()
canvas=QImage(160,100,QImage.Format.Format_ARGB32);canvas.fill(0)
painter=QPainter(canvas);renderer.render(painter);painter.end()
assert canvas.pixelColor(40,70)==QColor("#00D8D8")
assert canvas.pixelColor(70,60)==QColor("#101018")
for transform in (b'scale(2) scale(2)',b'translate(60,50) rotate(361)',b'translate(60,50) scale(9)',b'matrix(1 0 0 1 0 0)',b'translate(60,50) scale(2) garbage',b'translate(60,50) scale(2),'):
    bad=paint_svg.replace(b'translate(60,50)',transform)
    try:gate.attachment_media.validate("svg",bad)
    except gate.attachment_media.MediaRejected:pass
    else:raise AssertionError("invalid transform admitted: "+repr(transform))
print("R2d.4 combined transform native pixels and cumulative-scale guard PASS")


# R2f: complete practical static imports through the released CLI.
import struct,zlib
def encoded(image,fmt,**kw):
    out=io.BytesIO()
    image.save(out,format=fmt,**kw)
    return out.getvalue()
def chunk(kind,payload):
    return struct.pack(">I",len(payload))+kind+payload+struct.pack(">I",zlib.crc32(kind+payload))
palette=Image.new("P",(32,24),0)
palette.putpalette([40,120,200,255,0,255]+[0]*762)
palette.putpixel((1,0),1)
indexed=encoded(palette,"PNG",bits=1,transparency=1)
rgb=encode("PNG")
mono=encoded(Image.new("1",(32,24),1),"PNG")
gif=encoded(palette,"GIF",transparency=1)
bmp=encode("BMP")
tiff=encode("TIFF")
animated_gif=encoded(Image.new("RGB",(8,8),"red"),"GIF",save_all=True,append_images=[Image.new("RGB",(8,8),"blue")],duration=100)
multipage=encoded(Image.new("RGB",(8,8),"red"),"TIFF",save_all=True,append_images=[Image.new("RGB",(8,8),"blue")])
vector=b'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="24" viewBox="0 0 32 24"><rect width="32" height="24" fill="#2878c8"/></svg>'
vectors=[vector.replace(b'width="32" height="24" viewBox',b'viewBox',1),vector.replace(b'width="32" height="24"',b'width="32px" height="24px"',1),b'<?xml version="1.0" encoding="UTF-8"?>\n'+vector]
with tempfile.TemporaryDirectory() as d:
    base=Path(d);root=base/"notes"
    assert call(root,"load")["ok"]
    backup=call(root,"attachment_backup","ABSENT")["data"]
    assert call(root,"attachment_activate","ABSENT",backup["backupHash"])["ok"]
    for name,raw in (("standard.png",rgb),("indexed.PNG",indexed),("mono.png",mono),("palette.GIF",gif),("bitmap.BMP",bmp),("scan.TIF",tiff),("scan.tiff",tiff)):
        path=base/name;path.write_bytes(raw)
        result=call(root,"attachment_select","ABSENT",path.as_uri())
        assert result["ok"],(name,result)
        ref=result["data"]["ref"];assert ref.endswith(".png")
        stored=base64.b64decode(call(root,"attachment_resolve",None,ref)["data"]["base64"])
        gate.attachment_media.validate("png",stored)
        assert path.read_bytes()==raw
        if name=="standard.png": assert stored==raw
        image=QImage.fromData(stored,"PNG")
        assert not image.isNull() and (image.width(),image.height())==(32,24)
        if name=="mono.png": assert image.pixelColor(0,0)==QColor("white")
        else: assert image.pixelColor(0,0)==QColor("#2878c8"),name
        if name in ("indexed.PNG","palette.GIF"): assert image.pixelColor(1,0).alpha()==0
    for i,raw in enumerate(vectors):
        path=base/f"vector{i}.svg";path.write_bytes(raw)
        result=call(root,"attachment_select","ABSENT",path.as_uri())
        assert result["ok"],result
        ref=result["data"]["ref"];assert ref.endswith(".svg")
        assert base64.b64decode(call(root,"attachment_resolve",None,ref)["data"]["base64"])==raw
        renderer=QSvgRenderer(QByteArray(raw));assert renderer.isValid()
        canvas=QImage(32,24,QImage.Format.Format_ARGB32);canvas.fill(0)
        painter=QPainter(canvas);renderer.render(painter);painter.end()
        assert canvas.pixelColor(16,12)==QColor("#2878c8")
    inventory=sorted(p.name for p in (root/"assets").iterdir())
    bad_png=bytearray(indexed);bad_png[-1]^=1
    for name,raw in (
        ("animated.gif",animated_gif),("multipage.tiff",multipage),("mismatch.bmp",gif),
        ("broken.png",bytes(bad_png)),("animation.png",indexed[:33]+chunk(b"acTL",struct.pack(">II",2,0))+indexed[33:]),
        ("metadata.png",indexed[:33]+chunk(b"tEXt",b"k\0v")+indexed[33:]),
        ("unsafe.svg",b'<?xml version="1.0"?><?other x?>'+vector),
        ("huge.svg",vectors[0].replace(b'0 0 32 24',b'0 0 1025 24')),
        ("partial.svg",vector.replace(b'height="24" ',b'',1)),
    ):
        path=base/name;path.write_bytes(raw)
        result=call(root,"attachment_select","ABSENT",path.as_uri())
        assert result.get("error")=="MEDIA_REJECTED",(name,result)
        assert path.read_bytes()==raw
    assert sorted(p.name for p in (root/"assets").iterdir())==inventory
    assert call(root,"load")["data"]["sourceHash"]=="ABSENT"
print("R2f expanded static raster and SVG production imports, native pixels, source preservation and refusal guards PASS")


# Final combined draft-to-disk qualification: use the actual JS editing
# policies and released CLI, then restart/read and check the asset bytes.
with tempfile.TemporaryDirectory() as d:
    base=Path(d);root=base/"notes"
    assert call(root,"load")["ok"]
    backup=call(root,"attachment_backup","ABSENT")["data"]
    assert call(root,"attachment_activate","ABSENT",backup["backupHash"])["ok"]
    path=base/"diagram.svg";path.write_bytes(vector)
    result=call(root,"attachment_select","ABSENT",path.as_uri())
    assert result["ok"],result
    ref=result["data"]["ref"]
    js=r"""
const fs=require('fs'),vm=require('vm'),assert=require('assert/strict');
const draft=vm.createContext({}),presentation=vm.createContext({});
for(const [ctx,path] of [[draft,'NoteAttachmentDraftPolicy.js'],[presentation,'NoteAttachmentPresentationPolicy.js']])
    vm.runInContext(fs.readFileSync('widgets/hub/'+path,'utf8').replace('.pragma library',''),ctx);
const ref=process.argv[1];
let body='First paragraph';
const ins=draft.insert(body,body,ref,'Diagram',65536);
body+=ins.text;
body+='\nSecond paragraph';
function change(action,label){
    const row=presentation.segments(body,[]).find(r=>r.kind==='attachment');
    const e=draft.edit(body,body,row.start,row.end,row.ref,action,label,65536);
    assert.ok(e,action);
    body=body.slice(0,e.from)+e.replacement+body.slice(e.to);
}
change('caption','New caption');
change('layout','50:right');
change('move','down');
const row=presentation.segments(body,[]).find(r=>r.kind==='text');
const e=presentation.textEdit(body,body,row.start,row.end,'Updated paragraph\n\nSecond paragraph\n\n',[],65536);
assert.ok(e);
body=body.slice(0,e.from)+e.replacement+body.slice(e.to);
process.stdout.write(body);
"""
    body=subprocess.check_output(["node","-e",js,ref],cwd=ROOT,text=True)
    assert body=="Updated paragraph\n\nSecond paragraph\n\n![New caption]("+ref+' "pa-layout:50:right")' or body=="Updated paragraph\n\nSecond paragraph\n\n![New caption]("+ref+' "pa-layout:50:right")\n'
    fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
    doc=fixtures[-1]
    doc["notes"][0]["body"]=body
    source=json.dumps(doc,ensure_ascii=False)+"\n"
    saved=call(root,"save","ABSENT",source)
    assert saved["ok"],saved
    loaded=call(root,"load")["data"]
    assert json.loads(loaded["source"])["notes"][0]["body"]==body
    assert base64.b64decode(call(root,"attachment_resolve",None,ref)["data"]["base64"])==vector
print("R2 final combined editing policy, explicit durable save, fresh-process reload and original asset preservation PASS")
