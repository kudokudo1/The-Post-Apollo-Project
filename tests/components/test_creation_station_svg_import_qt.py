#!/usr/bin/env python3
"""Native independent surface assembly with actual pointer and rendered geometry."""
import os,tempfile,json,sys
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine,QQmlExpression
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import svg_form_candidate as svg
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-canvas-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0]
    window.resize(1340,600)
    window.setProperty("workshopHeight",450)
    QTest.qWait(100)
    def visual_find(owner,name):
        if owner.objectName()==name:return owner
        if isinstance(owner,QQuickItem):
            for child in owner.childItems():
                found=visual_find(child,name)
                if found is not None:return found
        return None
    def find(owner,name):
        item=owner.findChild(QObject,name)
        if item is None:item=visual_find(owner,name)
        assert item is not None,name
        return item
    def click(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(70)
    def doc(state):
        value=state.property("document")
        return value.toVariant() if hasattr(value,"toVariant") else value


    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    draft=find(frame,"creationStationCanvasDraft")
    pane=find(frame,"creationStationCanvasPane")
    preview=find(pane,"creationStationCanvasPreviewArea")
    base=find(pane,"creationStationCanvasSpecimen")
    def shapes():return draft.property("shapes").toVariant()
    raw=b'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 150"><path fill="#FF8800" fill-rule="evenodd" d="M10 10 H140 V140 H10 Z M40 40 H110 V110 H40 Z"/><g transform="translate(170 20) scale(1.2)"><circle fill="#00CCCC" cx="45" cy="45" r="35"/></g></svg>'
    receipt=svg.candidate(raw)
    original=draft.property('rawFormDocument').toVariant()['assembly']['shapes']
    background_point=preview.mapToScene(QPointF(4,4))
    background=window.grabWindow().pixelColor(round(background_point.x()),round(background_point.y())).name()
    expression=QQmlExpression(engine.rootContext(),draft,"acceptVectorImport("+json.dumps(receipt)+")")
    assert expression.evaluate()[0] and not expression.hasError(),expression.error().toString()
    QTest.qWait(150)
    assert len(shapes())==2
    assert shapes()==receipt["assembly"]["shapes"],(shapes(),receipt)
    second=find(pane,"creationStationCanvasSpecimen_shape-1")
    def pixel(item,x,y):
        QTest.qWait(50)
        p=item.mapToScene(QPointF(item.width()*x,item.height()*y))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y())).name()
    assert pixel(base,.2,.5)=="#ff8800",pixel(base,.2,.5)
    assert pixel(base,.5,.5)==background,(pixel(base,.5,.5),background)
    assert pixel(second,.5,.5)=="#00cccc",pixel(second,.5,.5)
    assert draft.selectShape("shape-1")
    QTest.qWait(80)
    slider=find(pane,"creationStationCanvasSlider_width")
    click(slider,slider.width()*.4,slider.height()/2)
    assert shapes()[1]["logicalWidth"]!=receipt["assembly"]["shapes"][1]["logicalWidth"]
    fill=find(pane,"creationStationVectorFill")
    click(fill)
    QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
    app.clipboard().setText("#00FF88");QTest.keyClick(window,Qt.Key_V,Qt.ControlModifier)
    click(find(pane,"creationStationVectorSetFill"))
    assert shapes()[1]["vectorContour"]["color"]=="#00FF88"
    QTest.qWait(80)
    assert pixel(second,.5,.5)=="#00ff88"
    assert shapes()[0]==receipt["assembly"]["shapes"][0]
    assert draft.undoEdit()
    assert draft.undoEdit()
    assert shapes()[1]["vectorContour"]["color"]=="#00CCCC"
    assert draft.undoEdit()
    assert shapes()==original,(shapes(),original)
    assert draft.redoEdit()
    QTest.qWait(100)
    assert len(shapes())==2 and pixel(base,.5,.5)==background
    print("PASS: actual Canvas typed vector rendering with transparent hole, second part, independent editable width/color and undo/redo")
