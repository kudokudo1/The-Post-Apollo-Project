"""Actual Notes plaintext surface selection, no store writes or native host."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QRect,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("NotesSelectableStatusFixture.qml"))))
assert engine.rootObjects()
window=engine.rootObjects()[0]
notes=window.findChild(QObject,"actualNotes")
store=window.property("store")
QTest.qWait(80)
def obj(name):
    result=notes.findChild(QObject,name)
    assert result is not None,name
    return result
def point(p): return QPoint(round(p.x()),round(p.y()))
def ctr(item): return point(window.pointFor(item,item.property("width")/2,item.property("height")/2))
def click_item(item,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,ctr(item));QTest.qWait(25)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier);QTest.qWait(15)
def ctrl(k): key(k,Qt.KeyboardModifier.ControlModifier)
def setprop(o,name,value): assert o.setProperty(name,value);QTest.qWait(35)
def editor(label):
    rows=label.findChildren(QObject,"postApolloSurfaceSelection")
    assert len(rows)==1,(label.objectName(),len(rows))
    return rows[0]
def crop(label):
    p=window.pointFor(label,0,0)
    return window.grabWindow().copy(QRect(round(p.x()),round(p.y()),
        round(label.property("width")),round(label.property("height"))))
def idle_pixels(label):
    assert label.property("visible") and label.property("surfaceSelectable")
    window.originalDisplay(label);QTest.qWait(45)
    before=crop(label)
    window.resetSelectable(label);QTest.qWait(45)
    after=crop(label)
    assert before==after,label.objectName()
def drag_select(label):
    native=editor(label)
    assert native.property("readOnly")
    value=label.property("text")
    assert native.property("visible"),(label.objectName(),native.property("text"),native.property("width"))
    start=point(window.editorPoint(native,0))
    end=point(window.editorPoint(native,len(value.encode("utf-16-le"))//2))
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,start)
    QTest.mouseMove(window,end,35)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,end)
    QTest.qWait(20)
    assert native.property("selectedText")==value,repr(native.property("selectedText"))
    ctrl(Qt.Key.Key_C)
    assert app.clipboard().text()==value
    ctrl(Qt.Key.Key_X)
    app.clipboard().setText("Not editable")
    ctrl(Qt.Key.Key_V)
    assert native.property("text")==value and label.property("text")==value
    key(Qt.Key.Key_Escape)
    assert native.property("selectedText")==""
    return value
def action(label):
    rows=[o for o in notes.findChildren(QObject)
          if o.property("visible") and o.property("label")==label and o.property("available")]
    assert len(rows)==1,(label,len(rows))
    return rows[0]
def menu(label):
    click_item(label,Qt.MouseButton.RightButton)
    rows=[m for m in label.findChildren(QObject,"postApolloTextMenu") if m.property("opened")]
    assert len(rows)==1,(label.objectName(),len(rows))
    return rows[0]
def menu_click(m,i):
    p=point(window.menuPoint(m,i))
    QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p)
    QTest.qWait(20)

page=obj("notesCatalogPageStatus")
idle_pixels(page)
assert drag_select(page)=="PAGE 3 // 0 SHOWN / 10000 TOTAL"
click_item(action("PREV"))
assert window.property("pageCalls")==1 and window.property("lastPageDirection")==-1
click_item(action("NEXT"))
assert window.property("pageCalls")==2 and window.property("lastPageDirection")==1
window.setWidth(250);QTest.qWait(80)
assert not editor(page).property("visible")
m=menu(page)
assert all(not window.menuEnabled(m,i) for i in (0,1,2,4))
assert window.menuEnabled(m,6)
menu_click(m,6)
assert app.clipboard().text()==page.property("text")
assert window.property("pageCalls")==2
window.setWidth(650);QTest.qWait(50)
print("STATUS actual catalog page visual equality, pointer/keyboard read-only copy, elided COPY WHOLE and adjacent pagination PASS")

window.openDetail();notes.beginMetadata();QTest.qWait(40)
heading=obj("notesMetadataHeading");feedback=obj("notesMetadataTagStatus")
idle_pixels(heading)
assert drag_select(heading)=="TAGS // COMMA SEPARATED"
tag=next(o for o in notes.findChildren(QObject) if o.inherits("QQuickTextInput") and o.property("maximumLength")==512)
click_item(tag);ctrl(Qt.Key.Key_A)
app.clipboard().setText("duplicate,duplicate");ctrl(Qt.Key.Key_V)
assert notes.property("draftTags") is None and notes.property("metadataDirty")
idle_pixels(feedback)
assert drag_select(feedback)=="INVALID // MAX 12 UNIQUE TAGS, 32 CHARACTERS EACH"
assert tag.property("text")=="duplicate,duplicate"
assert notes.property("metadataOpen") and not notes.property("discardArmed")
assert window.property("writeCalls")==0
click_item(tag);ctrl(Qt.Key.Key_A);app.clipboard().setText("valid");ctrl(Qt.Key.Key_V)
assert feedback.property("text")=="SEARCH EXACT TAG WITH #tag"
assert editor(feedback).property("selectedText")==""
assert drag_select(feedback)=="SEARCH EXACT TAG WITH #tag"
assert window.property("writeCalls")==0
print("STATUS metadata heading/error/read-only feedback exact appearance and copy; tag draft, owner, Escape remain intact PASS")

notes.clearEditor();window.openDetail();window.showRelations();QTest.qWait(40)
empty=obj("notesRelationEmptyStatus")
idle_pixels(empty)
assert drag_select(empty)=="NO RELATIONSHIPS // + LINK"
setprop(notes,"allLinkTargets",True)
assert drag_select(empty)=="NO MATCHING DOCUMENTS"
setprop(store,"relationResult",[{"id":"n2","title":"Related","folderId":None,"outgoing":True,"incoming":False}])
assert not empty.property("visible")
assert not empty.findChildren(QObject,"postApolloSurfaceSelection")
assert window.property("writeCalls")==0
print("STATUS relationship empty states exact copy and visual equality, selection layer disappears with real rows PASS")

setprop(notes,"fullNotebookMode",False)
assert not heading.findChildren(QObject,"postApolloSurfaceSelection")
assert not feedback.findChildren(QObject,"postApolloSurfaceSelection")
assert not page.findChildren(QObject,"postApolloSurfaceSelection")
print("STATUS compact Hub does not admit the four new selectable overlays PASS")
