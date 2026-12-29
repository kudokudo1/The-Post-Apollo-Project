"""Actual Projector landing text, exact legacy renderer, native selection and routing."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest

root=Path(__file__).resolve().parents[2]
host=(root/"widgets/ProjectorW.qml").read_text()
mount=host.split("ProjectorLanding {",1)[1].split("\n            }",1)[0]
assert "anchors.fill: parent" in mount
assert 'visible: root.helpPage !== "prism" && root.helpPage !== "soul"' in mount
assert "page: root.helpPage" in mount and "structuralColor: root.projectorBorderColor" in mount
assert host.count("ProjectorLanding {")==1
component=(root/"widgets/ProjectorLanding.qml").read_text()
for forbidden in ("MouseArea {","ActionButton {","Process {","Timer {","submitSpatial(","FileView {"):
    assert forbidden not in component
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).parents[1]/"fixtures"/"ProjectorLandingSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
landing=window.findChild(QObject,"actualLanding")
QTest.qWait(100)

def point(p): return QPoint(round(p.x()),round(p.y()))
def click(p,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(60)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier);QTest.qWait(20)
def surfaces():
    return [o for o in landing.childItems() if o.metaObject().indexOfProperty("surfaceEditor")>=0]
def active():return [o for o in surfaces() if o.property("surfaceEditor") is not None]
def drag(item,expected):
    editor=item.property("surfaceEditor")
    assert editor is not None
    a,b=window.hitRange(editor,0,len(expected.encode("utf-16-le"))//2).toVariant()
    click(window.pointFor(item));QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b))
    QTest.qWait(30)
    assert editor.property("selectedText")==expected,repr(editor.property("selectedText"))
    return editor
def menu(item):
    click(window.pointFor(item),Qt.MouseButton.RightButton)
    return next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def choose(popup,index):click(window.menuPoint(popup,index))
def compare_pixels():
    im=window.grabWindow()
    for y in range(310):
        for x in range(420):
            assert im.pixel(15+x,50+y)==im.pixel(485+x,50+y),(x,y,window.property("page"))

# Real new component compared to separately mounted exact legacy Column in
# every page. No geometry owner or preview controls mounted by the fixture.
for mode in ("overview","hologram","light"):
    window.setProperty("page",mode); QTest.qWait(60)
    assert len(active())==3
    compare_pixels()
print("All three Projector informational pages preserve exact legacy idle pixels and three ordinary native layers PASS")
window.setProperty("page","overview");QTest.qWait(60)
heading,body,caveat=surfaces()
drag(heading,"PROJECTOR")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="PROJECTOR"
app.clipboard().setText("sentinel")
popup=menu(heading);assert popup.property("count")==9
choose(popup,7)
assert window.property("notesCalls")==1 and window.property("selected")=="PROJECTOR"
assert app.clipboard().text()=="sentinel"
drag(caveat,"TESSERACT // SIZE AND SPATIAL")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="TESSERACT // SIZE AND SPATIAL"
print("Actual Overview heading and multiline caveat partial copy/exact explicit Notes callback PASS")

# Changing page dismisses stale selection and existing popup before action.
drag(heading,"PROJECTOR")
popup=menu(heading)
window.setProperty("page","hologram");QTest.qWait(80)
assert not popup.property("opened")
assert heading.property("surfaceEditor").property("selectedText")==""
assert window.property("notesCalls")==1 and window.property("cherryCalls")==0
drag(body,"HOLOGRAM // MATERIALS")
popup=menu(body);choose(popup,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="HOLOGRAM // MATERIALS"
window.setProperty("page","light");QTest.qWait(60)
drag(heading,"LIGHT // SEMANTIC")
key(Qt.Key.Key_X,Qt.KeyboardModifier.ControlModifier)
app.clipboard().setText("must not replace")
key(Qt.Key.Key_V,Qt.KeyboardModifier.ControlModifier)
assert heading.property("text")=="LIGHT // SEMANTIC ROUTING"
popup=menu(heading);choose(popup,3)
assert app.clipboard().text()=="LIGHT // SEMANTIC"
print("Page transition revokes stale selection/menu; Hologram exact Cherry callback and Light readonly Copy PASS")

window.setRoutes(False);QTest.qWait(50)
drag(heading,"LIGHT")
popup=menu(heading);assert popup.property("count")==7
choose(popup,3);assert app.clipboard().text()=="LIGHT"
assert window.property("notesCalls")==1 and window.property("cherryCalls")==1
window.setProperty("shown",False);QTest.qWait(60)
assert not active()
window.setProperty("shown",True);QTest.qWait(60)
assert len(active())==3
assert all(o.property("surfaceEditor").property("selectedText")=="" for o in active())
print("No mounted destination local Copy-only; hiding releases native layers and retained selection PASS")
