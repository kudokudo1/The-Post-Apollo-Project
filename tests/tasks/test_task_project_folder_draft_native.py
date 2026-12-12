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
        click("redoDraft")
        assert node("d4")["parent"]=="d2"
        click("draftSelect-d2")
        before=state()
        click("removeDraft")
        assert {n["id"] for n in state()["nodes"]}=={"d1"}
        click("undoDraft")
        assert state()==before
        click("undoDraft")
        assert node("d4")["parent"]=="d1"
        click("redoDraft")
        assert node("d4")["parent"]=="d2"
        click("redoDraft")
        assert {n["id"] for n in state()["nodes"]}=={"d1"}
        click("undoDraft")
        assert state()==before
        print("Actual PROJECTS QML direct creation, pointer drag/drop, subtree removal and multi-step undo/redo: PASS")
        # Build a long synthetic list through the real create control.
        for i in range(18):
            click("draftSelect-d1")
            find("folderDraftName").setProperty("text","Scroll task "+str(i));settle()
            click("newDraftTask")
        view=find("folderDraftList")
        view.setProperty("contentY",view.property("originY"));settle()
        start=point(find("drag-d2"))
        end=point(view,x=view.width()/2,y=view.height()-8)
        old=view.property("contentY")
        QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,start)
        QTest.mouseMove(window,end,100)
        QTest.qWait(600);settle()
        assert view.property("contentY")>old,"edge drag did not scroll"
        assert find("projectFolderDraft").property("dragging")=="d2","drag lost during scroll"
        # Release outside list: no mutation, no continued scrolling.
        before=state()
        QTest.mouseMove(window,QPoint(10,5),100)
        QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(10,5));settle()
        assert state()==before
        assert find("projectFolderDraft").property("dragging")==""
        stopped=view.property("contentY");QTest.qWait(200);settle()
        assert view.property("contentY")==stopped
        print("R3h actual pointer edge scroll and cancel without mutation: PASS")
    finally:
        window.close();window.deleteLater();engine.deleteLater();app.processEvents()
