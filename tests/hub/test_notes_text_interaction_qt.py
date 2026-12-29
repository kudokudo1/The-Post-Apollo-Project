"""Exercise the production opt-in surface and context menu using native Qt pointer/keys.

Synthetic text only. No note writer, filesystem contents or external transfer.
"""
import os
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

app = QGuiApplication([])
engine = QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("NotesTextInteractionFixture.qml"))))
assert engine.rootObjects(), "Fixture failed to load"
window = engine.rootObjects()[0]
window.show()
QTest.qWait(100)

def item(name):
    obj = window.findChild(QObject, name)
    assert obj is not None, name
    return obj

def point(x, y):
    return QPoint(round(x), round(y))

def mapped(qpoint):
    return point(qpoint.x(), qpoint.y())

def ctrl(key, target=window):
    QTest.keyClick(target, key, Qt.KeyboardModifier.ControlModifier)
    QTest.qWait(10)

def click(x, y, button=Qt.MouseButton.LeftButton, target=window):
    QTest.mouseClick(target, button, Qt.KeyboardModifier.NoModifier, point(x, y))
    QTest.qWait(40)

def drag_selection(editor, start, end):
    first, last = window.hitRange(editor, start, end).toVariant()
    QTest.mousePress(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, mapped(first))
    QTest.mouseMove(window, mapped(last), 30)
    QTest.mouseRelease(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, mapped(last))
    QTest.qWait(20)

def menu_for(parent, x, y, target=window):
    click(x, y, Qt.MouseButton.RightButton, target)
    candidates = parent.findChildren(QObject, "postApolloTextMenu")
    visible = [m for m in candidates if m.property("opened")]
    assert len(visible) == 1, (len(visible), len(candidates))
    return visible[0]

def menu_state(menu, index):
    return window.menuItemState(menu, index).toVariant()

def menu_click(menu, index, target=window):
    p = window.menuItemPoint(menu, index)
    click(p.x(), p.y(), target=target)

def utf16len(text):
    return len(text.encode("utf-16-le")) // 2

heading = item("heading")
status = item("status")
clipped = item("clipped")
assert heading.property("selectionFits")
assert status.property("selectionFits")
assert not clipped.property("selectionFits")
assert item("formatted").property("surfaceEditor") is None
assert item("buttonLabel").property("surfaceEditor") is None
assert heading.property("selectionAdmitted") is True
assert item("protectedLabel").property("surfaceEditor") is None
assert item("unrecognizedLabel").property("surfaceEditor") is None

# The text renderer, sizing and appearance remain the GohuText baseline.
image = window.grabWindow()
assert not image.isNull()
for y in range(32):
    for x in range(340):
        assert image.pixel(x+10, y+10) == image.pixel(x+10, y+50), (x,y)
print("T1 idle glyphs exactly match GohuText baseline PASS")

# Real drag across a Unicode-bearing heading, then native Ctrl+C.
editor = heading.property("surfaceEditor")
value = heading.property("text")
drag_selection(editor, 0, utf16len("Heading α 🌌"))
assert editor.property("selectedText") == "Heading α 🌌", repr(editor.property("selectedText"))
ctrl(Qt.Key.Key_C)
assert app.clipboard().text() == "Heading α 🌌", repr(app.clipboard().text())
QTest.keyClick(window, Qt.Key.Key_X)
ctrl(Qt.Key.Key_X)
app.clipboard().setText("Not a permitted edit")
ctrl(Qt.Key.Key_V)
assert heading.property("text") == value and editor.property("text") == value
print("T1 pointer-selected Unicode heading, clipboard and readonly invariants PASS")
# Optional destination callbacks are selection-only, not clipboard driven.
selected = "Heading α 🌌"
drag_selection(editor,0,utf16len(selected))
assert editor.property("selectedText")==selected
app.clipboard().setText("Clipboard sentinel")
menu = menu_for(heading,25,24)
assert menu.property("count")==9, (menu.property("count"),editor.property("selectedText"),[(i,menu_state(menu,i)) for i in range(menu.property("count"))])
assert menu_state(menu,7)=={"text":"OPEN IN NOTES","enabled":True}
assert menu_state(menu,8)=={"text":"ASK CHERRY","enabled":True}
menu_click(menu,7)
assert window.property("handoffCalls")==1
assert window.property("lastDestination")=="notes" and window.property("lastSelectedText")==selected
assert app.clipboard().text()=="Clipboard sentinel"
drag_selection(editor,0,utf16len(selected))
menu = menu_for(heading,25,24)
menu_click(menu,8)
assert window.property("handoffCalls")==2
assert window.property("lastDestination")=="cherry" and window.property("lastSelectedText")==selected
assert app.clipboard().text()=="Clipboard sentinel"
editor.deselect()
menu = menu_for(heading,25,24)
assert menu.property("count")==7
QTest.keyClick(window,Qt.Key.Key_Escape)
click(390,22,Qt.MouseButton.RightButton)
assert not item("protectedLabel").findChildren(QObject,"postApolloTextMenu")
assert window.property("handoffCalls")==2
# Native masked fields are excluded even if a future caller mistakenly
# attaches a local menu with a destination callback.
password=item("protectedNativeInput")
click(390,115);ctrl(Qt.Key.Key_A)
click(390,115,Qt.MouseButton.RightButton)
assert not any(m.property("opened") for m in password.findChildren(QObject,"postApolloTextMenu"))
assert window.property("handoffCalls")==2
# Changing a source to protected tears down selection and optional menu,
# even if the ordinary callback remains present.
drag_selection(editor,0,utf16len(selected))
menu=menu_for(heading,25,24)
assert menu.property("count")==9
heading.setProperty("surfaceRole","protected")
QTest.qWait(40)
assert heading.property("surfaceEditor") is None and window.property("handoffCalls")==2
heading.setProperty("surfaceRole","ordinary")
QTest.qWait(40)
editor=heading.property("surfaceEditor")
drag_selection(editor,0,utf16len(selected))
menu=menu_for(heading,25,24)
window.setProperty("label","Changed selected source")
QTest.qWait(40)
assert not menu.property("opened") and window.property("handoffCalls")==2
window.setProperty("label",value)
QTest.qWait(20)
print("RED default ordinary role and explicit protected/control exclusion; exact optional selection callbacks, no clipboard transfer PASS")


# Multiline status copy retains the ordinary line break.
editor2 = status.property("surfaceEditor")
drag_selection(editor2, 0, utf16len(status.property("text")))
ctrl(Qt.Key.Key_C)
assert app.clipboard().text() == status.property("text"), repr(app.clipboard().text())
assert editor.property("selectedText") == ""
print("T1 multiline copy and cross-surface focus release PASS")

# Context menu on clipped labels uses an explicit copy-whole action rather
# than pretending a drag across elided text is a valid hit-map.
menu = menu_for(clipped, 25, 185)
for i in (0, 1, 2, 4):
    assert not menu_state(menu,i)["enabled"], menu_state(menu,i)
assert menu_state(menu,6) == {"text": "COPY WHOLE", "enabled": True}
assert menu.property("count")==7, "clipped whole-copy cannot silently become a selection handoff"
menu_click(menu,6)
assert app.clipboard().text() == value, repr(app.clipboard().text())
menu = menu_for(clipped,25,185)
window.setProperty("label", "Different status α")
QTest.qWait(40)
assert not menu.property("opened")
window.setProperty("label", value)
QTest.qWait(20)
print("T1 right-click whole text on clipped label; mutating actions disabled, stale context closed PASS")

# Ordinary interactive labels are not converted or intercepted.
click(200,185)
assert window.property("buttonClicks") == 1
print("T1 unopted interactive label keeps its click behavior PASS")

draft = item("input")
click(45,253)
ctrl(Qt.Key.Key_A)
assert draft.property("selectedText") == "Draft alpha"
menu = menu_for(draft,45,253)
assert menu_state(menu,2)["enabled"]
assert menu_state(menu,3)["enabled"]
menu_click(menu,3)
assert app.clipboard().text() == "Draft alpha"
app.clipboard().setText("Edited from menu")
click(45,253)
ctrl(Qt.Key.Key_A)
menu = menu_for(draft,45,253)
assert menu_state(menu,4)["enabled"]
menu_click(menu,4)
assert draft.property("text") == "Edited from menu"
menu = menu_for(draft,45,253)
assert menu_state(menu,0)["enabled"]
menu_click(menu,0)
assert draft.property("text") == "Draft alpha"
menu = menu_for(draft,45,253)
assert menu_state(menu,1)["enabled"]
menu_click(menu,1)
assert draft.property("text") == "Edited from menu"
click(45,253)
menu = menu_for(draft,45,253)
assert menu_state(menu,5)["enabled"]
menu_click(menu,5)
assert draft.property("selectedText") == "Edited from menu"
menu = menu_for(draft,45,253)
assert menu_state(menu,2)["enabled"]
menu_click(menu,2)
assert draft.property("text") == "" and app.clipboard().text() == "Edited from menu"
print("T1 editable right-click copy/paste, undo/redo, select-all and cut PASS")

prompt = item("sharedPromptEditor")
click(30,290)
ctrl(Qt.Key.Key_A)
ctrl(Qt.Key.Key_C)
assert app.clipboard().text() == "Shared prompt"
assert prompt.property("text") == "Shared prompt"
print("T1 existing shared prompt editor still selects and copies PASS")
read_window = item("readTestWindow")
actual_read = item("actualRead")
read_window.show()
QTest.qWait(80)

def walk(node):
    yield node
    for child in node.childItems():
        yield from walk(child)

def read_control(name):
    candidates = [c for c in walk(actual_read) if c.objectName() == name]
    assert len(candidates) == 1, name
    return candidates[0]

def click_center(control):
    p = control.mapToScene(control.boundingRect().center())
    click(p.x(), p.y(), target=read_window)

rendered = read_control("notesReadSectionText")
click_center(rendered)
ctrl(Qt.Key.Key_A, read_window)
p = rendered.mapToScene(rendered.boundingRect().center())
menu = menu_for(rendered, p.x(), p.y(), read_window)
assert menu_state(menu,3)["enabled"]
assert not menu_state(menu,2)["enabled"]
assert not menu_state(menu,4)["enabled"]
menu_click(menu,3, read_window)
assert "Native heading" in app.clipboard().text() and "Plain α 🌌" in app.clipboard().text()
original = actual_read.property("sourceBody")
assert original == "# Native heading\n\nPlain α 🌌"
click_center(read_control("notesTextSectionEdit"))
draft = read_control("notesTextSectionInput")
click_center(draft)
ctrl(Qt.Key.Key_A, read_window)
app.clipboard().setText("Updated synthetic text")
p = draft.mapToScene(draft.boundingRect().center())
menu = menu_for(draft, p.x(), p.y(), read_window)
assert menu_state(menu,4)["enabled"]
menu_click(menu,4,read_window)
assert draft.property("text") == "Updated synthetic text"
assert actual_read.property("sourceBody") == original
requests = []
actual_read.textEditRequested.connect(lambda *args: requests.append(args))
click_center(read_control("notesTextSectionApply"))
assert requests == [(original, 0, utf16len(original), "Updated synthetic text")], requests
assert actual_read.property("sourceBody") == original
print("T1 actual READ section menu copies rendered text; editing remains a detached draft until existing apply request PASS")
read_window.close()
window.close()
