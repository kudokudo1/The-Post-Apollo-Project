#!/usr/bin/env python3
"""Native per-shape Negative true alpha through composed layers and modes."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine,QQmlExpression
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
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    background=sample(specimen,1,1)
    assert draft.applyTexture({"density":75,"strength":110,"mottle":40})
    click(find(frame,"creationStationCanvasMode_layers"))
    click(find(frame,"creationStationPositiveAddLayer"))
    assert sample(specimen).name()==red
    click(find(frame,"creationStationCanvasMode_holes"))
    negative=find(frame,"creationStationNegativeTools")
    click(find(negative,"creationStationNegativeAddHole"))
    QTest.qWait(250)
    assert specimen.property("ready")
    assert sample(specimen)==background, (sample(specimen).name(),background.name())
    assert sample(specimen,specimen.width()*.2,specimen.height()/2).name()==red
    assert records()[0]["negativeHoles"][0]["kind"]=="radius"
    assert records()[0]["negativeHoles"][0]["radius"]==0
    cornerX,cornerY=specimen.width()*.39,specimen.height()*.39
    assert sample(specimen,cornerX,cornerY)==background
    assert not any(item.objectName() in ("creationStationNegativeKind_rectangle","creationStationNegativeKind_rounded")
                   for item in negative.findChildren(QObject))
    radius=find(negative,"creationStationNegativeSlider_radius")
    click(radius,radius.width()-2,radius.height()/2)
    QTest.qWait(200)
    assert records()[0]["negativeHoles"][0]["radius"]>=450
    assert sample(specimen,cornerX,cornerY).name()==red
    assert sample(specimen)==background
    click(radius,2,radius.height()/2)
    QTest.qWait(200)
    assert records()[0]["negativeHoles"][0]["radius"]==0
    assert sample(specimen,cornerX,cornerY)==background
    click(find(negative,"creationStationNegativeKind_chamfer"))
    cut=find(negative,"creationStationNegativeSlider_cut")
    click(cut,cut.width()-2,cut.height()/2)
    QTest.qWait(200)
    assert records()[0]["negativeHoles"][0]["cut"]>=450
    assert sample(specimen,cornerX,cornerY).name()==red
    assert sample(specimen,specimen.width()*.5,specimen.height()*.40)==background
    assert specimen.property("ready") and sample(specimen)==background
    click(find(negative,"creationStationNegativeKind_ellipse"))
    QTest.qWait(200)
    assert specimen.property("ready") and sample(specimen)==background
    assert sample(specimen,cornerX,cornerY).name()==red
    # A narrow, unequal-axis opening rotates about its own actual pixel
    # center (not its normalized permille axes), while the chassis and
    # underlying Positive/Texture content stay stationary.
    assert draft.setNegativeParameter("kind","radius")
    assert draft.setNegativeParameter("radius",0)
    assert draft.setNegativeParameter("width",600) and draft.setNegativeParameter("height",100)
    assert records()[0]["negativeHoles"][0]["rotation"]==0
    delta=min(specimen.width(),specimen.height())*.15
    cx,cy=specimen.width()/2,specimen.height()/2
    QTest.qWait(200)
    assert sample(specimen,cx+delta,cy)==background and sample(specimen,cx,cy+delta).name()==red
    rotation=find(negative,"creationStationNegativeSlider_rotation")
    click(rotation,rotation.width()*.75,rotation.height()/2)
    actual=int(records()[0]["negativeHoles"][0]["rotation"])
    assert 70<=actual<=110,actual
    for _ in range(abs(actual-90)):
        QTest.keyClick(window,Qt.Key_Right if actual<90 else Qt.Key_Left)
    QTest.qWait(250)
    hole=records()[0]["negativeHoles"][0]
    assert hole["rotation"]==90 and hole["centerX"]==hole["centerY"]==500
    assert sample(specimen,cx+delta,cy).name()==red and sample(specimen,cx,cy+delta)==background
    assert sample(specimen,cx,cy)==background
    assert not draft.setNegativeParameter("rotation",181)
    assert not draft.setNegativeParameter("rotation",-181)
    assert draft.setNegativeParameter("rotation",0)
    assert draft.setNegativeParameter("width",250) and draft.setNegativeParameter("height",250)
    assert draft.setNegativeParameter("kind","ellipse")
    QTest.qWait(200)
    # Legacy records retain their physical cut: rectangle ignored its stored radius.
    old=records()[0]["negativeHoles"][0]
    legacy=dict(old,kind="rectangle",radius=500);legacy.pop("cut",None);legacy.pop("rotation",None)
    expression=QQmlExpression(engine.rootContext(),draft,"updateSelected("+json.dumps({"negativeHoles":[legacy]})+")")
    expression.evaluate()
    assert not expression.hasError(),expression.error().toString()
    QTest.qWait(200)
    assert sample(specimen,cornerX,cornerY)==background
    legacy["kind"]="rounded"
    expression=QQmlExpression(engine.rootContext(),draft,"updateSelected("+json.dumps({"negativeHoles":[legacy]})+")")
    expression.evaluate()
    assert not expression.hasError(),expression.error().toString()
    QTest.qWait(200)
    assert sample(specimen,cornerX,cornerY).name()==red
    # Canonical edit keeps rounded geometry and removes only legacy discriminator.
    click(find(negative,"creationStationNegativeKind_radius"))
    assert records()[0]["negativeHoles"][0]["kind"]=="radius"
    assert records()[0]["negativeHoles"][0]["radius"]==500
    slider=find(negative,"creationStationNegativeSlider_centerX")
    click(slider,slider.width()*.25,slider.height()/2)
    assert 200<=records()[0]["negativeHoles"][0]["centerX"]<=300
    QTest.qWait(250)
    assert sample(specimen).name()==red
    assert sample(specimen,specimen.width()*.25,specimen.height()/2)==background
    assert draft.setNegativeParameter("rotation",-35)
    retained=records()[0]["negativeHoles"]
    assert records()[0]["textureEnabled"]
    if os.environ.get("CREATION_STATION_NEGATIVE_CAPTURE"):
        window.grabWindow().save(os.environ["CREATION_STATION_NEGATIVE_CAPTURE"])
    for mode in ("shape","layers","format","holes"):
        click(find(frame,"creationStationCanvasMode_"+mode))
        QTest.qWait(150)
        assert records()[0]["negativeHoles"]==retained
        assert sample(specimen,specimen.width()*.25,specimen.height()/2)==background
    click(find(frame,"creationStationMode_textures"))
    build=find(frame,"creationStationTextureBuild")
    click(find(build,"creationStationTexturePreview_form"))
    QTest.qWait(250)
    form=find(frame,"creationStationTextureGeometryShape_base")
    assert form.property("ready")
    formBackground=sample(form,1,1)
    assert sample(form,form.width()*.25,form.height()/2)==formBackground
    assert sample(form).name()==red
    # A layer's own material stays above the current Magick base recipe but
    # beneath the same physical cutout. The Preview owner remains read-only.
    before=records()[0]["appliedTexture"]
    assert draft.selectPositiveLayer(records()[0]["positiveLayers"][0]["id"])
    expression=QQmlExpression(engine.rootContext(),draft,"setPositiveTextureEnabled(true,selectedShape.appliedTexture)")
    expression.evaluate();assert not expression.hasError(),expression.error().toString()
    QTest.qWait(500)
    layer=records()[0]["positiveLayers"][0]
    assert layer.get("textureEnabled") is True,layer
    textured=find(form,"creationStationPositiveTexture_base_"+layer["id"])
    assert textured.property("ready") and form.property("ready")
    assert sample(form,form.width()*.25,form.height()/2)==formBackground
    material_pixels=[sample(form,form.width()*x,form.height()*.5).name() for x in (.44,.46,.48,.5,.52,.54,.56)]
    assert any(v!=red for v in material_pixels),material_pixels
    assert records()[0]["negativeHoles"]==retained and records()[0]["appliedTexture"]==before
    expression=QQmlExpression(engine.rootContext(),draft,"setPositiveTextureEnabled(false,null)")
    value=expression.evaluate();assert not expression.hasError() and value[0] is True,(value,expression.error().toString())
    QTest.qWait(300)
    assert records()[0]["positiveLayers"][0]["textureEnabled"] is False
    assert sample(form).name()==red and sample(form,form.width()*.25,form.height()/2)==formBackground
    click(find(build,"creationStationTexturePreview_shape"))
    QTest.qWait(150)
    shapePreview=find(frame,"creationStationTextureGeometryShape_base")
    assert not shapePreview.property("masking")
    assert sample(shapePreview,shapePreview.width()*.25,shapePreview.height()/2)!=sample(shapePreview,1,1)
    assert records()[0]["negativeHoles"]==retained
    click(find(frame,"creationStationMode_surface"))
    specimen=find(frame,"creationStationCanvasSpecimen")
    click(find(frame,"creationStationCanvasMode_layers"))
    # Removing a positive fill must never remove or deselect the cutout.
    click(find(frame,"creationStationPositiveRemoveLayer"))
    QTest.qWait(200)
    assert not records()[0]["positiveLayers"]
    assert records()[0]["negativeHoles"]==retained
    assert records()[0]["selectedNegativeId"]==retained[0]["id"]
    assert sample(specimen,specimen.width()*.25,specimen.height()/2)==background
    click(find(frame,"creationStationPositiveAddLayer"))
    QTest.qWait(200)
    assert sample(specimen).name()==red
    click(find(frame,"creationStationCanvasMode_shape"))
    click(find(frame,"creationStationCanvasAddShape"))
    click(find(frame,"creationStationCanvasMode_holes"))
    negative=find(frame,"creationStationNegativeTools")
    assert not records()[1]["negativeHoles"]
    click(find(negative,"creationStationNegativeAddHole"))
    QTest.qWait(200)
    extra=find(frame,"creationStationCanvasSpecimen_shape-1")
    assert extra.property("ready") and sample(extra)==background
    assert records()[0]["negativeHoles"]==retained
    click(find(negative,"creationStationNegativeRemoveHole"))
    assert not records()[1]["negativeHoles"]
    click(find(negative,"creationStationNegativeShape_base"))
    assert records()[0]["negativeHoles"]==retained
    assert not draft.setNegativeParameter("width",0)
    click(find(negative,"creationStationNegativeRemoveHole"))
    QTest.qWait(150)
    assert sample(specimen,specimen.width()*.25,specimen.height()/2).name()==red
    print("PASS: true per-shape Negative alpha over Positive, Radius zero and positive, chamfer, ellipse, rotation, legacy normalization, Positive removal, Form alpha and Shape silhouette, relative move, independent shapes and all modes")
