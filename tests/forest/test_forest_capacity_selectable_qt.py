"""Actual diagnostics/capacity presentation, inert synthetic adapter only.

The two separately owned Quickshell Process-backed subpanels are inert
fixture stubs; this does not run real diagnostics or activate Forest.
"""
import os,shutil,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest

root=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
temp=tempfile.TemporaryDirectory(prefix="forest-capacity-red-")
scene=Path(temp.name)
for part in ("widgets","services/forest","tests/fixtures"):
    (scene/part).mkdir(parents=True)
shutil.copytree(root/"components",scene/"components")
for part in ("widgets/ForestDiagnosticsMenu.qml","widgets/ForestHardwareCapacityView.qml",
             "services/forest/ForestCapacityPolicy.js","tests/fixtures/ForestCapacitySelectableFixture.qml"):
    shutil.copy2(root/part,scene/part)
for child in ("ForestGroupObservationView.qml","ForestResourceFitExample.qml"):
    (scene/"widgets"/child).write_text("import QtQuick\nItem {height:0}\n")
(scene/"services/forest/ForestCapacityAdapter.qml").write_text('''import QtQuick
import "ForestCapacityPolicy.js" as Policy
QtObject {
    objectName:"syntheticCapacityAdapter"
    property string status:"NOT_CHECKED"
    property bool scanning:false
    property string requestedModel:""
    property string lastObservedLocalTime:""
    property int observationSequence:0
    property int checkCalls:0
    property var data: Policy.beginScan().data
    function inspectCapacity(model) {
        checkCalls++;
        requestedModel=model;
        const fresh=JSON.parse(JSON.stringify(Policy.beginScan().data));
        fresh.hostRam="12345"; fresh.cpuVisible="12"; fresh.cpuAffinity="8";
        fresh.ollamaVersion="synthetic";
        fresh.model={name:model, installed:true, resident:true, matched:true,
            artifactMiB:"50",residentMiB:"40",vramMiB:"20",calibrated:false,
            residentBytes:41943040,vramBytes:20971520,contextTokens:4096,
            placement:{state:"REPORTED",share:0.5,label:"50%"}};
        data=fresh; lastObservedLocalTime="12:34:56"; observationSequence++;
        status="OBSERVED";
        return true;
    }
}
''')
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(scene/"tests/fixtures/ForestCapacitySelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
menu_item=window.findChild(QObject,"actualDiagnostics")
owner=menu_item.findChild(QObject,"syntheticCapacityAdapter")
QTest.qWait(120)
def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)
viewport=next(o for o in descendants(menu_item) if o.inherits("QQuickFlickable"))
def point(p):return QPoint(round(p.x()),round(p.y()))
def click(p,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(60)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier);QTest.qWait(20)
def surfaces():return [o for o in descendants(menu_item) if o.metaObject().indexOfProperty("surfaceEditor")>=0]
def surface(prefix):return next(o for o in surfaces() if o.isVisible() and o.property("text").startswith(prefix))
def legacy(text):
    return next(o for o in descendants(menu_item) if o.isVisible() and o.metaObject().className().startswith("GohuText") and o.property("text")==text)
def reveal(item):
    window.reveal(item,viewport);QTest.qWait(60)
def drag(item,expected,scroll=True):
    if scroll:reveal(item)
    editor=item.property("surfaceEditor")
    assert editor is not None
    a,b=window.hitRange(editor,0,len(expected.encode("utf-16-le"))//2).toVariant()
    click(window.pointFor(item));QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b));QTest.qWait(30)
    assert editor.property("selectedText")==expected,repr(editor.property("selectedText"))
    return editor
def popup(item):
    click(window.pointFor(item),Qt.MouseButton.RightButton)
    return next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def choose(m,i):click(window.menuPoint(m,i))
def press(item):reveal(item);click(window.pointFor(item))

image=window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",False)
QTest.qWait(60)
assert image==window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",True)
QTest.qWait(60)
heading=surface("FOREST // DIAGNOSTICS")
drag(heading,"FOREST",False)
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="FOREST"
app.clipboard().setText("sentinel")
m=popup(heading);assert m.property("count")==9
choose(m,7)
assert window.property("notesCalls")==1 and window.property("selected")=="FOREST"
assert app.clipboard().text()=="sentinel" and owner.property("checkCalls")==0
warning=surface("MEMORY COUNTERS ONLY")
drag(warning,"MEMORY COUNTERS ONLY")
m=popup(warning);choose(m,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="MEMORY COUNTERS ONLY"
assert owner.property("checkCalls")==0
print("Native actual Forest diagnostics idle pixel equality, generic selected routes and no implicit check PASS")

# User must actually click the existing CHECK control. All model/host values
# are local-copy only, never included in destination handoffs.
check=legacy("CHECK")
assert not check.findChildren(QObject,"postApolloSurfaceSelection")
press(check)
assert owner.property("checkCalls")==1
label=surface("MODEL PREFLIGHT")
drag(label,"MODEL PREFLIGHT")
m=popup(label);assert m.property("count")==7
choose(m,3);assert app.clipboard().text()=="MODEL PREFLIGHT"
host=surface("MEM AVAILABLE // 12345")
drag(host,"MEM AVAILABLE // 12345")
m=popup(host);assert m.property("count")==7
choose(m,3);assert app.clipboard().text()=="MEM AVAILABLE // 12345"
assert owner.property("checkCalls")==1
assert window.property("notesCalls")==1 and window.property("cherryCalls")==1
print("Actual explicit CHECK, model/host report selection and local-only clipboard PASS")

hold=legacy("HOLD A")
assert not hold.findChildren(QObject,"postApolloSurfaceSelection")
press(hold)
held=surface("A // SyntheticTree")
drag(held,"A // SyntheticTree")
m=popup(held);assert m.property("count")==7
choose(m,3);assert app.clipboard().text()=="A // SyntheticTree"
press(legacy("CLEAR"))
assert surface("A // NO HELD OBSERVATION")
assert owner.property("checkCalls")==1
# Native wheel scrolling remains available.
viewport.setProperty("contentY",0);QTest.qWait(40)
p=window.pointFor(surface("MODEL PREFLIGHT"))
QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(),QPoint(0,-120),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.NoScrollPhase,False))
QTest.qWait(120)
assert viewport.property("contentY")>0
# Trackpad-style pixel delta is also owned by the same canonical rail.
viewport.setProperty("contentY",0);QTest.qWait(40)
QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(0,-25),QPoint(),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.ScrollUpdate,False))
QTest.qWait(60)
assert abs(viewport.property("contentY")-25)<1
# Existing canonical rail now receives the delta on selectable report text.
viewport.setProperty("contentY",0);QTest.qWait(30)
rail=next(o for o in descendants(menu_item) if o.metaObject().className().startswith("NeonScrollBar") and o.isVisible())
r=window.pointFor(rail)
bottom=QPointF(r.x(),r.y()+rail.property("height")/2-5)
QTest.mouseMove(window,point(r),30);QTest.qWait(60)
click(bottom)
assert viewport.property("contentY")>0,(viewport.property("contentY"),rail.property("height"),bottom)
print("Native wheel forwarding through existing rail and scrollbar click PASS")
close=next(o for o in descendants(menu_item) if o.metaObject().className().startswith("CrossCloseButton"))
click(window.pointFor(close))
assert window.property("closes")==1
print("Original HOLD A/CLEAR, actual scrollbar and close control PASS")
