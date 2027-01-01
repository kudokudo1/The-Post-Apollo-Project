from pathlib import Path
import os
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QUrl,QPointF,Qt,QMetaObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine();engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/'fixtures/SoulCanvasImportDialogNative.qml')))
assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
def find(name):
    items=[window.contentItem()]
    while items:
        item=items.pop()
        if item.objectName()==name:return item
        items.extend(item.childItems())
    raise AssertionError(name)
for key,expected in [('Shelf','shelf'),('Clipboard','new:clipboard'),('Photo','new:photo')]:
    button=find('soulCanvasImport'+key);pos=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(60);assert window.property('requested')==expected
assert window.property('closed')==2
QMetaObject.invokeMethod(window,'proveOwner');assert window.property('staleRejected') and window.property('accepted')
print('SOUL_IMPORT_DIALOG_NATIVE_PASS real source controls and same current canvas file-object owner, changed target refused')
