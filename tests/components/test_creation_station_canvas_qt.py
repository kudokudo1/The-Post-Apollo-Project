#!/usr/bin/env python3
"""Native Canvas subrail using the exact existing shared ModeButton family."""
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
    draft=find(frame,"creationStationPaletteDraft")
    click(find(frame,"creationStationSwatch_blue"))
    click(find(frame,"creationStationPickerShape_star"))
    state=doc(draft)
    click(find(frame,"creationStationMode_actions"))
    click(find(frame,"creationStationMachineMode_special"))
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_effects"))
    click(find(frame,"creationStationMode_saved"))
    click(find(frame,"creationStationLibraryMode_archive"))
    assert not frame.selectCanvasMode("format")
    click(find(frame,"creationStationMode_surface"))
    assert frame.property("selectedModeId")=="surface"
    rail=find(frame,"creationStationCanvasSubModeRail")
    content=find(frame,"creationStationCanvasModeContent")
    main=find(frame,"creationStationMainModeRail")
    body=find(frame,"creationStationCanvasBody")
    assert content.mapToScene(QPointF(0,0)).y()>=main.mapToScene(QPointF(0,main.height())).y()+8
    assert abs(rail.mapToScene(QPointF(0,0)).y()-content.mapToScene(QPointF(0,content.height())).y()-8)<.1
    assert abs(rail.mapToScene(QPointF(0,rail.height())).y()-body.mapToScene(QPointF(0,body.height())).y())<.1
    buttons=[find(frame,"creationStationCanvasMode_"+mode) for mode in ("shape","layers","holes","format")]
    assert [b.property("labelText") for b in buttons]==["Shape","Positive","Negative","Format"]
    assert all(b.height()==28 and b.property("labelFontSize")==10 and b.property("textOnly") and not b.property("bordered") for b in buttons)
    for left,right in zip(buttons,buttons[1:]):
        assert abs(right.mapToScene(QPointF(0,0)).x()-left.mapToScene(QPointF(left.width(),0)).x()-5)<.1
    assert content.property("modeId")=="shape" and buttons[0].property("selected")
    canvas_draft=find(frame,"creationStationCanvasDraft")
    pane=find(content,"creationStationCanvasPane")
    specimen=find(pane,"creationStationCanvasSpecimen")
    preview=find(pane,"creationStationCanvasPreviewArea")
    assert (canvas_draft.property("logicalWidth"),canvas_draft.property("logicalHeight"),canvas_draft.property("cornerRadius"))==(320,180,0)
    assert specimen.property("radius")==0
    assert find(pane,"creationStationCanvasShapeTools")
    def corner_pixel():
        p=specimen.mapToScene(QPointF(0,2))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    square=corner_pixel()
    radius_button=find(pane,"creationStationCanvasCorner_rounded")
    chamfer_button=find(pane,"creationStationCanvasCorner_chamfered")
    assert radius_button.property("labelText")=="Radius" and radius_button.property("selected")
    assert chamfer_button.property("labelText")=="Chamfered" and not chamfer_button.property("selected")
    assert visual_find(pane,"creationStationCanvasCorner_square") is None
    click(radius_button)
    assert canvas_draft.property("cornerRadius")==0,"selected Radius must not change square geometry"
    radius_slider=find(pane,"creationStationCanvasSlider_radius")
    click(radius_slider,radius_slider.width()*.28,radius_slider.height()/2)
    assert canvas_draft.property("cornerRadius")>0 and specimen.property("radius")>0
    rounded=corner_pixel()
    assert max(abs(a-b) for a,b in zip(square.getRgb()[:3],rounded.getRgb()[:3]))>35,(square.getRgb(),rounded.getRgb())
    for kind,fraction in (("width",.78),("height",.63),("radius",.55)):
        slider=find(pane,"creationStationCanvasSlider_"+kind)
        click(slider,slider.width()*fraction,slider.height()/2)
    geometry=tuple(canvas_draft.property(key) for key in ("logicalWidth","logicalHeight","cornerRadius"))
    assert geometry[0]>400 and geometry[1]>230 and geometry[2]>24,geometry
    scale=preview.property("previewScale")
    assert abs(specimen.width()-geometry[0]*scale)<.1
    assert abs(specimen.height()-geometry[1]*scale)<.1
    assert abs(specimen.property("radius")-geometry[2]*scale)<.1
    assert not canvas_draft.setDimension("width",-1) and not canvas_draft.setRadius(999)
    rounded_radius=geometry[2]
    click(find(pane,"creationStationCanvasCorner_chamfered"))
    assert canvas_draft.property("cornerMode")=="chamfered"
    assert canvas_draft.property("cornerRadius")==0 and canvas_draft.property("chamferCut")==24
    cut_slider=find(pane,"creationStationCanvasSlider_cut")
    click(cut_slider,cut_slider.width()*.65,cut_slider.height()/2)
    cut=canvas_draft.property("chamferCut")
    assert cut>24 and canvas_draft.property("logicalWidth")==geometry[0] and canvas_draft.property("logicalHeight")==geometry[1]
    assert specimen.property("chamfered") and abs(specimen.property("effectiveChamferCut")-cut*preview.property("previewScale"))<.1
    # A true diagonal outline with a transparent cut corner. Sample all four
    # diagonal midpoints, not a simulated overlay on an opaque rectangle.
    shot=window.grabWindow()
    wx,hy=specimen.width(),specimen.height()
    k=specimen.property("effectiveChamferCut")
    origin=specimen.mapToScene(QPointF(0,0))
    def pixel(x,y):return shot.pixelColor(round(origin.x()+x),round(origin.y()+y))
    def brightness(color):return sum(color.getRgb()[:3])
    for dx,dy in ((1,1),(-1,1),(1,-1),(-1,-1)):
        cx=0 if dx>0 else wx-1;cy=0 if dy>0 else hy-1
        corner_pixel_value=pixel(cx+dx*2,cy+dy*2)
        backdrop=pixel(cx-dx*2,cy-dy*2)
        assert max(abs(a-b) for a,b in zip(corner_pixel_value.getRgb()[:3],backdrop.getRgb()[:3]))<=3,(corner_pixel_value.getRgb(),backdrop.getRgb())
        outside=brightness(corner_pixel_value)
        diagonal=max(brightness(pixel(cx+dx*(k/2+i),cy+dy*(k/2+j))) for i in (-1,0,1) for j in (-1,0,1))
        assert diagonal>outside+150,(dx,dy,outside,diagonal,k)
    # Geometry remains separable and cut uses the same logical units.
    width_slider=find(pane,"creationStationCanvasSlider_width")
    click(width_slider,width_slider.width()*.56,width_slider.height()/2)
    assert canvas_draft.property("logicalWidth")!=geometry[0]
    assert canvas_draft.property("logicalHeight")==geometry[1] and canvas_draft.property("chamferCut")==cut
    assert canvas_draft.setDimension("height",60)
    assert canvas_draft.property("chamferCut")<=30 and canvas_draft.property("maxRadius")==30
    assert not canvas_draft.setChamfer(31)
    assert canvas_draft.setDimension("height",geometry[1])
    click(find(pane,"creationStationCanvasCorner_rounded"))
    assert canvas_draft.property("chamferCut")==0 and canvas_draft.property("cornerRadius")==min(30,rounded_radius)
    radius_slider=find(pane,"creationStationCanvasSlider_radius")
    click(radius_slider,2,radius_slider.height()/2)
    assert not specimen.property("chamfered") and specimen.property("radius")==0
    assert radius_button.property("selected") and canvas_draft.property("cornerMode")=="square"
    click(find(pane,"creationStationCanvasCorner_chamfered"))
    assert specimen.property("chamfered") and canvas_draft.property("chamferCut")==min(30,cut)
    geometry=tuple(canvas_draft.property(key) for key in ("logicalWidth","logicalHeight","cornerRadius","chamferCut"))
    for i,mode in enumerate(("shape","layers","holes","format")):
        click(buttons[i])
        assert content.property("modeId")==mode
        assert [b.property("selected") for b in buttons]==[i==j for j in range(4)]
        assert find(content,"creationStationCanvasSpecimen")==specimen
        assert tuple(canvas_draft.property(key) for key in ("logicalWidth","logicalHeight","cornerRadius","chamferCut"))==geometry
        assert (pane.findChild(QObject,"creationStationCanvasShapeTools") is not None)==(mode=="shape")
    buttons[1].forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert content.property("modeId")=="layers"
    assert not frame.selectCanvasMode("invalid")
    click(find(frame,"creationStationMode_textures"))
    assert frame.findChild(QObject,"creationStationCanvasSubModeRail") is None
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    click(find(frame,"creationStationMode_actions"))
    assert find(frame,"creationStationMachineModeContent").property("modeId")=="special"
    click(find(frame,"creationStationMode_saved"))
    assert find(frame,"creationStationLibraryModeContent").property("modeId")=="archive"
    click(find(frame,"creationStationMode_palette"))
    assert doc(draft)==state and draft.property("selectedRole")=="blue"
    assert draft.property("pickerShape")=="star"
    click(find(frame,"creationStationMode_surface"))
    assert find(frame,"creationStationCanvasModeContent").property("modeId")=="layers"
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationCanvasSubModeRail") is None
    assert not music.selectCanvasMode("format")
    assert music.findChild(QObject,"creationStationCanvasDraft") is None
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen") and window.property("musicOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert find(frame,"creationStationCanvasModeContent").property("modeId")=="layers"
    assert tuple(canvas_draft.property(key) for key in ("logicalWidth","logicalHeight","cornerRadius","chamferCut"))==geometry
    assert doc(draft)==state
    window.close()
print("PASS: Canvas Shape/Positive/Negative/Format native bottom navigation, shared native SurfaceFrame specimen, actual shape sliders, rounded and chamfer diagonal corner pixels, preserved draft, all other modes and Star preserved, Music blank, close/Escape")
