#!/usr/bin/env python3
"""Native per-shape Positive fill stack: actual pointer, color and alpha pixels."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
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
        # Local editor now has a true bounded viewport. Reveal an off-screen
        # control through that scroll owner before the same real pointer click.
        ancestor=item.parentItem()
        while ancestor is not None:
            if ancestor.objectName()=="creationStationPositiveToolsScroll":
                loc=item.mapToItem(ancestor,QPointF(0,0))
                cy=ancestor.property("contentY")
                if loc.y()<0 or loc.y()+item.height()>ancestor.height():
                    ancestor.setProperty("contentY",max(0,min(ancestor.property("contentHeight")-ancestor.height(),
                        cy+loc.y()-max(0,(ancestor.height()-item.height())/2))))
                    QTest.qWait(80)
                loc=item.mapToItem(ancestor,QPointF(0,0))
                assert loc.y()>=-1 and loc.y()+item.height()<=ancestor.height()+1,(item.objectName(),loc)
                break
            ancestor=ancestor.parentItem()
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(70)
    def doc(state):
        value=state.property("document")
        return value.toVariant() if hasattr(value,"toVariant") else value



    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    palette=find(frame,"creationStationPaletteDraft")
    click(find(frame,"creationStationMode_palette"))
    # An authored custom color is also an actual source of the local rail.
    assert palette.addSwatch()
    custom_id=palette.property("selectedRole")
    assert palette.editHsv(.55,.65,.72)
    custom=palette.property("selectedHex").lower()
    click(find(frame,"creationStationSwatch_red"))
    red=palette.property("selectedHex").lower()
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    draft=find(frame,"creationStationCanvasDraft")
    pane=find(frame,"creationStationCanvasPane")
    specimen=find(pane,"creationStationCanvasSpecimen")
    click(find(pane,"creationStationCanvasCorner_chamfered"))
    def records():return draft.property("shapes").toVariant()
    def layers():return records()[0]["positiveLayers"]
    def sample(item,x=None,y=None):
        QTest.qWait(80)
        for _ in range(20):
            if item.property("ready") is not False:break
            QTest.qWait(50)
        assert item.property("ready") is not False
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    background=sample(specimen);corner=sample(specimen,1,1)
    click(find(frame,"creationStationCanvasMode_layers"))
    positive=find(frame,"creationStationPositiveTools")
    assert not layers() and not draft.removePositiveLayer()
    assert not find(positive,"creationStationPositiveRemoveLayer").isEnabled()
    click(find(positive,"creationStationPositiveAddLayer"))
    assert len(layers())==1 and layers()[0]["color"]==red
    assert sample(specimen).name()==red
    # Each actual contour button changes only the selected added layer;
    # outer chamfer and the existing layer center remain intact.
    assert layers()[0]["contour"]=="inherit"
    scroll=find(positive,"creationStationPositiveToolsScroll")
    rail=find(positive,"creationStationPositiveToolsScrollbar")
    if rail.property("scrollable"):
        click(rail,rail.width()/2,rail.height()-4)
        assert scroll.property("contentY")>0
        scroll.setProperty("contentY",0);QTest.qWait(70)
    original_cut=records()[0]["chamferCut"]
    for kind,param,fraction in (("radius","radius",.8),("chamfer","cut",.65),
            ("ellipse",None,0),("polygon","sides",.65),("star","starPoints",.65)):
        click(find(positive,"creationStationPositiveContour_"+kind))
        assert layers()[0]["contour"]==kind and records()[0]["chamferCut"]==original_cut
        if param:
            prior=layers()[0][param]
            slider=find(positive,"creationStationPositiveSlider_"+param)
            click(slider,slider.width()*fraction,slider.height()/2)
            assert layers()[0][param]!=prior,(param,prior,layers()[0][param],slider.width())
        assert sample(specimen).name()==red and sample(specimen,1,1)==corner
    click(find(positive,"creationStationPositiveStarCurved"))
    assert layers()[0]["starCurved"] is False
    click(find(positive,"creationStationPositiveStarCurved"))
    assert layers()[0]["starCurved"] is True
    click(find(positive,"creationStationPositiveContour_inherit"))
    assert layers()[0]["contour"]=="inherit" and sample(specimen).name()==red
    first=layers()[0]
    # Actual separate palette choice then a second filled layer.
    click(find(frame,"creationStationMode_palette"))
    click(find(frame,"creationStationSwatch_blue"))
    blue=palette.property("selectedHex").lower()
    click(find(frame,"creationStationMode_surface"))
    positive=find(frame,"creationStationPositiveTools")
    specimen=find(frame,"creationStationCanvasSpecimen")
    click(find(positive,"creationStationPositiveAddLayer"))
    assert len(layers())==2 and layers()[0]==first and layers()[1]["color"]==blue
    assert sample(specimen).name()==blue
    # Actual order controls change the occluding pixel.
    click(find(positive,"creationStationPositiveLowerLayer"))
    assert layers()[1]==first and sample(specimen).name()==red
    click(find(positive,"creationStationPositiveRaiseLayer"))
    assert layers()[0]==first and sample(specimen).name()==blue
    second=layers()[1]
    for key,fraction in (("insetX",.7),("insetY",.42),("opacity",.42)):
        slider=find(positive,"creationStationPositiveSlider_"+key)
        click(slider,slider.width()*fraction,slider.height()/2)
    revised=layers()[1]
    assert all(revised[k]!=second[k] for k in ("insetX","insetY","opacity"))
    assert layers()[0]==first
    rendered=find(frame,"creationStationPositiveSpecimen_base_"+revised["id"])
    assert abs(rendered.width()-specimen.width()*(1-2*revised["insetX"]/1000))<.1
    assert abs(rendered.height()-specimen.height()*(1-2*revised["insetY"]/1000))<.1
    assert sample(specimen).name() not in (red,blue,background.name())
    opacity=find(positive,"creationStationPositiveSlider_opacity")
    click(opacity,2,opacity.height()/2)
    assert layers()[1]["opacity"]==0 and sample(specimen).name()==red
    assert sample(specimen,1,1)==corner
    click(opacity,opacity.width()-2,opacity.height()/2)
    assert layers()[1]["opacity"]==1000 and sample(specimen).name()==blue
    # Explicit Palette color snapshot changes only selected fill.
    click(find(frame,"creationStationMode_palette"))
    click(find(frame,"creationStationSwatch_green"))
    green=palette.property("selectedHex").lower()
    click(find(frame,"creationStationMode_surface"))
    positive=find(frame,"creationStationPositiveTools")
    specimen=find(frame,"creationStationCanvasSpecimen")
    assert layers()[1]["color"]==blue
    click(find(positive,"creationStationPositivePaletteColor"))
    assert layers()[1]["color"]==green and layers()[0]==first
    assert sample(specimen).name()==green
    assert sample(specimen,1,1)==corner
    # Direct local star changes only this fill; Palette selection stays green.
    click(find(positive,"creationStationPositiveSwatch_yellow"))
    assert layers()[1]["color"]==palette.colorFor("yellow").lower() and layers()[0]==first
    assert palette.property("selectedRole")=="green"
    assert sample(specimen).name()==layers()[1]["color"]
    local_scroll=find(positive,"creationStationPositivePaletteScroll")
    local_bar=find(positive,"creationStationPositivePaletteScrollbar")
    local_host=find(positive,"creationStationPositivePaletteHost")
    caption=find(positive,"creationStationPositiveSwatchCaption_yellow")
    swatch=find(positive,"creationStationPositiveSwatch_yellow")
    # The entire label must fit above the actual scrollbar, even under
    # narrow editor clipping. The full hit region is below the viewport.
    viewport_bottom=local_scroll.mapToItem(local_host,QPointF(0,local_scroll.height())).y()
    label_top=caption.mapToItem(local_host,QPointF(0,0)).y()
    label_bottom=caption.mapToItem(local_host,QPointF(0,caption.height())).y()
    swatch_bottom=swatch.mapToItem(local_host,QPointF(0,swatch.height())).y()
    bar_top=local_bar.mapToItem(local_host,QPointF(0,0)).y()
    assert swatch_bottom<=label_top+0.01 and label_bottom<=viewport_bottom+0.01
    assert viewport_bottom+1<=bar_top and bar_top+local_bar.height()<=local_host.height(),(viewport_bottom,label_bottom,bar_top)
    assert local_bar.property("scrollable")
    local_scroll.setProperty("contentX",0);QTest.qWait(80)
    click(swatch)
    p=swatch.mapToScene(QPointF(swatch.width()/2,swatch.height()/2))
    QGuiApplication.sendEvent(window,QWheelEvent(p,p,QPoint(),QPoint(0,-120),Qt.NoButton,Qt.NoModifier,Qt.ScrollUpdate,False))
    QTest.qWait(100)
    assert local_scroll.property("contentX")>0, "native wheel must move horizontal swatch viewport"
    click(local_bar,local_bar.width()-2,local_bar.height()/2)
    assert abs(local_scroll.property("contentX")-(local_scroll.property("contentWidth")-local_scroll.width()))<2
    QTest.qWait(70)
    click(find(positive,"creationStationPositiveSwatch_"+custom_id))
    assert layers()[1]["color"]==custom and layers()[0]==first and palette.property("selectedRole")=="green"
    assert sample(specimen).name()==custom
    local_scroll.setProperty("contentX",0);QTest.qWait(70)
    click(find(positive,"creationStationPositiveSwatch_green"))
    assert layers()[1]["color"]==green and sample(specimen).name()==green
    # Apply the actual texture recipe to this layer only, not the base or another layer.
    texture=find(frame,"creationStationTextureDraft")
    assert texture.loadPreset("metal")
    sample_before=sample(specimen)
    click(find(positive,"creationStationPositiveTextureToggle"))
    assert layers()[1]["textureEnabled"] is True and layers()[1]["appliedTexture"]
    assert layers()[0]==first and records()[0]["appliedTexture"] is None
    textured=find(frame,"creationStationPositiveTexture_base_"+layers()[1]["id"])
    QTest.qWait(300)
    assert textured.property("ready")
    # Compare several real pixels, not one possibly unchanged grain sample.
    pixels=[sample(specimen,specimen.width()*x,specimen.height()*.5).name() for x in (.44,.46,.48,.5,.52,.54,.56)]
    assert any(v!=green for v in pixels),pixels
    saved_recipe=layers()[1]["appliedTexture"]
    click(find(positive,"creationStationPositiveTextureToggle"))
    assert not layers()[1]["textureEnabled"] and layers()[1]["appliedTexture"]==saved_recipe
    assert sample(specimen)==sample_before and layers()[0]==first
    retained=layers()
    # Another independently registered shape has no inherited positive layers.
    click(find(frame,"creationStationCanvasMode_shape"))
    click(find(frame,"creationStationCanvasAddShape"))
    click(find(frame,"creationStationCanvasMode_layers"))
    positive=find(frame,"creationStationPositiveTools")
    assert draft.property("selectedShapeId")=="shape-1" and not records()[1]["positiveLayers"]
    click(find(positive,"creationStationPositiveAddLayer"))
    assert len(records()[1]["positiveLayers"])==1 and layers()==retained
    extra=find(frame,"creationStationCanvasSpecimen_shape-1")
    assert sample(extra).name()==green
    assert draft.applyTexture({"density":75,"strength":110,"mottle":40})
    extra_layers=records()[1]["positiveLayers"]
    assert draft.clearTextureSnapshot()
    assert records()[1]["appliedTexture"] is None and not records()[1]["textureEnabled"]
    assert records()[1]["positiveLayers"]==extra_layers
    click(find(positive,"creationStationPositiveShape_base"))
    assert draft.property("selectedShapeId")=="base" and layers()==retained
    assert find(positive,"creationStationPositiveLayer_"+retained[1]["id"]).property("selected")
    for mode in ("shape","holes","format","layers"):
        click(find(frame,"creationStationCanvasMode_"+mode))
        assert layers()==retained and len(records()[1]["positiveLayers"])==1
    positive=find(frame,"creationStationPositiveTools")
    for _ in range(4):click(find(positive,"creationStationPositiveAddLayer"))
    assert len(layers())==6 and not draft.addPositiveLayer(red)
    # Remove only authored layers; base and the other shape remain untouched.
    for _ in range(4):
        click(find(positive,"creationStationPositiveLayer_"+layers()[-1]["id"]))
        click(find(positive,"creationStationPositiveRemoveLayer"))
    assert layers()==retained
    click(find(positive,"creationStationPositiveLayer_"+retained[1]["id"]))
    click(find(positive,"creationStationPositiveRemoveLayer"))
    specimen=find(frame,"creationStationCanvasSpecimen")
    assert layers()==[first] and sample(specimen).name()==red
    click(find(positive,"creationStationPositiveLayer_"+first["id"]))
    click(find(positive,"creationStationPositiveRemoveLayer"))
    assert not layers() and sample(specimen)==background
    assert len(records())==2 and len(records()[1]["positiveLayers"])==1
    click(find(frame,"managedHeaderClose"))
    click(find(window,"postApolloCreationStationButton"))
    assert len(records()[1]["positiveLayers"])==1 and not layers()
    window.close()
print("PASS: actual per-shape Positive filled layers, Palette snapshot, native order/opacity/inset pixels, protected base and independent shape, mode and close retention")
