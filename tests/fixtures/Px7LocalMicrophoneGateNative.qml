import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"

ShellRoot {
    id: proof
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelWidth: 480
        panelLeftMargin: 200
        splitHifiPlayers: false
        rightSidePanelOpen: true
        anchors.top: true
        anchors.left: true
    }
    property int phase: 0
    property int attempts: 0
    property string firstTake: ""
    function named(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children ?? []) {
            const hit = named(child,name); if (hit) return hit;
        }
        return null;
    }
    function require(ok, text) { if (!ok) throw Error(text); }
    function click(button, mouseButton) {
        require(button?.visible && button.enabled,"mounted grille unavailable");
        pointer.mouseClick(button,button.width/2,button.height/2,mouseButton,Qt.NoModifier,20);
    }
    Timer {
        interval: 180
        repeat: true
        running: true
        onTriggered: try {
            if (++proof.attempts > 110) throw Error("timeout");
            const capture=proof.named(deck.contentItem,"mediaDeckTakeCapture");
            const grille=proof.named(deck.contentItem,"mediaDeckRecorderMicrophoneGrille");
            const button=proof.named(deck.contentItem,"mediaDeckRecorderMicPickerButton");
            const live=proof.named(deck.contentItem,"mediaDeckPx7LiveControls");
            if (!capture || !grille?.visible || !button?.enabled || !live || !deck.recorderControlsReady) return;
            switch(proof.phase) {
            case 0:
                proof.require(deck.recorderMicEnabled && capture.canMemo && capture.canRecord,"initial local capture enabled");
                proof.click(button,Qt.RightButton);
                break;
            case 1:
                proof.require(!deck.recorderMicEnabled && !capture.canMemo && !capture.canRecord
                    && !capture.startMemo() && !capture.startCapture() && Qt.colorEqual(grille.ink,Colors.red),
                    "disabled red, refuses both mic paths");
                proof.click(button,Qt.LeftButton);
                break;
            case 2:
                if (deck.recorderOrbFeature && !live.micFace) return;
                proof.require((deck.recorderOrbFeature ? deck.recorderTakeBrowserOpen : deck.recorderInputPickerOpen)
                    && !deck.recorderMicEnabled,"left still opens source");
                deck.recorderInputPickerOpen=false;
                deck.recorderTakeBrowserOpen=false;
                deck.recorderInputPosition=1;
                break;
            case 3:
                // No actual playback source is fetched in this fixture;
                // the verified source shape is synthetic, not a real route.
                capture.sourceSerial="23";
                proof.require(capture.canRecord && !capture.canMemo,"non-mic stream remains available");
                deck.recorderInputPosition=0;
                proof.click(button,Qt.RightButton);
                proof.require(deck.recorderMicEnabled && capture.startMemo(),"re-enable and start memo");
                break;
            case 4:
                if (capture.phase!=="recording") return;
                proof.require(!button.sourceAvailable,"left source is blocked while recording");
                proof.click(button,Qt.RightButton);
                proof.require(!deck.recorderMicEnabled,"right remains available during memo");
                break;
            case 5:
                if (capture.busy || capture.phase!=="idle") return;
                proof.require(capture.lastTake.endsWith("memo.wav"),"memo graceful stop retained saved receipt");
                proof.firstTake=capture.lastTake;
                proof.click(button,Qt.RightButton);
                proof.require(capture.startCapture(),"normal mic starts when reenabled");
                break;
            case 6:
                if (capture.phase!=="recording") return;
                proof.click(button,Qt.RightButton);
                break;
            case 7:
                if (capture.busy || capture.phase!=="idle") return;
                proof.require(!deck.recorderMicEnabled && capture.lastTake.endsWith("record.wav")
                    && capture.lastTake!==proof.firstTake,"normal recording graceful stop kept both receipts");
                proof.click(button,Qt.RightButton);
                deck.recorderLiveMode=true;
                if (deck.recorderOrbFeature) deck.requestRecorderOrbInput(true);
                break;
            case 8:
                if (!live.allowed || !live.choices.length) return;
                live.nextMic();
                proof.require(live.feedActionAvailable,"verified synthetic REC target");
                live.toggleFeed();
                break;
            case 9:
                if (live.phase!=="live") return;
                proof.click(button,Qt.RightButton);
                proof.require(!deck.recorderMicEnabled,"live feed local disable");
                break;
            case 10:
                if (live.working || live.phase!=="off") return;
                proof.require(!live.feedActionAvailable && live.liveStatusText==="PX-7 MICROPHONE DISABLED",
                    "feed stopped and refuses future start");
                live.toggleFeed();
                proof.require(!live.working,"no hidden restart");
                console.info("PX7_LOCAL_MIC_GATE_NATIVE_PASS", deck.recorderOrbFeature ? "ORB" : "LEGACY"); stop(); Qt.quit(); return;
            }
            proof.phase++;
        } catch (error) {
            console.error("PX7_LOCAL_MIC_GATE_NATIVE_FAIL", proof.phase, String(error));
            stop(); Qt.exit(1);
        }
    }
}
