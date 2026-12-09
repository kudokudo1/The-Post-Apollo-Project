"""Native Qt fixture: render admitted bytes, never resolve arbitrary URLs."""
import os,tempfile,struct,zlib
from pathlib import Path
os.environ["QT_QPA_PLATFORM"]="offscreen"
from PySide6.QtGui import QGuiApplication,QImage,QTextDocument,QTextCursor,QTextImageFormat,QPainter,QColor
from PySide6.QtCore import QByteArray,QBuffer,QIODevice,QUrl,QRectF
from PySide6.QtSvg import QSvgRenderer
import notes_attachment_custody_fixture as a
import notes_attachment_projection_fixture as projection
app=QGuiApplication([])
def chunk(k,d):
    return struct.pack(">I",len(d))+k+d+struct.pack(">I",zlib.crc32(k+d))
png=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",1,1,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(b"\0\0\xff\0"))+chunk(b"IEND",b"")
svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
class Document(QTextDocument):
    def loadResource(self,kind,url):
        return None
with tempfile.TemporaryDirectory(prefix="pa-notes-r1d1-",dir="/tmp") as d:
    root=Path(d);marker=root/"fixture.marker";marker.write_text(a.MARKER);marker.chmod(0o600)
    refs=[a.put(root,"png",png),a.put(root,"svg",svg)]
    rows=projection.project(root,"\n".join("![Image]("+r+")" for r in refs))
    assert len(rows)==2 and all(r["state"]=="ready" for r in rows)
    doc=Document();doc.setTextWidth(240)
    cursor=QTextCursor(doc);cursor.insertText("Report");cursor.insertBlock()
    for row in rows:
        if row["kind"]=="png":
            image=QImage.fromData(row["bytes"],"PNG")
            assert image.pixelColor(0,0)==QColor("#00ff00")
        else:
            renderer=QSvgRenderer(QByteArray(row["bytes"]))
            assert renderer.isValid()
            image=QImage(10,10,QImage.Format.Format_ARGB32);image.fill(0)
            painter=QPainter(image);renderer.render(painter);painter.end()
            assert image.pixelColor(5,5)==QColor("#ff0000")
        url=QUrl(row["ref"])
        doc.addResource(QTextDocument.ResourceType.ImageResource,url,image)
        fmt=QTextImageFormat();fmt.setName(row["ref"]);fmt.setWidth(30);fmt.setHeight(30)
        cursor.insertImage(fmt);cursor.insertBlock()
    cursor.insertText("Checklist: [ ] Review")
    canvas=QImage(240,180,QImage.Format.Format_ARGB32);canvas.fill(QColor("white"))
    painter=QPainter(canvas);doc.drawContents(painter,QRectF(0,0,240,180));painter.end()
    colors={canvas.pixelColor(x,y).name() for x in range(240) for y in range(180)}
    assert "#ff0000" in colors and "#00ff00" in colors
    assert "Report" in doc.toPlainText() and "Checklist: [ ] Review" in doc.toPlainText()
    assert doc.loadResource(QTextDocument.ResourceType.ImageResource,QUrl("file:///etc/passwd")) is None
    assert not (root/a.authority.SOURCE).exists()
print("R1d3 native Qt document pixels, text coexistence and denied resource fallback PASS")

# R2d: actual authority admission, exact custody and native rendering.
media=a.authority.attachment_media
vector=b'''<svg xmlns="http://www.w3.org/2000/svg" width="320" height="200" viewBox="0 0 320 200">
<rect x="1" y="1" width="318" height="198" rx="12" fill="#101018" stroke="#00D8D8" stroke-width="2"/>
<g fill="none" stroke="#00D8D8" stroke-width="2"><path d="M20 44V20H44 M276 20H300V44 M20 156V180H44 M276 180H300V156"/><circle cx="160" cy="100" r="72" opacity=".4"/><circle cx="160" cy="100" r="58"/><ellipse cx="160" cy="100" rx="92" ry="26" opacity=".5"/></g>
<g stroke="#FF00AA" stroke-width="5" fill="none" stroke-linejoin="round"><polygon points="160,46 207,73 207,127 160,154 113,127 113,73"/><path d="M113 73L160 100L207 73 M160 100V154"/></g>
<path d="M160 76L184 100L160 124L136 100Z" fill="#FF9900"/><circle cx="160" cy="100" r="9" fill="#FFFFFF"/>
</svg>'''
media.validate("svg",vector)
renderer=QSvgRenderer(QByteArray(vector))
assert renderer.isValid()
image=QImage(320,200,QImage.Format.Format_ARGB32);image.fill(0)
painter=QPainter(image);renderer.render(painter);painter.end()
assert image.pixelColor(160,100)==QColor("#FFFFFF")
assert image.pixelColor(160,85)==QColor("#FF9900")
assert image.pixelColor(30,30)==QColor("#101018")
for case_index,bad in enumerate((vector.replace(b'M160 76',b'M160'),vector.replace(b'M160 76',b'M160 76 A 5 5 0 2 0 20 20'),vector.replace(b'fill="#FF9900"',b'fill="url(https://example.com/x)"'),vector.replace(b'<circle',b'<circle onclick="alert(1)"',1),vector.replace(b'<circle',b'<image href="file:///etc/passwd"',1),vector.replace(b'<g ',b'<g transform="scale(9)" ',1),b'<!DOCTYPE svg>'+vector)):
    try:media.validate("svg",bad)
    except media.MediaRejected:pass
    else:raise AssertionError(f"invalid SVG admitted: case {case_index}")
for color,pixel,alpha in ((0,b"\x80",255),(4,b"\x80\x40",64)):
    raw=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",1,1,8,color,0,0,0))+chunk(b"IDAT",zlib.compress(b"\0"+pixel))+chunk(b"IEND",b"")
    media.validate("png",raw)
    image=QImage.fromData(raw,"PNG")
    assert not image.isNull() and image.pixelColor(0,0).alpha()==alpha
    assert abs(image.pixelColor(0,0).red()-128)<=2
print("R2d expanded vector native pixels, forbidden SVG features and grayscale PNG PASS")

# R2d.3: bounded arc flags/radii and native scale rendering.
arc=b'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100"><path d="M20 50 A30 30 0 0 1 80 50 L80 60 L20 60 Z" fill="#00D8D8"/><rect x="10" y="35" width="10" height="10" transform="scale(2)" fill="#FF00AA"/></svg>'
media.validate("svg",arc)
renderer=QSvgRenderer(QByteArray(arc));assert renderer.isValid()
image=QImage(100,100,QImage.Format.Format_ARGB32);image.fill(0)
painter=QPainter(image);renderer.render(painter);painter.end()
assert image.pixelColor(50,35)==QColor("#00D8D8")
assert image.pixelColor(30,80)==QColor("#FF00AA")
assert image.pixelColor(50,80).alpha()==0
for bad in (arc.replace(b"A30 30 0 0 1",b"A30 30 0 2 1"),
            arc.replace(b"A30 30",b"A-30 30"),
            arc.replace(b"A30 30",b"A4097 30"),
            arc.replace(b"0 0 1 80 50",b"0 0 1 80"),
            arc.replace(b"scale(2)",b"scale(0)"),
            arc.replace(b"scale(2)",b"scale(8.1)"),
            arc.replace(b'<rect x="10"',b'<g transform="scale(2)"><rect x="10"').replace(b'</svg>',b'</g></svg>')):
    try:media.validate("svg",bad)
    except media.MediaRejected:pass
    else:raise AssertionError("invalid arc or scale admitted")
print("R2d.3 native elliptical arc and scaling pixels, malformed flags and compounded scale rejection PASS")
