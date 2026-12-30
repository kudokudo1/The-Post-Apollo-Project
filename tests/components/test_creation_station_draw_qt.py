#!/usr/bin/env python3
"""Native independent surface assembly with actual pointer and rendered geometry."""
import os,tempfile,json,sys
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QCoreApplication,QEvent
from PySide6.QtGui import QGuiApplication,QPointingDevice,QTabletEvent,QInputDevice
from PySide6.QtQml import QQmlApplicationEngine,QQmlExpression
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import profile_store_candidate as owner
import vector_contour_contract as vector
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
    click(find(frame,"creationStationCanvasMode_draw"))
    draft=find(frame,"creationStationCanvasDraft")
    pane=find(frame,"creationStationCanvasPane")
    def shapes():return draft.property("shapes").toVariant()
    draw=find(pane,"creationStationDrawPane")
    pad=find(draw,"creationStationDrawPad")
    def draw_points(points):
        coords=[pad.mapToScene(QPointF(pad.width()*x,pad.height()*y)).toPoint() for x,y in points]
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,coords[0])
        for p in coords[1:]:
            QTest.mouseMove(window,p,20)
        QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,coords[-1])
        QTest.qWait(100)
    original=draft.property("rawFormDocument").toVariant()["assembly"]
    draw_points([(.23+i*.045,.5+(i%2)*.012) for i in range(12)])
    raw=draw.property("raw").toVariant()
    assert len(raw)>=10
    amount=find(draw,"creationStationDrawAmount")
    click(amount,amount.width()*.9,amount.height()/2)
    assert draw.property("amount")>=75
    corrected=draw.property("result").toVariant()
    click(find(draw,"creationStationDrawCorrect"))
    uncorrected=draw.property("result").toVariant()
    assert len(corrected["vectorContour"]["commands"])<len(uncorrected["vectorContour"]["commands"])
    assert draw.property("raw").toVariant()==raw
    click(find(draw,"creationStationDrawCorrect"))
    click(find(draw,"creationStationDrawCommit"))
    assert shapes()[0]["vectorContour"]==corrected["vectorContour"]
    assert draft.undoEdit() and draft.property("rawFormDocument").toVariant()["assembly"]==original
    assert draft.redoEdit()
    click(find(frame,"creationStationCanvasMode_shape"))
    QTest.qWait(150)
    specimen=find(pane,"creationStationCanvasSpecimen")
    frame_image=window.grabWindow()
    contour=shapes()[0]["vectorContour"]
    middle=contour["commands"][0]
    last=contour["commands"][1]
    p=specimen.mapToScene(QPointF(specimen.width()*(middle[1]+last[1])/2000000,
                                    specimen.height()*(middle[2]+last[2])/2000000)).toPoint()
    nearby=[frame_image.pixelColor(p+QPoint(x,y)) for x in range(-3,4) for y in range(-3,4)]
    assert any(c.green()>100 and c.blue()>90 for c in nearby),[c.name() for c in nearby]
    edge=specimen.mapToScene(QPointF(specimen.width()/2,2)).toPoint()
    assert frame_image.pixelColor(edge).name()!="#55cfca"
    click(find(frame,"creationStationCanvasMode_draw"))
    draw=find(pane,"creationStationDrawPane");pad=find(draw,"creationStationDrawPad")
    click(find(draw,"creationStationDrawOutline"))
    draw_points([(.3,.3),(.4,.3),(.5,.3),(.6,.3),(.6,.4),(.6,.5),(.6,.6),(.5,.6),(.4,.6),(.3,.6),(.3,.5),(.3,.4),(.3,.3)])
    assert draw.property("result").toVariant()["vectorContour"]["strokeWidth"]==0
    click(find(draw,"creationStationDrawCommit"))
    assert len(shapes())==2
    # Real existing archive owner, using the actual captured QML Form document.
    document=draft.property("currentFormDocument").toVariant()
    assert all(vector.validate(s["vectorContour"]) for s in document["assembly"]["shapes"])
    store=Path(temp)/"draw-owner";store.mkdir(mode=0o700)
    initialized=owner.run(str(store),{"operation":"initialize"})
    saved=owner.run(str(store),{"operation":"publish-form","id":"draw-fixture","displayName":"Drawn Form",
        "sourceRef":None,"draft":document,"expectedGeneration":initialized["state"]["generation"],
        "expectedStateSha256":initialized["stateSha256"]})
    assert owner.run(str(store),{"operation":"open","ref":saved["published"]})["document"]["assembly"]==document["assembly"]
    click(find(frame,"creationStationCanvasMode_shape"))
    QTest.qWait(140)
    specimen=find(pane,"creationStationCanvasSpecimen_shape-1")
    p=specimen.mapToScene(QPointF(specimen.width()/2,specimen.height()/2)).toPoint()
    assert window.grabWindow().pixelColor(p).name()=="#55cfca"
    click(find(frame,"creationStationCanvasMode_draw"))
    draw=find(pane,"creationStationDrawPane");pad=find(draw,"creationStationDrawPad")
    before=shapes();click(find(draw,"creationStationDrawOutline"));draw_points([(.2,.2),(.3,.4),(.4,.6)])
    assert not find(draw,"creationStationDrawCommit").isEnabled()
    click(find(draw,"creationStationDrawCancel"))
    assert shapes()==before
    # Synthetic Qt tablet events exercise the same native PointHandler without
    # assuming a physical tablet, driver, or pressure-sensitive brush.
    click(find(draw,"creationStationDrawOpen"))
    stylus=QPointingDevice("Fixture pen",0x700,QInputDevice.DeviceType.Stylus,QPointingDevice.PointerType.Pen,
        QInputDevice.Capability.Position|QInputDevice.Capability.Pressure,1,1)
    for i in range(10):
        pos=pad.mapToScene(QPointF(pad.width()*(.2+i*.05),pad.height()*.4))
        kind=QEvent.Type.TabletPress if i==0 else QEvent.Type.TabletRelease if i==9 else QEvent.Type.TabletMove
        button=Qt.LeftButton if i in (0,9) else Qt.NoButton
        buttons=Qt.NoButton if i==9 else Qt.LeftButton
        event=QTabletEvent(kind,stylus,pos,pos,.5 if i!=9 else 0,0,0,0,0,0,Qt.NoModifier,button,buttons)
        QCoreApplication.sendEvent(window,event);QTest.qWait(15)
    QTest.qWait(100)
    assert len(draw.property("raw").toVariant())>=8
    raw=draw.property("raw").toVariant()
    click(find(frame,"creationStationCanvasMode_shape"));click(find(frame,"creationStationCanvasMode_draw"))
    draw=find(pane,"creationStationDrawPane")
    assert draw.property("raw").toVariant()==raw
    click(find(draw,"creationStationDrawCancel"))
    print("PASS: actual pointer and synthesized Qt tablet drawing preserves raw samples, correction reduces wobble, open stroke and closed filled outline commit as native editable Forms, cancel and undo/redo")
