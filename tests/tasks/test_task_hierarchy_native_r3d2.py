"""Headless real Qt pane, real shared controls; stub only Quickshell import."""
import os
from pathlib import Path
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, Qt, QMetaObject, QUrl, QPoint, QPointF
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    stub=Path(tmp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine=QQmlEngine();engine.addImportPath(tmp)
    path=Path(__file__).parent/"fixtures/HierarchyR3d2Harness.qml"
    component=QQmlComponent(engine,QUrl.fromLocalFile(str(path.resolve())))
    root=component.create()
    assert root is not None, "\n".join(map(str,component.errors()))
    def settle():
        app.processEvents();QTest.qWait(60);app.processEvents()
    def val(obj,k):
        x=obj.property(k);return x.toVariant() if hasattr(x,"toVariant") else x
    def find(name):
        # ListView delegates are visual children, not necessarily QObject children.
        def walk(item):
            if item.objectName()==name:return item
            for child in item.childItems():
                found=walk(child)
                if found is not None:return found
        return walk(root.contentItem())
    def click(name):
        item=find(name);assert item is not None,name
        point=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(root,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(point.x()),round(point.y())))
        settle()
    def key(k):
        QTest.keyClick(root,k);settle()
    try:
        root.show();settle()
        pane=find("hierarchyPane");view=find("hierarchyList")
        assert pane is not None and view is not None
        assert val(pane,"writeReady") is False
        assert val(view,"count")==32
        original=val(pane,"rows")
        click("select-t2");assert val(pane,"selectedId")=="t2"
        click("expand-t1");assert val(pane,"selectedId")=="t1"
        assert val(view,"count")==31
        click("expand-b1");assert val(view,"count")==2
        assert val(pane,"selectedId")=="b1"
        click("expand-b1");assert val(view,"count")==31
        QMetaObject.invokeMethod(root,"focusPane");settle()
        key(Qt.Key.Key_Right);assert val(pane,"selectedId")=="t1"
        key(Qt.Key.Key_Right);assert val(view,"count")==32
        key(Qt.Key.Key_Right);assert val(pane,"selectedId")=="t2"
        key(Qt.Key.Key_Left);assert val(pane,"selectedId")=="t1"
        key(Qt.Key.Key_Down);assert val(pane,"selectedId")=="t2"
        for _ in range(28):key(Qt.Key.Key_Down)
        assert val(pane,"selectedId")=="t30"
        assert val(view,"contentY")>0
        assert val(pane,"rows")==original
        for width,height in [(260,220),(520,520)]:
            root.setWidth(width);root.setHeight(height);settle()
            assert view.width()<=width and view.height()<=height
            item=find("select-t30")
            if item is not None:
                assert item.width()>0
                assert item.x()+item.width()<=view.width()+0.01
        print("R3d2 actual Qt hierarchy pointer, keyboard, expansion, scroll, resize: PASS")
    finally:
        root.close();root.deleteLater();engine.deleteLater();app.processEvents()
