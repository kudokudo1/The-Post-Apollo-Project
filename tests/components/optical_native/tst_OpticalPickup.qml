import QtQuick
import QtTest
import "../../../widgets"

Item {
    id: fixture
    width: 270; height: 260
    MediaDeckOpticalSpindle { id: spindle; x: 8; y: 30; width: 254; height: 220 }
    MediaDeckOpticalDiscPickup {
        id: pickup
        anchors.fill: parent
        media: null
        spindle: spindle
        canSeat: true
        canSeatMedia: receipt => test.ready
        commitWaiting: receipt => test.waiting
    }
    SignalSpy { id: seated; target: pickup; signalName: "seatRequested" }
    SignalSpy { id: aborted; target: pickup; signalName: "seatAborted" }
    SignalSpy { id: timedOut; target: pickup; signalName: "seatTimedOut" }
    TestCase {
        id: test
        name: "OpticalDropOwnership"
        when: windowShown
        property bool ready: true
        property bool waiting: false
        function library(id, epoch = "exact-owner") {
            return {kind:"library", name:id, ref:{source:"local-mpd", id},
                    epoch, route:"optical:peer", folder:"/synthetic"}
        }
        function init() {
            fixture.height = 260;
            pickup.canSeat = true;
            test.ready = true;
            test.waiting = false;
            pickup.media = library("first.wav");
            pickup.externalMedia = null;
            pickup.externalHover = false;
            seated.clear();
            aborted.clear();
            timedOut.clear();
        }
        function cleanup() {
            pickup.canSeat = false;
        }
        function test_voicePostcardFitsCenterPinAtSixInchScale() {
            fixture.height = 398;
            const sixInch = spindle.fullDiameter * 1.27;
            verify(spindle.centerPinDiameter < sixInch * 6 / 160);
            verify(spindle.outerHubDiameter > sixInch * 6 / 160);
            verify(spindle.fitsVoicePostcard(sixInch));
            compare(spindle.discRectFor("voice-o-graph", sixInch).width, sixInch);
            compare(spindle.discRectFor("voice-o-graph", spindle.fullDiameter).width, 0);
            compare(spindle.discRectFor("dvd").width, spindle.fullDiameter);
        }
        function test_recordedReceiptKeepsCapturedDiameter() {
            const art = Qt.resolvedUrl("../../../assets/media/wav-apollo-disc.svg");
            const receipt = Object.freeze({kind:"take", ref:"file:///synthetic.wav",
                identity:"1:2:3:4:5", artwork:art, number:7, diameter:109});
            verify(spindle.miniDiameter !== receipt.diameter);
            verify(spindle.fitsPortableDiameter(receipt.diameter));
            verify(!spindle.fitsPortableDiameter(spindle.fullDiameter + 1));
            pickup.externalMedia = receipt;
            pickup.externalHover = true;
            compare(pickup.presentedMedia, receipt);
            compare(pickup.mountedDiameter, receipt.diameter);
            compare(spindle.discRectFor("mini-cd",receipt.diameter).width,receipt.diameter);
            const face = findChild(pickup,"mediaDeckOpticalPreviewTakeFace");
            verify(face);
            compare(face.disc,receipt);
            compare(face.width,receipt.diameter);
        }
        function test_blankReceiptKeepsCapturedDiameter_data() {
            return [{tag:"mini", kind:"mini-cdr", fraction:2/3},
                    {tag:"data", kind:"data-cdr", fraction:1},
                    {tag:"voice", kind:"voice-o-graph", fraction:1.27}];
        }
        function test_blankReceiptKeepsCapturedDiameter(data) {
            fixture.height = 398;
            const size = spindle.fullDiameter * data.fraction;
            const receipt = Object.freeze({kind:data.kind, ref:"", number:0,
                identity:"stock:"+data.kind, diameter:size,
                artwork:Qt.resolvedUrl("../../../assets/media/wav-apollo-disc.svg")});
            pickup.externalMedia = receipt;
            pickup.externalHover = true;
            compare(pickup.presentedMedia,receipt);
            compare(pickup.mountedDiameter,size);
            compare(spindle.discRectFor(data.kind,size).width,size);
            compare(spindle.discRectFor(data.kind,spindle.fullDiameter+1).width,0);
            const blank = findChild(pickup,"mediaDeckOpticalPreviewBlank");
            verify(blank.visible);
            verify(pickup.beginLanding(receipt));
            tryCompare(seated,"count",1,1200);
            compare(seated.signalArguments[0][0],receipt);
        }
        function test_sameExactIdentityAcrossObservation() {
            const captured = pickup.media;
            verify(pickup.beginLanding(captured));
            pickup.media = library("first.wav");
            tryCompare(seated, "count", 1, 1000);
            compare(seated.signalArguments[0][0], captured);
        }
        function test_rejectChangedRow() {
            verify(pickup.beginLanding(pickup.media));
            pickup.media = library("neighbor.wav");
            tryCompare(pickup, "landing", false, 1000);
            compare(seated.count, 0);
        }
        function test_rejectChangedOwner() {
            verify(pickup.beginLanding(pickup.media));
            pickup.media = library("first.wav", "new-owner");
            tryCompare(pickup, "landing", false, 1000);
            compare(seated.count, 0);
        }
        function test_noPreviewWhenNotReady() {
            test.ready = false;
            pickup.heldReceipt = pickup.media;
            verify(!pickup.inZone(pickup.well));
            verify(!pickup.beginLanding(pickup.media));
            pickup.heldReceipt = null;
        }
        function test_cancelNotifiesExactReceiptOnce() {
            const captured = pickup.media;
            verify(pickup.beginLanding(captured));
            pickup.canSeat = false;
            compare(pickup.landing, false);
            compare(aborted.count, 1);
            compare(aborted.signalArguments[0][0], captured);
            compare(seated.count, 0);
            compare(timedOut.count, 0);
            pickup.canSeat = true;
            verify(pickup.beginLanding(captured));
            tryCompare(seated, "count", 1, 1000);
            compare(aborted.count, 1);
        }
        function test_timeoutNotifiesExactReceiptOnce() {
            const captured = pickup.media;
            test.waiting = true;
            verify(pickup.beginLanding(captured));
            tryCompare(timedOut, "count", 1, 2500);
            compare(pickup.landing, false);
            compare(aborted.count, 1);
            compare(aborted.signalArguments[0][0], captured);
            compare(seated.count, 0);
        }
        function test_waitForReadOnlyStatus() {
            test.waiting = true;
            verify(pickup.beginLanding(pickup.media));
            tryCompare(pickup, "depth", 1, 1000);
            compare(seated.count, 0);
            verify(pickup.landing);
            test.waiting = false;
            tryCompare(seated, "count", 1, 1000);
        }
    }
}
