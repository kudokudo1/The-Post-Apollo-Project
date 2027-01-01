"""Actual QML form and pointer/keyboard/commit boundary; inert provider receipts."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import Qt,QPointF,QUrl,QEvent
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    t=Path(tmp);q=t/"Quickshell";q.mkdir();io=q/"Io";io.mkdir()
    (q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{property var process;function shellPath(p){return p}}")
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nSplitParser 1.0 SplitParser.qml\n")
    (io/"SplitParser.qml").write_text("import QtQuick\nQtObject{property string splitMarker;signal read(string line)}")
    (io/"Process.qml").write_text("""import QtQuick
import Quickshell
QtObject {
 property bool running:false;property bool stdinEnabled;property var command;property var stdout;property string last:""
 signal started();signal exited(int code,int status)
 onRunningChanged:if(running)started()
 function write(line){last=line}
 function reply(code,terminal){stdout.read(JSON.stringify(code));if(terminal){running=false;exited(0,0)}}
 Component.onCompleted:Quickshell.process=this
}""")
    (t/"widgets").mkdir()
    (t/"widgets/NetworkNativeVpnPane.qml").write_text((ROOT/"widgets/NetworkNativeVpnPane.qml").read_text())
    for name in ("components","assets"):(t/name).symlink_to(ROOT/name,target_is_directory=True)
    (t/"Witness.qml").write_text("""import QtQuick
import Quickshell
import "widgets"
Item{
 width:400;height:610
 NetworkNativeVpnPane{id:p;objectName:"pane";anchors.fill:parent}
 function begin(){return p.begin("vpn-gp",null)}
 function reply(code,terminal){Quickshell.process.reply(code,terminal)}
 function last(){return Quickshell.process.last}
}""")
    view=QQuickView();view.engine().addImportPath(str(t));view.setSource(QUrl.fromLocalFile(str(t/"Witness.qml")))
    assert view.status()==QQuickView.Ready,[e.toString() for e in view.errors()]
    view.show();root=view.rootObject();QTest.qWait(100)
    def find(name):
        pending=[root]
        while pending:
            item=pending.pop()
            if item.objectName()==name:return item
            pending.extend(item.childItems())
        raise AssertionError(name)
    def click(name):
        item=find(name);p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        QTest.mouseClick(view,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(70)
    def type_text(text):
        for c in text:app.sendEvent(view,QKeyEvent(QEvent.KeyPress,0,Qt.NoModifier,c))
    fields=[
        {"key":"gateway","label":"Gateway","kind":"text","group":"CONNECTION","default":"","required":True,"options":[]},
        {"key":"stoken_string","label":"Token","kind":"secret","group":"AUTH","default":"","options":[]},
    ]
    assert root.begin()
    assert json.loads(root.last())["action"]=="read"
    root.reply({"code":"READY","fields":fields,"name":""},True);QTest.qWait(150)
    pane=find("pane")
    click("vpnNativeName");type_text("Fixture")
    click("vpnNativeField_0");type_text("vpn.example.invalid")
    click("vpnNativeField_1");type_text("fictional")
    assert find("vpnNativeField_1").property("secretMasked")
    click("vpnNativeReview")
    request=json.loads(root.last());assert request["action"]=="review" and request["name"]=="Fixture"
    assert request["values"]=={"gateway":"vpn.example.invalid","stoken_string":"fictional"}
    root.reply({"code":"REVIEWED","materialCount":0},False);QTest.qWait(90)
    assert pane.property("reviewed") and find("vpnNativeField_1").property("readOnly")
    click("vpnNativeSave");assert json.loads(root.last())=={"action":"commit"}
    root.reply({"code":"SAVED_INACTIVE"},True);QTest.qWait(200)
    assert not pane.property("activeForm") and not pane.property("values").toVariant()
    print("VPN_NATIVE_FORM_QT_PASS pointer masked fields review commit clear")
