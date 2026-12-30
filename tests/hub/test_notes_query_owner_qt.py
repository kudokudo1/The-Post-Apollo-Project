"""Actual local/async Notes query input with a synthetic owner; no storage or remote route."""
import os
import sys
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name(
    "LegacyNotesQueryOwnerFixture.qml" if "--legacy" in sys.argv else "NotesQueryOwnerFixture.qml"))))
assert engine.rootObjects()
window=engine.rootObjects()[0]
notes=window.findChild(QObject,"actualNotes")
store=window.property("store")
# QObject aliases point to QML objects, use the fixture's exposed handle.
QTest.qWait(90)
def input_visible():
    rows=[obj for obj in notes.findChildren(QObject) if obj.inherits("QQuickTextInput")
          and obj.property("maximumLength")==160 and obj.property("visible")]
    assert len(rows)==1, [(o.objectName(),o.property("visible")) for o in rows]
    return rows[0]
def click(native,button=Qt.MouseButton.LeftButton):
    p=window.pointFor(native)
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(20)
def key(k,mod=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,mod);QTest.qWait(20)
def ctrl(k): key(k,Qt.KeyboardModifier.ControlModifier)
def paste(value):
    app.clipboard().setText(value);ctrl(Qt.Key.Key_V)
def fill(native,value):
    click(native);ctrl(Qt.Key.Key_A);paste(value)
    assert native.property("text")==value, repr(native.property("text"))
def count(name): return window.property(name)
def setprop(obj,name,value):
    assert obj.setProperty(name,value);QTest.qWait(35)

query=input_visible()
if "--legacy" not in sys.argv:
    fill(query,"Alpha Beta")
    assert not window.property("menuShortcutAllowed")
    key(Qt.Key_End);key(Qt.Key_Left,Qt.ShiftModifier)
    assert query.property("selectedText")
    ctrl(Qt.Key_Left)
    original=query.property("text")
    key(Qt.Key_S,Qt.ShiftModifier)
    assert len(query.property("text"))==len(original)+1
    ctrl(Qt.Key_Z);assert query.property("text")==original
    key(Qt.Key_Z,Qt.AltModifier)
    click(query);key(Qt.Key_Tab)
    click(query);key(Qt.Key_Tab,Qt.ShiftModifier)
    assert count("menuShortcutCount")==0
    print("QUERY actual Notes local input menu shortcut suppression and native selection/undo PASS")
raw="α\r\nSecond\nThird\u2028Tail"
fill(query,raw)
assert query.property("activeFocus") and notes.property("typing")
assert count("localCalls")>0 and count("lastQuery")==raw
ctrl(Qt.Key.Key_A);ctrl(Qt.Key.Key_C)
assert app.clipboard().text()==raw,repr(app.clipboard().text())
key(Qt.Key.Key_Return)
assert count("asyncCalls")==0
key(Qt.Key.Key_Escape)
assert query.property("activeFocus")
print("QUERY local live exact CRLF/LF/Unicode separators, native selection/clipboard and no async Enter PASS")

setprop(notes,"favoritesOnly",True)
assert count("favoriteCalls")>0 and count("lastQuery")==raw
setprop(notes,"favoritesOnly",False)
setprop(store,"asyncNotebook",True)
setprop(store,"pagedNotebook",True)
raw2="Pinned\r\nα\u2029Beta"
fill(query,raw2)
assert count("asyncCalls")==0
key(Qt.Key.Key_Return)
assert count("asyncCalls")==1 and count("lastQuery")==raw2 and not count("lastFavorites")
setprop(notes,"favoritesOnly",True)
assert count("asyncCalls")==1
key(Qt.Key.Key_Return)
assert count("asyncCalls")==2 and count("lastFavorites") and count("lastQuery")==raw2
setprop(store,"busy",True)
key(Qt.Key.Key_Return)
assert count("asyncCalls")==2
setprop(store,"busy",False)
setprop(notes,"favoritesOnly",False)
click(query);ctrl(Qt.Key.Key_A);key(Qt.Key.Key_Backspace)
key(Qt.Key.Key_Return)
assert count("folderCalls")==1 and count("asyncCalls")==2
setprop(notes,"favoritesOnly",True)
key(Qt.Key.Key_Return)
assert count("asyncCalls")==3 and count("lastQuery")=="" and count("lastFavorites")
fill(query,raw2)
ctrl(Qt.Key.Key_A)
click(query,Qt.MouseButton.RightButton)
menu=next(m for m in query.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
p=window.menuPoint(menu,3)
QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
QTest.qWait(20)
assert app.clipboard().text()==raw2 and count("asyncCalls")==3
click(query);ctrl(Qt.Key.Key_A);app.clipboard().setText(raw)
click(query,Qt.MouseButton.RightButton)
menu=next(m for m in query.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
p=window.menuPoint(menu,4)
QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
QTest.qWait(20)
assert query.property("text")==raw and count("asyncCalls")==3
print("QUERY async explicit Enter, exact raw query/favorites, busy refusal and empty root folder route PASS")

setprop(notes,"favoritesOnly",False)
setprop(notes,"openedId","doc-a")
setprop(notes,"editorOpen",True)
setprop(notes,"linksOpen",True)
link=input_visible()
raw3="Rel\r\nα\u2028"
fill(link,raw3)
assert count("relationCalls")==0
key(Qt.Key.Key_Return)
assert count("relationCalls")==1 and count("lastId")=="doc-a" and count("lastQuery")==raw3 and count("lastMode")=="related" and count("lastDirection")==0
setprop(notes,"allLinkTargets",True)
key(Qt.Key.Key_Return)
assert count("relationCalls")==2 and count("lastMode")=="all" and count("lastQuery")==raw3
key(Qt.Key.Key_Escape)
assert not notes.property("linksOpen")
assert count("relationCalls")==2
assert not link.findChildren(QObject,"postApolloTextMenu")
print("QUERY paged relationship search exact opened ID, scope/mode, Enter-only and Escape PASS")

# Local relationship owner must filter raw query text, not a normalized
# version: a newline between Alpha and Beta is deliberately not a space.
setprop(store,"pagedNotebook",False)
setprop(store,"asyncNotebook",False)
window.loadRelations();QTest.qWait(30)
setprop(notes,"linksOpen",True)
setprop(notes,"allLinkTargets",False)
link=input_visible()
fill(link,"Alpha Beta")
rows=notes.property("relationshipRows").toVariant()
assert [r["id"] for r in rows]==["doc-b"]
fill(link,"Alpha\nBeta")
assert notes.property("relationshipRows").toVariant()==[]
fill(link,"Alpha")
assert [r["id"] for r in notes.property("relationshipRows").toVariant()]==["doc-b"]
setprop(notes,"allLinkTargets",True)
assert [r["id"] for r in notes.property("relationshipRows").toVariant()]==["doc-b","doc-c"]
key(Qt.Key.Key_Return)
assert count("relationCalls")==2
key(Qt.Key.Key_Escape)
assert not notes.property("linksOpen")
print("QUERY local relationship scope and literal newline matching, no async Enter PASS")

# Legacy query cap is native UTF-16 length. Do not silently normalize bytes
# before that cap. The original TextInput accepts a separator in its input.
setprop(notes,"editorOpen",False)
query=input_visible()
fill(query,"x"*160)
click(query);ctrl(Qt.Key.Key_A);paste("x"*162)
assert len(query.property("text"))==160
assert count("asyncCalls")==3
print("QUERY actual native 160-character limit and no auto-submission PASS")
print("QUERY native geometry/font:", query.property("width"),query.property("height"),
      query.property("font").family(),query.property("font").pixelSize(),
      link.property("font").family(),link.property("font").pixelSize())
