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
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{property var process;property var picker;function shellPath(p){return p}}")
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nSplitParser 1.0 SplitParser.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"SplitParser.qml").write_text("import QtQuick\nQtObject{property string splitMarker;signal read(string line)}")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text;signal streamFinished()}")
    (io/"Process.qml").write_text("""import QtQuick
import Quickshell
QtObject {
 property bool running:false;property bool stdinEnabled;property var command;property var stdout;property string last:""
 signal started();signal exited(int code,int status)
 onRunningChanged:if(running)started()
 function write(line){last=line}
 function reply(code,terminal){stdout.read(JSON.stringify(code));if(terminal){running=false;exited(0,0)}}
 function fileReply(path){stdout.text=JSON.stringify({ok:true,path:path});stdout.streamFinished();running=false;exited(0,0)}
 Component.onCompleted:if(String(command).includes("vpn_native_editor.py"))Quickshell.process=this;else Quickshell.picker=this
}""")
    (t/"widgets").mkdir()
    (t/"widgets/NetworkNativeVpnPane.qml").write_text((ROOT/"widgets/NetworkNativeVpnPane.qml").read_text())
    (t/"widgets/NetworkSettingsModeButton.qml").write_text((ROOT/"widgets/NetworkSettingsModeButton.qml").read_text())
    for name in ("components","assets"):(t/name).symlink_to(ROOT/name,target_is_directory=True)
    (t/"Witness.qml").write_text("""import QtQuick
import Quickshell
import "widgets"
import "components"
Item{
 width:400;height:610
 QtObject{id:fixturePicker;property var lease:null
 function beginGeneralPick(owner,spec,accepted,canceled){if(lease)return false;lease={owner:owner,accepted:accepted,canceled:canceled};return true}
 function ownsGeneralPicker(owner){return lease&&lease.owner===owner}
 function cancelGeneralPick(owner,notify){if(!ownsGeneralPicker(owner))return false;const q=lease;lease=null;if(notify)q.canceled();return true}
 function select(path){const q=lease;lease=null;q.accepted(["file://"+path.split("/").map(encodeURIComponent).join("/")])}
 }
 Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker
 NetworkNativeVpnPane{id:p;objectName:"pane";anchors.fill:parent}
 function begin(){return p.begin("vpn-gp",null)}
 function reply(code,terminal){Quickshell.process.reply(code,terminal)}
 function last(){return Quickshell.process.last}
 function fileReply(path){fixturePicker.select(path);Quickshell.picker.fileReply(path)}
 function pickerCommand(){return String(Quickshell.picker.command)}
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
    click("vpnNativeReveal_1");assert not find("vpnNativeField_1").property("secretMasked")
    click("vpnNativeReveal_1");assert find("vpnNativeField_1").property("secretMasked")
    click("vpnNativeReview")
    request=json.loads(root.last());assert request["action"]=="review" and request["name"]=="Fixture"
    assert request["values"]=={"gateway":"vpn.example.invalid","stoken_string":"fictional"}
    root.reply({"code":"REVIEWED","materialCount":0},False);QTest.qWait(90)
    assert pane.property("reviewed") and find("vpnNativeField_1").property("readOnly")
    click("vpnNativeSave");assert json.loads(root.last())=={"action":"commit"}
    root.reply({"code":"SAVED_INACTIVE"},True);QTest.qWait(200)
    assert not pane.property("activeForm") and not pane.property("values").toVariant()
    root.setWidth(240);QTest.qWait(100)
    assert root.begin()
    fields=[
        {"key":"gateway","label":"Gateway","kind":"text","group":"CONNECTION","default":"","required":True,"options":[]},
        {"key":"auth-type","label":"Authentication","kind":"choice","group":"AUTH","default":"password","options":["password","key"]},
        {"key":"password-flags","label":"Password storage","kind":"choice","group":"AUTH","default":"2","options":["0","1","2","4"],"secretFlag":"password","when":{"auth-type":["password"]}},
        {"key":"password","label":"Password","kind":"secret","group":"AUTH","default":"","options":[],"when":{"auth-type":["password"]}},
        {"key":"key-file","label":"Private key","kind":"path","group":"AUTH","default":"","options":[],"when":{"auth-type":["key"]}},
    ]
    root.reply({"code":"READY","fields":fields,"name":""},True);QTest.qWait(100)
    assert not find("vpnNativeField_3").isVisible()
    click("vpnNativeOption_2");click("vpnNativeOption_2") # 2 -> 4 -> 0
    assert find("vpnNativeField_3").isVisible()
    click("vpnNativeField_3");type_text("fictional")
    click("vpnNativeOption_1") # password -> key
    assert not find("vpnNativeField_3").isVisible() and find("vpnNativeChooseFile_4").isVisible()
    assert "password" not in pane.property("values").toVariant() and "password-flags" not in pane.property("values").toVariant()
    click("vpnNativeChooseFile_4");assert pane.property("choosingFile")
    root.fileReply("/fixture/selected.key");QTest.qWait(80)
    assert pane.property("values").toVariant()["key-file"]=="/fixture/selected.key"
    click("vpnNativeCancel");assert not pane.property("activeForm")
    assert root.begin()
    root.reply({"code":"READY","fields":[{"key":"crl-verify-dir","label":"Live directory","kind":"directory","group":"SECURITY","default":"","options":[]}],"name":"Fixture"},True);QTest.qWait(100)
    click("vpnNativeChooseFile_0")
    assert "vpn_crl_directory.py" in root.pickerCommand() and "--inspect-stdin" in root.pickerCommand()
    root.fileReply("/fixture/revocations");QTest.qWait(80)
    assert pane.property("values").toVariant()["crl-verify-dir"]=="/fixture/revocations"
    click("vpnNativeCancel");assert not pane.property("activeForm")
    assert root.begin();QTest.qWait(80)
    click("vpnNativeCancelCheck");QTest.qWait(300)
    assert not pane.property("activeForm")
    assert root.begin()
    root.reply({"code":"READY","fields":[],"name":"Fixture"},True);QTest.qWait(80)
    # Return malformed commit outcome: owner must HOLD, never retry.
    assert pane.dispatch("review")
    root.reply({"code":"REVIEWED","materialCount":0},False);QTest.qWait(80)
    assert pane.dispatch("save")
    root.reply({"code":"unexpected"},True);QTest.qWait(150)
    assert pane.property("hold") and not root.begin()
    print("VPN_NATIVE_FORM_QT_PASS pointer masked/reveal fields conditional custody review commit clear")
