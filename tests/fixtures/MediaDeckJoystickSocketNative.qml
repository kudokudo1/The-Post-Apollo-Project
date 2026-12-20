// Stage at checkout root and run with a disposable hardware/audio-free Wayland session.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: witness
    MediaDeckW {
        id: deck
        menuOpen: true
        panelWidth: 520
        selectedOutput: Quickshell.screens[0]
        // One synthetic browsing row; do not request search/load/play.
        catalogSource: "direct-stream"
    }
    TestCase { id: input; when: false }
    property var stick: null
    property bool baseline: false
    property bool capturing: false
    property int phase: 0
    property int attempts: 0
    property point center
    Binding {
        target: witness.stick
        property: "socketDiameterReduction"
        when: witness.stick !== null && witness.baseline
        value: 0
        restoreMode: Binding.RestoreBindingOrValue
    }
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const hit = find(child, name);
            if (hit) return hit;
        }
        return null;
    }
    function check(ok, message) {
        if (!ok) { console.error("HIFI_SOCKET_FAIL", phase, message); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    Timer {
        interval: 380; repeat: true; running: true
        onTriggered: {
            if (witness.capturing) return;
            if (++witness.attempts > 62) { witness.check(false,"deadline"); return; }
            const frame = witness.find(deck.contentItem,"mediaDeckHousingFrame");
            const js = witness.find(frame,"mediaDeckTuningJoystick");
            const socket = witness.find(js,"selectorJoystickSocket");
            const backing = witness.find(js,"selectorJoystickSocketBacking");
            const face = ["Load","View","Back"].map(n=>witness.find(frame,"mediaDeckBrowser"+n+"Key"));
            if (!frame || frame.width !== deck.panelWidth || !js || !socket || !backing || face.some(x=>!x)) return;
            const art = socket.parent;
            const x = js.width / 2, y = js.restCenterY;
            const r = backing.mapToItem(frame,backing.width/2,backing.height/2);
            const cap = art.children.find(item => Math.abs(item.width - 76.8) < .02 && item.height === item.width);
            const faceSpan = Math.max(...face.map(k=>k.y+k.height)) - Math.min(...face.map(k=>k.y));
            if (!witness.check(!!cap && js.width===136 && js.height===160 && art.width===120
                    && faceSpan === (deck.panelWidth===520 ? 108 : 92)
                    && backing.width === (witness.baseline ? 121 : 117)
                    && socket.width === backing.width - 1, "only the ring and backing contract")) return;
            witness.stick = js;
            const localPhase = witness.phase % 4;
            if (localPhase === 0 || localPhase === 1) {
                if (js.socketLit || js.dragging || js.dx !== 0 || js.dy !== 0) return;
                if (localPhase === 0) witness.center = r;
                else if (!witness.check(Math.abs(r.x - witness.center.x + 2) < .02 && r.y===witness.center.y,
                        "larger backing shifts center left 2px and keeps its outer edge fixed")) return;
                witness.capturing = true;
                const suffix = deck.panelWidth + "-" + (witness.baseline ? "before" : "after");
                if (!js.grabToImage(result => {
                    if (!witness.check(result.saveToFile("/test/"+suffix+".png"), "native screenshot saved")) return;
                    witness.baseline = localPhase === 0;
                    ++witness.phase;
                    witness.capturing = false;
                })) witness.check(false,"native capture accepted");
                return;
            }
            if (!witness.check(js.interactive && !witness.baseline,"native input available")) return;
            if (localPhase === 2) {
                input.mousePress(js,x,y,Qt.LeftButton,Qt.NoModifier,20);
                if (!witness.check(js.dragging && js.socketLit,"center press grabs and powers the rim")) return;
                input.mouseMove(js,x+41,y+41,30,Qt.LeftButton);
                if (!witness.check(js.dragging && js.magnitude > 0.85,
                        "pointer deflects the unchanged cap near maximum throw")) return;
                const haloLoader = socket.children.find(item => item.sourceComponent !== undefined);
                if (!witness.check(haloLoader?.active && haloLoader.width === socket.width,
                        "halo follows the round rim and uses the real pressed state")) return;
                input.mouseRelease(js,x+41,y+41,Qt.LeftButton,Qt.NoModifier,20);
                if (!witness.check(!js.dragging,"native release clears grab")) return;
                input.mouseMove(deck.contentItem,10,15,20);
                ++witness.phase;
                return;
            }
            if (!witness.check(!js.dragging && !js.socketLit && deck.playbackController.loaded === null,
                    "release powers off without loading or playing a source")) return;
            if (deck.panelWidth === 520) { deck.panelWidth = 360; ++witness.phase; return; }
            console.warn("HIFI_SOCKET_METRICS_NATIVE_PASS");
            Qt.callLater(() => Qt.quit());
        }
    }
}
