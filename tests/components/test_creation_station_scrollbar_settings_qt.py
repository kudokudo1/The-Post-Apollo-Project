#!/usr/bin/env python3
"""Native Universal scrollbar settings: actual shared rail/handle geometry, paint and input."""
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
with tempfile.TemporaryDirectory(prefix="creation-material-lab-") as temp:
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
    window.resize(1340,900);window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740)
    QTest.qWait(140)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"));click(find(frame,"creationStationMode_actions"))
    pane=find(frame,"creationStationUniversalPane")
    palette_draft=find(frame,"creationStationPaletteDraft")
    def u(name):return find(pane,"creationStationUniversal"+name)
    def s(name):return find(pane,"creationStationScrollbar"+name)
    click(u("Family_scrollbar"))
    bar=u("ScrollBar");contents=u("ScrollContents");control=s("Controls")
    def reveal(item):
        # Scroll the real containing pane only through its own thumb/key
        # interface if required. All specific settings use actual pointers.
        workspace=u("Workspace")
        p=item.mapToItem(workspace,QPointF(0,item.height()/2))
        if p.y()<0 or p.y()>workspace.height():
            outer=u("WorkspaceScrollbar")
            for _ in range(16):
                if 0<=item.mapToItem(workspace,QPointF(0,item.height()/2)).y()<=workspace.height():break
                wheel(outer,-120 if p.y()>workspace.height() else 120)
        assert 0<=item.mapToItem(workspace,QPointF(0,item.height()/2)).y()<=workspace.height(),item.objectName()
        return item
    def wheel(item,delta):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        event=QWheelEvent(p,p,QPoint(),QPoint(0,delta),Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False)
        QCoreApplication.sendEvent(window,event);QTest.qWait(120)
    def setting(name):
        item=reveal(s(name));click(item)
    def page(name):
        setting("Page_"+name)
    def end_slider(name,high=True):
        item=reveal(s("Slider_"+name))
        click(item,item.width()-2 if high else 2,item.height()/2)
    def ink(role):
        item=s("Ink_"+role);item.forceActiveFocus();QTest.qWait(90);reveal(item)
        pal=s("Palette")
        assert item.mapToItem(pal,QPointF(0,0)).x()>=-.1 and item.mapToItem(pal,QPointF(item.width(),0)).x()<=pal.width()+.1
        click(item)
    def sample(item):
        p=item.mapToScene(QPointF(0,0))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(item.width()),int(item.height()))
    def rail_face():
        return next(item for item in bar.childItems() if item.metaObject().className().startswith("QQuickRectangle") and abs(item.width()-bar.property("railWidth"))<.1)
    def handle():
        return next(item for item in bar.childItems() if "QQuickLoader" in item.metaObject().className())
    base=sample(bar)
    assert bar.property("railWidth")==3 and bar.property("barHandleWidth")==7
    assert s("Page_rail").property("selected")
    end_slider("railWidth")
    assert bar.property("railWidth")==14 and bar.property("crossExtent")>=17
    assert rail_face().width()==14
    end_slider("railRadius");assert rail_face().property("radius")==8
    ink("green");assert bar.property("railColor")==QColor(palette_draft.colorFor("green"))
    assert bar.property("handleColor")==QColor(palette_draft.colorFor("magenta"))
    assert sample(bar)!=base
    setting("ColorPlane_railBorderColor");ink("white")
    end_slider("railBorderWidth")
    assert bar.property("railBorderWidth")==3 and bar.property("railBorderColor")==QColor(palette_draft.colorFor("white")),(bar.property("railBorderWidth"),bar.property("railBorderColor"),palette_draft.colorFor("white"),control.property("plane"),pane.property("stateDraft").toVariant())
    page("handle");ink("orange")
    assert bar.property("handleColor")==QColor(palette_draft.colorFor("orange"))
    assert bar.property("railColor")==QColor(palette_draft.colorFor("green"))
    end_slider("barHandleRadius",False);assert bar.property("barHandleRadius")==0
    end_slider("minimumHandleHeight");assert bar.property("minimumHandleHeight")==90
    assert handle().height()>=90
    # Real bar and star are separate existing scene-graph renderers.
    prior=sample(bar)
    setting("Choice_handleStyle_star")
    assert bar.property("starStyle")
    end_slider("starHandleSize");assert bar.property("starHandleSize")==30
    assert handle().width()==handle().height()==30
    assert sample(bar)!=prior
    # Every new contour uses the same native thumb travel/hit allocation.
    measured={}
    for shape in ("circle","ellipse","radius","chamfer","polygon","star"):
        setting("Choice_handleStyle_"+shape)
        assert bar.property("handleStyle")==shape
        if shape=="radius":
            end_slider("handleCornerRadius")
            assert bar.property("handleCornerRadius")==15
        if shape=="chamfer":
            end_slider("handleChamfer")
            assert bar.property("handleChamfer")==15
        if shape=="polygon":
            end_slider("handlePolygonSides",False)
            assert bar.property("handlePolygonSides")==3
        if shape=="star":
            end_slider("handleStarPoints",False)
            assert bar.property("handleStarPoints")==3
            setting("Toggle_handleStarCurved")
            assert bar.property("handleStarCurved")
        bar.forceActiveFocus();QTest.keyClick(window,Qt.Key_Home);QTest.qWait(70)
        measured[shape]=sample(handle())
        click(bar,bar.width()/2,bar.height()-1)
        assert abs(contents.property("contentY")-bar.property("contentEnd"))<1
        click(bar,bar.width()/2,1)
        assert abs(contents.property("contentY")-bar.property("contentStart"))<1
        assert bar.mapToScene(QPointF(0,0)).x()>contents.mapToScene(QPointF(contents.width(),0)).x()
    assert measured["circle"]!=measured["polygon"] and measured["ellipse"]!=measured["chamfer"]
    setting("Choice_handleStyle_bar")
    end_slider("minimumHandleHeight",False)
    cap=reveal(s("Slider_maximumBarHandleHeight"))
    click(cap,cap.width()*.20,cap.height()/2)
    assert 15<=bar.property("maximumBarHandleHeight")<=35
    assert handle().height()<=bar.property("maximumBarHandleHeight")+.1
    end_slider("maximumBarHandleHeight",False)
    assert bar.property("minimumHandleHeight")==8 and bar.property("maximumBarHandleHeight")==0
    page("rules")
    initial_length=bar.property("trackLength")
    end_slider("boxTopInset");end_slider("boxBottomInset")
    assert bar.property("boxTopInset")==40 and bar.property("boxBottomInset")==40
    assert bar.property("trackLength")<initial_length-50
    # Content endpoints are owned by the actual Flickable, not guessed.
    bar.forceActiveFocus();QTest.keyClick(window,Qt.Key_Home);QTest.qWait(70)
    assert abs(contents.property("contentY")-bar.property("contentStart"))<.1
    setting("Choice_trackClickMode_page")
    click(bar,bar.width()/2,bar.height()-3)
    assert abs(contents.property("contentY")-min(contents.height(),bar.property("contentEnd")))<1
    setting("Choice_trackClickMode_jump")
    click(bar,bar.width()/2,bar.height()-3)
    assert abs(contents.property("contentY")-bar.property("contentEnd"))<.1
    click(bar,bar.width()/2,1)
    assert abs(contents.property("contentY")-bar.property("contentStart"))<.1
    setting("Toggle_clickToJump");assert not bar.property("clickToJump")
    click(bar,bar.width()/2,bar.height()-3)
    assert contents.property("contentY")==0
    setting("Toggle_clickToJump")
    setting("Toggle_preserveDragOffset");assert bar.property("preserveDragOffset")
    # Drag the first 3 pixels of the actual native handle rather than its
    # center: preserved drag offset maps the intended +25px handle travel.
    p=bar.mapToScene(QPointF(bar.width()/2,3))
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.mouseMove(window,QPoint(round(p.x()),round(p.y()+25)),80)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y()+25)))
    QTest.qWait(130)
    assert abs(handle().y()-25)<2
    page("feel")
    setting("Toggle_useSystemScrollSensitivity")
    end_slider("wheelStep");assert bar.property("wheelStep")==120 and not bar.property("useSystemScrollSensitivity")
    bar.forceActiveFocus();QTest.keyClick(window,Qt.Key_Home);QTest.qWait(70)
    wheel(bar,-120);assert abs(contents.property("contentY")-120)<.1
    setting("Toggle_reverseWheelDirection")
    wheel(bar,-120);assert contents.property("contentY")==0
    setting("Choice_interactionStyle_distinct")
    end_slider("pressedHandleScale");assert abs(bar.property("pressedHandleScale")-1.25)<.001
    ink("cyan")
    p=bar.mapToScene(QPointF(bar.width()/2,handle().height()/2))
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    QTest.qWait(70)
    assert abs(handle().scale()-1.25)<.001 and bar.property("effectiveHandleColor")==QColor(palette_draft.colorFor("cyan"))
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    assert abs(handle().scale()-1)<.001
    page("rules")
    setting("Toggle_wheelEnabled")
    before=contents.property("contentY")
    wheel(bar,120);assert contents.property("contentY")==before
    setting("Toggle_interactive")
    assert not bar.property("interactive");click(bar,bar.width()/2,bar.height()-3)
    assert contents.property("contentY")==before
    setting("Toggle_interactive")
    setting("Toggle_keyboardEnabled")
    bar.forceActiveFocus();QTest.keyClick(window,Qt.Key_End);QTest.qWait(80)
    assert contents.property("contentY")==before
    assert frame.property("universalStateDirty") and not pane.setScrollbarParameter("injectCode","Qt.quit()")
    # At compact width the actual specimen gutter follows the larger rail,
    # while the editor scrolls independently of the specimen.
    window.setProperty("workshopWidth",600);window.setProperty("workshopHeight",320);QTest.qWait(130)
    assert bar.mapToScene(QPointF(0,0)).x()>contents.mapToScene(QPointF(contents.width(),0)).x()
    assert u("WorkspaceScrollbar").property("scrollable")
    # Session state survives leaving/reentering Universal, no global Apply.
    click(find(frame,"creationStationMachineMode_action"));click(find(frame,"creationStationMachineMode_universal"))
    pane=find(frame,"creationStationUniversalPane")
    window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740);QTest.qWait(140)
    click(u("Family_scrollbar"));bar=u("ScrollBar")
    assert bar.property("railWidth")==14 and bar.property("reverseWheelDirection")
    click(reveal(s("ResetSettings")))
    assert not frame.property("universalStateDirty")
    assert bar.property("railWidth")==3 and bar.property("handleStyle")=="bar" and bar.property("boxTopInset")==2
    print("PASS: actual independent rail and handle paint/shapes, native endpoint jump/page/drag/offset, wheel sensitivity/reverse/disable, pressed handle scale/color, keyboard and interaction gating, compact gutters and session reset")
