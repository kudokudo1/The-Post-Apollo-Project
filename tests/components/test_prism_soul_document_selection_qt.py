"""Real Soul reader and shared mode/action controls, native pointer/clipboard.
The actual Projector route is additionally witnessed by ProjectorEntryFacadeNative.
"""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QUrl,QPoint,QPointF,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
# Quickshell exposes named component types through this explicit manifest;
# unlike PySide's implicit directory search, it does not discover an unlisted
# nested type. Guard the exact module seam before any reader is constructed.
manifest=(Path(__file__).resolve().parents[2]/"components/qmldir").read_text()
assert "SpacedReadonlyText 1.0 SpacedReadonlyText.qml" in manifest.splitlines()
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).parents[1]/"fixtures"/"PrismSoulDocumentSelectionFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
scope=window.findChild(QObject,"postApolloDocumentSelection")
reader=window.findChild(QObject,"actualSoul")
QTest.qWait(180)
def fragments():return scope.property("fragments").toVariant()
def node(value): return next(f for f in fragments() if f.property("value").startswith(value))
def pt(f):
    p=window.pointFor(f.property("source"));return QPoint(round(p.x()),round(p.y()))
def drag(a,b):
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,a)
    QTest.mouseMove(window,b,70);QTest.qWait(60)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,b);QTest.qWait(70)
def click(p,button=Qt.LeftButton):
    QTest.mouseClick(window,button,Qt.NoModifier,p);QTest.qWait(70)
def key(k,mod=Qt.NoModifier):
    QTest.keyClick(window,k,mod);QTest.qWait(60)
def menu_select(index):
    menu=scope.findChild(QObject,"postApolloTextMenu")
    assert menu.property("opened")
    p=window.menuPoint(menu,index)
    click(QPoint(round(p.x()),round(p.y())))
base=window.grabWindow()
window.setProperty("allowSelection",False);QTest.qWait(100)
assert base==window.grabWindow()
window.setProperty("allowSelection",True);QTest.qWait(350)
paragraph=node("Orange, Pink and Cyan")
for _ in range(20):
    if paragraph.property("precise"):break
    QTest.qWait(50)
assert paragraph.property("precise")
endpoint=pt(paragraph)
editor=paragraph.property("preciseEditor")
local=editor.mapFromScene(QPointF(endpoint))
end_offset=editor.positionAt(local.x(),local.y())
expected_end=paragraph.property("value")[:end_offset]
assert 0<len(expected_end)<len(paragraph.property("value"))
start=node("CREATOR SOUL").property("source").mapToScene(QPointF(0,5))
drag(QPoint(round(start.x()),round(start.y())),endpoint)
selected=scope.property("selectedText")
assert selected.startswith("CREATOR SOUL\nUSER SOUL\nORANGE\nFAVORITES\n"),selected
assert "My favorite colors\nOrange\n#ED981A" in selected
assert selected.split("\n")[-1]==expected_end,selected
assert window.property("topMode")=="soul" and reader.property("chapterId")=="favorites"
key(Qt.Key_C,Qt.ControlModifier);assert app.clipboard().text()==selected
assert base!=window.grabWindow()
# Verify the endpoint itself, not merely some selection elsewhere.
end_editor=paragraph.property("preciseEditor")
assert end_editor.property("selectedText")==selected.split("\n")[-1],(end_editor.property("selectedText"),selected.split("\n")[-1])
click(pt(paragraph),Qt.RightButton);menu_select(3)
assert app.clipboard().text()==selected
app.clipboard().setText("sentinel")
click(pt(paragraph),Qt.RightButton);menu_select(8)
assert window.property("calls")==1 and window.property("selected")==selected
assert app.clipboard().text()=="sentinel"
key(Qt.Key_A,Qt.ControlModifier)
all_text=scope.property("selectedText")
assert all_text.startswith("OVERVIEW\nHOLOGRAM\nLIGHT\nPRISM\nSOUL\nCREATOR SOUL")
assert "CREATOR COMMENTARY // AUTHOR REVIEW" in all_text
assert "DOCUMENTS" not in all_text # hidden chapter control
assert "SOUL // HELP" in all_text
key(Qt.Key_C,Qt.ControlModifier);assert app.clipboard().text()==all_text
# Reverse drag and ordinary action click are independent.
drag(pt(paragraph),pt(node("ARTIST EYES")))
assert "ARTIST EYES" in scope.property("selectedText")
assert reader.property("chapterId")=="favorites"
click(pt(node("ARTIST EYES")));assert reader.property("chapterId")=="artist"
assert scope.property("selectedText")==""
assert not any(f.property("value").startswith("Orange, Pink and Cyan") for f in fragments())
# Actual compact scroll, from visible text; no wheel capture by selection.
reader.setWidth(420);reader.setHeight(300);QTest.qWait(150)
vp=reader.findChild(QObject,"prismSoulReadingPane").findChild(QObject,"neonScrollPaneViewport")
p=node("When I originally made")
start=vp.mapToScene(QPointF(0,0))
at=window.pointFor(p.property("source"));at=QPointF(at.x(),min(at.y(),start.y()+vp.height()-12))
QCoreApplication.sendEvent(window,QWheelEvent(at,at,QPoint(),QPoint(0,-120),Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False))
QTest.qWait(220)
assert vp.property("contentY")>0
# Switching top mode clears old selection and excludes inactive page.
scope.selectAll()
assert "When I originally made" in scope.property("selectedText")
# Elided text must never leak an invisible suffix in document-wide copy.
title=node("How I picked the colors")
if title.property("source").property("truncated"):
    assert title.property("renderedValue")!=title.property("value")
    assert title.property("value") not in scope.property("selectedText")
click(pt(node("PRISM")));assert window.property("topMode")=="prism"
assert not reader.isVisible() and not scope.property("active") and not scope.property("selectedText")
window.close();QTest.qWait(120)
print("Creator Soul document selection: actual native main/submode and chapter labels to partial body, reverse range, clipboard/menu/draft, Ctrl+A, unchanged clicks, pixels and scrolling PASS")
