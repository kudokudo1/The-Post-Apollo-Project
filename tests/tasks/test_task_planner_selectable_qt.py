"""Actual Planner read-only surface and native control pointer witness."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("fixtures")/"TaskPlannerSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
planner=window.findChild(QObject,"actualPlanner")
QTest.qWait(100)

def point(p): return QPoint(round(p.x()),round(p.y()))
def click(p, button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p))
    QTest.qWait(40)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier); QTest.qWait(20)
def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)
def surfaces():
    return [o for o in descendants(planner) if o.metaObject().className().startswith("TaskSelectableGlowText")]
def surface(text):
    return next(o for o in surfaces() if o.property("text")==text and o.isVisible())
def button(label):
    return next(o for o in descendants(planner) if o.metaObject().className().startswith("ActionButton") and o.property("label")==label and o.isVisible())
def menu(surface):
    click(window.pointFor(surface), Qt.MouseButton.RightButton)
    return next(m for m in surface.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def drag(surface,start,end):
    editor=surface.property("surfaceEditor")
    a,b=window.hitRange(editor,start,end).toVariant()
    # Separate focus click from drag to avoid a platform double-click gesture.
    click(window.pointFor(surface))
    QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b))
    QTest.qWait(30)
    return editor

title=surface("PLANNER // LOCAL CALENDAR")
active=[s for s in surfaces() if s.property("surfaceEditor") is not None]
assert len(active)==5, [(o.property("text"),o.isVisible()) for o in surfaces()]
# Idle glyph/geometry invariant with selection layer toggled, same production view.
before=window.grabWindow()
for o in surfaces(): o.setProperty("surfaceSelectable",False)
QTest.qWait(50)
after=window.grabWindow()
assert before==after
for o in surfaces(): o.setProperty("surfaceSelectable",True)
QTest.qWait(50)
editor=drag(title,0,7)
assert editor.property("selectedText")=="PLANNER",editor.property("selectedText")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="PLANNER"
app.clipboard().setText("sentinel")
key(Qt.Key.Key_V,Qt.KeyboardModifier.ControlModifier)
assert title.property("text")=="PLANNER // LOCAL CALENDAR"
popup=menu(title)
assert popup.property("count")==9
click(window.menuPoint(popup,7))
assert window.property("calls")==1
assert window.property("destination")=="notes" and window.property("selected")=="PLANNER"
assert app.clipboard().text()=="sentinel"
editor=drag(title,0,7)
popup=menu(title)
click(window.menuPoint(popup,8))
assert window.property("calls")==2
assert window.property("destination")=="cherry" and window.property("selected")=="PLANNER"
assert app.clipboard().text()=="sentinel"
print("Planner actual ordinary heading: identical idle pixels, native readonly copy, exact draft callback PASS")

# Existing date-grid click stays a selection control, not text selection.
cell=next(o for o in descendants(planner) if o.metaObject().className().startswith("TaskGlowText") and o.property("text")=="24" and o.isVisible())
assert not cell.findChildren(QObject,"postApolloSurfaceSelection")
click(window.pointFor(cell))
assert planner.property("selectedDate")=="2026-10-24"
click(window.pointFor(button("DAY")))
assert planner.property("viewMode")=="day"
status=surface("DONE // LOW")
drag(status,0,len("DONE // LOW"))
popup=menu(status)
click(window.menuPoint(popup,3))
assert app.clipboard().text()=="DONE // LOW"
click(window.pointFor(button("OPEN")))
assert window.property("openedId")=="neighbor"
assert window.property("calls")==2
print("Planner preserved calendar day, mode and OPEN pointer; agenda status copy PASS")

# Hub host has no destination mount. Copy remains available; selected text is
# not accidentally handed to any owner. Empty status is also copyable.
window.setProperty("routesEnabled",False)
planner.setProperty("selectedDate","2026-10-25")
QTest.qWait(50)
empty=surface("NO TASKS ON SELECTED DATE")
drag(empty,0,len("NO TASKS ON SELECTED DATE"))
popup=menu(empty)
assert popup.property("count")==7
click(window.menuPoint(popup,3))
assert app.clipboard().text()=="NO TASKS ON SELECTED DATE"
assert window.property("calls")==2
print("Planner Hub-like host no route and empty status native copy PASS")
