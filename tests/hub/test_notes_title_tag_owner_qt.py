"""Actual Notes native title/metadata entry, synthetic writer only."""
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
    "LegacyNotesTitleTagOwnerFixture.qml" if "--legacy" in sys.argv else "NotesTitleTagOwnerFixture.qml"))))
assert engine.rootObjects()
window=engine.rootObjects()[0]
notes=window.findChild(QObject,"actualNotes")
QTest.qWait(80)
def field(cap):
    rows=[i for i in notes.findChildren(QObject) if i.inherits("QQuickTextInput") and i.property("maximumLength")==cap]
    assert len(rows)==1
    return rows[0]
title=field(120)
tag=field(512)
def click(item,button=Qt.MouseButton.LeftButton):
    p=window.pointFor(item)
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(20)
def key(k,mod=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,mod);QTest.qWait(20)
def ctrl(k): key(k,Qt.KeyboardModifier.ControlModifier)
def paste(text): app.clipboard().setText(text);ctrl(Qt.Key.Key_V)
def fill(item,value):
    click(item);ctrl(Qt.Key.Key_A);paste(value)
    assert item.property("text")==value,repr(item.property("text"))
def count(name): return window.property(name)
def setprop(obj,name,value): assert obj.setProperty(name,value);QTest.qWait(25)
def observe(state,writable): window.observe(state,writable);QTest.qWait(30)
def owner(name): return notes.property(name)
def menu_action(item,index):
    ctrl(Qt.Key.Key_A);click(item,Qt.MouseButton.RightButton)
    menu=next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
    p=window.menuPoint(menu,index)
    QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(20)

notes.newNote();QTest.qWait(30)
assert owner("editorOpen") and title.property("activeFocus") and owner("typing")
assert title.property("cursorVisible") and title.property("cursorDelegate") is None
bad="Bad\r\nTitle"
fill(title,bad)
assert not owner("titleValid") and owner("draftDirty")
key(Qt.Key.Key_Return)
assert count("createCalls")==0
raw="  Note α 🌌  "
fill(title,raw)
assert owner("titleValid")
menu_action(title,3)
assert app.clipboard().text()==raw and count("createCalls")==0
click(title);key(Qt.Key.Key_Return)
assert count("createCalls")==1 and count("lastTitle")=="Note α 🌌" and count("lastBody")==""
assert owner("pendingAction")=="create" and not title.property("enabled") and title.property("text")==raw
observe("error",False)
assert owner("pendingAction")=="" and title.property("text")==raw and "DRAFT RETAINED" in owner("feedback")
observe("ready",True)
setprop(window,"admit",False);click(title);key(Qt.Key.Key_Return)
assert count("createCalls")==2 and title.property("text")==raw and owner("pendingAction")=="" and "SAVE REJECTED" in owner("feedback")
setprop(window,"admit",True);click(title);key(Qt.Key.Key_Return)
assert count("createCalls")==3 and owner("pendingAction")=="create"
observe("ready",True)
assert not owner("editorOpen") and title.property("text")==""
print("TITLE raw multiline admission/owner refusal; exact native clipboard/trim; pending/failure preserve and confirmed create PASS")

window.openExisting();QTest.qWait(25)
assert title.property("text")=="Existing α" and not owner("draftDirty")
fill(title,"Edited 🌌")
key(Qt.Key.Key_Return)
assert count("updateCalls")==1 and count("lastId")=="n1" and count("lastRevision")==5
assert count("lastTitle")=="Edited 🌌" and count("lastBody")=="Original body"
window.confirmUpdate();QTest.qWait(30)
assert owner("openedRevision")==6 and not owner("draftDirty")
fill(title,"Unsaved")
key(Qt.Key.Key_Escape)
assert owner("editorOpen") and owner("discardArmed") and title.property("text")=="Unsaved"
assert title.property("activeFocus")
key(Qt.Key.Key_Escape)
assert not owner("editorOpen")
print("TITLE exact revision/body-preserving update; two-stage Escape/discard and retained focus PASS")

window.openExisting();QTest.qWait(20)
notes.beginMetadata();QTest.qWait(30)
assert owner("metadataOpen") and not title.property("enabled") and tag.property("enabled")
assert tag.property("text")=="seed"
rawtags="ALPHA,\r\n beta"
fill(tag,rawtags)
assert owner("draftTags").toVariant()==["alpha","beta"]
key(Qt.Key.Key_Return)
assert count("metadataCalls")==0
ctrl(Qt.Key.Key_A);ctrl(Qt.Key.Key_C)
assert app.clipboard().text()==rawtags
fill(tag,"x,x")
assert owner("draftTags") is None
notes.saveMetadata()
assert count("metadataCalls")==0
fill(tag,rawtags)
key(Qt.Key.Key_Escape)
assert owner("metadataOpen") and owner("discardArmed") and tag.property("text")==rawtags
assert tag.property("activeFocus")
key(Qt.Key.Key_Escape)
assert not owner("metadataOpen")
print("TAG raw comma/CRLF policy parse, native clipboard, Enter does not save, invalid duplicates refused and two-stage Escape PASS")

notes.beginMetadata();QTest.qWait(25)
assert tag.property("text")=="seed"
fill(tag,rawtags)
if "--legacy" not in sys.argv:
    menu_action(tag,3)
    assert app.clipboard().text()==rawtags and count("metadataCalls")==0
    click(tag);app.clipboard().setText("GAMMA,\r\nDelta")
    menu_action(tag,4)
    assert tag.property("text")=="GAMMA,\r\nDelta"
    assert owner("draftTags").toVariant()==["gamma","delta"] and count("metadataCalls")==0
    fill(tag,rawtags)
setprop(notes,"draftFavorite",True)
notes.saveMetadata();QTest.qWait(25)
assert count("metadataCalls")==1 and count("lastId")=="n1" and count("lastRevision")==6
assert count("lastTags").toVariant()==["alpha","beta"] and count("lastFavorite")
assert owner("pendingAction")=="metadata" and tag.property("text")==rawtags
window.confirmMetadata();QTest.qWait(25)
assert owner("openedRevision")==7 and not owner("metadataOpen")
assert owner("openedTags").toVariant()==["alpha","beta"] and owner("openedFavorite")
print("TAG explicit owner metadata write, exact ID/revision/normalized tags, confirmation and favorite PASS")

click(title);ctrl(Qt.Key.Key_A);paste("x"*135)
assert len(title.property("text"))==120
# Metadata remains unavailable for dirty content.
notes.beginMetadata();QTest.qWait(20)
assert not owner("metadataOpen")
notes.clearEditor();window.openExisting();notes.beginMetadata();QTest.qWait(30)
click(tag);ctrl(Qt.Key.Key_A);paste("x"*530)
assert len(tag.property("text"))==512 and owner("draftTags") is None
assert count("metadataCalls")==1 and count("updateCalls")==1
print("TITLE/TAG native limits and dirty-content guard PASS")
probe=window.findChild(QObject,"nativeDefaultStyleProbe")
assert probe is not None
assert title.property("cursorDelegate") is None and tag.property("cursorDelegate") is None
assert title.property("selectionColor").name()=="#c74ec7"
assert title.property("selectedTextColor").name()=="#1b0623"
assert title.property("font").pixelSize()==15
for attr in ("font","selectionColor","selectedTextColor"):
    assert tag.property(attr)==probe.property(attr),attr
assert tag.property("cursorVisible")
print("STYLE title/tag:",title.property("width"),title.property("height"),tag.property("width"),tag.property("height"),
      title.property("font").family(),title.property("font").pixelSize(),
      title.property("selectionColor").name(),title.property("selectedTextColor").name(),
      tag.property("font").family(),tag.property("font").pixelSize(),
      tag.property("selectionColor").name(),tag.property("selectedTextColor").name(),
      title.property("cursorDelegate"),tag.property("cursorDelegate"))
