"""Production Today/Projects surface pointer, legacy glyph and action boundaries."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow, QQuickItem
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("fixtures")/"TaskTodayProjectsSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
today=window.findChild(QObject,"actualToday")
projects=window.findChild(QObject,"actualProjects")
today.setProperty("todayKey","2026-10-23")
QTest.qWait(100)

def point(p): return QPoint(round(p.x()),round(p.y()))
def click(p,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p)); QTest.qWait(40)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier); QTest.qWait(20)
def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)
def surfaces(pane):
    return [o for o in descendants(pane) if o.metaObject().className().startswith("TaskSelectableGlowText")]
def surface(pane,text):
    return next(o for o in surfaces(pane) if o.property("text")==text and o.isVisible())
def buttons(pane,label):
    return [o for o in descendants(pane) if o.metaObject().className().startswith("ActionButton") and o.property("label")==label and o.isVisible()]
def menu(item):
    click(window.pointFor(item),Qt.MouseButton.RightButton)
    return next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def drag(item,text):
    editor=item.property("surfaceEditor")
    assert editor is not None
    a,b=window.hitRange(editor,0,len(text.encode("utf-16-le"))//2).toVariant()
    click(window.pointFor(item)); QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b))
    QTest.qWait(30)
    assert editor.property("selectedText")==text,repr(editor.property("selectedText"))
    return editor
def choose_action(popup,index):
    click(window.menuPoint(popup,index))
def active_count(pane):
    return len([x for x in surfaces(pane) if x.property("surfaceEditor") is not None])

image=window.grabWindow()
for start in (15,240):
    for y in range(20):
        for x in range(210):
            assert image.pixel(start+x,650+y)==image.pixel(start+x,680+y),(start,x,y)
assert window.findChild(QObject,"newPlain").property("surfaceEditor") is not None
assert window.findChild(QObject,"newStyled").property("surfaceEditor") is None
plain=surface(today,"Plain α 🌌")
rich=surface(today,"<b>Styled title</b>")
assert rich.property("surfaceEditor") is None
assert not rich.findChildren(QObject,"postApolloTextMenu")
print("Legacy plain Unicode/ampersand and styled markup pixel equality, rich selection exclusion PASS")
editor=drag(plain,"Plain α 🌌")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="Plain α 🌌"
key(Qt.Key.Key_X,Qt.KeyboardModifier.ControlModifier)
app.clipboard().setText("sentinel")
key(Qt.Key.Key_V,Qt.KeyboardModifier.ControlModifier)
assert plain.property("text")=="Plain α 🌌"
popup=menu(plain)
assert popup.property("count")==9
choose_action(popup,7)
assert window.property("calls")==1 and window.property("destination")=="notes"
assert window.property("selected")=="Plain α 🌌" and app.clipboard().text()=="sentinel"
assert window.property("ownerCalls")==0
# The actual first OPEN action in the matching row is still available.
row=plain.parentItem()
click(window.pointFor(buttons(row,"OPEN")[0]))
assert window.property("openedId")=="plain"
status=surface(today,"2026-10-23 // HIGH")
drag(status,"2026-10-23")
popup=menu(status); choose_action(popup,3)
assert app.clipboard().text()=="2026-10-23"
print("TODAY selection/copy, exact unsent route, readonly, existing OPEN and due date pointer PASS; layers",active_count(today))

window.setProperty("projectsMode",True)
QTest.qWait(100)
assert active_count(today)==0
# Actual project catalog button is the control, not a selectable label.
catalog=buttons(projects,"Sample project // 1 OPEN / 1")[0]
assert not catalog.findChildren(QObject,"postApolloSurfaceSelection")
click(window.pointFor(catalog))
assert projects.property("selectedProjectId")=="p1"
heading=surface(projects,"Sample project // TASK ASSIGNMENTS")
drag(heading,"Sample project")
popup=menu(heading); choose_action(popup,8)
assert window.property("calls")==2 and window.property("destination")=="cherry"
assert window.property("selected")=="Sample project"
assert window.property("ownerCalls")==0
plain=surface(projects,"Plain α 🌌")
rich=surface(projects,"<b>Styled title</b>")
assert rich.property("surfaceEditor") is None
drag(plain,"Plain α 🌌")
popup=menu(plain); choose_action(popup,3)
assert app.clipboard().text()=="Plain α 🌌"
row=plain.parentItem()
click(window.pointFor(buttons(row,"OPEN")[0]))
assert window.property("openedId")=="plain" and window.property("ownerCalls")==0
click(window.pointFor(buttons(row,"ASSIGN")[0]))
assert window.property("ownerCalls")==1 and window.property("ownerTarget")=="plain"
feedback=surface(projects,"ASSIGN REJECTED")
drag(feedback,"ASSIGN REJECTED")
popup=menu(feedback); choose_action(popup,3)
assert app.clipboard().text()=="ASSIGN REJECTED"
assert window.property("ownerCalls")==1
print("PROJECTS catalog selection, title, exact explicit route, OPEN and owner-rejected ASSIGN unchanged PASS; layers",active_count(projects))

# No host route in Hub view. Menu copy remains and owner is untouched.
window.setProperty("routesEnabled",False)
drag(heading,"Sample project")
popup=menu(heading); assert popup.property("count")==7
choose_action(popup,3)
assert app.clipboard().text()=="Sample project"
assert window.property("calls")==2 and window.property("ownerCalls")==1
print("Hub-like no owner handoff remains local copy only PASS")
