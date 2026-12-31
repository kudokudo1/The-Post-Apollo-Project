import QtQuick
import QtTest
import Quickshell
import qs.services.input
import "widgets/cpuplus"
import "widgets/hub"
ShellRoot {
    id: h
    property int step: 0
    property int ticks: 0
    property int padReturns: 0
    TestEvent { id:pointer }
    QtObject {
        id:padOwner
        property var controls:[]
        property var draft:[]
        property var devices:[]
        property string status:"ready"
        property bool busy:false
        property bool armed:false
        signal selectedChanged()
    }
    Window { id:win;visible:true;width:600;height:900;color:"#17131f"
        CpuPlusSettingsKittyScrollPane { id:kitty;anchors.fill:parent;area:"devices";visible:h.step===0 }
        CpuPlusSettingsZellijScrollPane { id:zellij;anchors.fill:parent;area:"devices";visible:h.step===1 }
        CpuPlusSettingsScrollModePane { id:scrollMode;anchors.fill:parent;area:"devices";visible:h.step===2 }
        CpuPlusTabletPadPane { id:pad;anchors.fill:parent;area:"profile";owner:padOwner;visible:h.step===3;onBackRequested:h.padReturns++ }
        ApolloHubAppsExplore { id:apps;anchors.fill:parent;visible:h.step===4;selectedView:"details" }
        ApolloHubProcessesExplore { id:processes;anchors.fill:parent;visible:h.step===5;detailOpen:true }
        ApolloHubAudioStreams { id:audio;anchors.fill:parent;visible:h.step===6;detailsOpen:true }
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const c of item.children||[]){const v=find(c,name);if(v)return v;}
        return null;
    }
    function check(ok,msg) {
        if(!ok){console.error("BACK_CPU_HUB_FAIL",step,msg);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    function click(i) {
        const g=find(i,"backDaggerGlyph");
        if(!check(g&&g.rotation===90&&g.text==="\u0F12\uFE0E"&&i.available,"actual canonical rotated Dagger"))return false;
        for(let at=i.parent;at;at=at.parent){
            if(typeof at.contentY==="number"&&at.contentItem){
                const q=i.mapToItem(at.contentItem,0,0);
                at.contentY=Math.max(0,Math.min(at.contentHeight-at.height,q.y-4));
                break;
            }
        }
        return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    Timer { interval:250;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return;}
        win.requestActivate();if(!win.active)return;
        if(h.step===0){
            KittyScrollSettings.terminalMode=true;KittyScrollSettings.busy=false;ZellijScrollSettings.active=false;
            const b=h.find(kitty,"cpuKittyBack");if(!b||!b.visible)return;
            if(!h.check(h.click(b)&&!KittyScrollSettings.terminalMode,"Kitty to Sway"))return;h.step++;return;
        }
        if(h.step===1){
            ZellijScrollSettings.active=true;ZellijScrollSettings.busy=false;
            const b=h.find(zellij,"cpuZellijBack");if(!b||!b.visible)return;
            if(!h.check(h.click(b)&&!ZellijScrollSettings.active,"Zellij to Kitty"))return;h.step++;return;
        }
        if(h.step===2){
            ScrollModeSettings.modePage=true;ScrollModeSettings.busy=false;
            const b=h.find(scrollMode,"cpuScrollModeBack");if(!b||!b.visible)return;
            if(!h.check(h.click(b)&&!ScrollModeSettings.modePage,"Scroll lock to mouse sensitivity"))return;h.step++;return;
        }
        if(h.step===3){
            const b=h.find(pad,"cpuPadBack");if(!b||!b.visible)return;
            if(!h.check(h.click(b)&&h.padReturns===1,"Pad to Pen"))return;h.step++;return;
        }
        if(h.step===4){
            const b=h.find(apps,"hubAppsBack");if(!b||!b.visible)return;
            if(!h.check(h.click(b)&&apps.selectedView==="catalog","Apps to catalog"))return;h.step++;return;
        }
        if(h.step===5){
            const b=h.find(processes,"hubProcessesBack");if(!b||!b.visible)return;
            if(!h.check(h.click(b)&&!processes.detailOpen,"Processes to running"))return;h.step++;return;
        }
        if(h.step===6){
            const b=h.find(audio,"hubAudioBack");if(!b||!b.visible)return;
            if(!h.check(h.click(b)&&!audio.detailsOpen,"Audio to streams"))return;h.step++;return;
        }
        console.info("BACK_CPU_HUB_PASS all seven native return actions");Qt.quit();
    }}
}
