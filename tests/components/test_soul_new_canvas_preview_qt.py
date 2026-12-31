"""Actual New Canvas adaptive settings and seeded guide preview."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as t:
    q=Path(t)/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property var command;property bool stdinEnabled:false;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw new Error('Unexpected process');function write(s){throw 'no process'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    place=Path(t)/"qs/services/location";place.mkdir(parents=True)
    (place/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (place/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(t)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_new_canvas_defaults_harness.qml").resolve())))
    win=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        pending=[win.contentItem()]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        raise AssertionError(name)
    def click(name):
        i=find(name);assert i.isVisible(),name
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        QTest.mouseClick(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p);QTest.qWait(100)
    d=find("soulCanvasNewDialog");before=win.property("boardCount")
    preview=find("soulNewCanvasPreview")
    sheet=find("soulNewCanvasPreviewSheet");frame=find("soulNewCanvasPreviewSquare")
    form=find("soulNewCanvasFormHost")
    assert d.property("sideBySide") and frame.width()==frame.height()
    assert preview.mapToItem(d,QPointF(0,0)).x()>=form.x()+form.width()
    def resolution_label():
        label=find("soulNewResolutionLabel");dpi=find("soulNewDpi");preset=find("soulNewDpiPreset")
        assert label.property("text")=="RESOLUTION (DPI)" and label.property("contentWidth")<=label.width()+.1
        row=label.parentItem()
        for item in (label,preset,dpi.parentItem()) if dpi.isVisible() else (label,preset):
            pos=item.mapToItem(row,QPointF(0,0))
            assert pos.x()>=0 and pos.x()+item.width()<=row.width()+.1
        lp=label.mapToItem(row,QPointF(label.width(),0));ip=preset.mapToItem(row,QPointF(0,0))
        assert ip.y()>lp.y() or ip.x()>=lp.x()+2
    resolution_label()
    assert not find("soulNewDpi").isVisible()
    def choose_dpi(index):
        click("soulNewDpiPreset")
        QTest.keyClick(win,Qt.Key_Home)
        for _ in range(index):QTest.keyClick(win,Qt.Key_Down)
        QTest.qWait(100);click("soulNewDpiPresetOption_"+str(index))
    choose_dpi(3);assert d.property("dpi")==300 and not find("soulNewDpi").isVisible()
    choose_dpi(5);assert d.property("dpiCustom") and find("soulNewDpi").isVisible()
    def edit_dpi(value):
        click("soulNewDpi")
        QTest.keyClick(win,Qt.Key_A,Qt.ControlModifier)
        for digit in str(value):QTest.keyClick(win,Qt.Key(ord(digit)))
        QTest.keyClick(win,Qt.Key_Return);QTest.qWait(100)
    edit_dpi(300);assert d.property("dpi")==300 and d.property("dpiCustom")
    edit_dpi(333);assert d.property("dpi")==333 and find("soulNewDpiPreset").property("currentIndex")==5
    choose_dpi(1);assert d.property("dpi")==96 and not find("soulNewDpi").isVisible()
    choose_dpi(5);assert d.property("dpi")==333 and find("soulNewDpi").isVisible()
    for width in (430,320,220):
        win.resize(width,820);QTest.qWait(100);resolution_label()
    win.resize(620,820);QTest.qWait(100)
    choose_dpi(3);assert d.property("dpi")==300 and not find("soulNewDpi").isVisible()
    assert d.setDpi(300) and d.applyPreset(1)
    d.setProperty("guideOpacity",100)
    QTest.qWait(300)
    assert abs(sheet.width()/sheet.height()-2480/3508)<.001
    assert preview.property("seed")==d.property("previewSeed")
    def image(item):
        result=item.grabToImage();QTest.qWait(150);im=result.image();assert not im.isNull();return im
    guide=find("soulNewCanvasPreviewGuide")
    im=image(guide)
    assert im.pixelColor(im.width()//2,im.height()//2)==QColor("#686868")
    d.setProperty("guideOpacity",40);find("soulNewSkyGuide").setProperty("mode","checker")
    QTest.qWait(300)
    assert preview.property("guide").toVariant()["mode"]=="checker"
    im=image(guide);assert len({im.pixelColor(x,y).rgba() for y in range(im.height()) for x in range(im.width())})>1
    d.setProperty("paperEnabled",True);d.setProperty("paperColor","#123456");QTest.qWait(100)
    paper=find("soulNewCanvasPreviewPaper");assert paper.isVisible() and not guide.isVisible()
    im=image(paper);assert im.pixelColor(im.width()//2,im.height()//2)==QColor("#123456")
    # No native observer/sample starts when paper covers the guide; no fake
    # Astro positions in the local unavailable-owner fixture.
    assert not find("soulNewCanvasPreviewAstro").property("sampling")
    for width in (430,320,220):
        win.resize(width,820);QTest.qWait(100)
        assert d.property("sideBySide")== (width>=360)
        resolution_label()
        if width<360:
            assert preview.parentItem() is find("soulNewCanvasCompactPreviewHost")
        assert sheet.width()<=frame.width() and sheet.height()<=frame.height()
        assert frame.width()==frame.height()
        assert win.property("boardCount")==before
    # Explicit CPU source unavailable in this inert local fixture: no fake
    # pattern and no sampling subprocess.
    d.setProperty("paperEnabled",False)
    win.resize(620,820);QTest.qWait(100)
    click("soulNewSkyGuideMode_fixed")
    click("soulNewSkyGuideObserver_cpu")
    QTest.qWait(300)
    assert preview.property("guide")==False and not guide.isVisible()
    assert find("soulNewCanvasPreviewStatus").property("text")=="OBSERVER UNAVAILABLE"
    assert not find("soulNewCanvasPreviewAstro").property("sampling")
    # Restore valid guide, then operate the real tactile control (not its bound property).
    click("soulNewSkyGuideMode_checker")
    QTest.qWait(300)
    assert preview.property("guide").toVariant()["mode"]=="checker"
    switch=find("soulNewRecordTimelapse")
    assert switch.property("available") and not switch.property("topActive")
    def rocker(top):
        view=find("soulNewCanvasViewport")
        view.setProperty("contentY",max(0,view.property("contentHeight")-view.height()))
        QTest.qWait(100)
        p=switch.mapToScene(QPointF(switch.width()/2,switch.height()*(.25 if top else .75))).toPoint()
        QTest.mouseClick(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p);QTest.qWait(100)
    rocker(True);assert switch.property("topActive") and d.property("recordTimelapse")
    rocker(False);assert not switch.property("topActive")
    rocker(True);assert switch.property("topActive")
    seed=d.property("previewSeed")
    click("soulNewOkay")
    assert win.property("boardCount")==before+1
    board=win.property("selectedBoard").toVariant()
    assert board["skySeed"]==seed and board["skyGuide"]["mode"]=="checker"
    assert board["timelapse"]["enabled"] and len(board["timelapse"]["frames"])==1
    win.setProperty("opened",True);QTest.qWait(300)
    d=find("soulCanvasNewDialog");switch=find("soulNewRecordTimelapse")
    assert not switch.property("topActive") and not d.property("recordTimelapse")
    seed=d.property("previewSeed");click("soulNewOkay")
    board=win.property("selectedBoard").toVariant()
    assert win.property("boardCount")==before+2 and board["skySeed"]==seed and "timelapse" not in board
    print("PASS: actual wide/compact preview pixels, exact created seed/guide, tactile ON/OFF, baseline recording and fresh default OFF")

    # Every requested size is actually selectable in the visible shared dropdown.
    win.setProperty("opened",True);QTest.qWait(300)
    d=find("soulCanvasNewDialog")
    preview=find("soulNewCanvasPreview");sheet=find("soulNewCanvasPreviewSheet")
    assert d.setDpi(300)
    cases=[
        ("SVGA",800,600),("XGA",1024,768),("WXGA",1280,800),("SXGA",1280,1024),
        ("WSXGA",1600,1024),("UXGA",1600,1200),("FHD",1920,1080),("WUXGA",1920,1200),
        ("4K UHD",3840,2160),("Postcard",1181,1748),("Sticker",370,320),
        ("Animate Sticker 1",320,370),("Animate Sticker ×2",640,540)]
    for index,(name,w,h) in enumerate(cases,5):
        click("soulNewPreset")
        QTest.keyClick(win,Qt.Key_Home)
        for _ in range(index): QTest.keyClick(win,Qt.Key_Down)
        QTest.qWait(100)
        row=find("soulNewPresetOption_"+str(index))
        assert row.property("modelData").startswith(name),(index,row.property("modelData"))
        click("soulNewPresetOption_"+str(index))
        assert d.property("paperPreset")==index,(index,d.property("paperPreset"))
        assert (d.property("pixelWidth"),d.property("pixelHeight"))==(w,h)
        assert abs(sheet.width()/sheet.height()-w/h)<.002
    assert d.setDpi(600)
    assert (d.property("pixelWidth"),d.property("pixelHeight"),d.property("paperPreset"))==(640,540,17)
    # Select physical Postcard in another real projection of the same source.
    click("soulNewPaper_width");QTest.keyClick(win,Qt.Key_Home)
    for _ in range(14):QTest.keyClick(win,Qt.Key_Down)
    QTest.qWait(100);click("soulNewPaper_widthOption_14")
    assert (d.property("pixelWidth"),d.property("pixelHeight"))==(2362,3496)
    d.setProperty("unit","cm")
    assert d.setDpi(300)
    assert (d.property("pixelWidth"),d.property("pixelHeight"))==(1181,1748)
    assert d.property("paperPreset")==14
    click("soulNewOkay")
    board=win.property("selectedBoard").toVariant()
    assert (board["width"],board["height"],board["metadata"]["dpi"])==(1181,1748,300)
    assert win.property("confirmed").toVariant()["paperPreset"]==14
    win.setProperty("opened",True);QTest.qWait(300)
    d=find("soulCanvasNewDialog")
    assert d.property("paperPreset")==14 and d.property("unit")=="cm"
    assert d.applyPreset(0) and d.property("paperPreset")==0 and d.property("pixelWidth")==1181
    choose_dpi(5);edit_dpi(377)
    assert d.property("dpi")==377 and d.property("dpiCustom")
    click("soulNewOkay")
    assert win.property("selectedBoard").toVariant()["metadata"]["dpi"]==377
    win.setProperty("opened",True);QTest.qWait(300);d=find("soulCanvasNewDialog")
    assert d.property("dpi")==377 and d.property("dpiCustom") and find("soulNewDpi").isVisible()
    print("PASS: actual single Resolution DPI dropdown, optional custom numeric input, restored custom DPI, no duplicate control")
    print("PASS: every requested preset native pointer/keyboard selectable, shared selector, aspect, fixed px vs physical DPI, confirmed roundtrip")
