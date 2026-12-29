"""Actual Tasks mini native pointer and fake-owner witness; no persistent writer."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("TasksCompactEntryFixture.qml"))))
assert engine.rootObjects()
window=engine.rootObjects()[0]
QTest.qWait(90)
todo=window.findChild(QObject,"actualTaskMini")
assert todo
inputs=[obj for obj in todo.findChildren(QObject) if obj.inherits("QQuickTextInput")]
assert len(inputs)==1
native=inputs[0]

def click_native(button=Qt.MouseButton.LeftButton):
    p=window.pointFor(native)
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(20)

def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier)
    QTest.qWait(20)

def paste(text):
    app.clipboard().setText(text)
    key(Qt.Key.Key_V,Qt.KeyboardModifier.ControlModifier)

def select_all():
    key(Qt.Key.Key_A,Qt.KeyboardModifier.ControlModifier)

def val():
    return native.property("text")

def count(name):
    return window.property(name)

def observe(state,writable):
    window.observe(state,writable)
    QTest.qWait(30)

click_native()
assert native.property("activeFocus")
assert window.property("entryFocused")
paste("New task α 🌌")
assert val()=="New task α 🌌" and count("addCalls")==0
assert todo.property("unsavedLocalEntryDraft")
select_all()
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="New task α 🌌"
key(Qt.Key.Key_Return)
assert count("addCalls")==1 and window.property("lastValue")=="New task α 🌌"
assert todo.property("pendingWriteKind")=="add"
assert not todo.property("unsavedLocalEntryDraft") and val()=="New task α 🌌"
assert not native.property("enabled")
observe("ready",True)
assert not todo.property("pendingWriteKind") and val()==""
print("TASK native copy, explicit add, pending draft retention and confirmed clear PASS")

click_native()
paste("Keep this draft")
window.setProperty("admit",False)
key(Qt.Key.Key_Return)
assert count("addCalls")==2 and val()=="Keep this draft"
assert todo.property("pendingWriteKind")=="" and todo.property("feedback")=="ACTION REJECTED"
window.setProperty("admit",True)
click_native()
key(Qt.Key.Key_Return)
assert count("addCalls")==3 and todo.property("pendingWriteKind")=="add"
observe("error",False)
assert val()=="Keep this draft" and todo.property("pendingWriteKind")==""
observe("ready",True)
assert todo.property("unsavedLocalEntryDraft")
print("TASK rejected or failed write retains exact unsaved draft PASS")

window.rename()
QTest.qWait(30)
assert native.property("activeFocus")
assert native.property("selectedText")=="Existing title"
assert todo.property("editingTaskId")=="t1" and not todo.property("unsavedLocalEntryDraft")
paste("Rename attempt")
assert val()=="Rename attempt" and todo.property("unsavedLocalEntryDraft")
key(Qt.Key.Key_Escape)
assert count("escapeCalls")==1 and count("renameCalls")==0
assert val()=="Keep this draft" and todo.property("editingTaskId")==""
assert not native.property("activeFocus") and not window.property("entryFocused")
# First native Escape cancels rename, restores the exact unsaved add draft
# and hands focus to the panel, without bubbling the same key to the owner.
assert count("panelEscapeCalls")==0
key(Qt.Key.Key_Escape)
assert count("panelEscapeCalls")==1 and count("escapeCalls")==1
assert val()=="Keep this draft" and count("renameCalls")==0
print("TASK first Escape consumed; second Escape reaches synthetic panel owner only PASS")
window.rename()
QTest.qWait(30)
paste("Renamed α")
key(Qt.Key.Key_Return)
assert count("renameCalls")==1 and window.property("lastTarget")=="t1"
assert todo.property("pendingWriteKind")=="rename" and val()=="Renamed α"
observe("ready",True)
assert val()=="Keep this draft" and todo.property("editingTaskId")==""
print("TASK rename selection; Escape restores add draft; confirmed rename restores add draft PASS")

native.setProperty("text","")
click_native()
paste("x"*180)
assert len(val())==160 and todo.property("titleValid")
native.setProperty("text","")
click_native()
paste("Line 1\nLine 2")
assert not todo.property("titleValid")
key(Qt.Key.Key_Return)
assert count("addCalls")==3
native.setProperty("text","")
click_native()
key(Qt.Key.Key_Escape)
assert count("escapeCalls")==2 and not native.property("activeFocus")
print("TASK title length and invalid newline cannot invoke owner; Escape releases focus PASS")

# Baseline measured native field geometry is unchanged in this real fixture.
p=window.pointFor(native)
assert (p.x(),p.y(),native.property("width"),native.property("height")) == (211,44.5,388,23)
assert native.property("font").pixelSize()==12
assert native.property("objectName")=="tasksEntryInput"
assert len([o for o in todo.findChildren(QObject,"compactPromptCaret")])==1
click_native()
paste("Menu α")
select_all()
click_native(Qt.MouseButton.RightButton)
menu=next(m for m in native.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
p=window.menuPoint(menu,3)
QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
QTest.qWait(30)
assert app.clipboard().text()=="Menu α"
assert count("addCalls")==3
todo.setProperty("taskScrollbarEnabled",False)
QTest.qWait(30)
assert not native.findChildren(QObject,"postApolloTextMenu")
click_native()
select_all()
paste("Hub draft")
assert val()=="Hub draft" and count("addCalls")==3
key(Qt.Key.Key_Return)
assert count("addCalls")==4 and val()=="Hub draft"
observe("ready",True)
assert val()==""
print("TASK original native geometry, standalone local menu, no compact-Hub menu and same compact add owner PASS")
