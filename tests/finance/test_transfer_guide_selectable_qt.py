"""Actual offline Finance transfer guide; fictional inputs and native gestures only."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).parents[1]/"fixtures"/"FinanceTransferGuideSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
guide=window.findChild(QObject,"actualTransferGuide")
QTest.qWait(100)

def point(p):return QPoint(round(p.x()),round(p.y()))
def click(p,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(60)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier);QTest.qWait(20)
def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)
def surfaces():return [o for o in descendants(guide) if o.metaObject().indexOfProperty("surfaceEditor")>=0]
def surface(prefix):return next(o for o in surfaces() if o.isVisible() and o.property("text").startswith(prefix))
def button(prefix):
    return next(o for o in descendants(guide) if o.isVisible() and o.metaObject().className().startswith("ActionButton") and o.property("label").startswith(prefix))
def drag(item,expected):
    editor=item.property("surfaceEditor")
    assert editor is not None
    a,b=window.hitRange(editor,0,len(expected.encode("utf-16-le"))//2).toVariant()
    click(window.pointFor(item));QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b));QTest.qWait(30)
    assert editor.property("selectedText")==expected,repr(editor.property("selectedText"))
    return editor
def menu(item):
    click(window.pointFor(item),Qt.MouseButton.RightButton)
    return next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def choose(popup,i):click(window.menuPoint(popup,i))

assert not any(s.property("surfaceEditor") is not None for s in surfaces())
click(window.pointFor(button("TRANSFER HELP // OPEN DEMO")))
assert guide.property("expanded")
QTest.qWait(80)
image=window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",False)
QTest.qWait(60)
assert image==window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",True)
QTest.qWait(60)
heading=surface("GUIDANCE ONLY")
drag(heading,"GUIDANCE ONLY")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="GUIDANCE ONLY"
app.clipboard().setText("sentinel")
popup=menu(heading);assert popup.property("count")==9
choose(popup,7)
assert window.property("notesCalls")==1 and window.property("selected")=="GUIDANCE ONLY"
assert app.clipboard().text()=="sentinel"
assert guide.property("preview") is None
print("Offline Finance guide native idle pixel equality, partial heading and exact Notes route PASS")

# Real existing native input and existing preview button are unchanged.
amount=next(o for o in descendants(guide) if o.inherits("QQuickTextInput") and o.isVisible())
click(window.pointFor(amount))
app.clipboard().setText("17.50")
key(Qt.Key.Key_V,Qt.KeyboardModifier.ControlModifier)
assert amount.property("text")=="17.50"
click(window.pointFor(button("PREVIEW TRANSFER INSTRUCTIONS")))
preview=guide.property("preview").toVariant()
assert preview["ok"] and preview["moneyMoved"] is False and preview["connected"] is False
summary=surface("$17.50")
drag(summary,"$17.50")
popup=menu(summary);assert popup.property("count")==7
choose(popup,3)
assert app.clipboard().text()=="$17.50"
assert window.property("notesCalls")==1 and window.property("cherryCalls")==0
assert amount.property("text")=="17.50"
step=surface("1. Use only")
drag(step,"1. Use only the account owner's official app")
popup=menu(step); choose(popup,8)
assert window.property("cherryCalls")==1 and window.property("selected")=="1. Use only the account owner's official app"
assert guide.property("preview").toVariant()["moneyMoved"] is False
print("Actual fictional preview native input, local-only amount copy, explicit generic step draft route PASS")

before=guide.property("sourceIndex")
click(window.pointFor(button("FROM // DEMO")))
assert guide.property("sourceIndex")!=before and guide.property("preview") is None
assert amount.property("text")=="17.50"
window.setRoutes(False);QTest.qWait(50)
drag(heading,"GUIDANCE")
popup=menu(heading);assert popup.property("count")==7
choose(popup,3);assert app.clipboard().text()=="GUIDANCE"
click(window.pointFor(button("TRANSFER HELP // CLOSE DEMO")))
assert not guide.property("expanded") and amount.property("text")==""
assert guide.property("preview") is None
assert not any(s.property("surfaceEditor") is not None for s in surfaces())
assert window.property("notesCalls")==1 and window.property("cherryCalls")==1
print("Native source change/preview invalidation and close-reset, no router local copy, hidden overlays release PASS")
