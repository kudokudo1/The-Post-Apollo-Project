"""Actual native text controls and Qt shortcuts; no compositor or real data."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QMetaObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("fixtures")/"MenuKeyboardFocusNative.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
QTest.qWait(100)
def item(name):
    result=window.findChild(QQuickItem,name)
    assert result,name
    return result
def click(target):
    p=target.mapToScene(QPointF(target.width()/2,target.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,pos=p);QTest.qWait(30)
def key(k,mods=Qt.NoModifier,target=window):
    QTest.keyClick(target,k,mods);QTest.qWait(20)
def ctrl(k):key(k,Qt.ControlModifier)
def leaks():return window.property("menuKeys")
home=item("menuHome");nav=item("navigator")
home.forceActiveFocus();key(Qt.Key_Tab);assert leaks()==1
key(Qt.Key_Right);assert nav.property("keyboardPrimaryActive")
for name in ("directSearch","promptNative","chatNative","body"):
    field=item(name);click(field);assert field.property("activeFocus"),name
    assert window.property("guarded"),name
    assert not nav.property("inputAvailable")
    assert not nav.activate()
    before=leaks()
    key(Qt.Key_End)
    key(Qt.Key_Left,Qt.ShiftModifier)
    assert field.property("selectedText"),name
    field.forceActiveFocus();ctrl(Qt.Key_Left)
    original=field.property("text")
    field.forceActiveFocus();key(Qt.Key_S,Qt.ShiftModifier)
    assert len(field.property("text"))==len(original)+1,(name,repr(field.property("text")),repr(original))
    assert leaks()==before
    field.forceActiveFocus();ctrl(Qt.Key_Z)
    assert field.property("text")==original,(name,field.property("text"),original)
    field.forceActiveFocus();key(Qt.Key_Z,Qt.AltModifier)
    field.forceActiveFocus();key(Qt.Key_Tab)
    field.forceActiveFocus();key(Qt.Key_Tab,Qt.ShiftModifier)
    assert leaks()==before,name
    assert window.property("searchCommands")==0
# Dial focused means its own input remains available, not the generic cursor.
dial=item("dial");dial.forceActiveFocus();assert window.property("guarded")
before=leaks();key(Qt.Key_Left,Qt.ControlModifier);assert leaks()==before
home.forceActiveFocus();assert not window.property("guarded");key(Qt.Key_Tab);assert leaks()==before+1
# Application-scope Shift+S cannot leak into another window when its original
# menu is still open and retains a remembered focus item.
sibling=window.findChild(QQuickWindow,"siblingWindow");sibling.setProperty("visible",True)
sibling.requestActivate();QTest.qWait(100)
assert sibling.isActive() and not window.isActive()
before=leaks();key(Qt.Key_S,Qt.ShiftModifier,target=sibling)
assert leaks()==before
sibling.close();window.close()
print("PASS actual TextInput, PromptTextEditor single/multiline, TextEdit, dial, native Shift selection, Ctrl movement/undo and conditional application shortcut isolation")
