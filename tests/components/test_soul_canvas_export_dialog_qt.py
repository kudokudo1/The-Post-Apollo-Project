"""Actual Export pane pointer routing; mocked destination owner prevents filesystem access."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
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
click("soulExportWithBackground");assert window.property("requested")=="app:paper"
click("soulExportTrueAlpha");assert window.property("requested")=="app:alpha"
print("SOUL_EXPORT_DIALOG_NATIVE_PASS real format and explicit guide/paper/alpha pointers, JPEG alpha refused")
