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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_fill_layer_harness.qml").resolve())))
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
    assert window.prepFill();QTest.qWait(250)
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(find("soulRailTool_layer")));QTest.qWait(150)
    def click(name,scroll=None):
        item=find(name)
        if scroll:
            v=find(scroll);y=item.mapToItem(v,QPointF(0,0)).y()+v.property("contentY")
            v.setProperty("contentY",max(0,min(v.property("contentHeight")-v.height(),y-2)));QTest.qWait(80)
        assert item.isEnabled(),name
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(150)
    def menu(name):click("soulLayer_"+name,"soulLayerScroll")
    def field(name,value):
        click(name,"soulLayerPropertiesScroll");QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for ch in value:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(ch.upper()),Qt.NoModifier,ch))
        assert find(name).property("text")==value,(name,find(name).property("text"))
    def create(kind):
        menu("fill-new");menu("fill-"+kind)
        assert state()["layers"][-1]["content"][0]["recipe"]["kind"]==kind,state()
        QTest.qWait(120)
    def finish():
        click("soulLayerPropertiesApply");QTest.qWait(220)
    create("solid");field("soulFillColorA","#ff0000");field("soulFillAlphaA","128");finish()
    data=sample();checkcolor(px(data,20,20),(255,0,0,128));checkcolor(px(data,110,110),(255,0,0,128));assert exported()==data
    assert window.rejectPaint()
    # Same mark remains editable via native gear; undo/redo returns actual alpha and RGB.
    menu("fill-gradient");field("soulFillColorA","#00ff00");field("soulFillColorB","#0000ff");field("soulFillAngle","90");finish()
    data=sample();p=px(data,60,10);q=px(data,60,110);assert p[1]>220 and p[2]<30 and q[2]>220 and q[1]<30 and p[3]==255 and q[3]==255,(p,q)
    assert exported()==data
    # Create a checkerboard pattern with transparent B: underlying Fill
    # layers explicitly hidden; alpha comes from the typed recipe, not guide.
    menu("fill-pattern");field("soulFillColorA","#ffffff");field("soulFillAlphaA","255");field("soulFillAlphaB","0");field("soulFillCell","12");finish()
    assert window.visible("layer-2",False) and window.visible("layer-3",False);QTest.qWait(200)
    data=sample();assert px(data,6,6)==(255,255,255,255) and px(data,18,6)==(0,0,0,0) and px(data,18,18)==(255,255,255,255),(px(data,6,6),px(data,18,6),px(data,18,18))
    assert exported()==data
    click("soulLayerBack")
    clickrow("layer-4");click("soulLayerGear_layer-4")
    field("soulFillColorA","#00ffff");field("soulFillAngle","90");finish()
    assert px(sample(),18,6)==(0,255,255,255) and px(sample(),6,6)==(0,0,0,0)
    window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(200)
    assert px(sample(),6,6)==(255,255,255,255)
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(200)
    assert px(sample(),18,6)==(0,255,255,255) and px(sample(),6,6)==(0,0,0,0)
    data=sample()
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert sample()==data and exported()==data
    print("SOUL_EDITABLE_FILL_NATIVE_PASS actual L menu three types, editable gear, alpha, gradient, pattern, Undo/Redo, export and cold")
