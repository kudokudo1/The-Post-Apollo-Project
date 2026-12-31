import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.kill as Kill
import "widgets"
import "components"
import "services/tesseract" as Spatial
ShellRoot {
    id: h
    property int stage:0
    property int ticks:0
    readonly property int fixturePid:Number(Quickshell.env("PA_RESTART_PID"))
    readonly property double fixtureBirth:Number(Quickshell.env("PA_RESTART_BIRTH"))
    readonly property string fixtureComm:Quickshell.env("PA_RESTART_COMM")
    readonly property string fixtureApp:"org.example.PARestart"
    Spatial.WidgetGeometryStore{id:store}
    AppControlW{id:app;screen:Quickshell.screens[0];geometryStore:store;systemTelemetry:null;fanControl:null;menuOpen:true}
    TestEvent{id:pointer}
    FileView{id:marker;path:Quickshell.env("PA_RESTART_DIR")+"/replacement";blockLoading:true;printErrors:false}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(app.contentItem,n)}
    function check(ok,msg){if(!ok){console.error("APP_RESTART_FAIL",stage,msg);Qt.callLater(()=>Qt.exit(1));}return ok}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function observed(born,comm=fixtureComm){
        // The compositor receipt is synthetic and contains ONLY the isolated
        // child spawned by the private runner. The real KillStore gate still
        // checks the actual /proc birth, pidfd, and original exit.
        Kill.KillStore.telemetry.rows=[{_taskRecord:true,pid:fixturePid,ppid:1,startTicks:born,comm,user:"synthetic",state:"S",name:comm}];
        const w=Kill.KillStore.windowInventory;
        w.enabled=true;w.snapshot={windows:[{id:9001,pid:fixturePid,appId:fixtureApp,title:"PA Restart Fixture",name:"PA Restart Fixture",workspace:"1"}],outputs:[]};
        w.ready=true;w.loading=false;w.pending=false;w.error="";
    }
    function findConfirm(i,key){
        if(!i)return null;
        if(i.visible&&i.modelData?.key===key&&i.modelData?.choice!==undefined)return i;
        for(const c of i.children??[]){const x=findConfirm(c,key);if(x)return x;}
        return null;
    }
    Timer {interval:250;repeat:true;running:true;onTriggered:{
        if(++h.ticks>180){h.check(false,"timeout");return;}
        if(h.stage===0){
            const search=get("appControlSearchInput");if(!search)return;
            search.text="PA Restart Fixture";h.stage++;return;
        }
        const selected=app.selectedResult();
        if(!selected||String(selected.id||"").replace(/\.desktop$/i,"")!==h.fixtureApp){
            if(app.resultCount()>0)app.selectedResultIndex=0;return;
        }
        const b=get("appControlRestartApp"),gate=Kill.KillStore.actionGate;
        if(!b)return;
        if(h.stage===1){
            h.observed(h.fixtureBirth,"sway");
            if(!h.check(!app.canRestartSelectedApplication(),"protected target remains locked"))return;
            h.observed(h.fixtureBirth);
            if(!h.check(app.canRestartSelectedApplication()&&b.semanticColor===Colors.yellow&&b.label==="⟳","actual yellow canonical Reload"))return;
            const f=app.detailActionItem(b.detailIndex+1),k=app.detailActionItem(b.detailIndex+2);
            if(!h.check(f&&k&&app.detailActionItem(b.detailIndex)===b&&b.y<f.y&&f.y<k.y,"Restart above Freeze above Kill, keyboard indices"))return;
            app.detailFocused=true;app.selectedDetailActionIndex=b.detailIndex;app.ensureDetailActionVisible();h.stage++;return;
        }
        if(h.stage===2){
            h.observed(h.fixtureBirth);
            if(!h.check(h.click(b)&&app.destructiveConfirmOpen&&app.destructiveConfirmTargetPids[0]===h.fixturePid&&app.destructiveConfirmTargetStartTicks===h.fixtureBirth&&!gate.busy,"pointer only opens exact confirmation"))return;
            h.stage++;return;
        }
        if(h.stage===3){
            const cancel=h.findConfirm(app.contentItem,"cancel");if(!cancel)return;
            if(!h.check(h.click(cancel)&&!app.destructiveConfirmOpen&&!gate.busy,"actual cancel no restart"))return;
            h.observed(h.fixtureBirth+1);app.detailFocused=true;app.selectedDetailActionIndex=b.detailIndex;app.ensureDetailActionVisible();h.stage++;return;
        }
        if(h.stage===4){
            h.observed(h.fixtureBirth+1);
            if(!h.check(h.click(b)&&app.destructiveConfirmOpen,"stale identity review"))return;
            h.stage++;return;
        }
        if(h.stage===5){
            const confirm=h.findConfirm(app.contentItem,"confirm");if(!confirm)return;
            if(!h.check(h.click(confirm),"actual stale confirmation pointer"))return;
            h.stage++;return;
        }
        if(h.stage===6){
            if(gate.busy)return;
            if(!h.check(gate.feedback.includes("PROCESS IDENTITY NOT VERIFIED"),"live birth refused stale capture: "+gate.feedback))return;
            h.observed(h.fixtureBirth);app.detailFocused=true;app.selectedDetailActionIndex=b.detailIndex;app.ensureDetailActionVisible();h.stage++;return;
        }
        if(h.stage===7){
            h.observed(h.fixtureBirth);
            if(!h.check(h.click(b)&&app.destructiveConfirmOpen,"actual restart pointer"))return;
            h.stage++;return;
        }
        if(h.stage===8){
            const confirm=h.findConfirm(app.contentItem,"confirm");if(!confirm)return;
            if(!h.check(h.click(confirm),"actual restart confirmation pointer"))return;
            h.stage++;return;
        }
        if(h.stage===9){
            if(gate.busy)return;
            if(!h.check(gate.feedback.includes("ORIGINAL EXIT OBSERVED")&&gate.feedback.includes("LAUNCH ACCEPTED"),"actual identity owner result: "+gate.feedback))return;
            marker.reload();if(marker.text().trim()!=="after")return;
            console.info("APP_RESTART_NATIVE_PASS exact target, cancel, stale veto, confirmed observed exit and replacement");Qt.quit();
        }
    }}
}
