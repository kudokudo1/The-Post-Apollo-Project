"""R0e synthetic format-overlay experiment. No production schema or user data.
The Markdown source is authoritative; formatting offsets are plain-text UTF-16
positions tied to an exact source hash. Stale or unsupported overlays fail closed.
"""
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from PySide6.QtGui import QGuiApplication, QTextDocument, QTextCursor, QTextCharFormat, QColor, QTextBlockFormat

app = QGuiApplication([])
SOURCE = "# Report 🌲\n\n**Synthetic** paragraph\n\n- [ ] First\n- [x] Second\n\n| A | B |\n| --- | --- |\n| 1 | 2 |\n"
MAX_SOURCE = 65536
MAX_SPANS = 128

class Document(QTextDocument):
    def loadResource(self, kind, url):
        return None

def digest(source):
    return hashlib.sha256(source.encode("utf-8")).hexdigest()

def units(text):
    return len(text.encode("utf-16-le")) // 2

def envelope(source, spans):
    return {"version":1, "source":source, "sourceHash":digest(source), "spans":spans}

def restore(record):
    if type(record) is not dict or set(record) != {"version","source","sourceHash","spans"} or type(record["version"]) is not int or record["version"] != 1:
        raise ValueError("schema")
    source, spans = record["source"], record["spans"]
    if type(source) is not str or units(source) > MAX_SOURCE or record["sourceHash"] != digest(source):
        raise ValueError("source")
    if type(spans) is not list or len(spans) > MAX_SPANS:
        raise ValueError("spans")
    doc = Document()
    doc.setMarkdown(source)
    plain = doc.toPlainText()
    boundaries = {0}
    pos = 0
    for char in plain:
        pos += units(char)
        boundaries.add(pos)
    last = 0
    for span in spans:
        if type(span) is not dict or set(span) != {"start","end","color","size"}:
            raise ValueError("span schema")
        start, end = span["start"], span["end"]
        if type(start) is not int or type(end) is not int or not last <= start < end or start not in boundaries or end not in boundaries:
            raise ValueError("range")
        if type(span["color"]) is not str or len(span["color"]) != 7 or span["color"][0] != "#" or any(c not in "0123456789abcdefABCDEF" for c in span["color"][1:]):
            raise ValueError("color")
        if type(span["size"]) is not int or not 8 <= span["size"] <= 48:
            raise ValueError("size")
        cursor = QTextCursor(doc)
        cursor.setPosition(start)
        cursor.setPosition(end, QTextCursor.MoveMode.KeepAnchor)
        # V0 deliberately allows only one ordinary text block per span.
        if "\u2029" in cursor.selectedText() or "\ufffc" in cursor.selectedText():
            raise ValueError("structural selection")
        fmt = QTextCharFormat()
        fmt.setForeground(QColor(span["color"]))
        fmt.setFontPointSize(span["size"])
        cursor.mergeCharFormat(fmt)
        last = end
    return doc

def selection(source, word):
    doc = Document()
    doc.setMarkdown(source)
    cursor = doc.find(word)
    assert not cursor.isNull()
    return {"start":cursor.selectionStart(),"end":cursor.selectionEnd(),"color":"#55cfca","size":19}

def format_at(doc, word):
    cursor = doc.find(word)
    assert not cursor.isNull()
    return cursor.charFormat()

def marker(doc, label):
    block = doc.begin()
    while block.isValid():
        if block.text() == label:
            return block.blockFormat().marker()
        block = block.next()
    raise AssertionError("missing marker")

def sample():
    return envelope(SOURCE, [selection(SOURCE,"Synthetic")])

def styled(doc):
    fmt = format_at(doc, "Synthetic")
    return fmt.foreground().color() == QColor("#55cfca") and fmt.fontPointSize() == 19 and fmt.fontWeight() >= 700

def style_restore():
    assert styled(restore(sample()))

def source_export():
    record = sample()
    doc = restore(record)
    assert record["source"] == SOURCE
    plain = Document()
    plain.setMarkdown(record["source"])
    assert plain.toPlainText() == doc.toPlainText()
    assert not styled(plain)
    assert marker(doc,"First") == QTextBlockFormat.MarkerType.Unchecked
    assert marker(doc,"Second") == QTextBlockFormat.MarkerType.Checked
    assert doc.find("1").currentTable() is not None

def reopen():
    record = sample()
    with TemporaryDirectory(prefix="notes-r0e-") as root:
        path = Path(root) / "synthetic.json"
        path.write_text(json.dumps(record, ensure_ascii=False), encoding="utf-8")
        fresh = json.loads(path.read_text(encoding="utf-8"))
        assert fresh == record and styled(restore(fresh))

def rejected(record):
    try:
        restore(record)
    except ValueError:
        return
    raise AssertionError("invalid overlay admitted")

def stale():
    record = sample()
    record["source"] = "New prefix\n\n" + SOURCE
    rejected(record)

def malformed():
    for change in [{"size":999},{"color":"url(file:///tmp/test)"},{"start":-1},{"end":999999},{"end":True}]:
        record = sample()
        record["spans"][0].update(change)
        rejected(record)
    record = sample()
    record["spans"].append(dict(record["spans"][0]))
    rejected(record)
    record = sample()
    record["version"] = 2
    rejected(record)

def unicode_boundary():
    doc = Document()
    doc.setMarkdown(SOURCE)
    start = units(doc.toPlainText().split("🌲")[0])
    rejected(envelope(SOURCE,[{"start":start+1,"end":start+2,"color":"#55cfca","size":19}]))

results = {}
for name, fn in [("custom_style_restore",style_restore),("markdown_export_and_structure",source_export),
                 ("fresh_envelope_reopen",reopen),("stale_source_rejection",stale),
                 ("invalid_overlay_rejection",malformed),("utf16_boundary_rejection",unicode_boundary)]:
    try:
        fn()
        results[name] = {"pass":True}
    except Exception as exc:
        results[name] = {"pass":False,"error":repr(exc)}
print(json.dumps(results, indent=2), flush=True)
raise SystemExit(0 if all(v["pass"] for v in results.values()) else 1)
