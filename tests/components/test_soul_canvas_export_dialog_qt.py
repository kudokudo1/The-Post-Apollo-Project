"""Actual Export pane pointer routing; mocked destination owner prevents filesystem access."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QPoint,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/"fixtures/SoulCanvasExportDialogNative.qml")))
assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
def find(name):
    items=[window.contentItem()]
    while items:
        i=items.pop()
        if i.objectName()==name:return i
        items.extend(i.childItems())
    raise AssertionError(name)
def descendant(i,name):
    if i.objectName()==name:return i
    for child in i.childItems():
        got=descendant(child,name)
        if got:return got
    return None
for width in (260,430):
    window.setWidth(width);QTest.qWait(80)
    for key,expected in [('soulExportWithBackground','Save with Background'),('soulExportWithTransparency','Save with Transparency'),('soulExportTrueAlpha','Artwork only (alpha)')]:
        b=find(key);card=descendant(b,"saveButtonCardArtwork");caption=descendant(b,"saveActionCaption")
        assert card.isVisible() and card.property("artworkReady")
        assert caption.isVisible() and caption.property("text")==expected and not caption.property("truncated"),(width,key)
        assert card.mapToItem(b,QPointF(card.width(),card.height())).x()<=b.width()
        QTest.mouseMove(window,b.mapToScene(QPointF(b.width()/2,b.height()/2)).toPoint());QTest.qWait(75)
        if b.property("hovered"): # in compact layout can be below scroll viewport
            assert card.property("source").toString().endswith("/save-card-light-face.svg")
            assert caption.property("color").name()=="#1b0623"
        QTest.mouseMove(window,QPoint(1,1));QTest.qWait(50)
window.setWidth(430);QTest.qWait(80)
def click(name):
    i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
    assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),(name,p)
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(80)
click("soulExportWithBackground");assert window.property("requested")=="png:paper"
click("soulExportWithTransparency");assert window.property("requested")=="png:guide"
click("soulExportTrueAlpha");assert window.property("requested")=="png:alpha"
click("soulExportFormat_jpeg");assert not find("soulExportTrueAlpha").property("interactive")
click("soulExportTrueAlpha");assert window.property("requested")=="png:alpha"
click("soulExportWithTransparency");assert window.property("requested")=="jpeg:guide"
click("soulExportFormat_webp");click("soulExportTrueAlpha");assert window.property("requested")=="webp:alpha"
click("soulExportFormat_svg");click("soulExportWithBackground");assert window.property("requested")=="svg:paper"
window.setProperty("appMode",True);QTest.qWait(100)
assert not find("soulExportFormat_png").isVisible() and not find("soulExportWithTransparency").isVisible()
assert not descendant(find("soulExportWithBackground"),"saveButtonCardArtwork").isVisible()
click("soulExportWithBackground");assert window.property("requested")=="app:paper"
click("soulExportTrueAlpha");assert window.property("requested")=="app:alpha"
print("SOUL_EXPORT_DIALOG_NATIVE_PASS real format and explicit guide/paper/alpha pointers, JPEG alpha refused")
