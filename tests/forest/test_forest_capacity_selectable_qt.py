"""Actual full Forest diagnostics document, inert synthetic adapter/processes only."""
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
    shutil.copy2(root/"widgets"/child,scene/"widgets"/child)
for child in ("ForestGroupObservationPolicy.js","ForestResourceFitExamplePolicy.js"):
    shutil.copy2(root/"services/forest"/child,scene/"services/forest"/child)
stub=scene/"Quickshell";stub.mkdir()
(stub/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
(stub/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject { function shellPath(p){return p} }\n")
io=stub/"Io";io.mkdir()
(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
(io/"Process.qml").write_text("import QtQuick\nQtObject {property bool running:false;property var stdout;property var stderr;signal exited(int code,int status);function exec(args){throw 'NO REAL PROCESS ALLOWED'}}\n")
(io/"StdioCollector.qml").write_text("import QtQuick\nQtObject {property string text:'';signal streamFinished()}\n")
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
engine=QQmlApplicationEngine();engine.addImportPath(str(scene))
engine.load(QUrl.fromLocalFile(str(scene/"tests/fixtures/ForestCapacitySelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
menu_item=window.findChild(QObject,"actualDiagnostics")
owner=menu_item.findChild(QObject,"syntheticCapacityAdapter")
scope=menu_item.findChild(QObject,"forestDiagnosticsDocumentSelection")
QTest.qWait(150)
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
def fragments():
    return [f for f in scope.property("fragments").toVariant() if f and f.property("admitted")]
def fragment(prefix):
    return next(f for f in fragments() if f.property("renderedValue").startswith(prefix))
def reveal(f):
    window.reveal(f.property("source"),viewport);QTest.qWait(70)
def loc(f,left=False,right=False):
    source=f.property("source")
    return source.mapToScene(QPointF(1 if left else source.width()-1 if right else source.width()/2,source.height()/2))
def drag(a,b):
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point((a+b)/2),25)
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b));QTest.qWait(60)
def menu_for(f):
    click(loc(f),Qt.MouseButton.RightButton)
    return next(m for m in scope.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def choose(m,i):click(window.menuPoint(m,i))
def wheel(p,pixel,angle):
    QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(0,pixel),QPoint(0,angle),
      Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.ScrollUpdate if pixel else Qt.ScrollPhase.NoScrollPhase,False))
    QTest.qWait(100)

image=window.grabWindow();scope.setProperty("sessionEnabled",False);QTest.qWait(60)
assert image==window.grabWindow()
scope.setProperty("sessionEnabled",True);QTest.qWait(60)
heading=fragment("FOREST // DIAGNOSTICS")
check=fragment("CHECK")
preflight=fragment("MODEL PREFLIGHT")
drag(loc(heading,left=True),loc(preflight,right=True))
text=scope.property("selectedText")
assert "FOREST // DIAGNOSTICS" in text and "\nCHECK\n" in text and "MODEL PREFLIGHT" in text,repr(text)
assert owner.property("checkCalls")==0
assert not scope.property("selectionDraftEligible")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier);assert app.clipboard().text()==text
assert menu_for(check).property("count")==7
key(Qt.Key.Key_Escape)
# Drag directly from the real CHECK action must not activate it.
drag(loc(check,left=True),loc(preflight,right=True));assert owner.property("checkCalls")==0
click(loc(check));assert owner.property("checkCalls")==1
# Explicitly selected static heading alone retains exact existing draft route.
drag(loc(heading,left=True),loc(heading,right=True))
assert scope.property("selectionDraftEligible"),scope.property("selectedText")
selected=scope.property("selectedText")
m=menu_for(heading);assert m.property("count")==9
app.clipboard().setText("sentinel");choose(m,7)
assert window.property("notesCalls")==1 and window.property("selected")==selected and app.clipboard().text()=="sentinel"
# Mixed report including check/labels is local-only, clipboard exact and no routes.
click(loc(heading));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
all_text=scope.property("selectedText")
for required in ("FOREST // DIAGNOSTICS","CHECK","MODEL PREFLIGHT // SyntheticTree","HOLD A","HOLD B","CLEAR","MEM AVAILABLE // 12345","RESOURCE GROUP","RESOURCE FIT","NO BENCHMARK"):
    assert required in all_text,(required,all_text)
assert "ENTER EXISTING GROUP PATH" not in all_text and "HYPOTHETICAL VALUES ONLY" not in all_text
assert not scope.property("selectionDraftEligible")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()==all_text
# Native wheel with selection preserves the document range and no implicit check.
p=loc(preflight)
wheel(p,0,-120);assert viewport.property("contentY")>0
assert scope.property("selectedText")==all_text
viewport.setProperty("contentY",0);QTest.qWait(30)
wheel(p,-25,0);assert abs(viewport.property("contentY")-25)<1,viewport.property("contentY")
assert scope.property("selectedText")==all_text
key(Qt.Key.Key_Escape);assert not scope.property("selectedText")
# Static-only guidance retains the previous explicit Cherry route.
warning=fragment("MEMORY COUNTERS ONLY");reveal(warning)
editor=warning.property("preciseEditor");assert editor is not None
a,b=window.hitRange(editor,0,len("MEMORY COUNTERS ONLY")).toVariant();drag(a,b)
assert scope.property("selectionDraftEligible") and scope.property("selectedText")=="MEMORY COUNTERS ONLY"
m=menu_for(warning);choose(m,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="MEMORY COUNTERS ONLY"
key(Qt.Key.Key_Escape)
# Actual HOLD action, held report and CLEAR preserve private route exclusion.
hold=fragment("HOLD A");reveal(hold);click(loc(hold))
held=fragment("A // SyntheticTree");reveal(held)
editor=held.property("preciseEditor")
assert editor is not None
a,b=window.hitRange(editor,0,18).toVariant();drag(a,b)
assert scope.property("selectedText"),(held.property("renderedValue"),held.property("selected"),loc(held))
assert not scope.property("selectionDraftEligible")
assert menu_for(held).property("count")==7
key(Qt.Key.Key_Escape)
clear=fragment("CLEAR");reveal(clear);click(loc(clear))
assert fragment("A // NO HELD OBSERVATION")
# Actual nested subpanels expand but editable inputs never join selection.
group=fragment("+ RESOURCE GROUP");reveal(group);click(loc(group))
assert fragment("SELECT YOUR EXISTING NON-ROOT")
field=next(o for o in descendants(menu_item) if o.inherits("QQuickTextInput") and o.isVisible())
field.setProperty("text","private/group/path")
fit=fragment("+ RESOURCE FIT");reveal(fit);click(loc(fit))
assert fragment("HYPOTHETICAL VALUES ONLY")
# Focus document, not protected editor, then Ctrl+A includes visible headings only.
guide=fragment("NO BENCHMARK");reveal(guide);click(loc(guide));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
expanded=scope.property("selectedText")
assert "SELECT YOUR EXISTING NON-ROOT" in expanded and "HYPOTHETICAL VALUES ONLY" in expanded
assert "private/group/path" not in expanded and "ENTER EXISTING GROUP PATH" not in expanded
assert "EVALUATE" in expanded and "NEED" in expanded
assert not scope.property("selectionDraftEligible")
# Selection geometry is invalidated on true reflow.
menu_item.setWidth(490);QTest.qWait(70);assert not scope.property("selectedText")
assert owner.property("checkCalls")==1 and window.property("notesCalls")==1 and window.property("cherryCalls")==1
# Existing mechanical scrollbar still accepts the original click.
viewport.setProperty("contentY",0);QTest.qWait(40)
rail=next(o for o in descendants(menu_item) if o.metaObject().className().startswith("NeonScrollBar") and o.isVisible())
r=window.pointFor(rail)
bottom=QPointF(r.x(),r.y()+rail.property("height")/2-5)
QTest.mouseMove(window,point(r),30);QTest.qWait(60);click(bottom)
assert viewport.property("contentY")>0
close=next(o for o in descendants(menu_item) if o.metaObject().className().startswith("CrossCloseButton"))
click(window.pointFor(close));assert window.property("closes")==1
print("PASS: real Forest Diagnostics document cross-heading/button/body drag and local-only copy, static route, action clicks, wheel/expanded protected exclusions and reflow")
