"""Local native Qt software witness, with the Quickshell-specific Scope and
ElapsedTimer adapters replaced by Qt Item and real native QElapsedTimer.
The separate hosted fixture uses the unmodified Quickshell component.
"""
import os
from pathlib import Path
import tempfile
import sys
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, Slot, QElapsedTimer, QUrl, QTimer, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterType

ROOT=Path(__file__).resolve().parents[2]
class ElapsedTimer(QObject):
    def __init__(self, parent=None):
        super().__init__(parent); self.timer=QElapsedTimer()
    @Slot(result=int)
    def restartMs(self):
        if self.timer.isValid(): return self.timer.restart()
        self.timer.start(); return 0
    @Slot(result=int)
    def elapsedMs(self): return self.timer.elapsed()
qmlRegisterType(ElapsedTimer,"MeasurementNative",1,0,"ElapsedTimer")

FIXTURE='''import QtQuick
Window {width:100;height:100;visible:true
 id: harness
 QtObject {id: outputToken}
 Window {id: topWindow; width: 60; height: 60; visible:true; color:"red"; Rectangle {anchors.fill:parent;color:"red"}}
 Window {id: bottomWindow; width: 60; height: 60; visible:false; color:"blue"; Rectangle {anchors.fill:parent;color:"blue"}}
 QtObject {id:topPanel; property var contentItem:topWindow.contentItem; property var screen:outputToken; property bool backingWindowVisible:topWindow.visible}
 QtObject {id:bottomPanel; property var contentItem:bottomWindow.contentItem; property var screen:outputToken; property bool backingWindowVisible:bottomWindow.visible}
 WidgetStartupCoordinator {id:gate; topPanel:topPanel;bottomPanel:bottomPanel;targetOutput:outputToken}
 property int phase: 0
 Component.onCompleted: {gate.record("camera"); gate.record("camera"); gate.record("unknown-private");}
 Timer {interval:600; repeat:true; running:true; onTriggered: {
   if (harness.phase===0) { if(gate.ready) {console.error("FAIL premature gate"); Qt.quit(); return}; gate.record("hospital"); bottomWindow.visible=true; harness.phase++;return; }
   if (!gate.railsReported) { if(harness.phase++>8){console.error("FAIL no frame");Qt.quit()} return; }
   const rows=gate.milestones; console.log("NATIVE_STARTUP_CHECKPOINTS "+JSON.stringify(rows));
   if (rows[0].elapsedMs!==0 || rows.filter(row=>row.id==="camera").length!==1 || rows.find(row=>row.id==="unknown-private") || rows.find(row=>row.id==="hospital").elapsedMs-rows.find(row=>row.id==="camera").elapsedMs<400 || !rows.find(row=>row.id==="dock-frame") || !rows.find(row=>row.id==="rails-ready")) {console.error("FAIL invalid real checkpoint ledger");Qt.quit();return;}
   console.log("NATIVE_STARTUP_CHECKPOINT_PASS"); Qt.quit();
 }}
}'''
messages=[]
def message_handler(kind, context, message):
    messages.append(message); print(message)
qInstallMessageHandler(message_handler)
a=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    root=Path(tmp)
    source=(ROOT/"components/WidgetStartupCoordinator.qml").read_text()
    source=source.replace("import Quickshell\n","import MeasurementNative 1.0\n",1).replace("\nScope {","\nItem {",1)
    (root/"WidgetStartupCoordinator.qml").write_text(source)
    (root/"Fixture.qml").write_text(FIXTURE)
    e=QQmlApplicationEngine(); e.load(QUrl.fromLocalFile(str(root/"Fixture.qml")))
    assert e.rootObjects()
    QTimer.singleShot(8000,a.quit);a.exec()
assert "NATIVE_STARTUP_CHECKPOINT_PASS" in messages and not any(x.startswith("FAIL") or "TypeError" in x or "ReferenceError" in x for x in messages), messages
