"""Actual quota pane with isolated synthetic status service: no ledger or provider access."""
import os,shutil,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

root=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
temp=tempfile.TemporaryDirectory(prefix="finance-quota-red-")
scene=Path(temp.name)
for part in ("widgets","services/finance","tests/fixtures"):
    (scene/part).mkdir(parents=True)
shutil.copytree(root/"components",scene/"components")
for part in ("widgets/FinanceMarketQuotaStatusPane.qml","tests/fixtures/FinanceQuotaSelectableFixture.qml"):
    shutil.copy2(root/part,scene/part)
(scene/"services/finance/FinanceMarketQuotaStatusService.qml").write_text('''import QtQuick
QtObject {
    objectName:"syntheticQuota"
    property bool monitoring:false
    property bool loading:false
    property bool unknown:false
    property int refreshCalls:0
    property string message:"SYNTHETIC LOCAL STATUS"
    property var snapshot: ({utcDay:"2026-01-01",ledgerState:"ready",providers:[
        {provider:"eodhd",limit:20,reserved:2,recordState:"known"},
        {provider:"alpha-vantage",limit:25,reserved:1,recordState:"known"}]})
    function refresh(){refreshCalls++}
}
''')
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(scene/"tests/fixtures/FinanceQuotaSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
menu_item=window.findChild(QObject,"actualQuota")
owner=menu_item.findChild(QObject,"syntheticQuota")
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
heading=surface("LOCAL FREE API")
drag(heading,"LOCAL FREE API",False)
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="LOCAL FREE API"
app.clipboard().setText("sentinel")
m=popup(heading);assert m.property("count")==9
choose(m,7)
assert window.property("notesCalls")==1 and window.property("selected")=="LOCAL FREE API"
assert app.clipboard().text()=="sentinel"
warning=surface("LOCAL SQLITE RESERVATIONS")
drag(warning,"LOCAL SQLITE RESERVATIONS")
m=popup(warning);choose(m,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="LOCAL SQLITE RESERVATIONS"
assert owner.property("refreshCalls")==0
for value in ("SYNTHETIC LOCAL STATUS","LOCAL RESERVED 2 / 20"):
    label=surface(value)
    drag(label,value)
    m=popup(label);assert m.property("count")==7
    choose(m,3);assert app.clipboard().text()==value
assert window.property("notesCalls")==1 and window.property("cherryCalls")==1
viewport.setProperty("contentY",0);QTest.qWait(40)
p=window.pointFor(surface("LOCAL SQLITE RESERVATIONS"))
QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(),QPoint(0,-120),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.NoScrollPhase,False))
QTest.qWait(120)
assert viewport.property("contentY")>0
viewport.setProperty("contentY",0);QTest.qWait(40)
QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(0,-25),QPoint(),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.ScrollUpdate,False))
QTest.qWait(60)
assert abs(viewport.property("contentY")-25)<1
refresh=window.findChild(QObject,"marketQuotaRefreshButton")
assert not refresh.findChildren(QObject,"postApolloSurfaceSelection")
press(refresh)
assert owner.property("refreshCalls")==1
back=window.findChild(QObject,"marketQuotaBackButton")
click(window.pointFor(back))
assert window.property("closes")==1
print("Actual quota pane pixel parity, explicit generic drafts, local-only usage clipboard, native angle/pixel scrolling and controls PASS")
