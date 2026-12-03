"""Disposable Qt rich document probe. No Post Apollo imports or real files."""
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
import json
import time
from PySide6.QtGui import (QGuiApplication, QTextDocument, QTextCursor,
    QTextCharFormat, QFont, QColor, QTextBlockFormat, QImage)
from PySide6.QtCore import QUrl, Qt
from PySide6.QtQml import QQmlEngine, QQmlComponent

app=QGuiApplication([])
results={}
source="# Synthetic report\n\n**Bold** and *italic*\n\n- [x] First\n- [ ] Second\n\n| A | B |\n| --- | --- |\n| 1 | 2 |\n"
class SafeDocument(QTextDocument):
    def __init__(self):
        super().__init__()
        self.requests=[]
    def loadResource(self, kind, url):
        self.requests.append(url.toString())
        return None

def probe(name, fn):
    try:
        results[name]={"pass":bool(fn())}
    except Exception as exc:
        results[name]={"pass":False,"error":type(exc).__name__+": "+str(exc)}

def block(doc, text):
    b=doc.begin()
    while b.isValid():
        if b.text()==text:
            return b
        b=b.next()
    raise ValueError("missing block "+text)

def markdown():
    d=SafeDocument()
    d.setMarkdown(source)
    out=d.toMarkdown()
    e=SafeDocument()
    e.setMarkdown(out)
    return d.toPlainText()==e.toPlainText() and block(e,"First").blockFormat().marker()==QTextBlockFormat.MarkerType.Checked and block(e,"Second").blockFormat().marker()==QTextBlockFormat.MarkerType.Unchecked

def checkbox():
    d=SafeDocument();d.setMarkdown(source)
    b=block(d,"Second"); c=QTextCursor(b); f=b.blockFormat()
    f.setMarker(QTextBlockFormat.MarkerType.Checked);c.setBlockFormat(f)
    e=SafeDocument();e.setMarkdown(d.toMarkdown())
    return block(e,"Second").blockFormat().marker()==QTextBlockFormat.MarkerType.Checked

def format_undo():
    d=SafeDocument();d.setPlainText("select me")
    c=QTextCursor(d);c.select(QTextCursor.SelectionType.Document)
    f=QTextCharFormat();f.setFontWeight(QFont.Weight.Bold);f.setForeground(QColor("#55cfca"));f.setFontPointSize(18)
    c.mergeCharFormat(f)
    def first():
        return d.begin().begin().fragment().charFormat()
    ok=first().fontWeight()==QFont.Weight.Bold and first().foreground().color()==QColor("#55cfca") and first().fontPointSize()==18
    d.undo();ok=ok and first().fontWeight()!=QFont.Weight.Bold
    d.redo();return ok and first().fontWeight()==QFont.Weight.Bold

def rich_fidelity():
    d=SafeDocument();d.setPlainText("color")
    c=QTextCursor(d);c.select(QTextCursor.SelectionType.Document)
    f=QTextCharFormat();f.setForeground(QColor("#55cfca"));f.setFontPointSize(18);c.mergeCharFormat(f)
    html=SafeDocument();html.setHtml(d.toHtml())
    md=SafeDocument();md.setMarkdown(d.toMarkdown())
    def fmt(x):return x.begin().begin().fragment().charFormat()
    results["markdown_custom_style_retained"]={"observation":fmt(md).foreground().color()==QColor("#55cfca") and fmt(md).fontPointSize()==18}
    return fmt(html).foreground().color()==QColor("#55cfca") and fmt(html).fontPointSize()==18

def table():
    d=SafeDocument();d.setMarkdown(source)
    c=d.find("1"); t=c.currentTable()
    if not t:return False
    cell=t.cellAt(1,1); cell.firstCursorPosition().insertText("changed ")
    e=SafeDocument();e.setMarkdown(d.toMarkdown())
    return "changed 2" in e.toPlainText() and e.find("changed").currentTable() is not None

def assets():
    d=SafeDocument();d.setHtml('<img src="asset:synthetic"/>')
    img=QImage(8,8,QImage.Format.Format_ARGB32);img.fill(QColor("red"))
    d.addResource(QTextDocument.ResourceType.ImageResource,QUrl("asset:synthetic"),img)
    d.adjustSize()
    return isinstance(d.resource(QTextDocument.ResourceType.ImageResource,QUrl("asset:synthetic")),QImage)

def blocked():
    d=SafeDocument();d.setMarkdown("![x](https://example.invalid/x.png)\n\n![y](file:///nonexistent/synthetic.png)")
    d.adjustSize()
    for url in ("https://example.invalid/x.png","file:///nonexistent/synthetic.png"):
        if d.resource(QTextDocument.ResourceType.ImageResource,QUrl(url)) is not None:return False
    return len(d.requests)>=2

def qml():
    engine=QQmlEngine();component=QQmlComponent(engine)
    component.setData(b'import QtQuick\nTextEdit { property bool markdownMode: textFormat === TextEdit.MarkdownText; property string renderedPlain: getText(0, length); textFormat: TextEdit.MarkdownText; text: "**synthetic**"; width: 400; height: 200 }',QUrl())
    obj=component.create()
    if obj is None:raise RuntimeError("; ".join(e.toString() for e in component.errors()))
    ok=obj.property("markdownMode") is True and obj.property("renderedPlain") == "synthetic"
    results["qml_methods"]={"observation":[str(obj.metaObject().method(i).methodSignature().data().decode()) for i in range(obj.metaObject().methodCount()) if any(x in str(obj.metaObject().method(i).methodSignature().data()) for x in ("select","insert","undo","redo","format"))]}
    obj.deleteLater()
    return ok

def large():
    d=SafeDocument(); data="# Synthetic\n\n"+("**Text** and a list.\n\n- [ ] Task\n\n"*1800)
    t=time.perf_counter();d.setMarkdown(data);d.setTextWidth(700);d.adjustSize();out=d.toMarkdown()
    results["large_observation"]={"input_units":len(data),"output_units":len(out),"elapsed_ms":round((time.perf_counter()-t)*1000,2)}
    return len(out)>0 and "Task" in out

for name,fn in [("markdown_semantics",markdown),("checkbox_native_mutation",checkbox),("native_format_undo",format_undo),("html_style_roundtrip",rich_fidelity),("table_edit",table),("approved_image_resource",assets),("unapproved_resource_denial",blocked),("qml_markdown_smoke",qml),("large_document_smoke",large)]:
    probe(name,fn)
print(json.dumps(results,indent=2))
# Feasibility results are evidence, not a release gate. Fail only if no probe passed;
# individual failures remain explicit and must be reviewed before selecting an editor.
raise SystemExit(0 if any(v.get("pass") for v in results.values()) else 1)
