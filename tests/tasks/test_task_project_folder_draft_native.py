import os
import tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine=QQmlEngine();engine.addImportPath(temp)
    component=QQmlComponent(engine,QUrl.fromLocalFile(str((Path(__file__).parent/"fixtures/ProjectFolderDraftHarness.qml").resolve())))
    window=component.create()
    assert window is not None,"\n".join(map(str,component.errors()))
    assert isinstance(window,QQuickWindow),type(window)
    def settle():app.processEvents();QTest.qWait(100);app.processEvents()
    def find(name):
        def walk(item):
            if item.objectName()==name:return item
            for child in item.childItems():
                result=walk(child)
                if result is not None:return result
        found=walk(window.contentItem())
        assert found is not None,name
        return found
    def point(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        return QPoint(round(p.x()),round(p.y()))
    def click(name):
        QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(find(name)));settle()
    def state():
        s=find("projectFolderDraft").property("state")
        return s.toVariant() if hasattr(s,"toVariant") else s
    def node(id):return next(n for n in state()["nodes"] if n["id"]==id)
    try:
        window.show();settle()
        click("draftSelect-d2")
        find("folderDraftName").setProperty("text","Nested");settle()
        click("newDraftFolder")
        assert node("d5")["parent"]=="d2"
        start=point(find("drag-d4"))
        target=find("draftSelect-d2")
        end=point(target,y=20)
        QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,start)
        QTest.mouseMove(window,end,100);settle()
        assert find("projectFolderDraft").property("hoverId")=="d2"
        assert find("projectFolderDraft").property("hoverZone")=="inside"
        QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,end);settle()
        assert node("d4")["parent"]=="d2"
        click("undoDraft")
        assert node("d4")["parent"]=="d1"
        print("Actual PROJECTS QML direct folder creation, pointer drag/drop and undo: PASS")
    finally:
        window.close();window.deleteLater();engine.deleteLater();app.processEvents()
