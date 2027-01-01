"""Real Qt pointer/session and exact Network launch/visibility code; inert provider only."""
import os
from pathlib import Path
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl, QPointF, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
source=(ROOT/"widgets/NetworkW.qml").read_text()
session=(ROOT/"widgets/NetworkVpnEditorSession.qml").read_text()
add=next(l.strip() for l in source.splitlines() if 'objectName:"networkAddProfile"' in l)
entry="\n".join(l.strip() for l in source.splitlines() if l.strip().startswith(("readonly property bool vpnEditorReady:", "readonly property bool creationSupported:", "function openCreate()")))
entry=entry.replace("nativeVpn.begin(selectedMode,null)","vpnEditor.begin(selectedMode,null)").replace("&&!nativeVpn.activeForm&&!nativeVpn.hold","")
a=source.index("    Rectangle{\n        id:vpnOpeningOverlay")
b=source.index("    WindowPanelFrame{",a)
overlay=source[a:b]
frame_binding=next(l.strip() for l in source.splitlines() if "visible:root.menuOpen;enabled:!vpnEditor.busy" in l)
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="vpn-editor-disposable-") as t:
    temp=Path(t);q=temp/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {property var lastProcess:null;function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nSplitParser 1.0 SplitParser.qml\n")
    (io/"Process.qml").write_text("""import QtQuick
import Quickshell
QtObject{
  property bool running:false;property var command;property var stdout
  signal exited(int code,int signal)
  Component.onCompleted:Quickshell.lastProcess=this
  function deliver(code){stdout.read(JSON.stringify({code:code}))}
  function finish(ok){running=false;exited(ok?0:1,0)}
}
""")
    (io/"SplitParser.qml").write_text("import QtQuick\nQtObject{property string splitMarker:'';signal read(string line)}\n")
    (temp/"widgets").mkdir()
    (temp/"widgets/NetworkVpnEditorSession.qml").write_text(session)
    (temp/"widgets/NetworkSettingsModeButton.qml").write_text((ROOT/"widgets/NetworkSettingsModeButton.qml").read_text())
    (temp/"components").symlink_to(ROOT/"components",target_is_directory=True)
    (temp/"assets").symlink_to(ROOT/"assets",target_is_directory=True)
    witness=temp/"Witness.qml"
    witness.write_text('''
import QtQuick
import Quickshell
import "components"
import "widgets"
Item{
 id:root;width:440;height:440
 property bool menuOpen:true
 property bool savedProfilesMode:false
 property bool creationMode:false
 property bool vpnMode:true
 property bool vpnImportBusy:false
 property string selectedMode:"vpn-openvpn"
 property var profileContext:null
 property var extraReceipt:({plugin:{protocolAvailable:true,editorPresent:true}})
 QtObject{id:profiles;property bool busy:false;property bool outcomeUnknown:false}
 NetworkVpnEditorSession{id:vpnEditor}
 function clearBurn(){}
 function clearInfo(){}
 function deliver(code){Quickshell.lastProcess.deliver(code)}
 function finish(ok){Quickshell.lastProcess.finish(ok)}
 function busy(){return vpnEditor.busy}
 function ready(){return vpnEditor.editorReady}
 function status(){return vpnEditor.status}
 function hold(){return vpnEditor.hold}
 '''+entry+'''
 Rectangle{
    id:frame;objectName:"networkWindowFrame";anchors.fill:parent
    color:"#1B0623";'''+frame_binding+'''
    Column{anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;
        '''+add+'''
    }
 }
 '''+overlay+'''
}
''')
    view=QQuickView();view.engine().addImportPath(str(temp));view.setSource(QUrl.fromLocalFile(str(witness)))
    assert view.status()==QQuickView.Ready,[e.toString() for e in view.errors()]
    view.show();root=view.rootObject();QTest.qWait(150)
    def find(name):
        pending=[root]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        raise AssertionError(name)
    frame=find("networkWindowFrame")
    addButton=find("networkAddProfile")
    overlayItem=find("networkVpnOpeningOverlay")
    cancel=find("networkVpnCancelOpening")
    def click(i):
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        QTest.mouseClick(view,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(70)
    def begin():
        assert addButton.property("interactive")
        click(addButton)
        assert root.busy() and not root.ready() and frame.isVisible() and not frame.isEnabled()
        assert overlayItem.isVisible() and cancel.property("interactive")
    def returned(status,hold=False):
        QTest.qWait(80)
        assert not root.busy() and frame.isVisible() and frame.isEnabled()
        assert not overlayItem.isVisible() and root.status()==status and root.hold()==hold
    begin()
    root.deliver("EDITOR_READY");QTest.qWait(40)
    assert root.ready() and frame.isVisible() and not overlayItem.isVisible()
    root.deliver("CANCELLED");root.finish(True)
    returned("VPN EDIT CANCELLED")
    begin()
    root.deliver("EDITOR_UNAVAILABLE");root.finish(True)
    returned("INSTALLED VPN EDITOR UNAVAILABLE")
    begin()
    click(cancel)
    assert root.busy() and "CANCELLING" in root.status()
    # A terminated child that did not return a terminal receipt is unknown,
    # never a success or automatic retry.
    QTest.qWait(500)
    returned("OUTCOME UNKNOWN // CHECK SAVED PROFILES",True)
    assert not addButton.property("interactive")
    print("VPN_EDITOR_SESSION_NATIVE_PASS actual Add pointer/opening/cancel/mapped/unavailable/no-terminal HOLD")
