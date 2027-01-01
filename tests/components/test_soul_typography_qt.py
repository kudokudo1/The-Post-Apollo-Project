"""Actual editable Soul typography through native workspace controls and rendered artwork."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_typography_harness.qml").resolve())))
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
    def px(data,x,y):return tuple(data[(y*320+x)*4:(y*320+x)*4+4])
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
    assert window.prepTypography(),state();QTest.qWait(400)
    def click(name,scroll=None):
        item=find(name)
        if scroll:
            v=find(scroll);y=item.mapToItem(v,QPointF(0,0)).y()+v.property("contentY")
            v.setProperty("contentY",max(0,min(v.property("contentHeight")-v.height(),y-2)));QTest.qWait(80)
        assert item.isEnabled(),name
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(160)
    def combo(name,index):
        click(name,"soulToolGroupViewport")
        opts=find(name+"Options")
        opts.setProperty("contentY",0);QTest.qWait(100)
        opt=find(name+"Option_"+str(index))
        y=opt.mapToItem(opts,QPointF(0,opt.height()/2)).y()
        assert 0<=y<opts.height(),(name,index,y,opts.height())
        click(name+"Option_"+str(index))
        assert find(name).property("currentIndex")==index,(name,find(name).property("currentIndex"),typography())
    def typography():return json.loads(window.typographyState())["typography"]
    def type_text(value):
        i=find("soulInlineTextInput");assert i.hasActiveFocus()
        for c in value:
            if c=="\n":QTest.keyClick(window,Qt.Key_Return)
            else:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(c.upper()),Qt.NoModifier,c))
        return i
    click("soulPaneOneSection_4_button_3")
    combo("soulTextFontFamily",2);click("soulTextBold");click("soulTextItalic");combo("soulTextLayout",1)
    assert typography()["family"]=="monospace" and typography()["bold"] and typography()["italic"] and typography()["layout"]=="point",typography()
    click("soulPane2Mode_2")
    # Physical existing slider changes actual authored tracking and line spacing.
    def slider(name,ratio):
        v=find(name);p=v.mapToScene(QPointF(v.width()*ratio,v.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    slider("soulTextField_tracking",.35);slider("soulTextField_lineHeight",.47)
    t=typography();assert t["tracking"]>0 and t["lineHeight"]>120,t
    click("soulTextNumeric_tracking","soulToolGroupViewport")
    QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier);QTest.keyClick(window,Qt.Key_8);QTest.keyClick(window,Qt.Key_Return);QTest.qWait(120)
    t=typography();assert t["tracking"]==8,t
    click("soulPane2Mode_1")
    p=window.point(20,30).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(180)
    edit=type_text("WIDE TEXT\nSECOND");assert edit.property("text")=="WIDE TEXT\nSECOND"
    QTest.keyClick(window,Qt.Key_Return,Qt.ControlModifier);QTest.qWait(260)
    first=state()["layers"][1]["content"][0]
    assert first["text"]=="WIDE TEXT\nSECOND" and first["typography"]==t and first["width"]>130 and first["height"]>50,first
    data=sample();assert exported()==data
    # Verify both glyph rows actually rendered, separated by configured line pitch.
    occupied=[(x,y) for y in range(260) for x in range(320) if px(data,x,y)[3]>80]
    assert occupied and max(x for x,y in occupied)-min(x for x,y in occupied)>100
    rows=sorted({y for x,y in occupied});assert any(b-a>4 for a,b in zip(rows,rows[1:])),rows
    # Reopen exact authored text via real pointer; choose a different font in
    # contextual P2, retaining text and geometry origin; actual raster differs.
    p=window.point(22,32).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(180)
    assert find("soulInlineTextInput").property("text")==first["text"]
    combo("soulTextFontFamily",1);click("soulTextBold");click("soulTextItalic")
    click("soulInlineTextInput");QTest.keyClick(window,Qt.Key_Return,Qt.ControlModifier);QTest.qWait(250)
    second=state()["layers"][1]["content"][0]
    assert second["id"]==first["id"] and second["x"]==first["x"] and second["y"]==first["y"] and second["text"]==first["text"] and second["typography"]["family"]=="serif" and not second["typography"]["bold"] and not second["typography"]["italic"],second
    other=sample();assert other!=data and exported()==other
    window.focusCanvas();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(180)
    assert state()["layers"][1]["content"][0]==first and sample()==data
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(180)
    assert state()["layers"][1]["content"][0]==second and sample()==other
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(300)
        assert sample()==other and exported()==other
    print("SOUL_TYPOGRAPHY_NATIVE_PASS actual font, bold and italic, tracking and line-height sliders, point text measurement, edit, Undo/Redo, export, cold")
