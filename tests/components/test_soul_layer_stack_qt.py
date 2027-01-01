"""Actual composited artwork through Soul workspace, top-first layer list and native input."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF
from PySide6.QtGui import QGuiApplication,QKeyEvent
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_stack_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    import base64,subprocess,sys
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
    def screen(x,y):
        p=window.point(x,y).toPoint();q=window.grabWindow().pixelColor(p);return (q.red(),q.green(),q.blue())
    def checkcolor(got,expected,tol=3):assert all(abs(a-b)<=tol for a,b in zip(got,expected)),(got,expected,state())
    def row(id):return find("soulLayerEntry_"+id)
    def pos(item,ratio=.5):return item.mapToScene(QPointF(item.width()/2,item.height()*ratio)).toPoint()
    def clickrow(id):
        p=pos(row(id));QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(100);assert state()["selected"]==id,state()
    def verify_order(high,low):
        assert state()["rows"][:2]==[high,low],state()
        assert pos(row(high)).y()<pos(row(low)).y(),state()
    assert window.prep(),state();QTest.qWait(300)
    # Native stack already composites physical layers bottom-to-top; the P6
    # displayed order must describe that exact stack, not its storage order.
    data=sample();checkcolor(px(data,30,25),(0,0,255,255));checkcolor(px(data,45,45),(255,0,0,255));checkcolor(px(data,85,25),(127,0,128,255));assert px(data,105,105)==(0,0,0,0)
    checkcolor(screen(30,25),(0,0,255));checkcolor(screen(45,45),(255,0,0));assert exported()==data
    verify_order("layer-2","layer-1")
    clickrow("layer-1");checkcolor(screen(30,25),(0,0,255))
    # Actual held native drawing on LOWER selected layer stays behind upper.
    assert window.pencil(),state();window.focusCanvas();QTest.qWait(100)
    p=window.point(28,25).toPoint();q=window.point(58,25).toPoint();QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,p);QTest.mouseMove(window,q,40);QTest.qWait(120)
    assert state()["pending"],state();checkcolor(screen(40,25),(0,0,255));QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,q);QTest.qWait(150)
    assert not state()["pending"];checkcolor(screen(40,25),(0,0,255));assert exported()==sample()
    assert window.visible("layer-2",False);QTest.qWait(150);checkcolor(screen(40,25),(0,255,0));assert window.visible("layer-2",True);QTest.qWait(150)
    # Native pointer moves bottom row ABOVE current top row; owner storage
    # changes atomically, actual pixels and export change with the list.
    source=pos(row("layer-1"));target=pos(row("layer-2"),.15)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,source);QTest.mouseMove(window,source+QPointF(0,-12).toPoint(),30);QTest.mouseMove(window,target,50);QTest.qWait(150);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,target);QTest.qWait(220)
    verify_order("layer-1","layer-2");assert [l["id"] for l in state()["layers"]]==["layer-2","layer-1"],state();checkcolor(screen(40,25),(0,255,0));assert exported()==sample()
    window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(150);verify_order("layer-2","layer-1");checkcolor(screen(40,25),(0,0,255))
    # The actual L menu uses compositing order, not the storage-array labels.
    clickrow("layer-1");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulRailTool_layer")));QTest.qWait(120)
    def menu_action(name):
        item=find("soulLayer_"+name);scroll=find("soulLayerScroll");y=item.mapToItem(scroll,QPointF(0,0)).y()+scroll.property("contentY")
        scroll.setProperty("contentY",max(0,min(scroll.property("contentHeight")-scroll.height(),y-2)));QTest.qWait(80)
        assert item.property("interactive") and item.isEnabled(),name
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(180)
    menu_action("order");menu_action("top");verify_order("layer-1","layer-2");assert [l["id"] for l in state()["layers"]]==["layer-2","layer-1"]
    menu_action("bottom");verify_order("layer-2","layer-1");assert [l["id"] for l in state()["layers"]]==["layer-1","layer-2"]
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulLayerBack")));QTest.qWait(100)
    # Select above/below uses actual visible row order and leaves pixels fixed.
    clickrow("layer-1");window.focusCanvas();QTest.keyClick(window,Qt.Key_BracketRight,Qt.AltModifier);QTest.qWait(100);assert state()["selected"]=="layer-2",state()
    QTest.keyClick(window,Qt.Key_BracketLeft,Qt.AltModifier);QTest.qWait(100);assert state()["selected"]=="layer-1",state()
    # Actual composited folder rank is stable even after first member hidden.
    assert window.folderFixture(),state();QTest.qWait(400)
    assert state()["rows"]==["layer-2","folder-1","layer-3","layer-1"],state()
    data=sample();checkcolor(px(data,40,25),(0,0,255,255));checkcolor(screen(40,25),(0,0,255));assert exported()==data
    assert window.applyMask();QTest.qWait(300);data=sample();checkcolor(px(data,40,25),(0,255,0,255));checkcolor(screen(40,25),(0,255,0));assert exported()==data
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert state()["rows"]==["layer-2","folder-1","layer-3","layer-1"];assert sample()==data and exported()==data
    print("SOUL_LAYER_STACK_NATIVE_PASS actual top-first rows, pointer reorder/undo, covered held stroke, visibility, alpha hole, folder rank, mask, export and reopen")
    # Native New Layer menu while a lower folder member is selected: the
    # new layer is directly above that sibling, never above the outer layer.
    clickrow("layer-1")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulRailTool_layer")));QTest.qWait(120)
    menu_action("new");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulLayerBack")));QTest.qWait(150)
    assert state()["rows"]==["layer-2","folder-1","layer-3","layer-4","layer-1"],state()
    assert state()["selected"]=="layer-4" and state()["layers"][1]["folderId"]=="folder-1",state()
    window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(150)
    assert state()["rows"]==["layer-2","folder-1","layer-3","layer-1"],state()
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(150)
    assert state()["rows"]==["layer-2","folder-1","layer-3","layer-4","layer-1"],state()
    assert window.fillNew();QTest.qWait(200);checkcolor(screen(40,25),(0,255,0))
    assert exported()==sample()
    # Add a raster layer at the top of selected folder, preserving its root rank.
    assert window.selectFolder("folder-1");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulRailTool_layer")));QTest.qWait(120)
    menu_action("raster");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulLayerBack")));QTest.qWait(150)
    assert state()["rows"]==["layer-2","folder-1","layer-5","layer-3","layer-4","layer-1"],state()
    # The exact existing clipping chain must not be torn apart by New Layer.
    assert window.clip() and window.resolvedClip("layer-5")=="layer-3";clickrow("layer-3")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulRailTool_layer")));QTest.qWait(120)
    menu_action("new");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulLayerBack")));QTest.qWait(150)
    assert state()["rows"]==["layer-2","folder-1","layer-6","layer-5","layer-3","layer-4","layer-1"],state()
    assert window.resolvedClip("layer-5")=="layer-3";assert exported()==sample()
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert state()["rows"]==["layer-2","folder-1","layer-6","layer-5","layer-3","layer-4","layer-1"] and window.resolvedClip("layer-5")=="layer-3"
    print("SOUL_LAYER_INSERT_NATIVE_PASS exact lower sibling, folder top, undo/redo, clipping chain, pixels, export, cold")
    # Actual layer context action sets independent position lock. Verify
    # native Ctrl+T refuses it without disabling pigment edits or changing
    # stack order. Undo/redo the lock itself, then cold reopen.
    clickrow("layer-6")
    QTest.mouseClick(window,Qt.RightButton,Qt.NoModifier,pos(row("layer-6")));QTest.qWait(180)
    item=find("soulPositionLock_layer-6");assert item.isEnabled()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(180)
    assert next(l for l in state()["layers"] if l["id"]=="layer-6")["positionLocked"] is True,state()
    window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(100)
    assert not next(l for l in state()["layers"] if l["id"]=="layer-6").get("positionLocked"),state()
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(100)
    assert next(l for l in state()["layers"] if l["id"]=="layer-6")["positionLocked"],state()
    assert window.fillNew() and window.lockSelection(),state()
    window.focusCanvas();QTest.keyClick(window,Qt.Key_T,Qt.ControlModifier);QTest.qWait(250)
    assert window.transformReason()=="LAYER POSITION LOCKED" and "POSITION LOCKED" in state()["notice"],state()
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert next(l for l in state()["layers"] if l["id"]=="layer-6")["positionLocked"]
    print("SOUL_LAYER_POSITION_LOCK_NATIVE_PASS pointer lock, history, paint, Ctrl+T refused, cold")
    # Alt+eye solo is the actual shared compositor state. Original hidden
    # layer and folder visibility survive switching target, Undo and cold save.
    before=[(l["id"],l["visible"]) for l in state()["layers"]]
    QTest.mouseClick(window,Qt.LeftButton,Qt.AltModifier,pos(find("soulLayerVisibility_layer-6")));QTest.qWait(180)
    assert state()["solo"]["target"]=="layer-6",state()
    assert [l["id"] for l in state()["layers"] if l["visible"]]==["layer-6"],state()
    checkcolor(px(sample(),40,25),(255,255,0,255));assert exported()==sample()
    assert not window.visible("layer-2",True),state()
    # A different target does not overwrite the original restore state.
    QTest.mouseClick(window,Qt.LeftButton,Qt.AltModifier,pos(find("soulLayerVisibility_layer-2")));QTest.qWait(180)
    assert state()["solo"]["target"]=="layer-2",state()
    assert [(v["id"],v["visible"]) for v in state()["solo"]["rows"] if v["id"].startswith("layer-")]==before,state()
    window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(150)
    assert state()["solo"]["target"]=="layer-6",state()
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert state()["solo"]["target"]=="layer-6",state()
    QTest.mouseClick(window,Qt.LeftButton,Qt.AltModifier,pos(find("soulLayerVisibility_layer-6")));QTest.qWait(150)
    assert state()["solo"] is None and [(l["id"],l["visible"]) for l in state()["layers"]]==before,state()
    assert exported()==sample()
    print("SOUL_LAYER_SOLO_NATIVE_PASS actual Alt+eye, rendered pixels, original hidden states, switch, undo, cold, restore")
    # Selection -> mask through original L > Layer Mask action. Actual
    # white region, black exterior, invert with scoped keyboard and restore
    # visibility by painting white; original yellow artwork is never erased.
    clickrow("layer-6")
    QTest.mouseClick(window,Qt.LeftButton,Qt.AltModifier,pos(find("soulLayerVisibility_layer-6")));QTest.qWait(120)
    assert window.lockSelection()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulRailTool_layer")));QTest.qWait(120)
    menu_action("mask");QTest.qWait(220);assert window.maskEditing(),state()
    l=next(l for l in state()["layers"] if l["id"]=="layer-6")
    assert l["mask"]["version"]==2 and l["mask"]["base"]==0 and l["mask"]["region"]["runs"],state()
    data=sample();checkcolor(px(data,25,25),(255,255,0,255));assert px(data,40,25)==(0,0,0,0) and exported()==data
    window.focusCanvas();QTest.keyClick(window,Qt.Key_I,Qt.ControlModifier);QTest.qWait(200)
    data=sample();assert px(data,25,25)==(0,0,0,0);checkcolor(px(data,40,25),(255,255,0,255));assert exported()==data
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(150)
    assert next(l for l in state()["layers"] if l["id"]=="layer-6")["mask"]["base"]==0,state()
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(150)
    assert next(l for l in state()["layers"] if l["id"]=="layer-6")["mask"]["base"]==255,state()
    QTest.keyClick(window,Qt.Key_D,Qt.ControlModifier);QTest.qWait(100)
    assert window.whiteInk() and window.pencil();QTest.qWait(100)
    p=window.point(25,25).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(300)
    data=sample();checkcolor(px(data,25,25),(255,255,0,255));assert exported()==data
    assert next(l for l in state()["layers"] if l["id"]=="layer-6")["content"]==l["content"]
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert sample()==data and exported()==data
    print("SOUL_LAYER_SELECTION_MASK_NATIVE_PASS menu selection mask, Ctrl+I, Undo/Redo, brush reveal, exact source, export, cold")
