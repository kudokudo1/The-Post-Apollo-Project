#!/usr/bin/env python3
"""Native two-state Texture Build → Canvas specimen recipe and rendered grain witness."""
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
    assert not draft.property("textureEnabled")
    corners=[find(pane,"creationStationCanvasCorner_"+key) for key in ("rounded","chamfered")]
    assert [c.x() for c in corners]==sorted(c.x() for c in corners)
    assert [c.property("labelText") for c in corners]==["Radius","Chamfered"]
    assert visual_find(pane,"creationStationCanvasCorner_square") is None
    apply_button=find(pane,"creationStationCanvasApplyTexture")
    tools=find(pane,"creationStationCanvasShapeTools")
    assert apply_button.property("label")=="Texture" and not apply_button.property("selected")
    # Shape now has the distinct SVG import entry beside Texture. The entire
    # two-action row still fills the original bottom-edge allocation.
    import_button=find(pane,"creationStationCanvasImportSvg")
    assert import_button.property("labelText")=="IMPORT SVG" and import_button.isVisible() and import_button.isEnabled()
    assert import_button.parentItem() is apply_button.parentItem()
    assert abs(import_button.width()-apply_button.width())<.1
    assert abs(import_button.width()+3+apply_button.width()-tools.width()+12)<.1
    assert abs(import_button.mapToItem(tools,QPointF(0,0)).x()-6)<.1
    assert abs(apply_button.mapToItem(tools,QPointF(0,0)).x()
               -import_button.mapToItem(tools,QPointF(import_button.width(),0)).x()-3)<.1
    assert abs(apply_button.mapToItem(tools,QPointF(apply_button.width(),0)).x()-tools.width()+6)<.1
    for button in (import_button,apply_button):
        assert abs(button.mapToScene(QPointF(0,button.height())).y()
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
    assert draft.property("textureEnabled") and apply_button.property("selected")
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
    # Second click hides the texture without discarding its snapshot or
    # altering the draft recipe or geometry. The actual pixels revert exactly.
    click(apply_button)
    assert not draft.property("textureEnabled") and not apply_button.property("selected")
    assert draft.property("appliedTexture").toVariant()==recipe
    assert texture.property("recipe").toVariant()==recipe
    QTest.qWait(120)
    off=window.grabWindow()
    assert off.copy(x0,y0,w,h)==before.copy(x0,y0,w,h)
    assert visual_find(specimen,"creationStationCanvasAppliedTexture") is None
    click(apply_button)
    assert draft.property("textureEnabled") and apply_button.property("selected")
    QTest.qWait(120)
    assert window.grabWindow().copy(x0,y0,w,h)==after.copy(x0,y0,w,h)
    grain=find(specimen,"creationStationCanvasAppliedGrain")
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
    toggle=find(frame,"creationStationCanvasApplyTexture")
    click(toggle)
    assert not draft.property("textureEnabled")
    assert draft.property("appliedTexture").toVariant()==recipe
    click(toggle)
    assert draft.property("textureEnabled")
    assert draft.property("appliedTexture").toVariant()==revised
    assert not draft.applyTexture({"density":1001,"strength":100,"mottle":100})
    assert draft.property("appliedTexture").toVariant()==revised
    assert window.property("canonicalRed")==canonical
    click(find(frame,"managedHeaderClose"))
    click(find(window,"postApolloCreationStationButton"))
    assert draft.property("appliedTexture").toVariant()==revised
    assert find(frame,"creationStationCanvasAppliedGrain")
    assert draft.property("textureEnabled")
    toggle=find(frame,"creationStationCanvasApplyTexture")
    toggle.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Space)
    QTest.qWait(80)
    assert not draft.property("textureEnabled") and not toggle.property("selected")
    click(find(frame,"managedHeaderClose"))
    click(find(window,"postApolloCreationStationButton"))
    assert not draft.property("textureEnabled")
    assert draft.property("appliedTexture").toVariant()==revised
    assert visual_find(frame,"creationStationCanvasAppliedTexture") is None
    assert not draft.setTextureEnabled(True,{"density":1001,"strength":100,"mottle":100})
    assert not draft.property("textureEnabled")
    assert draft.property("appliedTexture").toVariant()==revised
    window.close()
print("PASS: real Texture Build shared recipe, paired bottom-row Import SVG and Texture toggle, exact on/off pixels, retained snapshot, changed PlasticGrain pixels, unchanged geometry and transparent corners, shared Canvas preview and snapshot continuity")
