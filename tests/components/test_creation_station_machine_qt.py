#!/usr/bin/env python3
"""Native Machine subrail using the exact existing shared ModeButton family."""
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
with tempfile.TemporaryDirectory(prefix="creation-machine-") as temp:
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
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(70)
    def doc(state):
        value=state.property("document")
        return value.toVariant() if hasattr(value,"toVariant") else value

    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    palette=find(frame,"creationStationPalettePane")
    draft=find(frame,"creationStationPaletteDraft")
    click(find(palette,"creationStationSwatch_blue"))
    state=doc(draft)
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_effects"))
    assert not frame.selectMachineMode("action")
    click(find(frame,"creationStationMode_actions"))
    assert frame.property("selectedModeId")=="actions"
    rail=find(frame,"creationStationMachineSubModeRail")
    content=find(frame,"creationStationMachineModeContent")
    main=find(frame,"creationStationMainModeRail")
    assert rail.mapToScene(QPointF(0,0)).y()>main.mapToScene(QPointF(0,main.height())).y()
    assert content.mapToScene(QPointF(0,0)).y()>=main.mapToScene(QPointF(0,main.height())).y()+8
    assert abs(rail.mapToScene(QPointF(0,0)).y()-content.mapToScene(QPointF(0,content.height())).y()-8)<.1
    body=find(frame,"creationStationMachineBody")
    assert abs(rail.mapToScene(QPointF(0,rail.height())).y()-body.mapToScene(QPointF(0,body.height())).y())<.1
    buttons=[find(frame,"creationStationMachineMode_"+mode) for mode in ("universal","action","special","actuators")]
    assert [b.property("labelText") for b in buttons]==["Universal","Action","Special","Actuators"]
    assert all(b.height()==28 and b.property("labelFontSize")==10 and b.property("textOnly") and not b.property("bordered") for b in buttons)
    for left,right in zip(buttons,buttons[1:]):
        assert abs(right.mapToScene(QPointF(0,0)).x()-left.mapToScene(QPointF(left.width(),0)).x()-5)<.1
    assert content.property("modeId")=="universal" and buttons[0].property("selected")
    # Universal's own control square is independent from Machine navigation.
    window.resize(1340,900);window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740);QTest.qWait(160)
    universal=find(content,"creationStationUniversalPane")
    def u(name):return find(universal,"creationStationUniversal"+name)
    def scene_bounds(item):
        p=item.mapToScene(QPointF(0,0))
        return p.x(),p.y(),p.x()+item.width(),p.y()+item.height()
    def layout_witness():
        square=scene_bounds(u("ControlSquare"));ink=scene_bounds(u("PaletteRail"))
        dimension=scene_bounds(u("DimensionRail"));parts=scene_bounds(u("Parts"))
        states=scene_bounds(u("StateRail"));palbar=scene_bounds(u("PaletteScrollbar"))
        scroll=scene_bounds(u("Workspace"));outer=scene_bounds(u("WorkspaceScrollbar"))
        assert parts[3]<ink[1] and ink[3]<dimension[1] and dimension[3]<states[1]
        part_rail=scene_bounds(u("PartsRail"));part_bar=scene_bounds(u("PartsScrollbar"))
        assert part_bar[1]>=part_rail[3]+1
        # All available Parts share one horizontal row, even at narrow size.
        names=[entry["id"] for entry in universal.property("planes").toVariant()]
        part_rows=[scene_bounds(u("Plane_"+name)) for name in names]
        assert all(abs(row[1]-part_rows[0][1])<.1 and abs(row[3]-part_rows[0][3])<.1 for row in part_rows)
        assert all(abs(a[2]+4-b[0])<.1 for a,b in zip(part_rows,part_rows[1:]))
        assert abs(states[0]-square[0]-8)<.1 and abs(states[2]-square[2]+8)<.1 and abs(states[3]-square[3]+8)<.1
        assert palbar[1]>=ink[3]+1 and outer[0]>=scroll[2]+1
        row=[scene_bounds(u("State_"+name)) for name in ("idle","hover","press")]
        assert abs(row[0][0]-states[0])<.1 and abs(row[-1][2]-states[2])<.1
        assert all(abs(a[2]+4-b[0])<.1 for a,b in zip(row,row[1:]))
        assert all(u("Dimension_"+name).height()==28 and u("Dimension_"+name).property("labelFontSize")==20
            for name in ("minus","plus"))
        assert [u("Dimension_"+name).property("labelText") for name in ("minus","plus")]==["−","+"]
    layout_witness()
    close=u("CloseSpecimen");old=close.width()
    click(u("Dimension_plus"));assert close.width()==old+1
    click(u("Dimension_minus"));assert close.width()==old
    def choose_ink(name):
        item=u("Ink_"+name);item.forceActiveFocus();QTest.qWait(70);click(item)
    click(u("State_idle"));click(u("Plane_fill"));choose_ink("blue")
    assert close.property("fillColor")==QColor(draft.colorFor("blue"))
    click(u("State_hover"));click(u("Plane_border"));choose_ink("green")
    point=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    QTest.mouseMove(window,QPoint(round(point.x()),round(point.y())));QTest.qWait(100)
    assert close.property("authoredPaintState")=="hover" and close.property("activeBorderColor")==QColor(draft.colorFor("green"))
    click(u("State_press"));click(u("Plane_icon"));choose_ink("orange")
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())));QTest.qWait(90)
    assert close.property("authoredPaintState")=="press" and close.property("foregroundColor")==QColor(draft.colorFor("orange"))
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
    assert frame.property("universalStateDirty") and window.property("creationOpen")
    click(u("ResetStates"));assert not frame.property("universalStateDirty")
    # Narrow canvas: actual full-width states remain at content bottom and
    # both shared rail gutters remain disjoint from their clipped viewports.
    for width,height in ((860,420),(600,320),(440,320)):
        window.setProperty("workshopWidth",width);window.setProperty("workshopHeight",height);QTest.qWait(140)
        layout_witness()
        if width==600:
            ink=u("PaletteRail");bar=u("PaletteScrollbar");workspace=u("Workspace");outer=u("WorkspaceScrollbar")
            def wheel(item,delta):
                point=item.mapToScene(QPointF(item.width()/2,item.height()/2))
                event=QWheelEvent(point,point,QPoint(),QPoint(0,delta),Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False)
                QCoreApplication.sendEvent(window,event);QTest.qWait(140)
            part_rail=u("PartsRail");part_scroll=u("PartsScrollbar")
            assert part_scroll.property("scrollable")
            part_fill=u("Plane_fill");part_fill.forceActiveFocus();QTest.qWait(80)
            local=part_fill.mapToItem(workspace,QPointF(part_fill.width()/2,part_fill.height()/2))
            assert 0<=local.x()<=workspace.width() and 0<=local.y()<=workspace.height()
            old_part=part_rail.property("contentX");wheel(part_fill,-120)
            assert part_rail.property("contentX")>old_part+1
            # Focus reveals the actual last part; pointer click must still
            # select it in the narrow horizontal rail.
            last=u("Plane_glow");last.forceActiveFocus();QTest.qWait(70);click(last)
            assert universal.property("selectedPlane")=="glow"
            red=u("Ink_red");red.forceActiveFocus();QTest.qWait(70)
            assert 0<=red.mapToItem(ink,QPointF(red.width()/2,red.height()/2)).x()<=ink.width()
            local=red.mapToItem(workspace,QPointF(red.width()/2,red.height()/2))
            assert 0<=local.x()<=workspace.width() and 0<=local.y()<=workspace.height()
            old_y=workspace.property("contentY")
            old_x=ink.property("contentX");wheel(red,-120)
            assert ink.property("contentX")>old_x+1
            assert workspace.property("contentY")==old_y
            assert bar.property("scrollable") and outer.property("scrollable")
            # Actual track click makes the anchored bottom state rail reachable.
            point=outer.mapToScene(QPointF(outer.width()/2,outer.height()-3))
            QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())));QTest.qWait(150)
            assert workspace.property("contentY")>0
            state_box=scene_bounds(u("StateRail"));view_box=scene_bounds(workspace)
            assert state_box[1]>=view_box[1] and state_box[3]<=view_box[3]+1
            click(u("State_idle"));assert universal.property("selectedState")=="idle"
            # Five-part Mode family must remain equally reachable; no
            # row wrap or loss of the far right rim control.
            for _ in range(12):
                if workspace.property("contentY")<1:break
                wheel(outer,120)
            click(u("Family_mode"));QTest.qWait(70);layout_witness()
            assert len(universal.property("planes").toVariant())==5
            for name in ("fill","border","icon","glow","rim"):
                item=u("Plane_"+name);item.forceActiveFocus();QTest.qWait(70);click(item)
                assert universal.property("selectedPlane")==name
            click(u("Family_close"))
            assert universal.property("selectedFamily")=="close" and universal.property("selectedPlane")=="fill"
    # Scrollbar family is still real only, no meaningless colors/states.
    window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740);QTest.qWait(140)
    click(u("Family_scrollbar"))
    assert not u("StateRail").isVisible() and not u("PaletteRail").isVisible()
    for _ in range(7):click(u("Dimension_plus"))
    bar=u("ScrollBar");contents=u("ScrollContents")
    assert bar.property("barHandleWidth")==14
    assert scene_bounds(bar)[0]>=scene_bounds(contents)[2]+1
    old_y=contents.property("contentY")
    point=bar.mapToScene(QPointF(bar.width()/2,bar.height()-3))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())));QTest.qWait(120)
    assert contents.property("contentY")>old_y
    click(u("Dimension_minus"));assert bar.property("barHandleWidth")==13
    click(u("Reset"));assert bar.property("barHandleWidth")==7
    # Universal Trash is the actual shared DockButton visual, not the
    # filesystem owner. Its far-right selector must be reachable when narrow.
    window.setProperty("workshopWidth",600);window.setProperty("workshopHeight",320);QTest.qWait(140)
    family=u("Family_trash");family.forceActiveFocus();QTest.qWait(70)
    rail=u("FamilyRail")
    assert family.mapToItem(rail,QPointF(0,0)).x()>=-.1
    assert family.mapToItem(rail,QPointF(family.width(),0)).x()<=rail.width()+.1
    click(family)
    assert universal.property("selectedFamily")=="trash"
    layout_witness()
    window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740);QTest.qWait(140)
    trash=u("TrashSpecimen");glyph=u("TrashGlyph")
    assert trash.width()==trash.height()==50 and glyph.property("text")=="♻︎"
    assert trash.property("normalForegroundColor")==QColor(draft.colorFor("white"))
    assert trash.property("normalContentGlowColor")==QColor(draft.colorFor("omnitrix"))
    assert trash.property("normalDockGlowColor")==QColor(draft.colorFor("green"))
    assert trash.property("contentGlowSource")==glyph
    assert len(universal.property("planes").toVariant())==5
    click(u("Dimension_plus"));assert trash.width()==trash.height()==51
    click(u("Reset"));assert trash.width()==50
    click(u("State_idle"));click(u("Plane_fill"));choose_ink("blue")
    assert trash.property("color")==QColor(draft.colorFor("blue"))
    click(u("State_hover"));click(u("Plane_border"));choose_ink("cyan")
    point=trash.mapToScene(QPointF(trash.width()/2,trash.height()/2))
    QTest.mouseMove(window,QPoint(round(point.x()),round(point.y())));QTest.qWait(100)
    assert trash.property("hovered") and trash.property("activeBorderColor")==QColor(draft.colorFor("cyan"))
    click(u("State_press"));click(u("Plane_icon"));choose_ink("orange")
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())));QTest.qWait(90)
    assert trash.property("pressed") and glyph.property("color")==QColor(draft.colorFor("orange"))
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
    QTest.qWait(100)
    assert trash.property("open") and universal.property("trashRequests")==1 and window.property("creationOpen")
    assert trash.property("color")==QColor(draft.colorFor("yellow"))
    assert glyph.property("color")==trash.property("contentGlowColor")==trash.property("dockGlowColor")==QColor(draft.colorFor("magenta"))
    click(trash);assert not trash.property("open") and universal.property("trashRequests")==2
    click(u("ResetStates"));assert not frame.property("universalStateDirty")
    click(u("Family_close"))
    window.resize(1340,380);window.setProperty("workshopWidth",860);window.setProperty("workshopHeight",240);QTest.qWait(160)
    print("PASS: Universal Parts-first/color-below/bottom-state geometry, real larger +/- and pointer idle/hover/press paint, four sizes, nested/outer rail actual scroll and maximum handle gutter")
    for i,mode in enumerate(("universal","action","special","actuators")):
        click(buttons[i])
        assert content.property("modeId")==mode
        assert [b.property("selected") for b in buttons]==[i==j for j in range(4)]
        if mode=="universal":
            specimen=visual_find(content,"creationStationUniversalPane")
            assert specimen is not None and specimen.isVisible()
            assert visual_find(specimen,"creationStationUniversalCloseSpecimen") is not None
        else:
            assert visual_find(content,"creationStationUniversalPane") is None
    buttons[1].forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert content.property("modeId")=="action"
    assert not frame.selectMachineMode("invalid")
    assert content.property("modeId")=="action"
    click(find(frame,"creationStationMode_textures"))
    assert frame.findChild(QObject,"creationStationMachineSubModeRail") is None
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    click(find(frame,"creationStationMode_palette"))
    assert doc(draft)==state and draft.property("selectedRole")=="blue"
    for mode in ("surface","saved"):
        click(find(frame,"creationStationMode_"+mode))
        assert frame.findChild(QObject,"creationStationMachineSubModeRail") is None
    click(find(frame,"creationStationMode_actions"))
    assert find(frame,"creationStationMachineModeContent").property("modeId")=="action"
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationMachineSubModeRail") is None
    assert not music.selectMachineMode("action")
    assert window.property("creationOpen")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen") and window.property("musicOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert find(frame,"creationStationMachineModeContent").property("modeId")=="action"
    assert doc(draft)==state
    window.close()
print("PASS: Machine shared compact Universal/Action/Special/Actuators navigation, native pointer/keyboard, independent selections, Universal specimen only, Palette and Magick preserved, Music blank, close/Escape")
