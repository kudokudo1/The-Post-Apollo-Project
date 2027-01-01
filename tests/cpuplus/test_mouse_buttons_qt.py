"""Actual native Qt focused pointer/key events, no physical device or live input."""
import json,os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QPointF,QCoreApplication
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\nScope 1.0 Scope.qml\n")
    (q/"Quickshell.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject{property string dataDir:"/fixture";function shellPath(p){return p}}\n')
    (q/"Scope.qml").write_text("import QtQuick\nItem{}")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\nFileView 1.0 FileView.qml\nsingleton FileViewError 1.0 FileViewError.qml\n")
    (io/"Process.qml").write_text('''import QtQuick\nQtObject{property bool running:false;property var command;property var stdout;property bool stdinEnabled;signal started();signal exited(int code,int status);onRunningChanged:if(running&&command&&String(command).includes("ensure_post_apollo_mouse_bindings"))started();function write(raw){const request=JSON.parse(raw);stdout.text=JSON.stringify(request.op==="prepare"?({status:"review",token:"a".repeat(64),changes:true,fragment:"fixture binding",count:2}):({status:"installed",backup:"fixture-backup",count:2}));stdout.streamFinished();running=false;exited(0,0)}}''')
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text;signal streamFinished()}")
    (io/"FileViewError.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{enum Error{FileNotFound}}")
    (io/"FileView.qml").write_text("import QtQuick\nQtObject{property string path;property bool atomicWrites;property bool watchChanges;property bool printErrors;signal loaded();signal loadFailed(int error);signal saved();signal saveFailed(int error);function text(){return ''}function setText(raw){saved()}Component.onCompleted:loadFailed(0)}")
    import shutil
    services=Path(d)/"qs"/"services"/"input";services.mkdir(parents=True)
    (services/"qmldir").write_text("module qs.services.input\nsingleton MouseButtonProfileApplyOwner 1.0 MouseButtonProfileApplyOwner.qml\n")
    shutil.copyfile(Path(__file__).resolve().parents[2]/"services/input/MouseButtonProfileApplyOwner.qml",services/"MouseButtonProfileApplyOwner.qml")
    engine.addImportPath(d);engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("fixtures")/"MouseButtonsNative.qml")))
    assert engine.rootObjects();w=engine.rootObjects()[0];QTest.qWait(100);w.setup();QTest.qWait(100)
    def find(name):
        queue=[w.contentItem()]
        while queue:
            v=queue.pop()
            if v.objectName()==name:return v
            queue.extend(v.childItems())
        raise AssertionError(name)
    def state():return json.loads(w.state())
    def click(name,button=Qt.MouseButton.LeftButton):
        item=find(name);assert item.isVisible(),name
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        QTest.mouseClick(w,button,Qt.KeyboardModifier.NoModifier,p);QTest.qWait(30)
    click("cpuMouseButtonLearn");assert state()["learning"],state()
    click("cpuMouseButtonCapture",Qt.MouseButton.BackButton);assert state()["candidate"]["code"]==275,state()
    assert not state()["rows"],state()
    click("cpuMouseButtonAccept");click("cpuMouseButtonAction")
    assert state()["rows"][0]["code"]==275 and "BTN_SIDE" in state()["review"],state()
    click("cpuMouseSlot_1");w.keyboard();QTest.qWait(30)
    # Native QKeyEvent scan code 10 = XKB offset for evdev 2. The fixture
    # declares the Wayland mapping only, preserving actual Qt focus routing.
    click("cpuMouseButtonLearn")
    event=QKeyEvent(QEvent.Type.KeyPress,Qt.Key.Key_1,Qt.KeyboardModifier.NoModifier,10,49,0,"1",False,1)
    QCoreApplication.sendEvent(w,event);QTest.qWait(30)
    assert state()["candidate"]["code"]==2,state()
    click("cpuMouseButtonAccept");click("cpuMouseButtonAction")
    assert "bindcode --no-repeat --input-device=3141:32774:Keyboard 10" in state()["review"],state()
    # Native unrelated key when not in active Learn never replaces a control.
    before=state()["rows"];QTest.keyClick(w,Qt.Key.Key_2);QTest.qWait(30);assert state()["rows"]==before
    click("cpuMouseButtonLearn");QTest.keyClick(w,Qt.Key.Key_Escape);QTest.qWait(30)
    assert not state()["learning"] and not state()["candidate"]
    click("cpuMouseButtonSave");assert state()["storage"]=="ready",state()
    # Only the typed receipt can complete native learn; ordinary Qt events
    # are swallowed by the focused test area, not converted to a native claim.
    click("cpuMouseSlot_2");w.nativeEndpoint();QTest.qWait(30);click("cpuMouseButtonLearn")
    QCoreApplication.sendEvent(w,QKeyEvent(QEvent.Type.KeyPress,Qt.Key.Key_2,Qt.KeyboardModifier.NoModifier,11,50,0,"2",False,1))
    QTest.qWait(30);assert state()["learning"] and not state()["candidate"],state()
    w.nativeReceipt(3);QTest.qWait(30)
    assert state()["candidate"]["source"]=="swaypx" and state()["candidate"]["code"]==3,state()
    assert find("cpuMouseButtonCapture").isVisible(),"retain capture during native forwarding"
    click("cpuMouseButtonAccept");assert state()["rows"][-1]["source"]=="swaypx",state()
    click("cpuMouseButtonSave");click("cpuMouseApplyPrepare");assert state()["applyStatus"]=="review",state()
    click("cpuMouseApplyConfirm");assert state()["applyResult"]["status"]=="installed",state()
    print("MOUSE_BUTTON_FOCUSED_NATIVE_PASS",flush=True)
