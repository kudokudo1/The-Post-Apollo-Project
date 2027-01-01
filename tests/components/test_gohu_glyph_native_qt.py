#!/usr/bin/env python3
"""Actual Gohu cmap and Qt glyph-run / native icon rendering witness.

The test font is the exact upstream blob in the workflow, never installed
system-wide. Existing platform fallback may differ from Fedora; compare the
actual former renderer on this same host, not a guessed fontconfig answer.
"""
import os
import hashlib
import shutil
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl, QRect
from PySide6.QtGui import QGuiApplication, QFontDatabase, QRawFont, QFont, QTextLayout
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
FONT=Path(os.environ["GOHU_AUDIT_FONT"])
FAMILY="GohuFont 11 Nerd Font Mono"
raw=FONT.read_bytes()
assert hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()=="7b4dcf61d99e2acf38c82a1d8b7faa399b7371c3"
app=QGuiApplication([])
index=QFontDatabase.addApplicationFont(str(FONT))
assert index>=0 and FAMILY in QFontDatabase.applicationFontFamilies(index)
font=QRawFont(str(FONT),20)
assert font.isValid() and font.familyName()==FAMILY
for value in (0xf073,0xf0c2,0x23fb,0x2665,0x26a1):
    assert font.supportsCharacter(value),hex(value)
for value in (0x1f5d3,0x1f512,0x1f5dd,0x2601,0x271e,0x27e1,0x232f,0x2332):
    assert not font.supportsCharacter(value),hex(value)

def actual_runs(text,family):
    f=QFont(family);f.setPixelSize(20)
    line=QTextLayout(text,f);line.beginLayout();l=line.createLine();l.setLineWidth(500);line.endLayout()
    return [(r.rawFont().familyName(),tuple(r.glyphIndexes())) for r in line.glyphRuns()]

with tempfile.TemporaryDirectory(prefix="gohu-native-") as scratch:
    p=Path(scratch);d=p/"components";d.mkdir()
    for name in ("GohuGlyphText.qml","GohuGlyphPolicy.js","NotoText.qml"):
        shutil.copyfile(ROOT/"components"/name,d/name)
    (p/"Test.qml").write_text('''import QtQuick
import "components"
import "components/GohuGlyphPolicy.js" as Glyphs
Item {
    id: root;width:440;height:240
    function available(n){return Glyphs.supportsCodePoint(n);}
    property string calendarMarkup:" ⌯⌲ <font color='white'>🗓</font> ⋆˙⟡ "
    Rectangle{anchors.fill:parent;color:"black"}
    Text { objectName:"oldCalendar";x:0;y:0;width:220;height:60;color:"white";font.family:"Noto Sans Symbols 2";font.pixelSize:20;textFormat:Text.StyledText;text:root.calendarMarkup }
    NotoText { objectName:"calendar";x:220;y:0;width:220;height:60;color:"white";font.pixelSize:20;textFormat:Text.StyledText;text:root.calendarMarkup }
    GohuGlyphText { objectName:"power";x:0;y:60;width:110;height:60;color:"white";font.pixelSize:20;text:"⏻" }
    NotoText { objectName:"nerdCalendar";x:110;y:60;width:110;height:60;color:"white";font.pixelSize:20;text:"\uf073" }
    NotoText { objectName:"cross";x:220;y:60;width:110;height:60;color:"white";font.pixelSize:20;text:"✞" }
    Text { objectName:"oldCross";x:330;y:60;width:110;height:60;color:"white";font.pixelSize:20;text:"✞";font.family:"Noto Sans Symbols 2" }
    GohuGlyphText { objectName:"lock";x:0;y:120;width:110;height:60;color:"white";font.pixelSize:20;text:"🔒︎" }
    Text { objectName:"oldLock";x:110;y:120;width:110;height:60;color:"white";font.pixelSize:20;text:"🔒︎" }
    GohuGlyphText { objectName:"cloud";x:220;y:120;width:110;height:60;color:"white";font.pixelSize:20;text:"☁︎" }
    Text { objectName:"oldCloud";x:330;y:120;width:110;height:60;color:"white";font.pixelSize:20;text:"☁︎" }
    NotoText { objectName:"heart";x:0;y:180;width:110;height:60;color:"white";font.pixelSize:20;text:"♥" }
    NotoText { objectName:"mixed";x:110;y:180;width:220;height:60;color:"white";font.pixelSize:20;text:"♥ ⋆" }
}''',encoding="utf-8")
    v=QQuickView();v.setSource(QUrl.fromLocalFile(str(p/"Test.qml")))
    assert v.status()==QQuickView.Ready,[e.toString() for e in v.errors()]
    v.show();QTest.qWait(200);root=v.rootObject()
    def get(name):
        return next(x for x in root.childItems() if x.objectName()==name)
    for name in ("power","nerdCalendar","heart"):
        item=get(name);assert item.property("gohuOwnsRun") and item.property("font").family()==FAMILY
        runs=actual_runs(item.property("text"),FAMILY)
        assert all(f==FAMILY and all(i>0 for i in ids) for f,ids in runs),(name,runs)
    # Actual boundary checks expose any incorrect claimed cmap coverage.
    import re
    js=(d/"GohuGlyphPolicy.js").read_text()
    for a,b in re.findall(r"\[0x([0-9a-f]+),0x([0-9a-f]+)\]",js):
        for code in (int(a,16)-1,int(a,16),int(b,16),int(b,16)+1):
            assert root.available(code)==font.supportsCharacter(code),hex(code)
    for name,old in (("calendar","oldCalendar"),("cross","oldCross"),("lock","oldLock"),("cloud","oldCloud")):
        item,prior=get(name),get(old)
        assert not item.property("gohuOwnsRun") and item.property("text")==prior.property("text")
        family=item.property("font").family();assert family==prior.property("font").family(),(name,family)
        text="🗓" if name=="calendar" else item.property("text")
        runs=actual_runs(text,family)
        assert runs==actual_runs(text,prior.property("font").family()),(name,runs)
        assert any(ids and all(i>0 for i in ids) for _,ids in runs),(name,runs)
        print("FALLBACK",name,runs)
    assert not get("mixed").property("gohuOwnsRun") and get("mixed").property("font").family()=="Noto Sans Symbols 2"
    img=v.grabWindow();assert not img.isNull()
    for a,b in ((QRect(0,0,220,60),QRect(220,0,220,60)),(QRect(220,60,110,60),QRect(330,60,110,60)),(QRect(0,120,110,60),QRect(110,120,110,60)),(QRect(220,120,110,60),QRect(330,120,110,60))):
        assert img.copy(a)==img.copy(b),"an unsupported glyph's existing pixels changed"
    if os.environ.get("PA_GOHU_CAPTURE"):assert img.save(os.environ["PA_GOHU_CAPTURE"])
    print("GOHU_GLYPH_NATIVE_PASS // exact Gohu cmap and glyph-run families; retained Unicode and existing fallback pixels")
    v.close()
