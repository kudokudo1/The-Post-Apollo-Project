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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_shape_fill_harness.qml").resolve())))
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
    assert window.prepShape(),state();QTest.qWait(300)
    def click(name,scroll=None):
        item=find(name)
        if scroll:
            v=find(scroll);y=item.mapToItem(v,QPointF(0,0)).y()+v.property("contentY")
            v.setProperty("contentY",max(0,min(v.property("contentHeight")-v.height(),y-2)));QTest.qWait(80)
        assert item.isEnabled(),name
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(150)
    def combo(name,index,scroll=None):
        click(name,scroll);click(name+"Option_"+str(index))
        assert find(name).property("currentIndex")==index,name
    def field(name,value):
        click(name,"soulLayerPropertiesScroll");QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for ch in value:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(ch.upper()),Qt.NoModifier,ch))
        assert find(name).property("text")==value
    click("soulPaneOneSection_4_button_2")
    click("soulFigureFill","soulToolGroupViewport")
    combo("soulFigureFillKind",1,"soulToolGroupViewport")
    p=window.point(20,20).toPoint();q=window.point(100,100).toPoint()
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,p);QTest.mouseMove(window,q,60);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,q);QTest.qWait(250)
    original=state()["layers"][1]["content"][0]
    assert original["figure"]["mode"]=="ellipse" and original["figure"]["fillRecipe"]["kind"]=="gradient",state()
    data=sample();a=px(data,35,60);b=px(data,85,60)
    assert a[0]>175 and a[1]<80 and b[1]>175 and b[0]<80 and a[3]==255 and b[3]==255,(a,b)
    assert px(data,21,21)==(0,0,0,0) and px(data,5,5)==(0,0,0,0);assert exported()==data
    # Exact single editable shape via its normal gear, no extra layer or rasterization.
    clickrow("layer-2");click("soulLayerGear_layer-2")
    combo("soulFillRecipeKind",2,"soulLayerPropertiesScroll")
    field("soulFillColorA","#00ffff");field("soulFillColorB","#000000");field("soulFillAlphaB","0");field("soulFillCell","12")
    click("soulLayerPropertiesApply");QTest.qWait(220)
    assert state()["layers"][1]["content"][0]["figure"]["fillRecipe"]["kind"]=="pattern",state()
    data=sample();print("SHAPE_PATTERN_PIXELS",px(data,50,50),px(data,62,50),px(data,20,60),px(data,21,21),flush=True)
    assert px(data,50,50)==(0,255,255,255) and px(data,62,50)==(0,0,0,0)
    assert px(data,21,21)==(0,0,0,0) and px(data,20,60)[0]>245 and px(data,20,60)[3]>245
    changed=state()["layers"][1]["content"][0]
    assert changed["figure"]["fillRecipe"]["kind"]=="pattern" and changed["points"]==original["points"] and changed["color"]==original["color"] and changed["width"]==original["width"]
    assert exported()==data
    window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(180)
    assert state()["layers"][1]["content"][0]==original
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(180)
    assert state()["layers"][1]["content"][0]==changed and sample()==data
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert sample()==data and exported()==data
    print("SOUL_SHAPE_FILL_NATIVE_PASS actual Figure pointer, gradient, gear pattern, transparent holes, ellipse silhouette and original outline, Undo/Redo and cold")
