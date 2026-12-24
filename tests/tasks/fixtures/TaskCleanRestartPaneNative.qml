import QtQuick
import Quickshell
import "widgets/tasks" as Tasks

// Real review pane, synthetic SQLite inspection packets, never a host.
ShellRoot {
    id: witness
    readonly property var packets: JSON.parse(Quickshell.env("PA_TASK_CLEAN_RESTART_FIXTURES"))
    property bool menuOpen:false
    property bool reviewVisible:true
    property string route:"SQLITE"
    property int step:0
    property int ticks:0
    function require(ok,msg) { if (!ok) throw Error(msg); }
    QtObject {
        id: owner
        property var productionReview:null
        property string productionReviewError:""
        property bool productionReviewPending:false
        readonly property bool productionReviewAvailable: !productionReviewPending && (!started || failed)
        property bool failed:false
        property bool started:false
        property var fixturePacket:witness.packets.clean
        property bool refuse:false
        property bool revise:false
        property bool inspectError:false
        property int inspections:0
        property int confirmations:0
        property var confirmedIdentity:null
        function exactProductionIdentity(p) {
            return p && Object.keys(p).sort().join(",")==="digest,historyDigest,revision"
                && Number.isSafeInteger(p.revision) && p.revision>=0
                && /^[0-9a-f]{64}$/.test(p.digest) && /^[0-9a-f]{64}$/.test(p.historyDigest);
        }
        function inspectProduction() {
            if (!productionReviewAvailable) return false;
            inspections++;
            productionReview=null;
            productionReviewError="";
            productionReviewPending=true;
            Qt.callLater(function() {
                owner.productionReviewPending=false;
                if (owner.inspectError) { owner.productionReviewError="INSPECT_REFUSED"; return; }
                owner.productionReview=owner.fixturePacket;
                if (owner.revise) {
                    const p=owner.productionReview;
                    owner.productionReview=Object.assign({},p,{review:{
                        confirmed:false,identity:Object.assign({},p.review.identity,{historyDigest:"1".repeat(64)})}});
                }
            });
            return true;
        }
        function confirmProductionReview(exact,confirmed) {
            confirmations++;
            confirmedIdentity=exact;
            if (refuse || confirmed!==true || !productionReview
                    || exact.revision!==productionReview.review.identity.revision
                    || exact.digest!==productionReview.review.identity.digest
                    || exact.historyDigest!==productionReview.review.identity.historyDigest) return false;
            started=true;
            productionReview=null;
            return true;
        }
    }
    FloatingWindow {
        visible:true
        implicitWidth:460
        implicitHeight:540
        Tasks.TaskProductionReviewPane {
            id: pane
            anchors.fill:parent
            visible:witness.menuOpen && witness.reviewVisible
            widgetOpen:witness.menuOpen
            startupRoute:witness.route
            provider:owner
        }
    }
    function open(packet,refuse=false,revise=false,failed=false,inspectError=false) {
        menuOpen=false;
        owner.started=false; owner.failed=failed;
        owner.fixturePacket=packet; owner.refuse=refuse; owner.revise=revise; owner.inspectError=inspectError;
        owner.productionReview=null; owner.productionReviewError="";
        reviewVisible=true;
        menuOpen=true;
    }
    Timer {
        interval:100; repeat:true; running:true
        onTriggered: try {
            witness.require(++witness.ticks<150,"timeout phase "+witness.step);
            switch(witness.step) {
            case 0: witness.open(witness.packets.initial); break;
            case 1:
                witness.require(owner.confirmations===0 && pane.canConfirm,"initial review must be manual");
                witness.open(witness.packets.exit); break;
            case 2:
                witness.require(owner.confirmations===0 && pane.canConfirm,"unexpected writer exit manual");
                witness.open(witness.packets.interrupted); break;
            case 3:
                witness.require(owner.confirmations===0 && pane.canConfirm,"interrupted save manual");
                witness.open(witness.packets.successor); break;
            case 4:
                witness.require(owner.confirmations===0 && pane.canConfirm,"interrupted successor manual");
                witness.open(witness.packets.clean); break;
            case 5:
                witness.require(owner.confirmations===1 && owner.started,"clean automatic opening");
                witness.require(owner.confirmedIdentity.revision===witness.packets.clean.review.identity.revision
                    && owner.confirmedIdentity.digest===witness.packets.clean.review.identity.digest
                    && owner.confirmedIdentity.historyDigest===witness.packets.clean.review.identity.historyDigest,"exact identity forwarded");
                witness.open(witness.packets.clean,true); break;
            case 6:
                witness.require(owner.confirmations===2 && !owner.started && pane.canConfirm
                    && pane.automaticStatus.includes("REFUSED"),"auto-refusal remains manual");
                witness.reviewVisible=false; break;
            case 7: witness.reviewVisible=true; break;
            case 8:
                witness.require(owner.confirmations===2 && pane.canConfirm,"mode change must not retry");
                witness.open(witness.packets.clean,false,true); break;
            case 9:
                witness.require(owner.confirmations===2 && pane.canConfirm
                    && pane.automaticStatus.includes("CHANGED"),"same-opening revision race blocks auto");
                witness.open(witness.packets.clean,false,false,true); break;
            case 10:
                witness.require(owner.confirmations===2 && pane.canConfirm,"failed provider remains manual");
                witness.open(witness.packets.clean,false,false,false,true); break;
            case 11:
                witness.require(owner.confirmations===2 && pane.automaticStatus.includes("REFUSED"),"inspection refusal no auto");
                witness.open(witness.packets.clean); break;
            case 12:
                witness.require(owner.confirmations===3 && owner.started,"new actual clean opening can admit once");
                console.warn("TASK_CLEAN_RESTART_PANE_NATIVE_PASS"); Qt.quit(); return;
            }
            witness.step++;
        } catch(e) { console.error("TASK_CLEAN_RESTART_PANE_NATIVE_FAIL",e); Qt.exit(1); }
    }
}
