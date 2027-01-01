from pathlib import Path
import os
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine();engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/'fixtures/SoulCanvasScopedExportDialogNative.qml')));assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(280)
def find(name):
    items=[window.contentItem()]
    while items:
        item=items.pop()
        if item.objectName()==name:return item
        items.extend(item.childItems())
    raise AssertionError(name)
def click(name):
    button=find(name);pos=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(80)
click('soulExportPage_square-2');click('soulScopedExportOpenApp');assert window.property('requested')=='pages';assert window.property('requestedIds').toVariant()==['square-1','square-3'],window.property('requestedIds').toVariant()
window.setProperty('mode','layer');QTest.qWait(100);click('soulScopedExportOpenApp');assert window.property('requested')=='layer'
print('SOUL_SCOPED_DIALOG_NATIVE_PASS actual page selection and single layer pointer routes')
