from pathlib import Path
import os
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QUrl,QPointF,Qt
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
for key,expected in [('save','save'),('save-as','save-as'),('export','export'),('export-layer','export-layer'),('export-pages','export-pages'),('open','open-file'),('recent','recent')]:
    button=find('soulCanvasCommand_'+key)
    pos=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(70)
    assert window.property('requested')==expected,(key,window.property('requested'))
    if key in ('save','save-as'):
        art=find('soulCanvasSaveCardArtwork_'+key);assert art.isVisible() and art.property('artworkReady') and art.width()>=10
assert not find('soulCanvasCommand_save-duplicate').property('interactive')
print('SOUL_CANVAS_COMMAND_NATIVE_PASS Save card and five distinct actual pointer routes')
