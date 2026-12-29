"""Actual list and detail read-only selection, unchanged navigation and writer boundaries."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("fixtures")/"TaskListDetailsSelectableFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
task_list=window.findChild(QObject,"actualList")
details=window.findChild(QObject,"actualDetails")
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
def legacy(pane,text):
    return next(o for o in descendants(pane) if o.metaObject().className().startswith("TaskGlowText") and o.property("text")==text and o.isVisible())
def button(pane,label):
    return next(o for o in descendants(pane) if o.metaObject().className().startswith("ActionButton") and o.property("label")==label and o.isVisible())
def menu(item):
    click(window.pointFor(item),Qt.MouseButton.RightButton)
    return next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def drag(item,start,end,expected):
    editor=item.property("surfaceEditor")
    assert editor is not None
    a,b=window.hitRange(editor,start,end).toVariant()
    click(window.pointFor(item)); QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b))
    QTest.qWait(30)
    assert editor.property("selectedText")==expected,repr(editor.property("selectedText"))
    return editor
def choose(popup,index):
    click(window.menuPoint(popup,index))
def active(pane):
    return [s for s in surfaces(pane) if s.property("surfaceEditor") is not None]

# Compare same actual surfaces enabled vs disabled; no change to idle pixels.
image=window.grabWindow()
for s in surfaces(task_list)+surfaces(details):s.setProperty("surfaceSelectable",False)
QTest.qWait(50)
assert image==window.grabWindow()
for s in surfaces(task_list)+surfaces(details):s.setProperty("surfaceSelectable",True)
QTest.qWait(50)
# restore original mini gate binding via a fresh test fixture call below
count=surface(task_list,"2 OPEN // 2 TOTAL")
drag(count,0,6,"2 OPEN")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="2 OPEN"
app.clipboard().setText("sentinel")
popup=menu(count); assert popup.property("count")==9
choose(popup,7)
assert window.property("calls")==1 and window.property("destination")=="notes"
assert window.property("selected")=="2 OPEN" and app.clipboard().text()=="sentinel"
assert window.property("ownerCalls")==0 and window.property("selectedCalls")==0

# Genuine title control still navigates on native single click; no selection
# overlay is admitted over its preexisting TapHandler.
title=legacy(task_list,"Plain α 🌌")
assert not title.findChildren(QObject,"postApolloSurfaceSelection")
click(window.pointFor(title))
assert details.property("selectedTaskId")=="plain" and window.property("selectedCalls")==1
heading=surface(details,"DETAILS // Plain α 🌌")
length=len("DETAILS // Plain α 🌌".encode("utf-16-le"))//2
drag(heading,len("DETAILS // "),length,"Plain α 🌌")
popup=menu(heading); choose(popup,8)
assert window.property("calls")==2 and window.property("destination")=="cherry"
assert window.property("selected")=="Plain α 🌌"
assert window.property("ownerCalls")==0 and window.property("selectedCalls")==1
print("TASKS status and detail native exact selection routes, same idle pixels, original single-click navigation PASS")

# Existing details editor changes only its local draft; feedback can be copied
# without invoking owner. Actual SAVE starts existing owner only on its click.
description=next(o for o in descendants(details) if o.inherits("QQuickTextEdit") and not o.property("readOnly") and o.isVisible())
click(window.pointFor(description))
key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)
app.clipboard().setText("Unsaved α 🌌")
key(Qt.Key.Key_V,Qt.KeyboardModifier.ControlModifier)
assert description.property("text")=="Unsaved α 🌌"
assert details.property("dirty") and window.property("ownerCalls")==0
click(window.pointFor(button(details,"SAVE")))
assert window.property("ownerCalls")==1 and window.property("lastTarget")=="plain"
assert window.property("lastDescription")=="Unsaved α 🌌"
feedback=surface(details,"SAVE REJECTED")
drag(feedback,0,len("SAVE REJECTED"),"SAVE REJECTED")
popup=menu(feedback); choose(popup,3)
assert app.clipboard().text()=="SAVE REJECTED"
assert details.property("dirty") and window.property("ownerCalls")==1
click(window.pointFor(button(details,"DISCARD")))
assert not details.property("dirty") and description.property("text")=="Existing detail"
assert window.property("ownerCalls")==1
click(window.pointFor(legacy(task_list,"<b>Styled title</b>")))
assert details.property("selectedTaskId")=="styled"
rich=surface(details,"DETAILS // <b>Styled title</b>")
assert rich.property("surfaceEditor") is None
print("TASKS actual dirty description, rejected SAVE, feedback copy, DISCARD and styled title preservation PASS")

# Raw storage diagnostic permits local Copy, not handoff. Empty status is a
# distinct generated label and keeps explicit callback when mounted by host.
window.setProperty("sampleSnapshot",{"state":"error","writable":False,"remaining":0,"total":0,"items":[],"error":"Synthetic storage issue"})
QTest.qWait(60)
error=surface(task_list,"STORAGE // Synthetic storage issue")
drag(error,0,len("STORAGE //"),"STORAGE //")
popup=menu(error); assert popup.property("count")==7
choose(popup,3); assert app.clipboard().text()=="STORAGE //"
empty=surface(task_list,"STORAGE LOCKED")
drag(empty,0,len("STORAGE LOCKED"),"STORAGE LOCKED")
popup=menu(empty); choose(popup,3)
assert app.clipboard().text()=="STORAGE LOCKED"
assert window.property("calls")==2 and window.property("ownerCalls")==1
# Re-create fixture for unmodified (not overridden) compact Hub gate.
engine2=QQmlApplicationEngine()
engine2.load(QUrl.fromLocalFile(str(Path(__file__).with_name("fixtures")/"TaskListDetailsSelectableFixture.qml")))
assert engine2.rootObjects()
other=engine2.rootObjects()[0]
mini=other.findChild(QObject,"actualList")
mini.setProperty("taskScrollbarEnabled",False); QTest.qWait(60)
assert not active(mini)
print("Raw diagnostic local copy, empty status copy, original compact Hub selection exclusion PASS")
