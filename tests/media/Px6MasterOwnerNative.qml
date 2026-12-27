import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: proof
    MediaDeckPx6PrivateSpeakerMix {id: mix}
    // Same production home ring controller as mounted PX-6, fed by the
    // real isolated private MAIN mix, not the fake pointer fixture owner.
    MediaDeckPx6Menu {
        id: menu
        width:62; height:78; ready:true
        rangeFloor:-42; brightness:100
        masterOwner: mix
    }
    property int ticks:0
    property bool applied:false
    readonly property bool absent: Quickshell.env("PA_MASTER_ABSENT")==="1"
    readonly property real target: Number(Quickshell.env("PA_MASTER_TARGET"))
    Timer {interval:100;running:true;repeat:true
        onTriggered:{
            if (++proof.ticks>60) {
                console.error("PX6_MASTER_OWNER_FAIL",mix.requested,JSON.stringify(mix.masterReceipt),mix.masterTicket,mix.masterVolume);
                Qt.exit(1);return;
            }
            if(proof.absent) {
                if(!mix.requested || !mix.outputSerial || !mix.liveNodes.library)return;
                if(mix.masterAvailable || mix.requestMasterVolume(0.2)) {console.error("old manifest accepted master write");Qt.exit(1);return;}
                menu.beginRingGesture(); menu.ringTurn(-220); menu.endRingGesture();
                if (!menu.masterReadoutActive || menu.masterAvailable) { console.error("old manifest UI not unavailable"); Qt.exit(1); return; }
                console.info("PX6_MASTER_OWNER_UNAVAILABLE_PASS");Qt.quit();return;
            }
            if(!mix.masterAvailable)return;
            if(!proof.applied) {
                if(mix.requestMasterVolume(0.2,"stale") || mix.requestMasterVolume(-0.1) || mix.requestMasterVolume(1.1)
                    ){console.error("master write admission");Qt.exit(1);return;}
                const turns=Math.round((proof.target-mix.masterVolume)*50);
                menu.beginRingGesture(); menu.ringTurn(turns*22); menu.endRingGesture();
                if (!menu.masterReadoutActive || menu.masterGestureTicket) {console.error("master UI gesture lifecycle");Qt.exit(1);return;}
                proof.applied=true;return;
            }
            if(Math.abs(mix.masterVolume-proof.target)<.015 && Math.abs(menu.masterVolume-proof.target)<.015) {
                console.info("PX6_MASTER_OWNER_PASS",mix.masterVolume);Qt.quit();
            }
        }
    }
}
