import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: test
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:520; panelLeftMargin:200
        splitHifiPlayers:false; anchors.top:true; anchors.left:true; shelfMediaPortOwner:shelf
        sideMixerOpen:true; opticalOpen:true
    }
    CredenzaW { id:shelf; menuOpen:true; sizeTick:33; screen:Quickshell.screens[0]; shelfMediaDeck:deck }
    property int phase:0
    property int ticks:0
    property var blank:null
    property var written:null
    property bool staleChecked:false
    function find(node,name,seen=[]) {
        if(!node||seen.includes(node))return null;
        if(node.objectName===name)return node;
        seen.push(node);
        for(const list of [node.children,node.data,node.resources]) {
            try {for(let i=0;i<(list?.length??0);i++){const result=find(list[i],name,seen);if(result)return result;}}catch(_){}
        }
        return null;
    }
    function activePrint(node,seen=[]) {
        if(!node||seen.includes(node))return null;
        if(node.objectName==="mediaDeckWrittenCdrPrint" && node.item)return node.item;
        seen.push(node);
        for(const list of [node.children,node.data,node.resources]) {
            try{for(let i=0;i<(list?.length??0);i++){const result=activePrint(list[i],seen);if(result)return result;}}catch(_){}
        }
        return null;
    }
    function printMatches(node,receipt) {
        const print=activePrint(node);
        if (!print) return false;
        check(print.fileName===receipt.name && print.fileSizeBytes===receipt.writtenReceipt.bytes
            && print.printMetadata.startsWith("WAV / "), "written receipt print mismatch");
        return true;
    }
    function check(ok,why) {if(!ok) throw Error(why);}
    function drop(surface) {
        const receipt=surface.disc;
        const spin=deck.opticalSpindleSeat;
        const pickup=find(deck.contentItem,"mediaDeckOpticalDiscPickup");
        const dest=deck.opticalPointOnOutput(pickup.well.x,pickup.well.y);
        surface.discGrabOffset=Qt.point(receipt.diameter/2,receipt.diameter/2);
        // Actual loose-surface drop handlers, including measured hole alignment
        // and existing landing animation; no direct seat assignment.
        deck.sharedPortableDiscDrop(surface,receipt,dest,false);
        deck.sharedPortableDiscDrop(surface,receipt,dest,true);
    }
    Timer {
        id:step
        interval:180; repeat:true; running:true
        onTriggered:try {
            if(++test.ticks>240)throw Error("timeout "+test.phase+" "+shelf.topMediaFeedback+" "+deck.opticalWriteNotice);
            const layout=test.find(shelf.contentItem,"shelfOrdinaryFiles");
            const owner=test.find(deck,"mediaDeckLooseDiscOwner");
            const face=test.find(deck.contentItem,"mediaDeckOpticalSidecarHousing");
            const play=test.find(face,"mediaDeckOpticalFaceKey_toggle");
            if(!layout || !owner || !face?.opticalControlsReady || !play || !deck.screen || layout.scanning) return;
            if(test.phase===0) {
                // Seed an exact stock object via the real loose-media owner,
                // then use the very same physical drop lane as a PX7-ejected blank.
                const d=deck.opticalSpindleSeat.fullDiameter;
                test.blank=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",ref:"",number:0,
                    caption:"DATA CD-R",diameter:d,artwork:Qt.resolvedUrl("assets/media/data-cdr-blank.svg")});
                check(owner.parkOpticalEject(test.blank,deck.opticalDiscPileMouth(),d),"stock issuance");
                test.phase++;return;
            }
            if(test.phase===1) {
                const s=owner.windows.find(w=>w.disc===test.blank);
                if(!s||!s.pilePickable) return;
                test.drop(s);test.phase++;return;
            }
            if(test.phase===2) {
                if(deck.opticalBlankDisc!==test.blank)return;
                check(!test.activePrint(face),"true blank must stay blank");
                if(layout.currentPath!==layout.homePath+"/Music"){layout.go(layout.homePath+"/Music",0);return;}
                const row=layout.rows.find(r=>r.name==="Silent.wav");
                if(!row)return;
                check(layout.selectRow(row),"exact shelf selection");
                test.phase++;return;
            }
            if(test.phase===3) {
                const key=test.find(layout,"shelfWriteCdr");
                if(!key?.visible || !key.available)return;
                check(pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual WRITE pointer");
                if(!test.staleChecked) {
                    const other=layout.rows.find(r=>r.name==="Other.wav");
                    check(other && layout.selectRow(other),"change selection during proof");
                    test.phase=8;return;
                }
                test.phase++;return;
            }
            if(test.phase===8) {
                if(shelf.pendingCd)return;
                check(deck.opticalBlankDisc===test.blank && !deck.opticalWriteIntent && !deck.opticalWrittenDisc,
                    "stale selection cannot dispatch write");
                check(layout.selectRow(layout.rows.find(r=>r.name==="Silent.wav")),"restore selected WAV");
                test.staleChecked=true;test.phase=3;return;
            }
            if(test.phase===4) {
                if(deck.opticalWriteIntent) {check(!deck.beginOpticalEject(),"eject while write in flight");return;}
                if(!deck.opticalWrittenDisc)return;
                test.written=deck.opticalWrittenDisc;
                if (!test.printMatches(face,test.written)) return;
                check(test.written!==test.blank && !deck.opticalBlankDisc && test.written.kind==="px9-data-cdr-written"
                    && test.written.diameter===test.blank.diameter && !play.available,"filled mechanical receipt; no autoplay");
                check(!deck.opticalWriteReady && !deck.requestOpticalCdrWrite({},null,shelf),"filled carrier cannot write again");
                check(deck.beginOpticalEject(),"exact filled eject");test.phase++;return;
            }
            if(test.phase===5) {
                const s=owner.windows.find(w=>w.disc===test.written);
                if(!s||!s.pilePickable||!test.printMatches(s.contentItem,test.written))return;
                check(!deck.opticalWrittenDisc,"filled receipt remains loose");
                test.drop(s);test.phase++;return;
            }
            if(test.phase===6) {
                if(!play.available || deck.opticalMountedReceipt!==test.written || !test.printMatches(face,test.written))return;
                check(play.action==="play","stopped cue");
                check(pointer.mouseClick(play,play.width/2,play.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual Play pointer");
                test.phase++;return;
            }
            if(test.phase===7 && play.action==="pause") {
                console.info("PX9_CDR_MOUNTED_PASS");step.running=false;Qt.exit(0);
            }
        } catch(e){console.error("PX9_CDR_MOUNTED_FAIL",e,e.stack);step.running=false;Qt.exit(1);}
    }
}
