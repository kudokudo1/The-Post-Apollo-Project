"""R0d: disposable attachment rendering and reference integrity.
Only generated fixtures, no shell imports, no user paths, no production storage.
The SVG admission subset is deliberately tiny, not a general sanitizer.
"""
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
import hashlib
import json
import re
import struct
import xml.etree.ElementTree as ET
from pathlib import Path
from tempfile import TemporaryDirectory
from PySide6.QtCore import QBuffer, QByteArray, QIODevice, QUrl, QRectF
from PySide6.QtGui import QGuiApplication, QColor, QImage, QPainter, QTextDocument
from PySide6.QtSvg import QSvgRenderer

app = QGuiApplication([])
MAX_BYTES = 256 * 1024
MAX_SIDE = 512
NS = "{http://www.w3.org/2000/svg}"
SVG = b'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="24"><rect x="0" y="0" width="32" height="24" fill="#55cfca"/></svg>'

def png_fixture():
    img = QImage(32, 24, QImage.Format.Format_ARGB32)
    img.fill(QColor("#c74ec7"))
    buf = QBuffer()
    assert buf.open(QIODevice.OpenModeFlag.WriteOnly)
    assert img.save(buf, "PNG")
    return bytes(buf.data())

def image_for(kind, raw):
    if not raw or len(raw) > MAX_BYTES:
        raise ValueError("asset size")
    if kind == "png":
        if len(raw) < 33 or raw[:8] != b"\x89PNG\r\n\x1a\n" or raw[12:16] != b"IHDR":
            raise ValueError("png header")
        w, h = struct.unpack(">II", raw[16:24])
        if not (0 < w <= MAX_SIDE and 0 < h <= MAX_SIDE):
            raise ValueError("png dimensions")
        img = QImage.fromData(raw, "PNG")
        if img.isNull() or (img.width(), img.height()) != (w, h):
            raise ValueError("png decode")
        return img
    if kind != "svg":
        raise ValueError("unsupported type")
    # No declarations, entities, processing instructions or external references.
    if b"<!" in raw or b"<?" in raw:
        raise ValueError("svg declaration")
    try:
        root = ET.fromstring(raw)
    except ET.ParseError as exc:
        raise ValueError("svg parse") from exc
    if root.tag != NS+"svg" or set(root.attrib) != {"width", "height"}:
        raise ValueError("svg root")
    def number(value):
        if not re.fullmatch(r"[0-9]{1,3}", value):
            raise ValueError("svg number")
        n = int(value)
        if n > MAX_SIDE:
            raise ValueError("svg size")
        return n
    w, h = number(root.attrib["width"]), number(root.attrib["height"])
    if not w or not h or not 1 <= len(root) <= 32:
        raise ValueError("svg dimensions")
    if (root.text or "").strip() or (root.tail or "").strip():
        raise ValueError("svg text")
    for child in root:
        if child.tag != NS+"rect" or len(child) or set(child.attrib) != {"x","y","width","height","fill"}:
            raise ValueError("svg unsupported element")
        if (child.text or "").strip() or (child.tail or "").strip():
            raise ValueError("svg text")
        for name in ("x","y","width","height"):
            number(child.attrib[name])
        if not re.fullmatch(r"#[0-9a-fA-F]{6}", child.attrib["fill"]):
            raise ValueError("svg paint")
    # Render freshly serialized allowlisted XML, never the original untrusted bytes.
    renderer = QSvgRenderer(QByteArray(ET.tostring(root, encoding="utf-8")))
    if not renderer.isValid():
        raise ValueError("svg renderer")
    image = QImage(w, h, QImage.Format.Format_ARGB32)
    image.fill(QColor("transparent"))
    painter = QPainter(image)
    try:
        renderer.render(painter, QRectF(0, 0, w, h))
    finally:
        painter.end()
    return image

class FixtureAssets:
    def __init__(self, root):
        self.root = root
    def put(self, kind, raw):
        image_for(kind, raw)
        key = hashlib.sha256(raw).hexdigest() + "." + kind
        path = self.root / key
        if not path.exists():
            with path.open("xb") as out:
                out.write(raw)
        elif path.read_bytes() != raw:
            raise ValueError("existing asset mismatch")
        return "asset:" + key
    def resolve(self, ref):
        match = re.fullmatch(r"asset:([0-9a-f]{64})\.(png|svg)", ref)
        if not match:
            return None
        path = self.root / (match[1] + "." + match[2])
        if not path.is_file() or path.is_symlink():
            return None
        with path.open("rb") as inp:
            raw = inp.read(MAX_BYTES + 1)
        if hashlib.sha256(raw).hexdigest() != match[1]:
            return None
        try:
            return image_for(match[2], raw)
        except ValueError:
            return None

class Document(QTextDocument):
    def __init__(self, assets):
        super().__init__()
        self.assets = assets
        self.requests = []
    def loadResource(self, kind, url):
        ref = url.toString()
        self.requests.append(ref)
        if kind != QTextDocument.ResourceType.ImageResource:
            return None
        return self.assets.resolve(ref)

def rendered(doc):
    doc.setTextWidth(400)
    doc.adjustSize()
    size = doc.size()
    canvas = QImage(max(1, int(size.width())+1), max(1, int(size.height())+1), QImage.Format.Format_ARGB32)
    canvas.fill(QColor("white"))
    painter = QPainter(canvas)
    try:
        doc.drawContents(painter)
    finally:
        painter.end()
    return canvas

def contains(image, color):
    return any(image.pixelColor(x,y) == QColor(color) for y in range(image.height()) for x in range(image.width()))

results = {}
def probe(name, fn):
    try:
        fn()
        results[name] = {"pass": True}
    except Exception as exc:
        results[name] = {"pass": False, "error": repr(exc)}

def refused(kind, raw):
    try:
        image_for(kind, raw)
    except ValueError:
        return
    raise AssertionError("unexpected admission")

with TemporaryDirectory(prefix="notes-r0d-") as tmp:
    root = Path(tmp)
    assets = FixtureAssets(root)
    def png_render():
        ref = assets.put("png", png_fixture())
        doc = Document(assets)
        doc.setMarkdown("![PNG](" + ref + ")")
        assert contains(rendered(doc), "#c74ec7"), doc.requests
    def svg_render():
        ref = assets.put("svg", SVG)
        doc = Document(assets)
        doc.setMarkdown("![SVG](" + ref + ")")
        assert contains(rendered(doc), "#55cfca"), doc.requests
    def reopen():
        p = assets.put("png", png_fixture())
        s = assets.put("svg", SVG)
        body = "# Synthetic\n\n![PNG](" + p + ")\n\n![SVG](" + s + ")\n"
        path = root / "synthetic.md"
        path.write_bytes(body.encode("utf-8"))
        fresh = Document(FixtureAssets(root))
        fresh.setMarkdown(path.read_bytes().decode("utf-8"))
        image = rendered(fresh)
        assert contains(image, "#55cfca") and contains(image, "#c74ec7"), fresh.requests
        assert path.read_bytes() == body.encode("utf-8")
    def identity():
        raw = png_fixture()
        assert assets.put("png", raw) == assets.put("png", raw)
        assert assets.resolve("asset:" + "0"*64 + ".png") is None
        ref = assets.put("svg", SVG)
        path = root / ref.removeprefix("asset:")
        path.write_bytes(b"changed")
        try:
            assert assets.resolve(ref) is None
        finally:
            path.write_bytes(SVG)
    def blocked_refs():
        doc = Document(assets)
        refs = ["https://example.invalid/a.png", "file:///nonexistent/a.png", "asset:../a.png"]
        for ref in refs:
            assert doc.resource(QTextDocument.ResourceType.ImageResource,QUrl(ref)) is None
        assert len(doc.requests) >= len(refs)
    def rejected_assets():
        for raw in [b"", b"not xml", b"x"*(MAX_BYTES+1),
                    SVG.replace(b'width="32"', b'width="999"'),
                    SVG.replace(b'<rect', b'<image href="https://example.invalid/x"'),
                    SVG.replace(b'fill="#55cfca"', b'fill="url(http://example.invalid/x)"'),
                    SVG.replace(b'</svg>', b'<script>test</script></svg>'),
                    b'<!DOCTYPE svg [<!ENTITY x SYSTEM "file:///nonexistent">]>'+SVG]:
            refused("svg", raw)
        refused("png", b"not png")
        raw = png_fixture()
        refused("png", raw[:16]+struct.pack(">II", 10000, 10000)+raw[24:])
    for name, fn in [("png_document_pixels", png_render), ("svg_document_pixels", svg_render),
                     ("fresh_document_reopen", reopen), ("dedup_missing_tampered", identity),
                     ("unapproved_reference_denial", blocked_refs), ("malformed_oversized_active_rejection", rejected_assets)]:
        probe(name, fn)

print(json.dumps(results, indent=2), flush=True)
raise SystemExit(0 if all(v["pass"] for v in results.values()) else 1)
