import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/MediaDeckUtilityCaps.js" as Caps
ShellRoot {
    id: proof
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelWidth: 480
        panelLeftMargin: 650
        splitHifiPlayers: false
        keyboardPreviewOpen: true
        px2Open: true
        anchors.top: true
        anchors.left: true
    }
    property int phase: 0
    property int attempts: 0
    property int waitTicks: 0
    function named(item,name,predicate=null) {
        if (!item) return null;
        if (item.objectName===name && (!predicate || predicate(item))) return item;
        for (const child of item.children ?? []) {
            const result=named(child,name,predicate); if (result) return result;
        }
        return null;
    }
    function require(ok,msg) { if (!ok) throw Error(msg); }
    function settled(ok,msg) {
        if (ok) { waitTicks=0; return true; }
        if (++waitTicks>=7) throw Error(msg);
        return false;
    }
    function click(item,button) {
        require(item?.visible,"missing physical click target");
        pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,20);
    }
    property var owner: null
    function looseGrip(id) { return named(owner?.looseSurfaces[id]?.contentItem,"mediaDeckLooseTileGrip_"+id); }
    function moveLoose(id,x,y,release=true) {
        const grip=looseGrip(id),surface=owner.looseSurfaces[id];
        require(grip?.visible,"missing loose grip "+id);
        pointer.mousePress(grip,grip.width/2,grip.height/2,Qt.LeftButton,Qt.NoModifier,20);
        const at=surface.contentItem.mapToItem(grip,x,y);
        pointer.mouseMove(grip,at.x,at.y,30,Qt.LeftButton,Qt.NoModifier);
        if(release){ const end=surface.contentItem.mapToItem(grip,x,y);pointer.mouseRelease(grip,end.x,end.y,Qt.LeftButton,Qt.NoModifier,20); }
    }
    Timer {
        interval:350;repeat:true;running:true
        onTriggered: try {
            if(++proof.attempts>115)throw Error("timeout "+proof.phase);
            const p1=proof.named(deck.contentItem,"mediaDeckKeyboardBed",item=>item.modelMark==="PX//1");
            const p2=proof.named(deck.contentItem,"mediaDeckKeyboardBed",item=>item.modelMark==="PX//2");
            if(proof.phase!==9 && proof.phase!==10 && (!p1?.visible||!p2?.visible))return;
            if(!proof.owner) proof.owner=p1?.capCustody;
            const shared=proof.owner;
            proof.require(shared && Caps.inventoryValid(shared.state),"one exact conserved shared inventory");
            const a=proof.named(p1,"mediaDeckUtilityCapInput_27"), second=proof.named(p1,"mediaDeckUtilityCapInput_26"), dest=proof.named(p1,"mediaDeckUtilityCapInput_28");
            const b=proof.named(p2,"mediaDeckNoteCapInput_32"), l1=proof.named(deck.contentItem,"mediaDeckPx1CapResetLever");
            switch(proof.phase){
            case 0:
                proof.click(a,Qt.MiddleButton);break;
            case 1:
                if(!proof.settled(shared.held?.id==="px1:27"&&!!shared.held?.pose&&!!proof.looseGrip("px1:27"),"missing detached whole tile/pose: "+JSON.stringify(shared.held)))return;
                proof.require(!proof.named(a.parent,"mediaDeckUtilityShoulder_27").visible&&proof.named(a.parent,"mediaDeckExposedKeyswitch").visible,"entire square tile lifted, bare switch remains");
                proof.require(proof.named(shared.looseSurfaces["px1:27"].contentItem,"mediaDeckLooseInstrumentTileBase")?.visible&&proof.named(shared.looseSurfaces["px1:27"].contentItem,"mediaDeckLooseInstrumentTileCap")?.visible,"one whole tile base and cap on native loose surface");
                proof.click(b,Qt.LeftButton);break;
            case 2:
                if(!proof.settled(!shared.held&&p2.capAt(32)?.id==="px1:27","cross transfer failed"))return;
                proof.click(b,Qt.LeftButton);break;
            case 3:
                if(!proof.settled(p2.previewOctave===1,"initial cross function execution"))return;
                proof.click(b,Qt.MiddleButton);break;
            case 4:
                if(!proof.settled(!!proof.looseGrip("px1:27"),"lift existing swapped tile"))return;
                proof.moveLoose("px1:27",1420,1250);break;
            case 5:
                if(!proof.settled(!shared.held&&shared.parked.length===1,"drag to desktop did not park: "+JSON.stringify(shared.state)))return;
                proof.click(second,Qt.MiddleButton);break;
            case 6:
                if(!proof.settled(!!proof.looseGrip("px1:26")&&shared.held?.id==="px1:26","second loose tile unavailable"))return;
                proof.click(proof.looseGrip("px1:26"),Qt.RightButton);break;
            case 7:
                if(!proof.settled(shared.parked.length===2&&!shared.held,"second park failed"))return;
                if(!proof.settled(Object.keys(shared.looseSurfaces).length===2 && !!proof.looseGrip("px1:26") && !!proof.looseGrip("px1:27"),"one visual per parked part: "+JSON.stringify(Object.keys(shared.looseSurfaces))+" expected="+JSON.stringify(shared.looseIds)))return;
                const grip=proof.looseGrip("px1:26");pointer.mousePress(grip,grip.width/2,grip.height/2,Qt.LeftButton,Qt.NoModifier,20);break;
            case 8:
                if(!proof.settled(shared.activeGrabId==="px1:26","parked pickup did not acquire"))return;
                deck.keyboardPreviewOpen=false;deck.px2Open=false;break;
            case 9:
                if(!proof.settled(shared.pendingReclaim&&shared.activeGrabId==="px1:26","close must wait for exact active grab"))return;
                const releaseGrip=proof.looseGrip("px1:26");pointer.mouseRelease(releaseGrip,releaseGrip.width/2,releaseGrip.height/2,Qt.LeftButton,Qt.NoModifier,20);break;
            case 10:
                if(!proof.settled(!shared.held&&!shared.parked.length&&!shared.activeGrabId,"close reclaim still pending"))return;
                proof.require(shared.capAt("px2",32).id==="px1:27"&&shared.capAt("px1",27).id==="px2:32"&&shared.capAt("px1",26).id==="px1:26","close returned to pickup seats, preserved installed custom swap");
                deck.keyboardPreviewOpen=true;deck.px2Open=true;break;
            case 11:
                proof.click(b,Qt.MiddleButton);break;
            case 12:
                if(!proof.settled(!!proof.looseGrip("px1:27"),"reopened lift unavailable"))return;
                proof.moveLoose("px1:27",1420,1250);break;
            case 13:
                if(!proof.settled(shared.parked.length===1&&!shared.held,"park before incompatible drop"))return;
                const longTile=proof.named(p1,"mediaDeckNoteCapInput_32");
                const wrongTarget=shared.projectPoint("px1",longTile,longTile.width/2,longTile.height/2);
                proof.require(!!wrongTarget,"incompatible long-seat projection");
                proof.moveLoose("px1:27",wrongTarget.point.x,wrongTarget.point.y);break;
            case 14:
                if(!proof.settled(shared.parked.length===1&&!shared.held&&p1.capAt(32)?.id==="px1:32","incompatible drop returned exact parked tile"))return;
                const target=shared.projectPoint("px1",dest,dest.width/2,dest.height/2);
                proof.require(!!target,"target exact output projection");
                proof.moveLoose("px1:27",target.point.x,target.point.y);break;
            case 15:
                if(!proof.settled(!shared.held&&!shared.parked.length&&p1.capAt(28)?.id==="px1:27","parked cross-PX drag failed"))return;
                proof.click(dest,Qt.LeftButton);break;
            case 16:
                if(!proof.settled(p1.previewOctave===1,"parked transfer retained actual OCT+ function"))return;
                proof.click(dest,Qt.MiddleButton);break;
            case 17:
                if(!proof.settled(!!proof.looseGrip("px1:27"),"lift before reset"))return;
                proof.click(proof.looseGrip("px1:27"),Qt.RightButton);break;
            case 18:
                if(!proof.settled(shared.parked.length===1&&!shared.held,"park one before reset"))return;
                proof.click(second,Qt.MiddleButton);break;
            case 19:
                if(!proof.settled(!!proof.looseGrip("px1:26"),"lift second before reset"))return;
                proof.click(proof.looseGrip("px1:26"),Qt.RightButton);break;
            case 20:
                if(!proof.settled(shared.parked.length===2&&!shared.held,"park two before reset"))return;
                proof.click(a,Qt.MiddleButton);break;
            case 21:
                if(!proof.settled(shared.held?.id==="px2:32","hold third before reset"))return;
                proof.click(l1,Qt.MiddleButton);break;
            case 22:
                if(!proof.settled(JSON.stringify(shared.state)===JSON.stringify(Caps.factoryInventory()),"factory reset failed"))return;
                proof.require(p1.previewOctave===1,"factory reset left unrelated preview octave alone");
                console.info("PX12_PARKED_TILES_NATIVE_PASS");stop();Qt.quit();return;
            }
            proof.phase++;
        } catch(error){ console.error("PX12_PARKED_TILES_NATIVE_FAIL",proof.phase,String(error));stop();Qt.exit(1); }
    }
}
