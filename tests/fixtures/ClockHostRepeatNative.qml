import QtQuick
import QtTest
import Quickshell
import qs.services.time
import "widgets"
ShellRoot {
    id: h
    property int stage: 0
    property int ticks: 0
    property int expectedGeneration: 0
    TestEvent { id: pointer }
    Window {
        visible: true; width: 920; height: 730
        Row { anchors.fill: parent; spacing: 10
            TimeSettingsPane { id: full; width: 455; height: parent.height; settingsSection: "all"; panelVisible:false; showClockPreview:false; showAutoTimeCheck:false }
            TimeSettingsCompact { id: compact; width:455; height:parent.height; settingsSection:"visual" }
        }
    }
    function find(i,n) { if(!i)return null; if(i.objectName===n&&i.visible)return i; for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null; }
    function click(i) {
        for(let p=i?.parent;p;p=p.parent) if(typeof p.contentY==="number" && p.contentItem){const q=i.mapToItem(p.contentItem,i.width/2,i.height/2);p.contentY=Math.max(0,Math.min(p.contentHeight-p.height,q.y-p.height/2));break;}
        return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)
    }
    function ck(ok,msg){if(!ok){console.error("CLOCK_HOST_REPEAT_FAIL",stage,msg);Qt.exit(1);}return ok;}
    function glyph(button){return find(button,"repeatLoadingOuroborosArtwork")}
    Timer { interval:100;repeat:true;running:true;onTriggered:{
        if(++h.ticks>180){h.ck(false,"deadline "+TimeSettings.hostReadLifecycle.phase);return;}
        const a=h.find(full,"timeHostRefreshFull"),b=h.find(compact,"timeHostRefreshCompact");
        if(!a||!b||!h.glyph(a)||!h.glyph(b))return;
        const life=TimeSettings.hostReadLifecycle;
        if(h.stage===0){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="idle"&&life.generation===0&&a.available&&b.available,"initial idle shared owner"))return;
            if(!h.ck(h.click(b),"actual compact refresh pointer"))return;h.stage++;return;
        }
        if(h.stage===1){
            if(!h.ck(TimeSettings.hostRefreshing&&life.phase==="running"&&life.generation===1&&!a.available&&!b.available
                &&h.glyph(a).animationActive&&h.glyph(b).animationActive&&h.glyph(a).filledTailCount===0
                &&TimeSettings.hostInfo.timezone!=="Fixture/Read1","actual two controls share one unknown-progress pending reader"))return;
            h.click(a);if(!h.ck(life.generation===1,"disabled sibling cannot duplicate"))return;h.stage++;return;
        }
        if(h.stage===2){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="success"&&h.glyph(a).filledTailCount===6&&h.glyph(b).filledTailCount===6
                &&TimeSettings.hostInfo.timezone==="Fixture/Read1"&&a.available&&b.available,"typed result plus successful exit confirms both"))return;
            if(!h.ck(h.click(a),"actual full pane refresh pointer"))return;h.stage++;return;
        }
        if(h.stage===3){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="failure"&&life.generation===2&&h.glyph(a).filledTailCount===0
                &&TimeSettings.hostInfo.timezone==="Fixture/Read1"&&TimeSettings.hostError==="HOST STATUS READ FAILED","valid payload plus failed exit preserves prior snapshot"))return;
            if(!h.ck(h.click(b),"actual retry pointer"))return;h.stage++;return;
        }
        if(h.stage===4){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="failure"&&life.generation===3&&TimeSettings.hostInfo.timezone==="Fixture/Read1"
                &&TimeSettings.hostError==="HOST STATUS UNAVAILABLE","malformed successful-exit payload refused"))return;
            if(!h.ck(h.click(a),"actual recovery refresh"))return;h.stage++;return;
        }
        if(h.stage===5){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="success"&&life.generation===4&&TimeSettings.hostInfo.timezone==="Fixture/Read4"
                &&a.available&&b.available&&h.glyph(a).filledTailCount===6,"later verified shared read recovers"))return;
            console.info("CLOCK_HOST_REPEAT_NATIVE_PASS");Qt.exit(0);
        }
    }}
}
