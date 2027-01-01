from pathlib import Path
import os
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QUrl,QPointF,QPoint,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/'fixtures/SoulCanvasCommandNative.qml')))
assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(300)
def find(name):
    items=[window.contentItem()]
    while items:
        item=items.pop()
        if item.objectName()==name:return item
        items.extend(item.childItems())
    raise AssertionError(name)
def actual_face(button,expected):
    assert button.property("color").name()==expected
    g=button.grabToImage();QTest.qWait(65);im=g.image()
    assert not im.isNull()
    p=im.pixelColor(7,im.height()//2)
    assert p.name()==expected,(expected,p.name())
for width in (220,320):
    window.setWidth(width);QTest.qWait(60)
    for key in ('save','save-as'):
        button=find('soulCanvasCommand_'+key)
        art=find('soulCanvasSaveCardArtwork_'+key)
        label=find('soulCanvasSaveCaption_'+key)
        assert label.isVisible() and label.property("text")==("Save As" if key=="save-as" else "Save") and not label.property("truncated")
        pos=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
        QTest.mouseMove(window,QPoint(1,1));QTest.qWait(75)
        actual_face(button,"#1b0623")
        assert label.property("color").name()=="#dcf3fa" and art.property("source").toString().endswith("/save-card.svg")
        QTest.mouseMove(window,pos);QTest.qWait(75)
        assert button.property("hovered") and button.property("saveLightFace")
        actual_face(button,"#f2be4e")
        assert label.property("color").name()=="#1b0623" and art.property("artworkReady") and art.property("source").toString().endswith("/save-card-light-face.svg")
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(75)
        actual_face(button,"#c74ec7")
        QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(75)
        assert window.property("requested")==key
for key,expected in [('save','save'),('save-as','save-as'),('export','export'),('export-layer','export-layer'),('export-pages','export-pages'),('open','open-file'),('recent','recent')]:
    button=find('soulCanvasCommand_'+key)
    pos=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(70)
    assert window.property('requested')==expected,(key,window.property('requested'))
    if key in ('save','save-as'):
        art=find('soulCanvasSaveCardArtwork_'+key);assert art.isVisible() and art.property('artworkReady') and art.width()>=10
assert not find('soulCanvasCommand_save-duplicate').property('interactive')
print('SOUL_CANVAS_COMMAND_NATIVE_PASS Save card and five distinct actual pointer routes')
