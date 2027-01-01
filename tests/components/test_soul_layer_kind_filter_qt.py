"""Actual P6 filter controls and shared renderer: view-only type projection."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPoint,QPointF,QRect
from PySide6.QtGui import QGuiApplication,QKeyEvent,QImage,QColor,QWheelEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected process';function write(v){throw 'unexpected write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_kind_filter_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    import base64,hashlib
    def state():return json.loads(window.state())
    def wait(prop,callback):
        assert callback(),state()
        for _ in range(160):
            QTest.qWait(35)
            value=window.property(prop)
            if value is not None:
                value=value.toVariant() if hasattr(value,"toVariant") else value
                if value:return value
        raise AssertionError((prop,window.property("error"),state()))
    def sample():return bytes(wait("editorBytes",window.editor))
    def exported():return base64.b64decode(wait("exportTile",window.exportImage)["rgba"])
    def px(data,x,y):return tuple(data[(y*120+x)*4:(y*120+x)*4+4])
    # Real retained-source File Object with an actual synthetic local PNG.
    image=QImage(8,6,QImage.Format_RGBA8888);image.fill(QColor(0,255,0,255))
    asset=Path(d)/"object.png";assert image.save(str(asset));sha=hashlib.sha256(asset.read_bytes()).hexdigest()
    asset=asset.rename(asset.with_name(sha+".png"))
    assert window.prep(asset.as_uri(),sha),state();QTest.qWait(350)
    original=state();print("SOUL_LAYER_KIND_FIXTURE",original["types"],original["selection"],original["allRows"])
    assert dict(original["types"])=={"layer-1":"Fill","layer-2":"Vector","layer-3":"Text","layer-4":"Adjustment","layer-5":"File Object R1","layer-6":"Empty"},original
    assert original["selection"]==["layer-6","layer-2"]
    baseline=sample();assert exported()==baseline
    assert px(baseline,12,12)[3]>0 and px(baseline,80,80)[1]>200
    # The full visible text is on a separate actual tile. Qt's fallback
    # text font raster changes subpixel glyph coverage even on unfiltered
    # pane resize in this cloud host, so use exact RGBA parity for the
    # 120x120 artwork tile and independently prove the actual visible text
    # tile retains its nonempty glyph coverage and exact immutable recipe.
    def visible_text():
        rgba=bytes(wait("editorBytes",window.textEditor))
        assert len(rgba)==120*40*4 and sum(a>0 for a in rgba[3::4])>25
        assert max(rgba[3::4])>=240
    def parity(label):
        assert sample()==baseline and exported()==baseline,label
        visible_text()
    parity("baseline")
    def pos(item,ratio=.5):return item.mapToScene(QPointF(item.width()/2,item.height()*ratio)).toPoint()
    def button(kind):return find("soulLayerKindFilter_"+kind)
    def filter_click(kind):
        item=button(kind);assert item.isVisible() and item.property("available"),(kind,state())
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(160)
        return state()
    def unchanged():
        s=state();assert s["board"]==original["board"] and s["selection"]==original["selection"] and s["editSequence"]==original["editSequence"] and s["allRows"]==original["allRows"],s
    def actual_rows(ids):
        view=find("soulPane6List");assert view.property("count")==len(ids),(view.property("count"),ids)
        assert state()["display"]==ids,state()
    for width in (94,240):
        assert window.railWidth(width);QTest.qWait(250)
        parity("after resize before filter")
        pane=find("soulPane6ModeOne");rail=find("soulLayerKindFilters");upper=find("soulPane6UpperLayerActions")
        fill=find("soulPane6FillControl");band=find("soulPane6FillFilterBand")
        assert rail.mapToItem(band,QPointF(rail.width(),0)).x()==band.width()
        assert find("soulPane6FillGuideTrack").width()>0 and find("soulPane6OpacityGuideTrack").width()>0
        assert find("soulPane6FillSlider").property("selectorProfile")==find("soulPane6OpacitySlider").property("selectorProfile")=="step"
        if width==240:
            assert abs(fill.y()+fill.height()/2-rail.y()-rail.height()/2)<.1
            assert fill.x()+fill.width()<=rail.x()-1
        else:
            assert fill.y()+fill.height()<=rail.y()
        assert rail.mapToItem(pane,QPointF(0,rail.height())).y()<=upper.mapToItem(pane,QPointF(0,0)).y()
        for kind in ["all","pixel","adjustment","text","vector","file"]:
            b=button(kind);q=b.mapToItem(rail,QPointF(0,0));assert b.width()>=16 and q.x()>=0 and q.x()+b.width()<=rail.width()+.1 and q.y()+b.height()<=rail.height()+.1
        s=filter_click("pixel");assert s["filters"]==["pixel"] and s["matchCount"]==1 and set(s["display"])=={"layer-1","layer-2","folder-1","layer-6"} and set(s["context"])=={"layer-2","folder-1","layer-6"};actual_rows(s["display"]);unchanged()
        s=filter_click("adjustment");assert s["matchCount"]==2 and set(s["display"])=={"layer-1","layer-2","folder-1","layer-4","layer-6"};actual_rows(s["display"]);unchanged()
        s=filter_click("text");assert s["matchCount"]==3 and "layer-3" in s["display"];unchanged()
        s=filter_click("vector");assert s["matchCount"]==4 and s["context"]==["layer-6"];unchanged()
        s=filter_click("file");assert s["matchCount"]==5 and s["display"]==original["allRows"];unchanged()
        parity("filtered")
        capture=os.environ.get("PA_LAYER_KIND_CAPTURE")
        if capture:
            QTest.mouseMove(window,QPoint(700,40));QTest.qWait(300)
            q=pane.mapToScene(QPointF(0,0)).toPoint();window.grabWindow().copy(QRect(q.x(),q.y(),int(pane.width()),int(band.mapToItem(pane,QPointF(0,band.height())).y()))).save(str(Path(capture)/f"kind-{width}.png"))
        s=filter_click("pixel");assert s["matchCount"]==4 and "layer-1" not in s["display"];unchanged()
        s=filter_click("all");assert not s["filters"] and s["display"]==s["allRows"] and not s["context"];unchanged()
    # Rows omitted from the projection may not become implicit move targets.
    s=filter_click("text");assert not find("soulPane6ModeOne").startLayerDrag("layer-2")
    assert not find("soulPane6ModeOne").commitLayerDrag();unchanged()
    parity("filtered")
    # Collapsed folder state remains owned by the real folder operation;
    # a matching descendant retains its ancestor without rewriting collapse.
    assert window.collapse();QTest.qWait(120);s=state();assert "folder-1" in s["display"] and "layer-3" not in s["display"] and s["matchCount"]==1
    assert window.collapse();QTest.qWait(120);assert "layer-3" in state()["display"]
    view=find("soulPane6List");view.setProperty("contentY",view.property("originY"));QTest.qWait(100)
    # Actual native row selection remains the one existing owner route.
    row=find("soulLayerEntry_layer-3");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(row));QTest.qWait(120)
    assert state()["selected"]=="layer-3" and not state()["selection"] and state()["display"]==["folder-1","layer-3"] and not state()["context"]
    parity("filtered")
    assert filter_click("text")["filters"]==[]
    assert state()["display"]==state()["allRows"]
    assert filter_click("file")["filters"]==["file"]
    view=find("soulPane6List");view.setProperty("contentY",view.property("originY"));QTest.qWait(80)
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulLayerEntry_layer-5")));QTest.qWait(160)
    assert state()["selected"]=="layer-5" and state()["display"]==["layer-5"]
    ref=find("soulPane6ModeOne").property("referencePlan").toVariant();assert ref=={"ok":False,"reason":"FILE OBJECT // REFERENCE ROLE NOT AVAILABLE"},ref
    assert find("soulPane6List").property("activeFocus")
    parity("file selected through filter")
    assert filter_click("all")["display"]==state()["allRows"]
    assert window.resetSelection();QTest.qWait(150)
    def percent():return json.loads(window.percentageState())
    assert percent()=={"fill":100,"opacity":100}
    fill=find("soulPane6FillSlider");assert fill.property("enabledSlider")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(fill));QTest.qWait(150)
    changed=percent();assert 30<changed["fill"]<70 and changed["opacity"]==100,changed
    assert window.undoPercentage();QTest.qWait(150);assert percent()=={"fill":100,"opacity":100}
    opacity=find("soulPane6OpacitySlider");assert opacity.property("enabledSlider")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(opacity));QTest.qWait(150)
    changed=percent();assert 30<changed["opacity"]<70 and changed["fill"]==100,changed
    # Opacity's existing owner is intentionally unchanged; unlike Fill it
    # is not a layer-properties history entry. Restore via its own pointer.
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,opacity.mapToScene(QPointF(opacity.width()-1,opacity.height()/2)).toPoint());QTest.qWait(150)
    assert percent()=={"fill":100,"opacity":100},percent()
    # Intermediate geometry should share the Fill/filter band even when
    # six filters do not fit a single row; no target may overlap or collapse.
    for width in (94,160,196,240):
        assert window.railWidth(width);QTest.qWait(180)
        fill=find("soulPane6FillControl");band=find("soulPane6FillFilterBand")
        filters=find("soulLayerKindFilters");opacity=find("soulPane6OpacitySlider")
        assert fill.width()<=119 and opacity.parentItem().width()<=119
        if width>=160:
            assert abs(fill.y()+fill.height()/2-filters.y()-filters.height()/2)<.1
            assert abs(fill.x()+fill.width()+2-filters.x())<.1
        else:
            assert fill.y()+fill.height()<=filters.y()
        assert filters.x()+filters.width()<=band.width()+.1
        assert find("soulPane6FillSlider").width()>=12
        for kind in ["all","pixel","adjustment","text","vector","file"]:
            b=button(kind);q=b.mapToItem(filters,QPointF(0,0))
            assert b.width()>=16 and q.x()>=0 and q.x()+b.width()<=filters.width()+.1
        print("SOUL_LAYER_PERCENT_GEOMETRY",width,fill.width(),filters.width(),filters.height())
    def wheel(name,delta):
        item=find(name);assert item.isVisible()
        p=QPointF(pos(item))
        QCoreApplication.sendEvent(window,QWheelEvent(p,p,QPoint(),QPoint(0,delta),Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False))
        QTest.qWait(90)
    scroll=find("soulPane6BodyViewport");before=scroll.property("contentY")
    wheel("soulPane6FillReadback",-120)
    assert percent()=={"fill":99,"opacity":100},percent()
    wheel("soulPane6FillReadback",120);wheel("soulPane6FillReadback",120)
    assert percent()=={"fill":100,"opacity":100} and scroll.property("contentY")==before
    wheel("soulPane6OpacityReadback",-120)
    assert percent()=={"fill":100,"opacity":99}
    wheel("soulPane6OpacityReadback",120)
    assert percent()=={"fill":100,"opacity":100}
    assert window.lockPercentage(True);QTest.qWait(90)
    wheel("soulPane6FillReadback",-120);wheel("soulPane6OpacityReadback",-120)
    assert percent()=={"fill":100,"opacity":100}
    assert window.lockPercentage(False) and window.gradientControls();QTest.qWait(220)
    assert window.gradientOpacity()==100
    wheel("soulToolGroupOpacityReadback",-120);assert window.gradientOpacity()==99
    wheel("soulToolGroupOpacityReadback",120);wheel("soulToolGroupOpacityReadback",120)
    assert window.gradientOpacity()==100
    print("SOUL_LAYER_PERCENT_WHEEL_PASS Fill, Opacity, locked refusal, actual Gradient opacity")
    print("SOUL_LAYER_KIND_FILTER_NATIVE_PASS all five types, view-only union/reset, compact/wide, exact sampled/export pixels, context, folder and selection")
