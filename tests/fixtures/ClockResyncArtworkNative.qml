import QtQuick
import QtTest
import Quickshell
import qs.services.time
import "widgets"

// Actual Clock header and compact/full prepare-only actions, private CI seat.
// No Confirm action, external authorization, or host time change.
ShellRoot {
    id: h
    property int stage:0
    property int ticks:0
    property int readGeneration:0
    TestEvent { id: pointer }
    TimeW { id:panel; screen:Quickshell.screens[0]; menuOpen:true; keyboardActive:true; selectedModeIndex:0; settingsView:"sync" }
    Window {
        width:430;height:720;visible:h.stage>=5
        TimeSettingsPane { id:full; anchors.fill:parent; settingsSection:"all"; panelVisible:false; showResyncTrigger:true; showClockPreview:false; showAutoTimeCheck:false }
    }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function get(n){return find(panel.contentItem,n)}
    function click(i){for(let p=i?.parent;p;p=p.parent)if(typeof p.contentY==="number"&&p.contentItem){const q=i.mapToItem(p.contentItem,i.width/2,i.height/2);p.contentY=Math.max(0,Math.min(p.contentHeight-p.height,q.y-p.height/2));break;}return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,msg){if(!ok){console.error("CLOCK_RESYNC_ARTWORK_NATIVE_FAIL",stage,msg);Qt.exit(1);}return ok;}
    function staticArtwork(button,caption){
        const glyph=find(button,"resetOuroborosArtwork");
        return !!glyph && !find(button,"repeatLoadingOuroborosArtwork") && !find(button,"managedReloadLoadingArtwork")
            && (!caption || find(button,"resetRenderedCaption")?.text==="RESYNC");
    }
    function noActuation(){return !TimeSettings.resyncAuthPending&&!TimeSettings.authSessionActive
        &&!TimeSettings.ntpWorking&&!TimeSettings.timezoneAuthPending&&TimeSettings.resyncAuthPath==="NOT REQUESTED"
        &&TimeSettings.hostReadLifecycle.generation===h.readGeneration;}
    Timer { interval:150;repeat:true;running:true;onTriggered:{
        if(++h.ticks>110){h.check(false,"deadline");return;}
        if(h.stage===0){
            if(TimeSettings.hostRefreshing)return;
            const header=h.get("timeResyncOptionsButton");if(!header||!h.staticArtwork(header,false))return;
            h.readGeneration=TimeSettings.hostReadLifecycle.generation;
            if(!h.check(panel.selectedMode==="clock"&&!header.showLabel&&!header.loadingArtworkEnabled
                &&!panel.resyncPopupOpen&&!TimeSettings.resyncConfirmRequired&&h.noActuation(),"actual header static C10, original idle options"))return;
            if(!h.check(h.click(header),"actual header open pointer"))return;h.stage++;return;
        }
        if(h.stage===1){
            const header=h.get("timeResyncOptionsButton");
            if(!h.check(panel.resyncPopupOpen&&header.selected&&TimeSettings.resyncConfirmRequired&&TimeSettings.resyncStatus==="confirm"
                &&h.staticArtwork(header,false)&&h.noActuation(),"static header opens existing confirmation only"))return;
            if(!h.check(h.click(header),"actual same header close pointer"))return;h.stage++;return;
        }
        if(h.stage===2){
            if(!h.check(!panel.resyncPopupOpen&&!TimeSettings.resyncConfirmRequired&&TimeSettings.resyncStatus==="idle"&&h.noActuation(),"header closes and cancels only preparation"))return;
            const settings=h.get("timeMainMode_settings");if(!settings)return;
            if(!h.check(h.click(settings),"actual Clock settings navigation"))return;h.stage++;return;
        }
        if(h.stage===3){
            if(TimeSettings.hostRefreshing)return;
            const button=h.get("timeCompactResyncPrepare");if(!button||!h.staticArtwork(button,true))return;
            h.readGeneration=TimeSettings.hostReadLifecycle.generation;
            if(!h.check(panel.selectedMode==="settings"&&button.label==="RESYNC"&&button.resetArtwork&&!TimeSettings.resyncConfirmRequired&&h.noActuation(),"compact actual snake and retained caption"))return;
            if(!h.check(h.click(button),"compact preparation pointer"))return;h.stage++;return;
        }
        if(h.stage===4){
            const confirm=h.get("timeCompactResyncConfirm"),cancel=h.get("timeCompactResyncCancel");
            if(!h.check(!!confirm&&!!cancel&&TimeSettings.resyncConfirmRequired&&TimeSettings.resyncStatus==="confirm"&&h.noActuation(),"compact separate confirmation protected"))return;
            if(!h.check(h.click(cancel)&&!TimeSettings.resyncConfirmRequired&&h.noActuation(),"actual compact cancel"))return;
            panel.menuOpen=false;h.stage++;return;
        }
        if(h.stage===5){
            const button=h.find(full,"timeFullResyncPrepare");if(!button||!h.staticArtwork(button,true))return;
            h.readGeneration=TimeSettings.hostReadLifecycle.generation;
            if(!h.check(button.label==="RESYNC"&&button.resetArtwork&&!TimeSettings.resyncConfirmRequired&&h.noActuation(),"full shared prepare static C10 and caption"))return;
            if(!h.check(h.click(button),"actual full preparation pointer"))return;h.stage++;return;
        }
        if(h.stage===6){
            const confirm=h.find(full,"timeFullResyncConfirm"),cancel=h.find(full,"timeFullResyncCancel");
            if(!h.check(!!confirm&&!!cancel&&TimeSettings.resyncConfirmRequired&&TimeSettings.resyncStatus==="confirm"&&h.noActuation(),"full separate protected confirmation"))return;
            if(!h.check(h.click(cancel)&&!TimeSettings.resyncConfirmRequired&&TimeSettings.resyncStatus==="idle"&&h.noActuation(),"full actual cancel, no host operation"))return;
            console.info("CLOCK_RESYNC_ARTWORK_NATIVE_PASS");Qt.exit(0);
        }
    }}
}
