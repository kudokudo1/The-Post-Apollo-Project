"""Actual legacy Notes/Media save buttons; only disposable owner callbacks."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QPoint,Qt,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
engine=QQmlApplicationEngine()
def walk(item):
    yield item
    for child in item.childItems():yield from walk(child)
def get(item,name):
    return next(i for i in walk(item) if i.objectName()==name)
def save(item):
    return next(i for i in walk(item) if i.property("label")=="SAVE" and i.isVisible())
def point(item):
    return item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
def click(window,item):
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,point(item));QTest.qWait(80)
def visual(window,button,compact):
    card=get(button,"saveButtonCardArtwork")
    caption=get(button,"saveActionCaption")
    assert card.isVisible() and card.property("artworkReady")
    assert caption.property("text")=="SAVE" and caption.isVisible()!=compact
    if not compact: assert not caption.property("truncated")
    p=point(button);QTest.mouseMove(window,p);QTest.qWait(80)
    assert button.property("hovered")
    if button.property("fillColor").name()=="#f2be4e":
        assert card.property("source").toString().endswith("/save-card-light-face.svg")
    grab=card.grabToImage();QTest.qWait(65)
    assert not grab.image().isNull() and any(grab.image().pixelColor(x,y).alpha()>0 for y in range(grab.image().height()) for x in range(grab.image().width()))
    QTest.mouseMove(window,QPoint(1,1));QTest.qWait(50)
engine.load(QUrl.fromLocalFile(str(ROOT/"tests/hub/NotesTitleTagOwnerFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[-1];notes=window.findChild(QObject,"actualNotes")
notes.newNote();QTest.qWait(120)
title=next(i for i in notes.findChildren(QObject) if i.inherits("QQuickTextInput") and i.property("maximumLength")==120)
title.setProperty("text","  Native save fixture  ");QTest.qWait(70)
button=save(notes);assert button.property("available")
visual(window,button,True)
assert window.property("createCalls")==0
click(window,button)
assert window.property("createCalls")==1 and window.property("lastTitle")=="Native save fixture"
assert notes.property("pendingAction")=="create"
window.close()
engine.load(QUrl.fromLocalFile(str(ROOT/"tests/fixtures/LegacySaveMediaNative.qml")))
window=engine.rootObjects()[-1];QTest.qWait(160)
editor=get(window.contentItem(),"takeEditor")
click(window,get(editor,"mediaDeckPx7EditTakeLabel"))
entry=get(editor,"mediaDeckPx7TakeLabelEntry");entry.setProperty("text","Synthetic renamed take")
QTest.qWait(70)
button=save(editor);visual(window,button,False)
assert window.property("writes")==0
click(window,button)
assert window.property("writes")==1 and window.property("savedRef")=="synthetic-take"
assert window.property("savedIdentity")=="synthetic-identity" and window.property("savedLabel")=="Synthetic renamed take"
assert not editor.property("editing")
print("LEGACY_SAVE_NATIVE_PASS actual compact Notes Save and full Media Save: card, caption, hover, explicit exact owner receipt")
