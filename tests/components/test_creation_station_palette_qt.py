#!/usr/bin/env python3
"""Native palette pointer, picker geometry, HSV/hex and draft isolation witness."""
import colorsys
import json
import math
import re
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
    expected_order=["red","orange","yellow","green","omnitrix","cyan","blue","purple","magenta","rose","black","dark","white"]
    assert tovar(draft.property("swatchNames"))==expected_order
    assert set(tovar(draft.property("roleNames")))==set(expected_order)
    swatch_buttons=[find(pane,"creationStationSwatch_"+role) for role in expected_order]
    assert all(a.mapToScene(QPointF(a.width(),0)).x()<b.mapToScene(QPointF(0,0)).x()
               for a,b in zip(swatch_buttons,swatch_buttons[1:]))
    assert draft.property("selectedRole")=="red"
    assert draft.property("pickerShape")=="star"
    assert find(pane,"creationStationPickerShape_star").property("selected")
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
    def solar_radius(x,y):
        d=math.hypot(x,y)
        if not x or not y:return 1
        nx,ny=abs(x)/d,abs(y)/d
        a=(22*ny-20*nx)/28;b=(6*ny+48*nx)/28
        t=2*nx/(b+math.sqrt(b*b+4*a*nx))
        return math.hypot((22*t*t+6*t)/28,(28-48*t+20*t*t)/28)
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
                scale*=solar_radius(x,y)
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
    # At this shoulder the original straight star included x=.54; the
    # actual canonical quadratic at y=-.2 has x=.452. Prove the rendered
    # field rejects it, while a nearby interior pointer paints HSV.
    def field_pixel(x,y):
        p=wheel.mapToScene(QPointF(cx+fr*x,cy+fr*y))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    inside=field_pixel(-.32,-.2);outside=field_pixel(-.54,-.2);background=field_pixel(-.68,-.2)
    assert max(abs(a-b) for a,b in zip(outside.getRgb()[:3],background.getRgb()[:3]))<20,(outside.getRgb(),background.getRgb(),fr)
    assert max(abs(a-b) for a,b in zip(inside.getRgb()[:3],outside.getRgb()[:3]))>35,(inside.getRgb(),outside.getRgb(),fr,hsv())
    click(wheel,cx+fr*.54,cy-fr*.2);assert hsv()==before
    click(wheel,cx+fr*.32,cy-fr*.2);assert hsv()!=before
    expected_s=(.32/solar_radius(.32,-.2)*math.hypot(.32,-.2)/.32+1)/2
    assert abs(hsv()[1]-expected_s)<.05,hsv()
    def scene_point(x,y):
        p=wheel.mapToScene(QPointF(cx+fr*x,cy+fr*y))
        return QPoint(round(p.x()),round(p.y()))
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,scene_point(.1,.1))
    QTest.mouseMove(window,scene_point(.6,.6),90)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,scene_point(.6,.6))
    QTest.qWait(90)
    assert hsv()[1]>.95 and hsv()[2]<.05,hsv()
    marker=find(wheel,"creationStationSvMarker")
    assert abs((marker.x()+marker.width()/2-cx)/fr-solar_radius(1,1)/math.sqrt(2))<.03
    assert abs((marker.y()+marker.height()/2-cy)/fr-solar_radius(1,1)/math.sqrt(2))<.03
    # Four buttons fit the same selector column without overlap.
    shape_buttons=[find(pane,"creationStationPickerShape_"+shape) for shape in ("square","circle","triangle","star")]
    assert all(b.width()==24 and b.height()==24 for b in shape_buttons)
    source=(ROOT/"widgets/CreationStationPickerIcons.js").read_text()
    for shape,button in zip(("square","circle","triangle","star"),shape_buttons):
        icon=find(button,"creationStationPickerIcon_"+shape)
        assert icon.property("artworkReady") and icon.width()==16 and icon.height()==16
        glow=find(button,"modePrimaryGlow")
        # Same known local-sibling pattern as CPU++ and Finance mode icons.
        # Cross-parent mapToItem can leave an extra displaced sampled face.
        assert glow.parentItem()==icon.parentItem()
        assert abs(glow.x()-icon.x())<.01 and abs(glow.y()-icon.y())<.01
        assert glow.width()==icon.width() and glow.height()==icon.height()
        assert glow.property("sourceSharesGlowHost")
        assert button.property("labelText")==shape.title()
        asset=(ROOT/f"assets/creation/picker/{shape}.svg").read_text()
        geometry=re.search(r' d="([^"]+)"',asset).group(1)
        if shape=="star":
            weather=(ROOT/"BUILD/assets/weather/w1-candidates/sun-uv-moderate.svg").read_text()
            assert f'd="{geometry}"' in weather and 'star: solarCorePath' in source
        else:
            assert f'{shape}: "{geometry}"' in source
        shot=window.grabWindow()
        pos=icon.mapToScene(QPointF(0,0))
        expected=button.property("primaryColor")
        ink=0
        for y in range(16):
            for x in range(16):
                px=shot.pixelColor(round(pos.x())+x,round(pos.y())+y)
                if max(abs(px.red()-expected.red()),abs(px.green()-expected.green()),abs(px.blue()-expected.blue()))<40:
                    ink+=1
        assert 16<=ink<145,(shape,ink,expected.name())
    for left,right in ((shape_buttons[0],shape_buttons[1]),(shape_buttons[2],shape_buttons[3])):
        assert right.mapToScene(QPointF(0,0)).x()>=left.mapToScene(QPointF(left.width(),0)).x()+4
    assert shape_buttons[2].mapToScene(QPointF(0,0)).y()>=shape_buttons[0].mapToScene(QPointF(0,24)).y()+4
    # The glow must be co-registered again after actual panel resize.
    window.setProperty("workshopWidth",720)
    QTest.qWait(60)
    for shape,button in zip(("square","circle","triangle","star"),shape_buttons):
        icon=find(button,"creationStationPickerIcon_"+shape)
        glow=find(button,"modePrimaryGlow")
        assert abs(glow.mapToScene(QPointF(0,0)).x()-icon.mapToScene(QPointF(0,0)).x())<.01
        assert abs(glow.mapToScene(QPointF(0,0)).y()-icon.mapToScene(QPointF(0,0)).y())<.01
        assert glow.property("requestedVisible")
    window.setProperty("workshopWidth",860)
    QTest.qWait(80)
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
    # Bottom swatch rail has fixed minus/plus ends and canonical roles
    # remain intact. Extras duplicate the current color in a distinct
    # identity; editing/removing them cannot revise the canonical document.
    rail=find(pane,"creationStationSwatchRail")
    swatch_scroll=find(pane,"creationStationSwatchScroll")
    minus=find(pane,"creationStationRemoveSwatch")
    plus=find(pane,"creationStationAddSwatch")
    assert abs(rail.mapToScene(QPointF(0,rail.height())).y()-pane.mapToScene(QPointF(0,pane.height())).y())<.1
    assert minus.mapToScene(QPointF(minus.width(),0)).x()<swatch_scroll.mapToScene(QPointF(0,0)).x()
    assert plus.mapToScene(QPointF(0,0)).x()>swatch_scroll.mapToScene(QPointF(swatch_scroll.width(),0)).x()
    assert not minus.property("enabled")
    core_doc=doc(); before=hsv(); original=draft.property("selectedHex")
    click(minus)
    assert doc()==core_doc and not draft.removeSelectedSwatch()
    click(plus)
    first=draft.property("selectedRole")
    assert first=="custom-1" and draft.property("selectedHex")==original and hsv()==before
    assert minus.property("enabled")
    assert tovar(draft.property("swatchNames"))==expected_order+[first]
    assert draft.editHsv(.25,.85,.65)
    first_hex=draft.property("selectedHex")
    assert first_hex!=original and doc()==core_doc
    click(plus)
    second=draft.property("selectedRole")
    assert second=="custom-2" and draft.property("selectedHex")==first_hex
    assert draft.editHsv(.8,.9,.9) and doc()==core_doc
    click(minus)
    assert draft.property("selectedRole")==first and draft.property("selectedHex")==first_hex
    assert tovar(draft.property("customSwatchIds"))==[first]
    window.setProperty("workshopWidth",330)
    QTest.qWait(100)
    assert swatch_scroll.property("interactive") and swatch_scroll.property("contentWidth")>swatch_scroll.width()
    click(plus)
    third=draft.property("selectedRole")
    assert third=="custom-3" and swatch_scroll.property("contentX")>0,(third,swatch_scroll.property("contentX"),swatch_scroll.property("contentWidth"),swatch_scroll.width(),plus.mapToScene(QPointF(0,0)))
    current=find(pane,"creationStationSwatch_"+third)
    x=current.mapToScene(QPointF(current.width()/2,0)).x()
    left=swatch_scroll.mapToScene(QPointF(0,0)).x()
    assert left<x<left+swatch_scroll.width()
    click(minus)
    assert draft.property("selectedRole")==first
    window.setProperty("workshopWidth",860)
    QTest.qWait(100)
    assert draft.property("selectedRole")==first and doc()==core_doc
    assert tovar(draft.property("customSwatchIds"))==[first]
    print("PASS: bottom swatch rail, protected required roles, duplicate/edit/delete custom identity, fixed +/- and narrow scrolling")
    # Native state survives rail switches and normal window close/reopen,
    # with no second palette owner inherited into Music.
    final=doc()
    click(find(pane,"creationStationPickerShape_circle"))
    assert draft.property("pickerShape")=="circle"
    click(find(frame,"creationStationMode_surface"))
    assert frame.property("selectedModeId")=="surface"
    assert frame.findChild(QObject,"creationStationPalettePane") is None
    click(find(frame,"creationStationMode_palette"))
    assert doc()==final and draft.property("selectedRole")==first and draft.property("selectedHex")==first_hex
    assert draft.property("pickerShape")=="circle"
    pane=find(frame,"creationStationPalettePane")
    click(find(frame,"managedHeaderClose"))
    assert not window.property("creationOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert doc()==final and draft.property("pickerShape")=="circle"
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationPaletteDraft") is None and music.findChild(QObject,"creationStationPalettePane") is None
    assert doc()==final
    print("PASS: HSV faders, isolated role edits, latent hue, unchanged canonical theme, mode/close continuity, no Music inheritance")
    # Native owner sample uses the same HSV transaction and exact RGB.
    pane=find(frame,"creationStationPalettePane")
    before_count=len(tovar(draft.property("undoActions")))
    before_hex=draft.property("selectedHex")
    assert find(pane,"creationStationScreenPick").property("visible")
    assert not draft.applyScreenSample("#123") and not draft.applyScreenSample("#ABCD1234")
    assert draft.applyScreenSample("#123ABC") and draft.property("selectedHex")=="#123ABC"
    assert len(tovar(draft.property("undoActions")))==before_count+1 and draft.undoEdit()
    assert draft.property("selectedHex")==before_hex and draft.redoEdit()
    assert draft.property("selectedHex")=="#123ABC" and draft.undoEdit()
    assert draft.property("selectedHex")==before_hex
    window.close()
