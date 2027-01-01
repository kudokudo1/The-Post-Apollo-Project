"""Native File Object affine transform, source retention and cold export."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_file_object_affine_harness.qml").resolve())))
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
    def mark():return state()["layers"][-1]["content"][0]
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
    def pos(item):return item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    def click(name,scroll=None):
        item=find(name)
        if scroll:
            v=find(scroll);y=item.mapToItem(v,QPointF(0,0)).y()+v.property("contentY")
            v.setProperty("contentY",max(0,min(v.property("contentHeight")-v.height(),y-2)));QTest.qWait(80)
        assert item.isEnabled(),name
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(160)
    script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        # Actual project-local asset admission; no system clipboard/real documents.
        code="""import importlib.util,io,json,sys
from PIL import Image
s=importlib.util.spec_from_file_location('canvas_archive',sys.argv[1]);m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
im=Image.new('RGBA',(40,24));im.paste((255,0,0,255),(0,0,20,12));im.paste((0,255,0,255),(20,0,40,12));im.paste((0,0,255,128),(0,12,20,24));b=io.BytesIO();im.save(b,'PNG');print(json.dumps(m.admit_picture(b.getvalue())))"""
        imported=json.loads(subprocess.run([sys.executable,"-B","-c",code,str(script)],env=env,text=True,capture_output=True,check=True).stdout)
        assert window.prep(json.dumps(imported));QTest.qWait(500)
        original=mark();assert original["object"]=={"version":1,"revision":1,"x":40,"y":48,"width":40,"height":24},original
        before=sample();assert exported()==before
        assert px(before,50,54)==(255,0,0,255) and px(before,70,54)==(0,255,0,255) and px(before,50,66)==(0,0,255,128) and px(before,70,66)[3]==0
        click("soulRailTool_layer");click("soulLayer_file","soulLayerScroll");click("soulLayer_file-edit","soulLayerScroll")
        handle=find("soulFileObjectRotate_layer-2");p=pos(handle)
        center=window.point(60,60).toPoint()
        from PySide6.QtCore import QPoint
        q=QPoint(center.x()-(p.y()-center.y()),center.y()+(p.x()-center.x()))
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,p);QTest.mouseMove(window,q,100);QTest.qWait(300)
        assert mark()==original,"preview mutated document"
        composite=find("soulSceneArtworkComposite_"+window.property("boardId"))
        preview=composite.property("fileObjectPreview")
        preview=preview.toVariant() if hasattr(preview,"toVariant") else preview
        assert preview and abs(preview["geometry"]["angle"]-90)<=1,preview
        def visiblePixel(x,y):
            point=composite.mapFromScene(window.point(x,y)).toPoint();grab=composite.grabToImage();QTest.qWait(180)
            image=grab.image();assert not image.isNull();return image.pixelColor(point).getRgb()
        assert visiblePixel(66,50)==(255,0,0,255),visiblePixel(66,50)
        assert exported()==before,"uncommitted preview leaked into export"
        QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,q);QTest.qWait(400)
        rotated=mark()
        assert rotated["sha256"]==original["sha256"] and rotated["width"]==40 and rotated["height"]==24 and rotated["object"]["version"]==2 and abs(rotated["object"]["angle"]-90)<=1,rotated
        r=exported();assert sample()==r
        assert px(r,66,50)==(255,0,0,255) and px(r,66,70)==(0,255,0,255) and px(r,54,50)==(0,0,255,128) and px(r,54,70)[3]==0
        click("soulFileObjectFlipX_layer-2")
        fx=mark();assert fx["object"]["flipX"] and not fx["object"]["flipY"] and fx["sha256"]==original["sha256"]
        f=exported();assert px(f,66,70)==(255,0,0,255) and px(f,66,50)==(0,255,0,255) and px(f,54,70)==(0,0,255,128) and px(f,54,50)[3]==0
        click("soulFileObjectFlipY_layer-2")
        both=mark();assert both["object"]["flipX"] and both["object"]["flipY"]
        b=exported();assert px(b,54,70)==(255,0,0,255) and px(b,54,50)==(0,255,0,255) and px(b,66,70)==(0,0,255,128) and px(b,66,50)[3]==0
        window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(150)
        assert mark()==fx and exported()==f
        QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(150)
        assert mark()==both and exported()==b
        assert window.positionLock(True) and window.rejectLocked() and mark()==both
        QTest.qWait(120)
        h=find("soulFileObjectRotate_layer-2")
        # MouseArea has an independent enabled property; QQuickItem.isEnabled
        # alone does not inspect that actual pointer admission gate.
        assert not h.property("enabled"),state()
        p=pos(h);QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,p);QTest.mouseMove(window,p+QPoint(25,10),75);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,p+QPoint(25,10));QTest.qWait(120)
        assert mark()==both and exported()==b
        assert window.positionLock(False);QTest.qWait(120)
        # Existing rotated corner still adjusts local width instead of world Y.
        corner=find("soulFileObjectResize_layer-2");p=pos(corner);delta=window.point(60,66).toPoint()-window.point(60,60).toPoint()
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,p);QTest.mouseMove(window,p+delta,100);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,p+delta);QTest.qWait(300)
        resized=mark()
        assert resized["object"]["width"]>both["object"]["width"] and abs(resized["object"]["height"]-both["object"]["height"])<=1 and resized["sha256"]==original["sha256"],resized
        assert exported()!=b
        window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(180)
        assert mark()==both and exported()==b
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})
        assert cold["entry"]["document"]==snap and cold["assetSources"][original["sha256"]]==imported["source"]
        assert window.reopen(json.dumps(cold));QTest.qWait(300)
        assert mark()==both and exported()==b and sample()==b
        print("SOUL_FILE_OBJECT_AFFINE_NATIVE_PASS immutable project-local asset, actual rotate preview/commit and both flips, exact alpha/export/history/position lock/cold")
