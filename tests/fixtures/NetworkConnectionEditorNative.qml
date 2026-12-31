import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "widgets"
import "modules" as Modules
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property int calls:0
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{top:true;left:true} implicitWidth:280;implicitHeight:70
    Modules.Network{id:dock;networkWindow:window;onConnectionEditorSettled:(ok,notice)=>{h.calls++;console.info("NETWORK_EDITOR_RECEIPT",ok,notice)}}
 }
 NetworkW{id:window;screen:Quickshell.screens[0];networkSource:dock}
 // The actual native Process invokes the fixed helper path. Only the
 // disposable native test root replaces that helper's executable with a
 // private test stub, never the real desktop connection editor.
 FileView{id:mode;path:Quickshell.env("PA_NETWORK_EDITOR_MODE");blockWrites:true;atomicWrites:true}
 function get(n,i=window.contentItem){if(i.objectName===n)return i;for(const c of i.children||[]){const q=get(n,c);if(q)return q;}return null;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function check(ok,reason){if(!ok){console.error("NETWORK_EDITOR_FAIL",step,reason);Qt.callLater(()=>Qt.exit(1));}return ok;}
 Timer{interval:150;repeat:true;running:true;onTriggered:{
    if(++h.ticks>100){h.check(false,"timeout");return;}
    if(h.step===0){mode.setText("fail");if(!h.check(h.click(dock)&&window.menuOpen,"actual launcher"))return;h.step++;return;}
    const b=h.get("networkManageConnections");
    if(h.step===1){if(!h.check(!b&&window.manageConnections()&&dock.connectionEditorBusy&&!dock.requestConnectionManager(),"retained explicit manager owner starts and refuses duplicate without standalone button"))return;h.step++;return;}
    if(h.step===2){if(dock.connectionEditorBusy)return;if(!h.check(h.calls===1&&window.menuOpen&&window.actionNotice.includes("EXITED (7)")&&!b,"nonzero real stub exit shown, overlay stays open"))return;mode.setText("success");h.step++;return;}
    if(h.step===3){if(!h.check(window.manageConnections()&&dock.connectionEditorBusy,"retry explicit retained owner"))return;h.step++;return;}
    if(h.step===4){if(dock.connectionEditorBusy)return;if(!h.check(h.calls===2&&!window.menuOpen&&dock.connectionEditorNotice.includes("ACCEPTED"),"successful external handoff clears overlay only after receipt"))return;
       if(!h.check(h.click(dock)&&window.menuOpen&&window.actionNotice.includes("ACCEPTED"),"reopen retains honest receipt"))return;mode.setText("running");h.step++;return;}
    if(h.step===5){if(!h.check(!b&&window.manageConnections()&&dock.connectionEditorBusy,"long-lived editor request through preserved owner"))return;h.step++;return;}
    if(h.step===6){if(dock.connectionEditorBusy)return;if(!h.check(h.calls===3&&!window.menuOpen&&dock.connectionEditorNotice.includes("PROCESS STARTED"),"running child receipt does not claim visible window"))return;console.info("NETWORK_EDITOR_NATIVE_PASS");Qt.quit();}
 }}
}
