#!/usr/bin/env python3
"""Actual shape-local frame width/ink, shared heading/divider and mask composition."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QColor,QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-format-native-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];window.resize(1340,650)
    window.setProperty("workshopHeight",500);window.setProperty("workshopWidth",1020)
    QTest.qWait(120)
    def visual_find(item,name):
        if item.objectName()==name:return item
        if isinstance(item,QQuickItem):
            for child in item.childItems():
                found=visual_find(child,name)
                if found is not None:return found
        return None
    def find(item,name):
        value=item.findChild(QObject,name)
        if value is None:value=visual_find(item,name)
        assert value is not None,name
        return value
    def click(item,x=None,y=None):
        point=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
        QTest.qWait(90)
    def value(item,key):
        v=item.property(key)
        return v.toVariant() if hasattr(v,"toVariant") else v
    def crop(item):
        p=item.mapToScene(QPointF(0,0))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(item.width()),int(item.height()))
    def pixel(item,x,y):
        p=item.mapToScene(QPointF(x,y))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    palette=find(frame,"creationStationPaletteDraft")
    assert palette.selectRole("red") and palette.editHsv(.12,.87,.96)
    ink=QColor(palette.colorFor("red")); palette_before=value(palette,"document")
    click(find(frame,"creationStationMode_surface"))
    draft=find(frame,"creationStationCanvasDraft")
    click(find(frame,"creationStationCanvasMode_format"))
    tools=find(frame,"creationStationCanvasFormatPane")
    specimen=find(frame,"creationStationCanvasSpecimen")
    base=find(frame,"creationStationCanvasFormatFrame_base")
    preview=find(frame,"creationStationCanvasPreviewArea")
    assert base.property("borderWidth")==1 and base.property("borderColor")==QColor("#DCF3FA")
    assert value(draft,"baseShape").get("format") is None
    initial_geometry=(specimen.width(),specimen.height(),specimen.property("radius"))
    original=crop(specimen)
    slider=find(tools,"creationStationFormatBorderWidth")
    click(slider,slider.width()*.76)
    record=value(draft,"baseShape")["format"]
    assert record["borderWidth"]>=6
    scale=preview.property("previewScale")
    assert abs(base.property("borderWidth")-max(1,record["borderWidth"]*scale))<.1
    red=find(tools,"creationStationFormatBorderColor_red");red.forceActiveFocus();QTest.qWait(50);click(red)
    record=value(draft,"baseShape")["format"]
    assert record["borderSwatchId"]=="red" and QColor(record["borderColor"])==ink
    assert base.property("borderColor")==ink and crop(specimen)!=original
    assert pixel(base,base.width()/2,2)==ink
    border_only=crop(specimen)
    click(find(tools,"creationStationFormatHeader_top"))
    title=find(frame,"creationStationFormatHeading_base")
    assert title.isVisible() and title.property("text")=="WIDGET //"
    assert title.property("color")==ink and title.property("font").pixelSize()==max(1,round(16*scale))
    assert title.property("ownerGlowActive")
    top_y=title.mapToScene(QPointF(0,0)).y()
    assert crop(specimen)!=border_only
    click(find(tools,"creationStationFormatDividerToggle"))
    divider=find(frame,"creationStationFormatDivider_base")
    assert divider.isVisible() and divider.property("color")==ink
    assert pixel(divider,divider.width()/2,divider.height()/2)==ink
    assert divider.mapToScene(QPointF(0,0)).y()>top_y+title.height()
    top_appearance=crop(specimen)
    bottom=find(tools,"creationStationFormatHeader_bottom")
    bottom.forceActiveFocus();QTest.keyClick(window,Qt.Key_Return);QTest.qWait(90)
    assert value(draft,"baseShape")["format"]["headerPlacement"]=="bottom"
    assert title.mapToScene(QPointF(0,0)).y()>top_y
    assert divider.mapToScene(QPointF(0,0)).y()<title.mapToScene(QPointF(0,0)).y()
    assert crop(specimen)!=top_appearance
    # Real detail controls keep geometry, draw distinct native pixels.
    click(find(tools,"creationStationFormatPage_Detail"))
    def choose_detail(name):
        control=find(tools,name)
        # Keyboard focus is the actual accessible path when a row is below
        # the viewport, not an injected draft setter.
        control.forceActiveFocus();QTest.qWait(60);click(control);QTest.qWait(140)
    size=find(tools,"creationStationFormat_headerSize");click(size,size.width()*.7)
    assert value(draft,"baseShape")["format"]["headerSize"]>16 and title.property("font").pixelSize()>max(1,round(16*scale))
    gap=find(tools,"creationStationFormat_headerGap");click(gap,gap.width()*.9)
    assert value(draft,"baseShape")["format"]["headerGap"]>6
    length=find(tools,"creationStationFormat_dividerLength");click(length,length.width()*.5)
    assert 10<=value(draft,"baseShape")["format"]["dividerLength"]<100
    assert divider.width()<base.width()*.7
    thickness=find(tools,"creationStationFormat_dividerThickness");click(thickness,thickness.width()*.7)
    assert value(draft,"baseShape")["format"]["dividerThickness"]>1
    appearances=[]
    for pattern in ["solid","dash","dot","wave","star","double","zigzag"]:
        choose_detail("creationStationFormatPattern_"+pattern)
        assert value(draft,"baseShape")["format"]["dividerPattern"]==pattern
        appearances.append(crop(specimen))
    assert all(appearances[i]!=appearances[j] for i in range(len(appearances)) for j in range(i))
    choose_detail("creationStationFormatPattern_dash")
    count=find(tools,"creationStationFormat_repeatCount");count.forceActiveFocus()
    before_count=value(draft,"baseShape")["format"]["repeatCount"];before=crop(specimen)
    QTest.keyClick(window,Qt.Key_Right);QTest.qWait(150)
    assert value(draft,"baseShape")["format"]["repeatCount"]==before_count+1 and crop(specimen)!=before
    mark=find(tools,"creationStationFormat_markSize");mark.forceActiveFocus()
    before=value(draft,"baseShape")["format"]["markSize"]
    QTest.keyClick(window,Qt.Key_Right);QTest.qWait(150)
    assert value(draft,"baseShape")["format"]["markSize"]==before+1
    ends=[]
    for endpoint in ["none","diamond","star","cap"]:
        choose_detail("creationStationFormatEndpoint_"+endpoint)
        assert value(draft,"baseShape")["format"]["endpoint"]==endpoint
        ends.append(crop(specimen))
    assert all(ends[i]!=ends[j] for i in range(len(ends)) for j in range(i))
    choose_detail("creationStationFormatDividerGlow")
    assert value(draft,"baseShape")["format"]["dividerGlow"] and crop(specimen)!=ends[-1]
    assert not tools.updateFormat({"repeatCount":25}) and not tools.updateFormat({"endpoint":"unknown"})
    click(find(tools,"creationStationFormatPage_Basic"))
    assert initial_geometry==(specimen.width(),specimen.height(),specimen.property("radius"))
    assert value(palette,"document")==palette_before
    assert not tools.updateFormat({"borderWidth":13}) and not tools.updateFormat({"headerPlacement":"unsupported"})
    # Positive/Negative stay shape-local and real masking owns the full frame.
    assert draft.addPositiveLayer("#314159")
    assert draft.addNegativeHole()
    layers=value(draft,"baseShape")["positiveLayers"]; holes=value(draft,"baseShape")["negativeHoles"]
    QTest.qWait(280)
    assert specimen.property("ready")
    masked_center=pixel(specimen,specimen.width()/2,specimen.height()/2)
    click(find(tools,"creationStationFormatHeader_top"));QTest.qWait(280)
    assert specimen.property("ready")
    assert pixel(specimen,specimen.width()/2,specimen.height()/2)==masked_center
    assert value(draft,"baseShape")["positiveLayers"]==layers and value(draft,"baseShape")["negativeHoles"]==holes
    retained=value(draft,"baseShape")["format"]
    # Independent second registered shape, selectable in Format itself.
    click(find(frame,"creationStationCanvasMode_shape"));click(find(frame,"creationStationCanvasAddShape"))
    click(find(frame,"creationStationCanvasMode_format"))
    tools=find(frame,"creationStationCanvasFormatPane")
    click(find(tools,"creationStationFormatShape_base"))
    assert draft.property("selectedShapeId")=="base" and value(draft,"selectedShape")["format"]==retained
    click(find(tools,"creationStationFormatShape_shape-1"))
    assert draft.property("selectedShapeId")=="shape-1" and value(draft,"selectedShape").get("format") is None
    click(find(tools,"creationStationFormatHeader_top"))
    slider=find(tools,"creationStationFormatBorderWidth");slider.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Left);QTest.qWait(90)
    extra=find(frame,"creationStationCanvasFormatFrame_shape-1")
    assert extra.property("borderWidth")==0 and find(frame,"creationStationFormatHeading_shape-1").isVisible(), (extra.property("borderWidth"),value(draft,"selectedShape"),find(frame,"creationStationFormatHeading_shape-1").isVisible())
    assert value(draft,"baseShape")["format"]==retained
    click(find(tools,"creationStationFormatReset"))
    assert value(draft,"selectedShape").get("format") is None and extra.property("borderWidth")==1
    assert draft.removeShape()
    assert draft.removeNegativeHole() and draft.removePositiveLayer()
    click(find(tools,"creationStationFormatReset"))
    assert value(draft,"baseShape").get("format") is None
    assert base.property("borderWidth")==1 and base.property("borderColor")==QColor("#DCF3FA")
    # Actual shared original look baseline still cyan/1px until explicit override.
    assert palette.resetSelectedSwatch()
    assert frame.loadOriginalLook()
    actual=find(frame,"creationStationCanvasLookSpecimen")
    assert actual.property("borderColor")==QColor("#55CFCA") and actual.property("borderWidth")==1
    tools=find(frame,"creationStationCanvasFormatPane")
    click(find(tools,"creationStationFormatHeader_top"))
    assert frame.property("lookSaveBlock")=="FORMAT OVERRIDES NOT IN LOOK SCHEMA"
    live_title=find(frame,"creationStationFormatHeading_base")
    assert live_title.isVisible() and live_title.property("color")==QColor("#55CFCA")
    slider=find(tools,"creationStationFormatBorderWidth");click(slider,slider.width()*.52)
    swatch=find(tools,"creationStationFormatBorderColor_red");swatch.forceActiveFocus();QTest.qWait(50);click(swatch)
    assert actual.property("borderColor")==QColor(palette.colorFor("red")) and actual.property("borderWidth")>1
    assert pixel(actual,actual.width()/2,1)==QColor(palette.colorFor("red"))
    click(find(tools,"creationStationFormatReset"))
    assert actual.property("borderColor")==QColor("#55CFCA") and actual.property("borderWidth")==1
    assert value(draft,"baseShape").get("format") is None and frame.property("lookSaveBlock")==""
    # Independent, exact v3 subheaders leave the main v2 appearance alone.
    assert draft.setDimension("height",300)
    click(find(tools,"creationStationFormatHeader_top"))
    click(find(tools,"creationStationFormatDividerToggle"))
    v2=value(draft,"baseShape")["format"]
    click(find(tools,"creationStationFormatPage_Subheaders"))
    subtools=find(tools,"creationStationCanvasSubheaderPane")
    before=crop(specimen)
    click(find(subtools,"creationStationFormatSubheaderAdd"))
    r=value(draft,"baseShape")["format"]
    assert r["version"]==3 and len(r["subheaders"])==1
    assert {k:v for k,v in r.items() if k not in ("version","subheaders")}=={k:v for k,v in v2.items() if k!="version"}
    def first_objects():
        obj=find(frame,"creationStationFormatSubheader_base_subheader-1")
        return obj,find(obj,"creationStationFormatSubheader_base_subheader-1_title")
    first,first_title=first_objects()
    assert first.isVisible() and first_title.property("text")=="SUBHEADER 1" and crop(specimen)!=before
    main=find(frame,"creationStationFormatHeading_base");rule=find(frame,"creationStationFormatDivider_base")
    main_y=main.mapToScene(QPointF(0,0)).y();rule_y=rule.mapToScene(QPointF(0,0)).y()
    assert first.mapToScene(QPointF(0,0)).y()>=rule_y+rule.height()
    edit=find(subtools,"creationStationFormatSubheaderTitle");click(edit)
    QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
    for key in (Qt.Key_D,Qt.Key_E,Qt.Key_T,Qt.Key_A,Qt.Key_I,Qt.Key_L):
        QTest.keyClick(window,key)
    entered=edit.property("text");assert entered.lower()=="detail",entered
    before=crop(specimen)
    QTest.keyClick(window,Qt.Key_Return);QTest.qWait(140)
    assert value(draft,"baseShape")["format"]["subheaders"][0]["title"]==entered
    first,first_title=first_objects()
    assert first_title.property("text")==entered and crop(specimen)!=before
    first_y=first.y()
    gap=find(subtools,"creationStationFormatSubheader_gap");click(gap,gap.width()*.7)
    first,first_title=first_objects()
    assert value(draft,"baseShape")["format"]["subheaders"][0]["gap"]>4 and first.y()>first_y
    size=find(subtools,"creationStationFormatSubheader_size")
    font_size=first_title.property("font").pixelSize();click(size,size.width()*.75)
    first,first_title=first_objects()
    assert first_title.property("font").pixelSize()>font_size
    click(find(subtools,"creationStationFormatSubheaderDivider"))
    first,first_title=first_objects()
    first_line=find(first,"creationStationFormatSubheader_base_subheader-1_divider")
    assert first_line.isVisible() and first_line.height()>0
    samples=[pixel(first_line,first_line.width()/2,y) for y in (-.5,0,.5,1)]
    assert first_line.property("color") in samples,([s.getRgb() for s in samples],first_line.property("color").getRgb(),first_line.height())
    assert main.mapToScene(QPointF(0,0)).y()==main_y and rule.mapToScene(QPointF(0,0)).y()==rule_y
    # The same real NegativeSurface masks subheader ink, not just the
    # underlying material. Put a disposable cut across the line midpoint.
    line_color=first_line.property("color")
    line_center=first_line.mapToScene(QPointF(first_line.width()/2,first_line.height()/2))
    origin=specimen.mapToScene(QPointF(0,0))
    assert draft.addPositiveLayer("#314159") and draft.addNegativeHole()
    assert draft.setNegativeParameter("centerY",round((line_center.y()-origin.y())/specimen.height()*1000))
    assert draft.setNegativeParameter("width",300) and draft.setNegativeParameter("height",200)
    QTest.qWait(260)
    assert specimen.property("ready")
    assert window.grabWindow().pixelColor(round(line_center.x()),round(line_center.y()))!=line_color
    assert draft.removeNegativeHole() and draft.removePositiveLayer()
    QTest.qWait(160)
    first_record=value(draft,"baseShape")["format"]["subheaders"][0]
    click(find(subtools,"creationStationFormatSubheaderAdd"))
    click(find(subtools,"creationStationFormatSubheaderPlacement_bottom"))
    first,first_title=first_objects()
    second=find(frame,"creationStationFormatSubheader_base_subheader-2")
    assert second.isVisible() and second.y()>first.y()+first.height()
    assert value(draft,"baseShape")["format"]["subheaders"][0]==first_record
    click(find(subtools,"creationStationFormatSubheaderSelect_subheader-1"))
    assert subtools.property("selectedId")=="subheader-1"
    assert not subtools.edit({"title":"\n"}) and not subtools.edit({"size":29})
    full=value(draft,"baseShape")["format"]
    # Form preview uses the same actual renderer with exact titles.
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    click(find(frame,"creationStationTexturePreview_form"))
    form=find(frame,"creationStationTextureGeometryPreview")
    form_title=find(form,"creationStationFormatSubheader_base_subheader-1_title")
    assert form_title.property("text")==entered and form_title.isVisible()
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"));click(find(frame,"creationStationCanvasAddShape"))
    click(find(frame,"creationStationCanvasMode_format"))
    tools=find(frame,"creationStationCanvasFormatPane")
    click(find(tools,"creationStationFormatPage_Subheaders"));subtools=find(tools,"creationStationCanvasSubheaderPane")
    assert len(value(subtools,"rows"))==0
    click(find(subtools,"creationStationFormatSubheaderAdd"))
    assert value(draft,"selectedShape")["format"]["subheaders"][0]["title"]=="SUBHEADER 1"
    assert value(draft,"baseShape")["format"]==full
    click(find(tools,"creationStationFormatShape_base"))
    assert value(subtools,"rows")==full["subheaders"]
    click(find(subtools,"creationStationFormatSubheaderSelect_subheader-2"));click(find(subtools,"creationStationFormatSubheaderRemove"))
    click(find(subtools,"creationStationFormatSubheaderRemove"))
    assert value(draft,"baseShape")["format"]==v2
    assert value(draft,"shapes")[1]["format"]["version"]==3
    alternate_id=value(draft,"shapes")[1]["id"]
    click(find(tools,"creationStationFormatShape_"+alternate_id))
    for _ in range(5):click(find(subtools,"creationStationFormatSubheaderAdd"))
    assert len(value(subtools,"rows"))==6
    assert not find(subtools,"creationStationFormatSubheaderAdd").property("enabled")
    assert not subtools.add() and not subtools.edit({"title":"🌟"*33})
    assert draft.setDimension("height",60) and draft.chooseCorners("ellipse")
    QTest.qWait(160)
    compact=value(draft,"selectedShape")["format"]
    assert sum(find(frame,"creationStationFormatSubheader_"+alternate_id+"_subheader-"+str(n)).isVisible() for n in range(1,7))<6
    assert draft.setDimension("height",300)
    QTest.qWait(160)
    assert value(draft,"selectedShape")["format"]==compact
    assert all(find(frame,"creationStationFormatSubheader_"+alternate_id+"_subheader-"+str(n)).isVisible() for n in range(1,7))
    print("PASS: subheader pointer Add/Select/Remove, native keyboard text, size/gap/placement/divider pixels, exact v2 return and independent shape/Form preview")
    # Independent vertical lines render alongside the existing horizontal rule.
    click(find(tools,"creationStationFormatShape_base"))
    click(find(tools,"creationStationFormatPage_Vertical"))
    vertical_tools=find(tools,"creationStationCanvasVerticalDividerPane")
    click(find(vertical_tools,"creationStationFormatVerticalAdd"))
    vertical=find(frame,"creationStationFormatVertical_base_vertical-1")
    horizontal=find(frame,"creationStationFormatDivider_base")
    assert horizontal.isVisible() and vertical.isVisible()
    record=value(draft,"baseShape")["format"]
    assert record["version"]==4 and len(record["verticalDividers"])==1
    assert {k:v for k,v in record.items() if k not in ("version","verticalDividers")}=={k:v for k,v in v2.items() if k!="version"}
    xslider=find(vertical_tools,"creationStationFormatVertical_position")
    xslider.forceActiveFocus();QTest.qWait(40);click(xslider,xslider.width()*.7)
    assert value(draft,"baseShape")["format"]["verticalDividers"][0]["position"]!=50
    color=find(vertical_tools,"creationStationFormatVerticalColor_red")
    color.forceActiveFocus();QTest.qWait(80);click(color)
    vertical_ink=QColor(palette.colorFor("red"))
    assert QColor(value(draft,"baseShape")["format"]["verticalDividers"][0]["color"])==vertical_ink
    # Thick, straight selected line provides an exact native pixel witness.
    slider=find(vertical_tools,"creationStationFormatVertical_dividerThickness")
    slider.forceActiveFocus();QTest.qWait(40);click(slider,slider.width()*.8)
    QTest.qWait(120)
    vertical=find(frame,"creationStationFormatVertical_base_vertical-1")
    mid=vertical.mapToScene(QPointF(vertical.width()/2,vertical.height()*.65))
    assert window.grabWindow().pixelColor(round(mid.x()),round(mid.y()))==vertical_ink
    add=find(vertical_tools,"creationStationFormatVerticalAdd");add.forceActiveFocus();QTest.qWait(50);click(add)
    assert len(value(draft,"baseShape")["format"]["verticalDividers"])==2
    second=find(frame,"creationStationFormatVertical_base_vertical-2")
    assert second.isVisible()
    click(find(vertical_tools,"creationStationFormatVerticalSelect_vertical-1"))
    # A true cutout removes the ink, not merely underlying surface.
    specimen=find(frame,"creationStationCanvasSpecimen")
    origin=specimen.mapToScene(QPointF(0,0))
    assert draft.addNegativeHole()
    assert draft.setNegativeParameter("centerX",round((mid.x()-origin.x())/specimen.width()*1000))
    assert draft.setNegativeParameter("centerY",round((mid.y()-origin.y())/specimen.height()*1000))
    assert draft.setNegativeParameter("width",250) and draft.setNegativeParameter("height",200)
    QTest.qWait(260)
    assert specimen.property("ready")
    assert window.grabWindow().pixelColor(round(mid.x()),round(mid.y()))!=vertical_ink
    # Form is the same renderer; selected Shape remains separate.
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    form_button=find(frame,"creationStationTexturePreview_form")
    if not form_button.property("selected"):click(form_button)
    form=find(frame,"creationStationTextureGeometryPreview")
    assert find(form,"creationStationFormatVertical_base_vertical-1").isVisible()
    assert find(form,"creationStationFormatDivider_base").isVisible()
    print("PASS: independent vertical lines, actual position/width/color pointer, simultaneous horizontal and vertical, negative alpha, Apply Form shared renderer")
    window.close()
print("PASS: actual Format border width/ink pixels, shared heading size/gap, seven distinct divider patterns, repeat size and count, four endpoints, native Prism glow, selected independent shapes, Positive/Negative composition, Original defaults and unsupported durable-save refusal")
