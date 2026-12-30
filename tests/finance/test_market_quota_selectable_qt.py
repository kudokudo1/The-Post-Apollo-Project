"""Actual quota reading scope with isolated synthetic status owner; no ledger or provider access."""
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
scope=menu_item.findChild(QObject,"financeQuotaDocumentSelection")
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

image=window.grabWindow()
scope.setProperty("sessionEnabled",False);QTest.qWait(60)
assert image==window.grabWindow()
scope.setProperty("sessionEnabled",True);QTest.qWait(60)
heading=fragment("LOCAL FREE API")
back=fragment("BACK TO STOCKS")
warning=fragment("LOCAL SQLITE RESERVATIONS")
refresh=fragment("REFRESH LOCAL STATUS")
status=fragment("SYNTHETIC LOCAL STATUS")
drag(loc(heading,left=True),loc(status,right=True))
selected=scope.property("selectedText")
assert "LOCAL FREE API" in selected and "\nBACK TO STOCKS\n" in selected and "\nREFRESH LOCAL STATUS\n" in selected and "SYNTHETIC LOCAL STATUS" in selected,repr(selected)
assert owner.property("refreshCalls")==0 and window.property("closes")==0
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()==selected
assert not scope.property("selectionDraftEligible") and menu_for(refresh).property("count")==7
key(Qt.Key.Key_Escape)
# A real button-origin drag must not trigger its owner. Normal clicks do.
drag(loc(refresh,left=True),loc(status,right=True))
assert owner.property("refreshCalls")==0
click(loc(refresh));assert owner.property("refreshCalls")==1
# Back label drag is local-copy and must not exit.
drag(loc(back,left=True),loc(warning,right=True))
assert window.property("closes")==0
key(Qt.Key.Key_Escape)
# Preserve exact public static handoff and unchanged clipboard.
exact(heading,len("LOCAL FREE API"))
assert scope.property("selectionDraftEligible") and scope.property("selectedText")=="LOCAL FREE API"
m=menu_for(heading);assert m.property("count")==9
app.clipboard().setText("sentinel");choose(m,7)
assert window.property("notesCalls")==1 and window.property("selected")=="LOCAL FREE API" and app.clipboard().text()=="sentinel"
reveal(warning);exact(warning,len("LOCAL SQLITE RESERVATIONS"))
m=menu_for(warning);assert m.property("count")==9;choose(m,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="LOCAL SQLITE RESERVATIONS"
# Whole report in logical card order, including offscreen rows but no
# unknown/unrendered values. Mixed owner data disables handoffs.
click(loc(heading));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
all_text=scope.property("selectedText")
ordered=("LOCAL FREE API","BACK TO STOCKS","LOCAL SQLITE RESERVATIONS","REFRESH LOCAL STATUS","SYNTHETIC LOCAL STATUS","UTC DAY","EODHD","LOCAL RESERVED 2 / 20","LOCAL UNRESERVED 18","ALPHA VANTAGE","LOCAL RESERVED 1 / 25","LOCAL UNRESERVED 24","ZERO LOCAL RESERVED","MISSING, BUSY","TWO LOCAL PRICE READERS")
offset=-1
for value in ordered:
    found=all_text.find(value,offset+1);assert found>offset,(value,all_text);offset=found
assert not scope.property("selectionDraftEligible")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier);assert app.clipboard().text()==all_text
p=loc(warning)
wheel(p,0,-120);assert viewport.property("contentY")>0 and scope.property("selectedText")==all_text
viewport.setProperty("contentY",0);QTest.qWait(40)
wheel(p,-25,0);assert abs(viewport.property("contentY")-25)<1 and scope.property("selectedText")==all_text
key(Qt.Key.Key_Escape);assert not scope.property("selectedText")
reserved=fragment("LOCAL RESERVED 2 / 20");reveal(reserved);exact(reserved,len("LOCAL RESERVED 2 / 20"))
assert scope.property("selectedText")=="LOCAL RESERVED 2 / 20" and not scope.property("selectionDraftEligible")
m=menu_for(reserved);assert m.property("count")==7
choose(m,3);assert app.clipboard().text()=="LOCAL RESERVED 2 / 20"
# Two-column responsive reflow preserves ordering but invalidates old highlights.
click(loc(heading));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
window.resize(850,770);menu_item.setWidth(760);menu_item.setHeight(390);QTest.qWait(100)
assert not scope.property("selectedText")
grid=menu_item.findChild(QObject,"marketQuotaProviderGrid");assert grid.property("columns")==2
click(loc(heading));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
assert scope.property("selectedText")==all_text
# Drag across the real paired cards in the reflowed layout.
eod=fragment("EODHD");alpha=fragment("ALPHA VANTAGE");reveal(eod)
drag(loc(eod,left=True),loc(alpha,right=True))
selected=scope.property("selectedText")
assert "EODHD" in selected and "LOCAL RESERVED 2 / 20" in selected and "ALPHA VANTAGE" in selected,repr(selected)
assert not scope.property("selectionDraftEligible")
key(Qt.Key.Key_Escape)
# Local owner changing data invalidates a stale selected report.
reserved=fragment("LOCAL RESERVED 2 / 20");reveal(reserved);exact(reserved,len("LOCAL RESERVED 2 / 20"))
owner.setProperty("snapshot",{"utcDay":"2026-01-02","ledgerState":"ready","providers":[{"provider":"eodhd","limit":20,"reserved":3,"recordState":"known"},{"provider":"alpha-vantage","limit":25,"reserved":1,"recordState":"known"}]})
QTest.qWait(100)
assert not scope.property("selectedText")
assert owner.property("refreshCalls")==1 and window.property("notesCalls")==1 and window.property("cherryCalls")==1
# The actual existing NeonScrollBar remains independently clickable.
menu_item.setHeight(280);viewport.setProperty("contentY",0);QTest.qWait(70)
rail=next(o for o in descendants(menu_item) if o.metaObject().className().startswith("NeonScrollBar") and o.isVisible())
r=window.pointFor(rail);bottom=QPointF(r.x(),r.y()+rail.property("height")/2-4)
QTest.mouseMove(window,point(r),30);QTest.qWait(50);click(bottom);assert viewport.property("contentY")>0
click(loc(heading));key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
assert scope.property("selectedText")
menu_item.setProperty("active",False);QTest.qWait(50)
assert not scope.property("selectedText") and not scope.property("active")
menu_item.setProperty("active",True);QTest.qWait(50)
click(loc(back));assert window.property("closes")==1
print("PASS: actual Finance quota whole-document drag/copy, responsive card order, public-only draft paths, explicit Back/Refresh, wheel/reflow and stale owner invalidation")
