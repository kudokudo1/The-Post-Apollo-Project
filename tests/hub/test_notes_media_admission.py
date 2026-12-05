import json,struct,zlib,tempfile
from pathlib import Path
import notes_media_admission_fixture as m
import notes_attachment_custody_fixture as a
def chunk(k,d):
    return struct.pack(">I",len(d))+k+d+struct.pack(">I",zlib.crc32(k+d))
def png(w=1,h=1,pixels=b"\0\xff\0\0"):
    return b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(pixels))+chunk(b"IEND",b"")
SVG=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
def selected(root,kind,raw):
    p=root/("selected."+kind);p.write_bytes(raw);return p
def denied(root,kind,raw):
    try:m.import_selected(root,selected(root,kind,raw),kind)
    except a.Refused:pass
    else:raise AssertionError("admitted invalid media")
    assert not (root/"assets").exists()
def valid(root):
    for kind,raw in [("png",png()),("svg",SVG)]:
        ref=m.import_selected(root,selected(root,kind,raw),kind)
        assert a.resolve(root,ref)==raw
        assert m.import_selected(root,root/("selected."+kind),kind)==ref
def invalid_png(root):
    for raw in [b"not png",png()[:-1],png()+b"x",png(1025),png(pixels=b"\5\0\0\0"),png(pixels=b"x"*100000),png()[:29]+b"xxxx"+png()[33:]]:denied(root,"png",raw)
def invalid_svg(root):
    for raw in [SVG.replace(b"<rect",b"<script"),SVG.replace(b"#ff0000",b"url(https://example.com)"),b"<!DOCTYPE svg>"+SVG,SVG.replace(b'width="10"',b'width="9999"'),SVG.replace(b"<rect",b'<rect onclick="x"'),SVG.replace(b"<rect",b"<image")]:denied(root,"svg",raw)
def unsafe(root):
    p=root/"selected.png";p.symlink_to("/dev/null")
    try:m.import_selected(root,p,"png")
    except OSError:pass
    else:raise AssertionError("symlink admitted")
    assert not (root/"assets").exists()
results={}
for name,fn in [("valid_png_svg_custody",valid),("invalid_png",invalid_png),("invalid_svg",invalid_svg),("unsafe_selection",unsafe)]:
    with tempfile.TemporaryDirectory(prefix="pa-notes-r1d1-",dir="/tmp") as d:
        root=Path(d);marker=root/"fixture.marker";marker.write_text(a.MARKER);marker.chmod(0o600)
        try:fn(root);results[name]={"pass":True}
        except Exception as e:results[name]={"pass":False,"error":repr(e)}
print(json.dumps(results,indent=2))
raise SystemExit(0 if all(v["pass"] for v in results.values()) else 1)
