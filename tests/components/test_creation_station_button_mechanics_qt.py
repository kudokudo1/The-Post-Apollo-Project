#!/usr/bin/env python3
"""Native Universal button mechanics: real contour, local transforms and interaction signals."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QColor,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-material-lab-") as temp:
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
    window.resize(1340,900);window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740)
    QTest.qWait(140)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"));click(find(frame,"creationStationMode_actions"))
    pane=find(frame,"creationStationUniversalPane")
    palette=find(frame,"creationStationPaletteDraft")
    def u(name):return find(pane,"creationStationUniversal"+name)
    def b(name):return find(pane,"creationStationButton"+name)
    def wheel(item,delta):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        event=QWheelEvent(p,p,QPoint(),QPoint(0,delta),Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False)
        QCoreApplication.sendEvent(window,event);QTest.qWait(120)
    def reveal(item):
        work=u("Workspace")
        for _ in range(16):
            y=item.mapToItem(work,QPointF(0,item.height()/2)).y()
            if 0<=y<=work.height():break
            wheel(u("WorkspaceScrollbar"),-120 if y>work.height() else 120)
        assert 0<=item.mapToItem(work,QPointF(0,item.height()/2)).y()<=work.height(),item.objectName()
        return item
    def setting(name):click(reveal(b(name)))
    def select(name):
        family=u("Family_"+name);family.forceActiveFocus();QTest.qWait(70);click(family)
    def slider(name,fraction):
        item=reveal(b("Slider_"+name));click(item,max(2,min(item.width()-2,item.width()*fraction)),item.height()/2)
    def events():return pane.property("selectedButtonEvents").toVariant()
    def read(name,family="close"):return pane.buttonValue(family,name)
    def sample(item):
        p=item.mapToScene(QPointF(0,0))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(item.width()),int(item.height()))
    close=u("CloseSpecimen")
    assert close.width()==34 and close.height()==32 and close.property("radius")==0
    click(u("MechanicsToggle"))
    setting("Choice_shape_square")
    assert close.width()==close.height()==34 and close.property("radius")==0
    square=sample(close)
    setting("Choice_shape_circle")
    assert close.width()==close.height()==34 and close.property("radius")==17
    assert sample(close)!=square
    setting("Choice_shape_rounded")
    slider("height",.55)
    assert close.height()>32 and close.height()<100
    slider("radius",1)
    assert close.property("radius")==min(close.width(),close.height())/2
    # Independent motion controls change actual Item transform during a
    # real press, including time-bounded easing and return on release.
    setting("Page_motion")
    slider("hoverScale",.85);slider("pressScale",.35)
    slider("pressOffsetX",.7);slider("pressOffsetY",.6);slider("motionDuration",.65)
    px,py=read("pressOffsetX"),read("pressOffsetY")
    assert 1<=px<=7 and 1<=py<=5
    duration=read("motionDuration");assert duration>50
    p=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    QTest.mouseMove(window,QPoint(round(p.x()),round(p.y())));QTest.qWait(duration+100)
    assert abs(close.scale()-read("hoverScale")/100)<.01
    before=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(duration+100)
    assert close.property("pressed") and abs(close.scale()-read("pressScale")/100)<.01
    moved=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    zoom=pane.property("specimenZoom")
    assert abs(moved.x()-before.x()-px*zoom)<.25 and abs(moved.y()-before.y()-py*zoom)<.25
    assert events()["press"]>=1
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(duration+100)
    assert events()["release"]>=1 and pane.property("closeRequests")==1 and window.property("creationOpen")
    restored=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    assert abs(restored.x()-before.x())<.25 and abs(restored.y()-before.y())<.25
    setting("Page_input")
    setting("Choice_activationPolicy_observe")
    count=pane.property("closeRequests");old=events().get("click",0)
    click(close);assert pane.property("closeRequests")==count and events().get("click",0)>old
    setting("Toggle_interactive")
    old=events().get("press",0);click(close)
    assert not close.property("interactive") and events().get("press",0)==old
    setting("Toggle_interactive")
    setting("Toggle_available")
    assert not close.property("available") and not close.property("interactive")
    old=events().get("press",0);click(close);assert events().get("press",0)==old
    setting("Toggle_available")
    setting("Toggle_leftHoldEnabled")
    assert close.property("leftHoldEnabled")
    p=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    old=events().get("hold",0);old_click=events().get("click",0)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())));QTest.qWait(1100)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    assert events().get("hold",0)>old and events().get("click",0)==old_click
    setting("Toggle_leftDoubleClickEnabled")
    old=events().get("double",0)
    QTest.mouseDClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(100)
    assert events().get("double",0)>old
    # Real toggle owners on local ModeButton and Trash; Observe-only keeps
    # native input events but does not change local selected/open state.
    select("mode");mode=u("ModeSpecimen")
    setting("Page_shape");setting("Choice_shape_circle")
    assert mode.width()==mode.height() and mode.property("radius")==mode.width()/2
    setting("Page_input");click(mode);assert pane.property("modeSelected")
    setting("Choice_activationPolicy_observe")
    old=events().get("click",0);click(mode);assert pane.property("modeSelected") and events().get("click",0)>old
    select("trash");trash=u("TrashSpecimen")
    assert trash.width()==trash.height()==50 and abs(trash.property("radius")-.5)<.001
    setting("Page_input");click(trash);assert pane.property("trashOpen")
    setting("Choice_activationPolicy_observe");click(trash);assert pane.property("trashOpen")
    select("close")
    assert close.property("radius")==min(close.width(),close.height())/2
    assert read("activationPolicy")=="observe"
    # Mechanics and paint are independent: reset one without erasing other.
    # Close compact mechanics first so the ordinary paint controls fit.
    click(u("MechanicsToggle"))
    click(u("State_idle"));click(u("Plane_fill"))
    ink=u("Ink_blue");ink.forceActiveFocus();QTest.qWait(80);click(ink)
    assert close.property("authoredStateColors").toVariant()["idle"]["fill"]==palette.colorFor("blue")
    click(u("ResetStates"))
    assert close.property("authoredStateColors") is None and read("activationPolicy")=="observe"
    assert frame.property("universalStateDirty")
    # Compact geometry retains separate control and outer scrollbar gutters.
    window.setProperty("workshopWidth",600);window.setProperty("workshopHeight",320);QTest.qWait(130)
    assert u("WorkspaceScrollbar").property("scrollable")
    assert u("WorkspaceScrollbar").mapToScene(QPointF(0,0)).x()>u("Workspace").mapToScene(QPointF(u("Workspace").width(),0)).x()
    click(find(frame,"creationStationMachineMode_action"));click(find(frame,"creationStationMachineMode_universal"))
    pane=find(frame,"creationStationUniversalPane")
    window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740);QTest.qWait(140)
    assert pane.buttonValue("close","activationPolicy")=="observe"
    click(u("MechanicsToggle"));setting("ResetMechanics")
    close=u("CloseSpecimen");assert close.width()==34 and close.height()==32 and close.property("radius")==0
    assert pane.buttonValue("mode","shape")=="circle" and frame.property("universalStateDirty")
    assert not pane.setButtonParameter("execute","Qt.quit()")
    print("PASS: actual button contour pixels, independent height/radius, real hover/press scale and XY motion with duration/release, native press/release/click/hold/double, interactive/available/observe gating, Mode and Trash local toggle, separate state resets and compact session retention")
