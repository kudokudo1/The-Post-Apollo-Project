import QtQuick
import QtQuick.Window
import Px7Proof 1.0
import Quickshell
import "widgets"
import "components"

ShellRoot {
    id: root
    Probe { id: pointer }
    readonly property string a: Quickshell.env("PX7_TEST_A")
    readonly property string b: Quickshell.env("PX7_TEST_B")
    QtObject {
        id: owner
        property var savedTakes: [root.a,root.b]
        property var savedTakeIdentities: ({[root.a]:"1:2:3:4:5",[root.b]:"6:7:8:9:10"})
        property bool trashBusy: false
        property bool recording: false
        property bool busy: false
        property bool paused: false
        property bool canRecord: false
        property int trashRequests: 0
        property int normalStops: 0
        property string requested: ""
        signal takeTrashed(string uri, string neighbor)
        function canTrashTake(uri) {
            return !trashBusy && !recording && savedTakes.includes(uri) && !!savedTakeIdentities[uri];
        }
        function trashTake(uri) {
            if (!canTrashTake(uri)) return false;
            trashRequests++; requested=uri; trashBusy=true; return true;
        }
        function stopCapture() { normalStops++; recording=false; return true; }
    }
    Window {
        id: win
        visible: true; width: 340; height: 160
        Item {
            id: controls; anchors.fill: parent
            MediaDeckRecorderPianoRow {
                id: piano; anchors.fill: parent
                transport: recorder
                shiftHeld: false
            }
            Item { id: focusSink; width: 1; height: 1 }
            MediaDeckPx7TrashFeedback {
                id: ring
                x: 280; y: 8; width: 50; height: 50; apertureRadius: 25
                feedback: recorder.trashReceiptFlash ? 2 : piano.trashArmed ? 1 : 0
            }
            MediaDeckRecorderTransport {
                id: recorder; anchors.fill: piano
                panelOpen: true
                faceOpen: true
                takeBrowserOpen: true
                recordPort: owner
                pianoOwner: piano
            }
        }
        Component.onCompleted: requestActivate()
    }
    function named(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const result=named(child,name); if (result) return result;
        }
        return null;
    }
    function check(ok, message) { if (!ok) throw Error(message); }
    Timer {
        interval: 180; running: true; repeat: false
        onTriggered: try {
            console.info("PX7_TEST_START");
            const stop=root.named(piano,"mediaDeckRecorderTransport_stop");
            root.check(!!stop && win.active,"native stop target/window active");
            const glyph=root.named(stop,"mediaDeckRecorderPianoGlyph_stop");
            root.check(glyph?.symbol==="stop" && !Qt.colorEqual(glyph.ink,Colors.red),"permanent STOP engraving");
            root.check(recorder.chooseTakeFromBrowser(root.a) && piano.trashEligible,"saved exact selection");
            pointer.mouse(stop,0,Qt.NoModifier);
            root.check(owner.trashRequests===0,"ordinary STOP cannot Trash");
            console.info("PX7_TEST_ORDINARY_PASS");
            // Changed URI during a held action must cancel; it must not trash the replacement.
            pointer.mouse(stop,1,Qt.ShiftModifier);
            root.check(piano.trashArmed && ring.feedback===1 && ring.visible,"Shift press arms actual key and quiet ring");
            root.check(recorder.chooseTakeFromBrowser(root.b),"change selection");
            pointer.mouse(stop,2,Qt.ShiftModifier);
            root.check(owner.trashRequests===0 && !piano.trashArmed,"selection changed while held");
            console.info("PX7_TEST_URI_PASS");
            // Replaced identity at the same URI also invalidates the pinned context.
            pointer.mouse(stop,1,Qt.ShiftModifier);
            owner.savedTakeIdentities=({[root.a]:"1:2:3:4:5",[root.b]:"6:7:8:9:11"});
            pointer.mouse(stop,2,Qt.ShiftModifier);
            root.check(owner.trashRequests===0,"identity changed while held");
            console.info("PX7_TEST_IDENTITY_PASS");
            // Shift released before pointer release must cancel.
            pointer.mouse(stop,1,Qt.ShiftModifier);
            pointer.mouse(stop,2,Qt.NoModifier);
            root.check(owner.trashRequests===0,"modifier release cancelled");
            console.info("PX7_TEST_RELEASE_PASS");
            // Ctrl+Shift is not the exact modifier.
            pointer.mouse(stop,0,Qt.ShiftModifier|Qt.ControlModifier);
            root.check(owner.trashRequests===0,"unrelated modifier refused");
            console.info("PX7_TEST_OTHER_MODIFIERS_PASS");
            // Recording still stops normally, never enters saved-take trash.
            owner.recording=true;
            pointer.mouse(stop,0,Qt.NoModifier);
            root.check(owner.normalStops===1 && owner.trashRequests===0,"normal recording Stop");
            console.info("PX7_TEST_RECORDING_STOP_PASS");
            // Keyboard focus loss cancels a pinned shifted key.
            stop.forceActiveFocus();
            pointer.key(stop,1,Qt.Key_Space,Qt.ShiftModifier);
            focusSink.forceActiveFocus();
            pointer.key(stop,2,Qt.Key_Space,Qt.ShiftModifier);
            root.check(owner.trashRequests===0,"focus loss cancelled keyboard gesture");
            console.info("PX7_TEST_FOCUS_PASS");
            // A deliberate keyboard chord uses the same exact owner as click.
            stop.forceActiveFocus();
            pointer.key(stop,0,Qt.Key_Space,Qt.ShiftModifier);
            root.check(owner.trashRequests===1 && owner.requested===root.b,"Shift keyboard dispatches exact selected take once");
            root.check(!recorder.trashReceiptFlash,"no flash on request");
            owner.takeTrashed(root.a,root.b);
            root.check(!recorder.trashReceiptFlash,"wrong receipt ignored");
            owner.savedTakes=[root.a];
            owner.takeTrashed(root.b,root.a);
            owner.trashBusy=false;
            root.check(recorder.trashReceiptFlash && ring.feedback===2 && recorder.browserSelection===root.a,"confirmed exact receipt flashes and selects existing neighbor");
            pointer.mouse(stop,0,Qt.ShiftModifier);
            root.check(owner.trashRequests===2 && owner.requested===root.a,"deliberate Shift pointer uses same exact owner");
            console.info("PX7_SHIFT_STOP_NATIVE_PASS");
            Qt.quit();
        } catch(error) { console.error("PX7_SHIFT_STOP_NATIVE_FAIL",error); Qt.exit(1); }
    }
}
