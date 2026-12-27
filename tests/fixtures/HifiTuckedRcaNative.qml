import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:proof
    TestEvent {id:pointer}
    TestCase {id:pause;when:false}
    MediaDeckW {
        id:deck
        menuOpen:true;contextTrayManualOpen:true;sideMixerOpen:true;rightSidePanelOpen:true;receiverBayOpen:true
        selectedOutput:Quickshell.screens[0];panelLeftMargin:720;panelTopMargin:120;panelWidth:520
        cordsVisible:true;splitHifiPlayers:false
    }
    property int phase:0; property int ticks:0; property bool stepping:false
    property var originalClaims:null;property var analog:null;property var placed:null
    property point parkedBefore;property point seamBefore
    function need(ok,why){if(!ok)throw Error(why)}
    function near(a,b){return a&&b&&Math.hypot(a.x-b.x,a.y-b.y)<1.5}
    function drag(item,dx,dy){const x=item.width/2,y=item.height/2;
        pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(item,x+dx,y+dy,30,Qt.LeftButton,Qt.NoModifier);pause.wait(180);
        pointer.mouseRelease(item,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
    Timer {interval:250;repeat:true;running:true
        onTriggered:try {
            if(proof.stepping)return;proof.stepping=true;
            proof.need(++proof.ticks<110,"timeout phase "+proof.phase);
            const cords=deck.trayRcaCordOwners;
            if(cords.length!==3||cords.some(c=>!c))return;
            if(!deck.layoutMotionSettled)return;
            // Route paint is coalesced after the physical socket update.
            // Observe the committed revision, regardless of whether that
            // revision contains a valid route. Never wait on expected paint.
            if(proof.phase===4 || proof.phase===6) {
                const relevant=proof.phase===4 ? [proof.placed] : cords;
                console.info("RCA_PHASE",proof.phase,JSON.stringify(relevant.map(c=>[c.endpointA.hasClaim,c.endpointA.paintHead,c.factoryTailTucked,c.endpointB.paintHead,!!c.route,c.paintPoseKey,c.presentedFrame?.key,c.endpointB.restSeat,c.endpointB.parked])));
                if(relevant.some(c=>c.paintPoseKey && c.presentedFrame?.key!==c.paintPoseKey))return;
            }
            switch(proof.phase){
            case 0:
                if(!cords.every(c=>c.endpointA.fitted && c.endpointA.paintHead && c.endpointB.paintHead && c.route))return;
                proof.originalClaims=Object.assign({},deck.digitalCordRegistry.claims);
                proof.analog=[].concat(...deck.receiverApolloSongLinks.map(c=>[c.endpointA,c.endpointB]))
                    .find(e=>e.socketKey.startsWith("px6:") && e.hasClaim && e.fitted);
                proof.need(!!proof.analog,"actual receiver-to-PX6 analog stock connection required");
                console.info("RCA_TUCK_OPEN",JSON.stringify(cords.map(c=>[c.cordId,c.endpointA.socketKey,c.endpointB.restSeat])));
                deck.contextTrayManualOpen=false;deck.sideMixerOpen=false;proof.phase++;return;
            case 1:
                if(deck.contextTrayMenuOpen || deck.contextTraySurfaceReserved || deck.sideMixerOpen) return;
                proof.need(cords.every(c=>c.endpointA.hasClaim && c.endpointA.socketKey===c.initialSocket
                    && c.factoryTailTucked && !c.endpointA.paintHead && !c.endpointB.paintHead && !c.route),"all untouched RCA stock tails tuck with collar without losing claim");
                for(const c of cords)proof.need(deck.digitalCordRegistry.claims[c.initialSocket]===proof.originalClaims[c.initialSocket],"exact claim retained");
                proof.need(proof.analog.hasClaim && !proof.analog.fitted && !proof.analog.paintHead,"valid hidden analog PX6 retained without painted head");
                deck.contextTrayManualOpen=true;deck.sideMixerOpen=true;proof.phase++;return;
            case 2:
                if(!cords.every(c=>c.endpointA.fitted && c.endpointB.paintHead && c.route))return;
                proof.placed=cords[0];proof.drag(proof.placed.endpointB,30,50);proof.phase++;return;
            case 3:
                proof.need(proof.placed.endpointB.parked && !proof.placed.endpointB.socketKey,"real pointer parks one independently placed mate");
                proof.parkedBefore=proof.placed.endpointB.restSeat;
                deck.contextTrayManualOpen=false;proof.phase++;return;
            case 4:
                // layoutMotionSettled can be true at either rail endpoint.
                // Require the requested closed tray's actual tucked pose,
                // independently of the cord paint outcome.
                if(deck.contextTrayMenuOpen || deck.contextTraySurfaceReserved) return;
                proof.need(proof.placed.endpointA.hasClaim && !proof.placed.endpointA.paintHead && !proof.placed.factoryTailTucked
                    && proof.placed.endpointB.paintHead && proof.placed.route,"placed remote mate remains visible and connected to the covered seam");
                proof.need(proof.near(proof.placed.endpointB.restSeat,proof.parkedBefore),"placed mate does not move with chassis");
                const covered=proof.placed.endpointA.witnessedHostContact;
                proof.need(covered && Math.abs(covered.point.x-deck.externalCordChassis.x-2)<.01,"covered endpoint converges on actual Hi-Fi left seam");
                proof.seamBefore=covered.point;
                deck.panelLeftMargin+=45;deck.panelTopMargin+=26;proof.phase++;return;
            case 5:
                const newCover=proof.placed.endpointA.witnessedHostContact;
                proof.need(newCover && Math.abs(newCover.point.x-deck.externalCordChassis.x-2)<.01 && newCover.point.x>proof.seamBefore.x,
                    "hidden socket cord seam follows actual PX5 move");
                proof.need(proof.near(proof.placed.endpointB.restSeat,proof.parkedBefore),"parked mate remains stable through movement");
                deck.contextTrayManualOpen=true;proof.phase++;return;
            case 6:
                if(!cords.every(c=>c.endpointA.fitted))return;
                proof.need(proof.near(proof.placed.endpointB.restSeat,proof.parkedBefore) && cords.every(c=>c.endpointA.hasClaim && c.route),"same claims reopen; manually placed mate preserved");
                console.info("HIFI_RCA_TUCK_NATIVE_PASS");Qt.quit();return;
            }
        } catch(e){console.error("HIFI_RCA_TUCK_NATIVE_FAIL",proof.phase,String(e));Qt.exit(1)}finally{proof.stepping=false}
    }
}
