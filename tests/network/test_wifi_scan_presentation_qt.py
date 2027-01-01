"""Actual owner + exact NetworkW model reconciliation, synthetic scanner only.

Quickshell's native device observer is replaced by QObject-shaped fixtures: no
NetworkManager, real AP, credentials, process, or hardware changes. Qt Quick
executes the actual owner and ListModel/holder code; the visible delegate is
a minimal Text row, not a timing claim for full dashboard rendering.
"""
import os
from pathlib import Path
import sys
import tempfile
import time
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl, QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
baseline="--baseline" in sys.argv
source=(ROOT/"widgets/NetworkW.qml").read_text()
start=source.index("    ListModel{id:visibleRows;dynamicRoles:true}")
end=source.index("    readonly property string currentLabel",start)
model=source[start:end]
if "readonly property var projectedRows:" in source:
    model=source[source.index("    readonly property var projectedRows:"):start]+model
# Instrument count only, leaving every production operation in place.
model=model.replace("function syncVisibleRows(){","function syncVisibleRows(){ root.syncCalls++;",1)
model=model.replace("property var record:null","property var record:null; property int recordChanges:0; onRecordChanged:recordChanges++",1)
owner=(ROOT/"modules/NetworkWifiActions.qml").read_text()
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="wifi-native-burst-") as t:
    temp=Path(t)
    q=temp/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Scope.qml").write_text("import QtQuick\nItem { visible:false; width:0; height:0 }\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject {property bool running:false;property var command;property bool stdinEnabled:false;property var stdout;signal started();signal exited(int code,int status);onRunningChanged:if(running)throw new Error('Unexpected process');function write(s){throw new Error('Unexpected process')}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject {property string text:'';signal streamFinished()}\n")
    net=q/"Networking";net.mkdir()
    (net/"qmldir").write_text("module Quickshell.Networking\nsingleton WifiSecurityType 1.0 WifiSecurityType.qml\n")
    (net/"WifiSecurityType.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {enum Kind { Open, Wpa2Psk }}\n")
    modules=temp/"modules";modules.mkdir()
    (modules/"NetworkWifiActions.qml").write_text(owner)
    witness=temp/"Witness.qml"
    witness.write_text('''
import QtQuick
import "modules" as M
Item {
 id:root;width:320;height:540
 property string selectedMode:"wifi"
 property bool menuOpen:true
 property int syncCalls:0
 property int publishes:0
 property int heartbeat:0
 property double lastBeat:0
 property double maxGap:0
 property var inventory:[]
 property var savedPool:[]
 property var beforeHolder:null
 property var beforeRecord:null
 property int beforeChanges:0
 property var removed:null
 property var firstNative:null
 readonly property var rows:menuOpen?inventory:[]
 readonly property var wifiListRows:wifiActions.displayRows
 readonly property int shown:visibleRows.count
 readonly property int presentationCount:wifiActions.displayRows.length
 readonly property bool targetRejected:removed!==null&&!wifiActions.validTarget(removed)
 QtObject{id:backendFixture;property bool wifiEnabled:true;property bool wifiHardwareEnabled:true}
 QtObject{id:deviceFixture;property bool scannerEnabled:false;property string name:"synthetic"}
 M.NetworkWifiActions{id:wifiActions;backend:backendFixture;device:deviceFixture;networks:root.inventory;contextActive:root.menuOpen
   onDisplayRowsChanged:root.publishes++}
 Component{id:ap;QtObject{
   property var device:null;property string name:"";property int security:1
   property real signalStrength:.5;property bool known:false
   property bool connected:false;property bool stateChanging:false
 }}
 Timer{interval:8;repeat:true;running:true;onTriggered:{
   const now=Date.now();
   if(root.lastBeat>0)root.maxGap=Math.max(root.maxGap,now-root.lastBeat);
   root.lastBeat=now;root.heartbeat++;
 }}
 function resetHeartbeat(){lastBeat=Date.now();maxGap=0;}
 function initialize(){
   const stock=[];
   for(let k=0;k<160;k++)stock.push(ap.createObject(root,{device:deviceFixture,name:"Synthetic-"+(k%120),security:1,signalStrength:.5}));
   savedPool=stock;inventory=stock.slice(0,128);firstNative=stock[0];wifiActions.requestScan();
 }
 function captureIdentity(){beforeHolder=visibleRows.get(0).holder;beforeRecord=beforeHolder.record;beforeChanges=beforeHolder.recordChanges;}
 function sameHolder(){return visibleRows.get(0).holder===beforeHolder}
 function sameRecord(){return visibleRows.get(0).holder.recordChanges===beforeChanges}
 function burst(n,changed){
   // Same exact native QObject order and one signal change per callback.
   // Fresh array receipt mimics native model valuesChanged.
   for(let k=0;k<n;k++){
      if(changed){const net=inventory[5];net.signalStrength=(k%2===0?.65:.8);}
      inventory=inventory.slice();
   }
 }
 function removeRaw(){removed=inventory[10];inventory=inventory.filter(n=>n!==removed);}
 function stableOrder(){return visibleRows.get(0).holder.record.native===firstNative}
 function duplicateWitness(){
   const a=wifiActions.displayRows.filter(r=>r.name==="Synthetic-0");
   return a.length===2&&a[0].native!==a[1].native
       &&wifiActions.rowTarget(a[0])===a[0].native&&wifiActions.rowTarget(a[1])===a[1].native;
 }
 function finalSignal(){return wifiActions.displayRows.find(r=>r.native===inventory[5])?.signalStrength;}
 function retainedTarget(){return wifiActions.rowTarget(wifiActions.displayRows[0])===firstNative}
 function stopAndHide(){wifiActions.stopScan();inventory=[];}
 function restartAndFill(){inventory=savedPool.slice(0,128);wifiActions.requestScan();}
 function removeAndExternalStop(){
   removed=inventory[10];inventory=inventory.filter(n=>n!==removed);
   // Stop immediately, before the bounded presentation timer flushes.
   deviceFixture.scannerEnabled=false;inventory=[];
 }
 '''+model+'''
 ListView{
    anchors.fill:parent;clip:true;model:visibleRows;cacheBuffer:64;reuseItems:false
    delegate:Rectangle{
       required property var holder
       width:320;height:42;color:"#16051F"
       Text{anchors.centerIn:parent;color:"white";text:holder?.record?.name??""}
    }
 }
}
''')
    view=QQuickView();view.engine().addImportPath(str(temp))
    view.setSource(QUrl.fromLocalFile(str(witness)))
    assert view.status()==QQuickView.Ready, [e.toString() for e in view.errors()]
    root=view.rootObject();view.show();root.initialize();QTest.qWait(150)
    assert root.property("shown")==128 and root.property("presentationCount")==128
    root.captureIdentity()
    def burst(changed):
        startpub=root.property("publishes");startsync=root.property("syncCalls");root.resetHeartbeat()
        first=time.perf_counter();root.burst(48,changed);ms=(time.perf_counter()-first)*1000
        QTest.qWait(120)
        return ms,root.property("publishes")-startpub,root.property("syncCalls")-startsync,root.property("maxGap")
    unchanged=burst(False);changed=burst(True)
    print("WIFI_NATIVE_BURST",{"baseline":baseline,"unchanged_ms_publish_sync_heartbeat_gap":unchanged,
        "changed_ms_publish_sync_heartbeat_gap":changed,"heartbeat":root.property("heartbeat")})
    assert root.sameHolder() and root.stableOrder() and root.duplicateWitness()
    assert abs(root.finalSignal()-.8)<.001
    if not baseline:
        # One stable unchanged publication is unnecessary; bounded burst
        # produces at most one real presentation and one row reconcile.
        assert unchanged[1:3]==(0,0),unchanged
        assert changed[1]<=1 and changed[2]<=1,changed
        assert root.sameRecord(),"unchanged exact first row must keep object"
    root.removeRaw()
    assert root.property("targetRejected"),"raw exact membership invalidation must be immediate"
    QTest.qWait(120)
    root.stopAndHide();QTest.qWait(120)
    assert root.property("shown")>0 and root.retainedTarget(),"stop retains exact live native target"
    assert root.property("targetRejected"),"stale AP removed during scan must not gain action permission at stop"
    root.restartAndFill();QTest.qWait(120)
    root.removeAndExternalStop();QTest.qWait(120)
    assert root.retainedTarget(),"external stop retains still-observed exact AP"
    assert root.property("targetRejected"),"external stop before pending projection cannot promote removed AP"
    print("WIFI_SCAN_PRESENTATION_NATIVE_PASS")
