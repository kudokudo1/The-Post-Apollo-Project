"""Native actual Atlas Guide subtree; inactive knowledge/Soul readers are inert.

The test package copies production PrismHelpContent, PrismWidgetAtlas,
PrismAtlas, and shared components verbatim. Only the two unrelated reader
types (which mount Quickshell-backed knowledge outside this Atlas exercise)
are fixture stubs. No source content, live service, or geometry route loaded.
"""
import os, tempfile, shutil
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
temp=tempfile.TemporaryDirectory(prefix="prism-guide-native-")
scene=Path(temp.name)
for part in ("widgets","services/prism","tests/fixtures"):
    (scene/part).mkdir(parents=True)
shutil.copytree(ROOT/"components",scene/"components")
for part in ("widgets/PrismHelpContent.qml","widgets/PrismWidgetAtlas.qml","services/prism/PrismAtlas.js","tests/fixtures/PrismAtlasSelectableFixture.qml"):
    shutil.copy2(ROOT/part,scene/part)
(scene/"widgets/PrismKnowledgeReader.qml").write_text(
    "import QtQuick\nItem { property bool rules: false; property bool busy: false; "
    "signal backRequested(); function acceptReference(value) { return false; } }\n")
(scene/"widgets/PrismSoulReader.qml").write_text(
    "import QtQuick\nItem { property var documentSelectionOwner: null; property bool tesseractOpen: false; "
    "signal knowledgeRequested(); function closeDescendant() { return false; } }\n")
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(scene/"tests/fixtures/PrismAtlasSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
help_item=window.findChild(QObject,"actualPrismHelp")
viewport=help_item.findChild(QObject,"prismAtlas")
QTest.qWait(150)

def point(p):return QPoint(round(p.x()),round(p.y()))
def reveal(item):window.reveal(item,viewport);QTest.qWait(50)
def click(p,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(60)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier);QTest.qWait(20)
def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)
def surfaces():
    return [o for o in descendants(help_item) if o.metaObject().indexOfProperty("surfaceEditor")>=0]
def surface(text):return next(o for o in surfaces() if o.property("text")==text and o.isVisible())
def action(label):
    return next(o for o in descendants(help_item) if o.metaObject().className().startswith("ActionButton") and o.property("label")==label and o.isVisible())
def mode(label):
    return next(o for o in descendants(help_item) if o.metaObject().className().startswith("ModeButton") and o.property("labelText")==label and o.isVisible())
def menu(item):
    click(window.pointFor(item),Qt.MouseButton.RightButton)
    return next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def drag(item,expected):
    reveal(item);editor=item.property("surfaceEditor")
    assert editor is not None
    a,b=window.hitRange(editor,0,len(expected.encode("utf-16-le"))//2).toVariant()
    click(window.pointFor(item));QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b))
    QTest.qWait(30)
    assert editor.property("selectedText")==expected,repr(editor.property("selectedText"))
    return editor
def choose(popup,i):click(window.menuPoint(popup,i))
def press(item):reveal(item);click(window.pointFor(item))
def active():return [o for o in surfaces() if o.property("surfaceEditor") is not None]

# Compare actual guide pixels with its native overlay suppressed. Controls
# are the real ActionButton/ModeButton, not synthetic handlers.
initial=len(active())
image=window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",False)
QTest.qWait(70)
assert image==window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",True)
QTest.qWait(70)
title=surface("ATLAS // POST APOLLO")
drag(title,"ATLAS")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="ATLAS"
app.clipboard().setText("sentinel")
popup=menu(title);assert popup.property("count")==9
choose(popup,7)
assert window.property("notesCalls")==1 and window.property("selected")=="ATLAS"
assert app.clipboard().text()=="sentinel"
purpose=surface("Find and manage applications and their running processes.")
drag(purpose,"Find and manage applications")
popup=menu(purpose);choose(popup,3)
assert app.clipboard().text()=="Find and manage applications"
assert window.property("cherryCalls")==0
# Actual wheel still scrolls this long static list.
p=window.pointFor(purpose)
before=viewport.property("contentY")
QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(),QPoint(0,-120),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.NoScrollPhase,False))
QTest.qWait(120)
assert viewport.property("contentY")>before
print("Prism actual guide index idle pixel equality, partial native copy, owner callback and wheel PASS; layers",initial)

app_control=action("APP CONTROL")
assert not app_control.findChildren(QObject,"postApolloSurfaceSelection")
press(app_control)
assert help_item.property("guideKey")=="AppControlW"
press(action("APP CONTROL // KILL"))
assert help_item.property("guideKey")=="app-kill"
path=surface("APP CONTROL > KILL > SELECT PROCESS")
drag(path,"APP CONTROL > KILL > SELECT PROCESS")
popup=menu(path);choose(popup,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="APP CONTROL > KILL > SELECT PROCESS"
press(next(i for i in window.findChildren(QObject,"prismAtlasBack") if i.property("visible")))
assert help_item.property("guideKey")=="AppControlW"
press(next(i for i in window.findChildren(QObject,"prismAtlasBack") if i.property("visible")))
assert help_item.property("guideKey")==""
assert len(active())==initial
print("Actual guide/related-feature/back navigation, exact route and hidden detail teardown PASS")

press(mode("LOCATIONS"))
assert help_item.property("showLocations")
workspace=surface("WORKSPACE")
drag(workspace,"WORKSPACE")
popup=menu(workspace);choose(popup,3)
assert app.clipboard().text()=="WORKSPACE"
press(action("APP CONTROL"))
assert help_item.property("guideKey")=="AppControlW" and not help_item.property("showLocations")
press(mode("WIDGETS"))
assert help_item.property("showWidgets")
assert not any(o.property("text")=="REQUESTED GEOMETRY // NOT NATIVE PLACEMENT PROOF" for o in active())
press(mode("GUIDE"))
assert not help_item.property("showWidgets") and help_item.property("guideKey")==""
window.setRoutes(False);QTest.qWait(60)
drag(surface("ATLAS // POST APOLLO"),"ATLAS")
popup=menu(surface("ATLAS // POST APOLLO"));assert popup.property("count")==7
choose(popup,3)
assert app.clipboard().text()=="ATLAS"
assert window.property("notesCalls")==1 and window.property("cherryCalls")==1
print("Actual Locations guide controls, widget geometry untouched and absent router local Copy only PASS")
