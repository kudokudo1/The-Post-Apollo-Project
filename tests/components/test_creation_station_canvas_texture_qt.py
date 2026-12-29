#!/usr/bin/env python3
"""Native explicit Texture Build → Canvas specimen recipe and rendered grain witness."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-canvas-texture-") as temp:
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
    texture=find(frame,"creationStationTextureDraft")
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    # Actual Texture Build sliders feed the existing lifetime draft owner.
    for key,fraction in (("density",.88),("strength",.91),("mottle",.72)):
        slider=find(frame,"creationStationTextureSlider_"+key)
        click(slider,slider.width()*fraction,slider.height()/2)
    recipe=texture.property("recipe").toVariant()
    assert recipe["version"]==2 and len(recipe["layers"])==1
    grain_recipe=recipe["layers"][0]
    assert all(grain_recipe[k]>600 for k in ("density","strength","mottle")),recipe
    canonical=window.property("canonicalRed")
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    draft=find(frame,"creationStationCanvasDraft")
    pane=find(frame,"creationStationCanvasPane")
    specimen=find(pane,"creationStationCanvasSpecimen")
    click(find(pane,"creationStationCanvasCorner_chamfered"))
    geom=tuple(draft.property(k) for k in ("logicalWidth","logicalHeight","cornerRadius","chamferCut"))
    assert geom[3]>0 and draft.property("appliedTexture") is None
    apply_button=find(pane,"creationStationCanvasApplyTexture")
    tools=find(pane,"creationStationCanvasShapeTools")
    assert apply_button.property("label")=="Apply Texture"
    assert abs(apply_button.width()-tools.width()+12)<.1
    assert abs(apply_button.mapToScene(QPointF(0,apply_button.height())).y()
               -tools.mapToScene(QPointF(0,tools.height())).y()+6)<.1
    before=window.grabWindow()
    p=specimen.mapToScene(QPointF(0,0))
    click(apply_button)
    QTest.qWait(160)
    grain=find(specimen,"creationStationCanvasAppliedGrain")
    assert abs(grain.property("density")-grain_recipe["density"]/1000)<1e-9
    assert abs(grain.property("strength")-grain_recipe["strength"]/1000)<1e-9
    assert abs(grain.property("mottleStrength")-grain_recipe["mottle"]/1000)<1e-9
    assert abs(grain.property("straightCornerCut")-specimen.property("effectiveChamferCut"))<1e-9
    assert draft.property("appliedTexture").toVariant()==recipe
    assert tuple(draft.property(k) for k in ("logicalWidth","logicalHeight","cornerRadius","chamferCut"))==geom
    after=window.grabWindow()
    # Actual interior pixels changed; the four cutouts remain precisely the
    # same backdrop pixels as before the texture was applied.
    x0,y0=round(p.x()),round(p.y())
    w,h=round(specimen.width()),round(specimen.height())
    changed=sum(before.pixel(x,y)!=after.pixel(x,y)
                for y in range(y0+20,y0+h-20,2) for x in range(x0+20,x0+w-20,2))
    assert changed>40,changed
    for x,y in ((x0+2,y0+2),(x0+w-3,y0+2),(x0+2,y0+h-3),(x0+w-3,y0+h-3)):
        assert before.pixel(x,y)==after.pixel(x,y)
    # Rounding uses the actual PlasticGrain roundedRect path; it never
    # paints a square texture across the detached curved corner.
    click(find(pane,"creationStationCanvasCorner_rounded"))
    assert grain.property("straightCornerCut")==0
    assert abs(grain.property("roundedCornerRadius")-specimen.property("radius"))<1e-9
    QTest.qWait(120)
    rounded=window.grabWindow()
    for x,y in ((x0+2,y0+2),(x0+w-3,y0+2),(x0+2,y0+h-3),(x0+w-3,y0+h-3)):
        assert rounded.pixel(x,y)==before.pixel(x,y)
    for mode in ("layers","holes","format"):
        click(find(frame,"creationStationCanvasMode_"+mode))
        assert find(pane,"creationStationCanvasAppliedGrain")==grain
        assert pane.findChild(QObject,"creationStationCanvasApplyTexture") is None
        assert draft.property("appliedTexture").toVariant()==recipe
    # Magick changes are not automatic Canvas applications.
    click(find(frame,"creationStationMode_textures"))
    slider=find(frame,"creationStationTextureSlider_strength")
    click(slider,slider.width()*.18,slider.height()/2)
    revised=texture.property("recipe").toVariant()
    assert revised!=recipe
    click(find(frame,"creationStationMode_surface"))
    assert draft.property("appliedTexture").toVariant()==recipe
    click(find(frame,"creationStationCanvasMode_shape"))
    click(find(frame,"creationStationCanvasApplyTexture"))
    assert draft.property("appliedTexture").toVariant()==revised
    assert not draft.applyTexture({"density":1001,"strength":100,"mottle":100})
    assert draft.property("appliedTexture").toVariant()==revised
    assert window.property("canonicalRed")==canonical
    click(find(frame,"managedHeaderClose"))
    click(find(window,"postApolloCreationStationButton"))
    assert draft.property("appliedTexture").toVariant()==revised
    assert find(frame,"creationStationCanvasAppliedGrain")
    window.close()
print("PASS: real Texture Build shared recipe, explicit full-width Apply Texture, changed PlasticGrain pixels, unchanged geometry and transparent corners, shared Canvas preview and snapshot continuity")
