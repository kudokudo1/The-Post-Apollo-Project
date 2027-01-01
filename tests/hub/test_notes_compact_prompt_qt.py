"""Native compact and default multiline prompt witness; no durable Notes writes."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPoint, QPointF, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickItem

app = QGuiApplication([])
engine = QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("NotesCompactPromptFixture.qml"))))
assert engine.rootObjects(), "Fixture failed to load"
window = engine.rootObjects()[0]
window.show()
QTest.qWait(80)

def item(name):
    obj = window.findChild(QObject, name)
    assert obj is not None, name
    return obj

def point(p):
    return QPoint(round(p.x()), round(p.y()))

def click(x, y, button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window, button, Qt.KeyboardModifier.NoModifier, QPoint(x, y))
    QTest.qWait(20)

def key(k, modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window, k, modifier)
    QTest.qWait(15)

def ctrl(k):
    key(k, Qt.KeyboardModifier.ControlModifier)

def paste(value):
    app.clipboard().setText(value)
    ctrl(Qt.Key.Key_V)

def select_all():
    ctrl(Qt.Key.Key_A)

def assert_value(owner, native, value):
    assert native.property("text") == value, repr(native.property("text"))
    assert owner.property("text") == value, repr(owner.property("text"))

compact = item("compact")
native = item("compactNative")
multi = item("multi")
multi_native = item("multiNative")
folder = item("folder")
folder_native = item("folderNative")
assert compact.property("editor") == native
assert multi.property("editor") == multi_native
assert native.inherits("QQuickTextInput"), native.metaObject().className()
assert multi_native.inherits("QQuickTextEdit"), multi_native.metaObject().className()
assert_value(compact, native, "Folder α")
assert_value(multi, multi_native, "Multi <b>literal</b>\nSecond")
window.setProperty("callerText", "Owner updated\nsecond line")
QTest.qWait(20)
assert_value(multi, multi_native, "Owner updated\nsecond line")
click(55,90)
key(Qt.Key.Key_End, Qt.KeyboardModifier.ControlModifier)
key(Qt.Key.Key_Return)
assert_value(multi,multi_native,"Owner updated\nsecond line\n")
assert window.property("multilineAccepts")==0
key(Qt.Key.Key_Escape)
assert window.property("multilineEscapes")==1
assert not multi_native.property("activeFocus")
# Return to the same baseline before the explicit mode conversion test.
multi.setProperty("text","Owner updated\nsecond line")
print("RED true TextInput native mode; unchanged default TextEdit, bound draft, newline Enter and Escape PASS")

click(48,37)
assert native.property("activeFocus")
start = point(window.editorPoint(native, 0))
end = point(window.editorPoint(native, len("Folder α")))
QTest.mousePress(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, start)
QTest.mouseMove(window, end, 30)
QTest.mouseRelease(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, end)
assert native.property("selectedText") == "Folder α", native.property("selectedText")
ctrl(Qt.Key.Key_C)
assert app.clipboard().text() == "Folder α"
paste("Name <b>literal</b> 🌌")
assert_value(compact, native, "Name <b>literal</b> 🌌")
assert native.property("cursorPosition") == len("Name <b>literal</b> 🌌".encode("utf-16-le")) // 2
# Rich-looking text remains literal; valid paste is one native undo.
ctrl(Qt.Key.Key_Z)
assert_value(compact,native,"Folder α")
ctrl(Qt.Key.Key_Y)
assert_value(compact,native,"Name <b>literal</b> 🌌")
print("RED pointer selection, exact Unicode clipboard, literal formatting and native undo/redo PASS")

# Qt Quick TextInput accepts multiline clipboard by default. Our explicit
# compact validator rejects the whole invalid user edit rather than silently
# truncating or saving a different record.
select_all()
before = native.property("text")
for bad in ("Line 1\nLine 2", "Line 1\r\nLine 2", "Line 1\u2028Line 2", "Line 1\u2029Line 2"):
    paste(bad)
    assert_value(compact,native,before)
select_all()
paste("x"*95)
assert_value(compact,native,"x"*80)
assert native.property("cursorPosition") == 80
assert native.property("cursorRectangle").right() <= native.property("width") + 1
caret = compact.findChild(QObject,"compactPromptCaret")
assert caret is not None and caret.property("visible")
# The writing caret is now a native delegate descendant, not a sibling
# of TextInput. Verify actual mapped visible position (including clipping).
def assert_caret():
    rect=native.property("cursorRectangle")
    origin=caret.mapToItem(native,QPointF(0,0))
    right=caret.mapToItem(native,QPointF(caret.width(),caret.height()))
    expected=max(0,min(rect.x()-1,native.width()-caret.width()*caret.scale()))
    assert abs(origin.x()-expected)<1,(origin.x(),expected,rect,caret.x(),caret.scale())
    assert origin.x()>=-1 and right.x()<=native.width()+1,(origin,right,native.width())
assert_caret()
key(Qt.Key.Key_Home)
assert native.property("cursorPosition")==0
assert_caret()
print("RED rejects newline paste and preserves length/horizontal cursor reveal PASS")

# Actual local menu copy and paste (same shared menu as T1).
select_all()
click(48,37,Qt.MouseButton.RightButton)
menu = next(m for m in native.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
p = point(window.menuItemPoint(menu,3))
click(p.x(),p.y())
assert app.clipboard().text() == "x"*80
click(48,37)
select_all()
app.clipboard().setText("Menu text")
click(48,37,Qt.MouseButton.RightButton)
menu = next(m for m in native.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
p = point(window.menuItemPoint(menu,4))
click(p.x(),p.y())
assert_value(compact,native,"Menu text")
click(48,37)
select_all()
app.clipboard().setText("bad\nmenu")
click(48,37,Qt.MouseButton.RightButton)
menu = next(m for m in native.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
p = point(window.menuItemPoint(menu,4))
click(p.x(),p.y())
assert_value(compact,native,"Menu text")
print("RED native local menu copy/paste respects compact validation PASS")

click(45,37)
key(Qt.Key.Key_Return)
assert window.property("accepts")==1
assert_value(compact,native,"Menu text")
key(Qt.Key.Key_Escape)
assert window.property("escapes")==1
assert not native.property("activeFocus")
click(45,37)
click(455,38)
assert not native.property("activeFocus")
assert window.property("outsideClicks")==1
print("RED Enter and Escape delegates; outside focus release preserves target click PASS")

# Explicit machine-side reconfiguration is distinct from user paste. Only
# compact mode flattens line breaks; multiline default retains them.
compact.setProperty("text","A\r\nB\nC\u2028D")
QTest.qWait(30)
assert_value(compact,native,"A B C D")
multi.setProperty("singleLine",True)
QTest.qWait(30)
switched = multi.property("editor")
assert switched.inherits("QQuickTextInput")
assert_value(multi,switched,"Owner updated second line")
multi.setProperty("singleLine",False)
QTest.qWait(30)
assert multi.property("editor")==multi_native
assert_value(multi,multi_native,"Owner updated second line")
print("RED explicit mode change and programmatic line transfer policy PASS")

# Mirror production Notes folder owner: the existing caller retains Enter
# and Escape, maximumLength and the actual native editor handle.
folder_native.setProperty("text","Folder number one")
click(70,220)
key(Qt.Key.Key_Return)
assert window.property("folderSaves")==1
assert_value(folder,folder_native,"Folder number one")
key(Qt.Key.Key_Escape)
assert window.property("folderEscapes")==1
folder.setProperty("enabled",False)
click(70,220)
key(Qt.Key.Key_Return)
assert window.property("folderSaves")==1
assert not folder_native.property("activeFocus")
print("RED Notes folder mount owner callbacks, bounded native handle and disabled state PASS")

source = (Path(__file__).resolve().parents[2] / "widgets/hub/ApolloHubNotesMini.qml").read_text()
assert "readonly property Item folderNameInput: folderNameEntry.editor" in source
pilot = source.split("id: folderNameEntry",1)[1].split("TextHashGlow",1)[0]
for contract in ("singleLine: true", "maximumLength: 80", "enabled: notesMini.writable",
                 "onAccepted: notesMini.saveFolder()", "onEditingEscape: notesMini.cancelFolderEdit()"):
    assert contract in pilot, contract
assert "NotesPolicy.validFolderName(folderNameInput.text.trim())" in source
search = source.split("id: searchInput",1)[1].split("AnimatedTextCursor",1)[0]
assert "maximumLength: 160" in search and "onAccepted: notesMini.runAsyncSearch()" in search
assert "notesStore.searchNotes(searchInput.text)" in source
assert "notesStore.requestSearch(searchInput.text,favoritesOnly)" in source
print("RED production Notes name pilot and unchanged local/async search owner source contract PASS")
