"""Exact root/managed-body QML seam with real child and inert receipts.
No live NetworkManager, display server or credentials."""
import os,json,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
source=(ROOT/"widgets/NetworkW.qml").read_text()
a=source.index("    property Item nativeVpnHost:null")
b=source.index("    readonly property bool creationSupported",a)
owner=source[a:b]
a=source.index("                        Item {\n                            id:nativeVpnHostItem")
b=source.index("                        NeonScrollBar{id:extraBar",a)
host=source[a:b]
assert source.count("id:nativeVpn\n")==1
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    t=Path(tmp);q=t/"Quickshell";q.mkdir();io=q/"Io";io.mkdir()
    (q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{property var process;function shellPath(p){return p}}")
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nSplitParser 1.0 SplitParser.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"SplitParser.qml").write_text("import QtQuick\nQtObject{property string splitMarker;signal read(string line)}")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text;signal streamFinished()}")
    (io/"Process.qml").write_text("""import QtQuick
import Quickshell
QtObject{
 property bool running:false;property bool stdinEnabled;property var command;property var stdout;property string last:""
 signal started();signal exited(int code,int status)
 onRunningChanged:if(running)started()
 function write(line){last=line}
 function reply(code,terminal){stdout.read(JSON.stringify(code));if(terminal){running=false;exited(0,0)}}
 Component.onCompleted:if(String(command).includes("vpn_native_editor.py"))Quickshell.process=this
}""")
    (t/"widgets").mkdir()
    (t/"widgets/NetworkNativeVpnPane.qml").write_text((ROOT/"widgets/NetworkNativeVpnPane.qml").read_text())
    # The advanced follow-up uses the current settings button wrapper.
    wrapper=ROOT/"widgets/NetworkSettingsModeButton.qml"
    if wrapper.exists():(t/"widgets/NetworkSettingsModeButton.qml").write_text(wrapper.read_text())
    for name in ("components","assets"):(t/name).symlink_to(ROOT/name,target_is_directory=True)
    (t/"Witness.qml").write_text("""import QtQuick
import Quickshell
import "widgets"
Item{
 id:root;width:400;height:610
 property Item contentItem:root
 property bool menuOpen:true
 property bool extraType:true
 property bool hasBody:true
 property Item pane:nativeVpn
 QtObject{id:vpnEditor;function begin(mode,receipt){return true}}
 Timer{id:extraRefreshTimer;interval:1000}
 """+owner+"""
 Loader{anchors.fill:parent;active:root.hasBody;sourceComponent:Component{"""+host+"""}}
 function begin(){return nativeVpn.begin("vpn-gp",null)}
 function reply(code,terminal){Quickshell.process.reply(code,terminal)}
 function last(){return Quickshell.process.last}
}""")
    view=QQuickView();view.engine().addImportPath(str(t));view.setSource(QUrl.fromLocalFile(str(t/"Witness.qml")))
    assert view.status()==QQuickView.Ready,[e.toString() for e in view.errors()]
    view.show();root=view.rootObject();QTest.qWait(120)
    pane=root.property("pane")
    assert root.begin() and pane.property("activeForm") and pane.property("busy")
    first=root.property("nativeVpnHost")
    assert first and pane.parentItem()==first and pane.isVisible()
    root.setProperty("hasBody",False);QTest.qWait(120)
    assert root.property("nativeVpnHost") is None and pane.parentItem()==root
    assert not pane.isVisible() and pane.property("busy")
    root.reply({"code":"READY","fields":[],"name":"Fixture"},True);QTest.qWait(100)
    assert pane.property("profileName")=="Fixture" and pane.property("activeForm")
    root.setProperty("hasBody",True);QTest.qWait(150)
    assert pane.parentItem()==root.property("nativeVpnHost") and pane.isVisible() and root.property("pane")==pane
    assert pane.dispatch("review")
    root.reply({"code":"REVIEWED","materialCount":0},False);QTest.qWait(100)
    assert pane.property("reviewed") and pane.dispatch("save")
    assert json.loads(root.last())=={"action":"commit"}
    root.setProperty("hasBody",False);QTest.qWait(100)
    assert pane.property("busy") and root.property("pane")==pane
    root.reply({"code":"SAVED_INACTIVE"},True);QTest.qWait(150)
    assert not pane.property("busy") and not pane.property("activeForm")
    root.setProperty("hasBody",True);QTest.qWait(100)
    assert root.property("pane")==pane and not pane.isVisible()
    print("VPN_NATIVE_HOST_QT_PASS exact root owner survives managed body unload/reload through read and commit")
