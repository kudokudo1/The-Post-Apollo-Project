#!/usr/bin/env python3
"""Native Qt pixel proof of shared optical panel border/halo, not dock artwork.

Actual Creation and Music surface types plus Projector's same shared chassis
with its owner-established header geometry. Full compositor/Projector content
is not started here.
"""
import os
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
projector=(ROOT/"widgets/ProjectorW.qml").read_text()
creation=(ROOT/"widgets/CreationStationSurface.qml").read_text()
music=(ROOT/"widgets/MusicCreationStationSurface.qml").read_text()
assert 'ProjectorPanelFrame {\n        id: prismFrame' in projector
assert 'ProjectorPanelFrame {' in creation
assert 'CreationStationSurface {' in music
assert 'borderColor: root.projectorBorderColor' in projector
assert 'borderColor: Colors.white' in creation

app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="projector-panels-qt-") as d:
    stub=Path(d)/"Quickshell"; stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlEngine(); engine.addImportPath(d)
    component=QQmlComponent(engine,QUrl.fromLocalFile(str(ROOT/"tests/components/projector_panel_chassis_native_harness.qml")))
    assert not component.isError(),component.errorString()
    window=component.create(); assert isinstance(window,QQuickWindow),component.errorString()
    QTest.qWait(300)
    names=("projectorWidgetFrame","creationStationWidgetFrame","musicCreationStationWidgetFrame")
    frames=[window.findChild(QObject,name) for name in names]
    assert all(frames)
    for frame in frames:
        assert frame.property("borderWidth")==1
        assert frame.property("borderColor")==frames[0].property("borderColor")
        assert not frame.property("borderVisible")
        assert not frame.property("glowVisible")
        line=frame.findChild(QObject,"projectorFamilyBorder")
        inner=frame.findChild(QObject,"projectorFamilyInnerGlow")
        outer=frame.findChild(QObject,"projectorFamilyOuterGlow")
        divider=frame.findChild(QObject,"projectorFamilyDividerGlow")
        assert line and inner and outer and divider
        for layer in (line,inner,outer):
            assert layer.width()==frame.width() and layer.height()==frame.height()
        assert line.property("z")==-1
        assert inner.property("clip") and inner.property("z")==3
        assert outer.parentItem()==frame and outer.property("z")==-1
        assert outer.property("strength")==1.6
        assert divider.property("divider")
        assert divider.width()>0 and divider.height()==1
    shot=window.grabWindow()
    assert not shot.isNull()
    bg=shot.pixelColor(0,0)
    def rgb(x,y):
        return shot.pixelColor(x,y).getRgb()[:3]
    def near(a,b,tol=3):
        return max(abs(x-y) for x,y in zip(a,b))<=tol
    corners=[]
    for frame in frames:
        x,y,w,h=map(round,(frame.x(),frame.y(),frame.width(),frame.height()))
        # Prism diagonal: cyan top-left/bottom-right, magenta top-right,
        # orange bottom-left. Compare real rendered pixels, not just QML flags.
        tl,tr,bl,br=[rgb(a,b) for a,b in ((x,y),(x+w-1,y),(x,y+h-1),(x+w-1,y+h-1))]
        assert tl[1]>tl[0]+35 and tl[2]>tl[0]+35
        assert tr[0]>tr[1]+35 and tr[2]>tr[1]+35
        assert bl[0]>bl[2]+60 and bl[1]>bl[2]+35
        assert near(tl,br)
        corners.append((tl,tr,bl,br))
        # At 4px outside the border, warm/cool aura is visible; it falls off
        # by 12px, without washing the main content with the spectrum.
        warm=rgb(x-4,y+h-4)
        assert warm[0]>bg.red()+20 and warm[0]>warm[2]+15
        assert rgb(x-12,y+h-4)==bg.getRgb()[:3]
        # The general workshop now has an intentional 38px mode rail under
        # its header. Probe its actual empty content, not a button surface.
        fill_y=140
        if frame.objectName()=="creationStationWidgetFrame":
            empty=frame.findChild(QObject,"creationStationModeContent")
            assert empty and empty.findChild(QObject,"creationStationPalettePane") is None
            assert empty.findChild(QObject,"creationStationCanvasPane") is None
            start=empty.mapToScene(QPointF(0,0))
            assert start.y() < y+fill_y < start.y()+empty.height()
            assert start.x() < x+w//2 < start.x()+empty.width()
        assert rgb(x+w//2,y+fill_y)==rgb(round(frames[0].x()+frames[0].width()/2),
                                                round(frames[0].y()+fill_y))
        divider=frame.findChild(QObject,"projectorFamilyDividerGlow")
        pos=divider.mapToScene(QPointF(0,0))
        left=rgb(round(pos.x()+2),round(pos.y()))
        right=rgb(round(pos.x()+divider.width()-3),round(pos.y()))
        assert left[0]>left[2]+30 and right[0]>right[1]+30 and right[2]>right[1]+30
    assert all(all(near(a,b) for a,b in zip(corners[0],c)) for c in corners[1:])
    capture=os.environ.get("PROJECTOR_FAMILY_CAPTURE")
    if capture: assert shot.save(capture)

    # Close each actual managed control; the other surfaces remain visible.
    for frame,prop in zip(frames,("projectorOpen","creationOpen","musicOpen")):
        close=frame.findChild(QObject,"managedHeaderClose")
        point=close.mapToScene(QPointF(close.width()/2,close.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
        QTest.qWait(80)
        assert not window.property(prop) and not frame.property("visible")
        # The entire outer halo disappears when this owner closes.
        shot=window.grabWindow()
        assert rgb(round(frame.x()-4),round(frame.y()+frame.height()-4))==bg.getRgb()[:3]
    window.close()
print("PASS: native shared panel corner colors, exterior falloff, inner spectral divider, unaffected fill and independent close behavior")
