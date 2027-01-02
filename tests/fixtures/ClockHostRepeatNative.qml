import QtQuick
import QtTest
import Quickshell
import qs.services.time
import "widgets"
import "widgets/cpuplus"
ShellRoot {
    id: h
    property int stage: 0
    property int ticks: 0
    property int expectedGeneration: 0
    property int offsetWrites: 0
    property int resetWriteBaseline: 0
    Connections { target:TimeSettings; function onPendingDocumentChanged(){ if(TimeSettings.pendingDocument!==null) h.offsetWrites++; } }
    TestEvent { id: pointer }
    Window {
        visible: true; width: 1220; height: 730
        Row { anchors.fill: parent; spacing: 10
            TimeSettingsPane { id: full; width: 400; height: parent.height; settingsSection: "all"; panelVisible:false; showClockPreview:false; showAutoTimeCheck:false }
            TimeSettingsCompact { id: compact; width:400; height:parent.height; settingsSection:"visual" }
            CpuPlusSettingsTimeAdvancedPane { id: advanced; width:400; height:parent.height; panelVisible:false }
        }
    }
    function find(i,n) { if(!i)return null; if(i.objectName===n&&i.visible)return i; for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null; }
    function reveal(i) {
        for(let p=i?.parent;p;p=p.parent) if(typeof p.contentY==="number" && p.contentItem){const q=i.mapToItem(p.contentItem,i.width/2,i.height/2);p.contentY=Math.max(0,Math.min(p.contentHeight-p.height,q.y-p.height/2));break;}
    }
    function click(i) {reveal(i);return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function calibrationColor(b,fill,ink,rim) {
        const art=find(b,"resetOuroborosArtwork");
        return b && art && Qt.colorEqual(b.fillColor,fill)&&Qt.colorEqual(b.foregroundColor,ink)
            && Qt.colorEqual(b.activeBorderColor,rim)&&Qt.colorEqual(art.ink,ink);
    }
    function ck(ok,msg){if(!ok){console.error("CLOCK_HOST_REPEAT_FAIL",stage,msg);Qt.exit(1);}return ok;}
    function glyph(button){return find(button,"repeatLoadingOuroborosArtwork")}
    Timer { interval:100;repeat:true;running:true;onTriggered:{
        if(++h.ticks>180){h.ck(false,"deadline "+TimeSettings.hostReadLifecycle.phase);return;}
        const a=h.find(full,"timeHostRefreshFull"),b=h.find(compact,"timeHostRefreshCompact"),c=h.find(advanced,"cpuPlusTimeHostRefresh");
        if(!a||!b||!h.glyph(a)||!h.glyph(b)||!c||!h.glyph(c))return;
        const life=TimeSettings.hostReadLifecycle;
        if(h.stage===0){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="idle"&&life.generation===0&&a.available&&b.available&&c.available,"initial idle shared owner"))return;
            if(!h.ck(h.click(b),"actual compact refresh pointer"))return;h.stage++;return;
        }
        if(h.stage===1){
            if(!h.ck(TimeSettings.hostRefreshing&&life.phase==="running"&&life.generation===1&&!a.available&&!b.available&&!c.available
                &&h.glyph(a).animationActive&&h.glyph(b).animationActive&&h.glyph(c).animationActive&&h.glyph(a).filledTailCount===0&&h.glyph(c).filledTailCount===0
                &&TimeSettings.hostInfo.timezone!=="Fixture/Read1","actual two controls share one unknown-progress pending reader"))return;
            h.click(a);h.click(c);if(!h.ck(life.generation===1,"disabled sibling cannot duplicate"))return;h.stage++;return;
        }
        if(h.stage===2){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="success"&&h.glyph(a).filledTailCount===6&&h.glyph(b).filledTailCount===6&&h.glyph(c).filledTailCount===6
                &&TimeSettings.hostInfo.timezone==="Fixture/Read1"&&a.available&&b.available&&c.available,"typed result plus successful exit confirms both"))return;
            if(!h.ck(h.click(c),"actual CPU++ refresh pointer"))return;h.stage++;return;
        }
        if(h.stage===3){
            if(TimeSettings.hostRefreshing)return;
            if(!h.ck(life.phase==="failure"&&life.generation===2&&h.glyph(a).filledTailCount===0&&h.glyph(c).filledTailCount===0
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
                &&a.available&&b.available&&c.available&&h.glyph(a).filledTailCount===6&&h.glyph(c).filledTailCount===6,"later verified shared read recovers"))return;
            console.info("CLOCK_HOST_REPEAT_NATIVE_PASS");h.stage++;return;
        }
        const cr=h.find(compact,"timeCalibrationCompactReset"),fr=h.find(full,"timeCalibrationFullReset");
        const plus=h.find(compact,"timeCalibrationCompact+1S"),minus=h.find(full,"timeCalibrationFull-1S");
        if(!cr||!fr||!plus||!minus)return;
        if(h.stage===6){
            if(!TimeSettings.canEdit||TimeSettings.storageState==="saving")return;
            if(!h.ck(TimeSettings.displayOffsetMs===0&&h.calibrationColor(cr,"#1B0623","#D16041","#D16041")
                &&h.calibrationColor(fr,"#1B0623","#D16041","#D16041")&&!plus.calibrationResetFace&&!minus.calibrationResetFace,"exact two idle red snakes, adjacent buttons unchanged"))return;
            if(!h.ck(h.click(plus),"actual compact +1 second"))return;h.stage++;return;
        }
        if(h.stage===7){
            if(TimeSettings.storageState==="saving")return;
            if(!h.ck(TimeSettings.displayOffsetMs===1000,"real display-only offset"))return;
            h.resetWriteBaseline=h.offsetWrites;h.reveal(cr);pointer.mouseMove(cr,cr.width/2,cr.height/2,20,Qt.NoButton,Qt.NoModifier);h.stage++;return;
        }
        if(h.stage===8){
            if(!h.ck(cr.hovered&&h.calibrationColor(cr,"#F2BE4E","#D16041","#D16041"),"actual compact hover yellow with red snake"))return;
            pointer.mousePress(cr,cr.width/2,cr.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
        }
        if(h.stage===9){
            if(!h.ck(cr.pressed&&h.calibrationColor(cr,"#D16041","#1B0623","#1B0623")
                &&TimeSettings.displayOffsetMs===1000&&h.offsetWrites===h.resetWriteBaseline,"actual held red face/dark snake, no early write"))return;
            pointer.mouseRelease(cr,cr.width/2,cr.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
        }
        if(h.stage===10){
            if(TimeSettings.storageState==="saving")return;
            if(!h.ck(TimeSettings.document.displayOffsetMs===0&&TimeSettings.displayOffsetMs===0
                &&h.offsetWrites===h.resetWriteBaseline+1&&!cr.pressed&&h.calibrationColor(cr,"#F2BE4E","#D16041","#D16041"),"release one actual reset receipt and hover restored"))return;
            // QtTest mouseClick on a different item isn't a physical hover
            // transition. Move the same pointer across the actual mounted row
            // and let layout/hover settle before the next press.
            h.reveal(minus);pointer.mouseMove(minus,minus.width/2,minus.height/2,20,Qt.NoButton,Qt.NoModifier);h.stage=101;return;
        }
        if(h.stage===101){
            if(!h.ck(!cr.hovered&&h.calibrationColor(cr,"#1B0623","#D16041","#D16041")&&minus.hovered,
                "compact actual hover leave: "+JSON.stringify([cr.hovered,cr.fillColor,cr.foregroundColor,minus.hovered])))return;
            if(!h.ck(h.click(minus),"actual full -1 second"))return;h.stage=11;return;
        }
        if(h.stage===11){
            if(TimeSettings.storageState==="saving")return;
            if(!h.ck(TimeSettings.displayOffsetMs===-1000&&h.calibrationColor(cr,"#1B0623","#D16041","#D16041"),
                "compact leaves hover and full actual offset: "+JSON.stringify([TimeSettings.displayOffsetMs,cr.hovered,cr.fillColor,h.offsetWrites])))return;
            h.resetWriteBaseline=h.offsetWrites;h.reveal(fr);pointer.mouseMove(fr,fr.width/2,fr.height/2,20,Qt.NoButton,Qt.NoModifier);h.stage++;return;
        }
        if(h.stage===12){
            if(!h.ck(fr.hovered&&h.calibrationColor(fr,"#F2BE4E","#D16041","#D16041"),"actual full hover face"))return;
            pointer.mousePress(fr,fr.width/2,fr.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
        }
        if(h.stage===13){
            if(!h.ck(fr.pressed&&h.calibrationColor(fr,"#D16041","#1B0623","#1B0623")
                &&TimeSettings.displayOffsetMs===-1000&&h.offsetWrites===h.resetWriteBaseline,"full held face and no write"))return;
            pointer.mouseRelease(fr,fr.width/2,fr.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
        }
        if(h.stage===14){
            if(TimeSettings.storageState==="saving")return;
            if(!h.ck(TimeSettings.document.displayOffsetMs===0&&h.offsetWrites===h.resetWriteBaseline+1&&h.offsetWrites===4
                &&h.calibrationColor(fr,"#F2BE4E","#D16041","#D16041"),"full exactly one durable reset, no host change"))return;
            console.info("CLOCK_CALIBRATION_RESET_NATIVE_PASS");Qt.exit(0);
        }
    }}
}
