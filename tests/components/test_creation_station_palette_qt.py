#!/usr/bin/env python3
"""Native palette pointer, picker geometry, HSV/hex and draft isolation witness."""
import colorsys
import json
import math
import os
from pathlib import Path
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
seed=json.loads((ROOT/"services/hologram/OriginalPalette.json").read_text())["palette"]
assert len(seed)==13
src=(ROOT/"widgets/CreationStationPaletteDraft.qml").read_text()
assert "PalettePolicy.names" in src and "Shared.Colors[name]" in src and "PalettePolicy.editColor" in src
for forbidden in ("FileView","Process {","IpcHandler","previewDraft(","requestSelected(","save("):
    assert forbidden not in src
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-palette-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0]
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
        QTest.qWait(90)
    def tovar(value):
        return value.toVariant() if hasattr(value,"toVariant") else value
    def doc():
        return tovar(draft.property("document"))
    def hsv():
        return tuple(draft.property(name) for name in ("hue","saturation","brightness"))
    def expect_hex():
        h,s,v=hsv()
        expect="#"+"".join(f"{round(x*255):02X}" for x in colorsys.hsv_to_rgb(h,s,v))
        assert draft.property("selectedHex")==expect,(h,s,v,expect,draft.property("selectedHex"))
        assert draft.property("selectedColor").alpha()==255
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    assert window.property("creationOpen")
    draft=find(frame,"creationStationPaletteDraft")
    pane=find(frame,"creationStationPalettePane")
    wheel=find(pane,"creationStationColorWheel")
    assert doc()["palette"]==seed and doc()["revision"]==0
    for name in seed:
        assert find(pane,"creationStationSwatch_"+name)
    assert window.property("canonicalRed").name().upper()==seed["red"]
    assert window.property("canonicalOrange").name().upper()==seed["orange"]
    print("PASS: actual Hologram v2 13 editable roles, exact canonical values, opaque draft only")
    # Select and edit one swatch through pointer input. Native hue anchor
    # at right = red, top = 270°; saturation/value stay unchanged on ring.
    click(find(pane,"creationStationSwatch_orange"))
    assert draft.property("selectedRole")=="orange"
    before=hsv()
    cx,cy=wheel.property("centerX"),wheel.property("centerY")
    rr=wheel.property("ringMarkerRadius");fr=wheel.property("fieldRadius")
    click(wheel,cx,cy-rr)
    assert abs(hsv()[0]-.75)<.02 and abs(hsv()[1]-before[1])<1e-9 and abs(hsv()[2]-before[2])<1e-9
    expect_hex()
    # The visible ring is drawn, not just clickable: sample bottom-left
    # cyan/green sector away from the hue marker after the actual render.
    shot=window.grabWindow();p=wheel.mapToScene(QPointF(cx-rr,cy))
    pixel=shot.pixelColor(round(p.x()),round(p.y()))
    assert pixel.green()>170 and pixel.blue()>170 and pixel.red()<80,pixel.getRgb()
    old_shape_color=draft.property("selectedHex")
    for shape in ("square","circle","triangle","star"):
        click(find(pane,"creationStationPickerShape_"+shape))
        assert draft.property("pickerShape")==shape
        assert draft.property("selectedHex")==old_shape_color
        # Actual center field pixel approximates shared HSV coordinate at
        # this point. Move the marker elsewhere before reading it.
        p=wheel.mapToScene(QPointF(cx,cy))
        expected=colorsys.hsv_to_rgb(hsv()[0],.5,2/3 if shape=="triangle" else .5)
        shot=window.grabWindow();pixel=shot.pixelColor(round(p.x()),round(p.y()))
        assert max(abs(actual-round(want*255)) for actual,want in zip(pixel.getRgb()[:3],expected))<25,(shape,pixel.getRgb(),expected)
        # Same target HSV through each shape's own projected point.
        s,v=.78,.70
        x,y=2*s-1,1-2*v
        if shape=="square": x,y=x/math.sqrt(2),y/math.sqrt(2)
        elif shape in ("circle","star"):
            scale=max(abs(x),abs(y))/math.hypot(x,y)
            if shape=="star":
                d=math.hypot(x,y); hi=max(abs(x),abs(y))/d; lo=min(abs(x),abs(y))/d
                scale/=hi+.68*lo/.32
            x,y=x*scale,y*scale
        else: x,y=(math.sqrt(3)/2)*v*x,1-1.5*v
        click(wheel,cx+fr*x,cy+fr*y)
        assert abs(hsv()[1]-s)<.045 and abs(hsv()[2]-v)<.045,(shape,hsv())
        expect_hex()
        old_shape_color=draft.property("selectedHex")
    print("PASS: native ring and all four actual rendered/clickable HSV fields; same state/hex and shape-switch continuity")
    # Star concavity is actual geometry, not a cosmetic overlay on a disk.
    assert draft.property("pickerShape")=="star"
    before=hsv()
    click(wheel,cx+fr*.6,cy+fr*.6)
    assert hsv()==before
    def scene_point(x,y):
        p=wheel.mapToScene(QPointF(cx+fr*x,cy+fr*y))
        return QPoint(round(p.x()),round(p.y()))
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,scene_point(.1,.1))
    QTest.mouseMove(window,scene_point(.6,.6),90)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,scene_point(.6,.6))
    QTest.qWait(90)
    assert hsv()[1]>.95 and hsv()[2]<.05,hsv()
    marker=find(wheel,"creationStationSvMarker")
    assert abs((marker.x()+marker.width()/2-cx)/fr-.32)<.03
    assert abs((marker.y()+marker.height()/2-cy)/fr-.32)<.03
    # Four buttons fit the same selector column without overlap.
    shape_buttons=[find(pane,"creationStationPickerShape_"+shape) for shape in ("square","circle","triangle","star")]
    assert all(b.height()==24 for b in shape_buttons)
    for upper,lower in zip(shape_buttons,shape_buttons[1:]):
        assert lower.mapToScene(QPointF(0,0)).y()>=upper.mapToScene(QPointF(0,upper.height())).y()+4
    # Three shared hardware faders; each pointer gesture changes only its
    # channel and the selected role's hex.
    for index,fraction in ((0,.22),(1,.26),(2,.88)):
        fader=find(pane,"creationStationHsvSlider_"+str(index))
        old=hsv()
        click(fader,fader.width()*fraction,fader.height()/2)
        new=hsv()
        assert abs(new[index]-fraction)<.12 and abs(new[index]-old[index])>.07,(index,old,new)
        for other in range(3):
            if other!=index:assert abs(new[other]-old[other])<1e-9,(index,old,new)
        expect_hex()
    edited=doc()
    assert edited["revision"]>0
    assert edited["palette"]["orange"]!=seed["orange"]
    assert all(edited["palette"][name]==value for name,value in seed.items() if name!="orange")
    assert window.property("canonicalOrange").name().upper()==seed["orange"]
    # A truly achromatic swatch keeps hidden hue intent; no RGB revision
    # occurs merely from changing latent hue with zero saturation.
    click(find(pane,"creationStationSwatch_white"))
    # Set brightness and saturation to exact zero via native fader endpoints.
    fader=find(pane,"creationStationHsvSlider_1");click(fader,2,fader.height()/2)
    assert hsv()[1]<.02
    before=doc()["revision"];oldhex=draft.property("selectedHex")
    click(wheel,cx+rr,cy)
    assert hsv()[0]<.02 or hsv()[0]>.98
    assert doc()["revision"]==before and draft.property("selectedHex")==oldhex
    assert draft.property("selectedColor").alpha()==255
    assert not draft.editHsv(float("nan"),.2,.3)
    assert not draft.selectRole("materialAlpha")
    assert not draft.selectShape("unknown")
    # Native state survives rail switches and normal window close/reopen,
    # with no second palette owner inherited into Music.
    final=doc()
    click(find(frame,"creationStationMode_surface"))
    assert frame.property("selectedModeId")=="surface"
    assert frame.findChild(QObject,"creationStationPalettePane") is None
    click(find(frame,"creationStationMode_palette"))
    assert doc()==final
    pane=find(frame,"creationStationPalettePane")
    click(find(frame,"managedHeaderClose"))
    assert not window.property("creationOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert doc()==final
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationPaletteDraft") is None and music.findChild(QObject,"creationStationPalettePane") is None
    assert doc()==final
    print("PASS: HSV faders, isolated role edits, latent hue, unchanged canonical theme, mode/close continuity, no Music inheritance")
    window.close()
