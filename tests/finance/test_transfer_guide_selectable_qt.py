"""Actual Banking transfer owner and guide, native gestures, inert unrelated account/process mounts."""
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
temp=tempfile.TemporaryDirectory(prefix="finance-transfer-document-")
scene=Path(temp.name)
for part in ("widgets","tests/fixtures"):
    (scene/part).mkdir(parents=True)
shutil.copytree(root/"components",scene/"components")
for part in ("widgets/FinanceBankingPane.qml","widgets/FinanceBankingImportPolicy.js",
             "widgets/FinanceTransferGuidePane.qml","widgets/FinanceTransferGuidePolicy.js",
             "tests/fixtures/FinanceTransferGuideSelectableFixture.qml"):
    shutil.copy2(root/part,scene/part)
(scene/"widgets/FinanceBankingAccountsPane.qml").write_text("import QtQuick\nItem {property bool active:false;signal returnToTopRequested();height:0}\n")
stub=scene/"Quickshell";stub.mkdir()
(stub/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
(stub/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
io=stub/"Io";io.mkdir()
(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
(io/"Process.qml").write_text("import QtQuick\nQtObject {property bool running:false;property bool stdinEnabled:false;property var stdout;signal started();signal exited(int code,int status);function exec(args){throw 'NO REAL PROCESS ALLOWED'} function write(v){throw 'NO REAL PROCESS ALLOWED'}}\n")
(io/"StdioCollector.qml").write_text("import QtQuick\nQtObject {property string text:'';signal streamFinished()}\n")
engine=QQmlApplicationEngine();engine.addImportPath(str(scene))
engine.load(QUrl.fromLocalFile(str(scene/"tests/fixtures/FinanceTransferGuideSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
banking=window.findChild(QObject,"financeBankingPane")
guide=window.findChild(QObject,"financeTransferGuidePane")
scope=window.findChild(QObject,"bankingTransferDocumentSelection")
viewport=window.findChild(QObject,"neonScrollPaneViewport")
QTest.qWait(150)
def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)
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
    QTest.mouseMove(window,point((a+b)/2),30);QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b));QTest.qWait(60)
def menu_for(f):
    click(loc(f),Qt.MouseButton.RightButton)
    return next(m for m in scope.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def choose(m,i):click(window.menuPoint(m,i))
def exact(f,length):
    editor=f.property("preciseEditor");assert editor is not None
    a,b=window.hitRange(editor,0,length).toVariant();drag(a,b)
def wheel(p,pixel,angle):
    QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(0,pixel),QPoint(0,angle),
      Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.ScrollUpdate if pixel else Qt.ScrollPhase.NoScrollPhase,False))
    QTest.qWait(100)
assert not any(f.property("renderedValue").startswith("GUIDANCE ONLY") for f in fragments())
open_demo=fragment("TRANSFER HELP // OPEN DEMO")
click(loc(open_demo));assert guide.property("expanded")
QTest.qWait(80)
image=window.grabWindow();scope.setProperty("sessionEnabled",False);QTest.qWait(60)
assert image==window.grabWindow()
scope.setProperty("sessionEnabled",True);QTest.qWait(60)
heading=fragment("BANKING // TRANSFER ASSISTANT")
disclaimer=fragment("GUIDANCE ONLY")
from_demo=fragment("FROM // DEMO")
before=guide.property("sourceIndex")
drag(loc(heading,left=True),loc(from_demo,right=True))
selected=scope.property("selectedText")
for expected in ("BANKING // TRANSFER ASSISTANT","TRANSFER HELP // CLOSE DEMO","GUIDANCE ONLY","FROM // DEMO"):
    assert expected in selected,(expected,selected)
assert guide.property("sourceIndex")==before and guide.property("preview") is None
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier);assert app.clipboard().text()==selected
assert not scope.property("selectionDraftEligible")
m=menu_for(from_demo);assert m.property("count")==7;key(Qt.Key.Key_Escape)
# Fictional action-origin drag versus actual click.
to_demo=fragment("TO // DEMO")
drag(loc(from_demo,left=True),loc(to_demo,right=True));assert guide.property("sourceIndex")==before
click(loc(from_demo));assert guide.property("sourceIndex")!=before
# Restore distinct source and destination with normal existing controls.
guide.setProperty("sourceIndex",0);QTest.qWait(60)
exact(disclaimer,len("GUIDANCE ONLY"));assert scope.property("selectionDraftEligible")
app.clipboard().setText("sentinel");m=menu_for(disclaimer);assert m.property("count")==9;choose(m,7)
assert window.property("notesCalls")==1 and window.property("selected")=="GUIDANCE ONLY" and app.clipboard().text()=="sentinel"
# Editable amount always owns its own selection/clipboard; not registered.
amount=next(o for o in descendants(guide) if o.inherits("QQuickTextInput") and o.isVisible())
click(window.pointFor(amount));app.clipboard().setText("17.50")
key(Qt.Key.Key_V,Qt.KeyboardModifier.ControlModifier);assert amount.property("text")=="17.50"
key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
assert amount.property("selectedText")=="17.50" and not scope.property("selectedText"),(amount.property("selectedText"),scope.property("selectedText"))
preview=fragment("PREVIEW TRANSFER INSTRUCTIONS");reveal(preview);click(loc(preview))
receipt=guide.property("preview").toVariant()
assert receipt["ok"] and not receipt["moneyMoved"] and not receipt["connected"]
summary=fragment("$17.50");reveal(summary);exact(summary,len("$17.50"))
assert scope.property("selectedText")=="$17.50" and not scope.property("selectionDraftEligible")
m=menu_for(summary);assert m.property("count")==7;choose(m,3);assert app.clipboard().text()=="$17.50"
step=fragment("1. Use only");reveal(step);exact(step,len("1. Use only the account owner's official app"))
m=menu_for(step);assert m.property("count")==9;choose(m,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="1. Use only the account owner's official app"
# Entire logical report includes local preview summary but never input value
# itself (or hidden account/import content). Exact amount occurs once.
reveal(heading);click(loc(heading));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
all_text=scope.property("selectedText")
assert all_text.count("17.50")==1 and "ACCOUNTS" in all_text and "FICTIONAL SPENDING EXAMPLE" in all_text
assert "SELECT A LOCAL CSV" not in all_text and not scope.property("selectionDraftEligible")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier);assert app.clipboard().text()==all_text
banking.setHeight(330);QTest.qWait(80);assert not scope.property("selectedText")
reveal(heading);click(loc(heading));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
all_text=scope.property("selectedText");p=loc(disclaimer)
wheel(p,0,-120);assert viewport.property("contentY")>0 and scope.property("selectedText")==all_text
viewport.setProperty("contentY",0);QTest.qWait(40);wheel(p,-25,0)
assert abs(viewport.property("contentY")-25)<1 and scope.property("selectedText")==all_text
key(Qt.Key.Key_Escape)
# Normal mode change clears selection and removes the private import scope.
import_tab=fragment("IMPORT");click(loc(import_tab));assert banking.property("selectedTool")=="import"
assert not scope.property("active") and not scope.property("selectedText")
banking.setProperty("selectedTool","transfers");QTest.qWait(80)
close=fragment("TRANSFER HELP // CLOSE DEMO");reveal(close);click(loc(close))
assert not guide.property("expanded") and amount.property("text")=="" and guide.property("preview") is None
assert not any(f.property("renderedValue").startswith("GUIDANCE ONLY") for f in fragments())
assert window.property("notesCalls")==1 and window.property("cherryCalls")==1
print("PASS: actual Banking Transfers aggregate selection, original controls, editable amount isolated, local-only summary, exact public handoffs, scrolling and reflow")
