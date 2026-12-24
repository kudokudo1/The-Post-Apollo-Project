// Stage at checkout root. Run in a private Wayland/D-Bus namespace with no
// user records, no hardware, no network, and only the synthetic store below.
import QtQuick
import QtTest
import Quickshell
import "modules"

ShellRoot {
    id: witness
    TestCase { id: input; when: false }
    QtObject {
        id: fixtureStore
        property string storageState: "ready"
        property int writes: 0
        property var lastSave: null
        function recordForOutput(id, output) {
            return id === "cherry" ? {level:"expanded", position:null, positionDeferred:false,
                dimensionLocked:false, positionLocked:false, keepOpen:false, startupReopen:false} : null;
        }
        function save(id, value) {
            if (id !== "cherry") return false;
            lastSave = value;
            ++writes;
            return true;
        }
    }
    HyperVoice {
        id: cherry
        screen: Quickshell.screens[0]
        menuOpen: Quickshell.env("CHERRY_TESSERACT_ISOLATED") === "1"
        geometryStore: fixtureStore
        microphoneHost: null
        voiceConversationHost: null
        heldCompactPreview: false
        allowDevelopmentChat: false
    }
    property int phase: 0
    property int attempts: 0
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
        if (!ok) { console.error("CHERRY_TESSERACT_FAIL", phase, message); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    function quiet() {
        return !cherry.tomographVoiceBusy && !cherry.talkAvailable && !cherry.developmentRequested
            && !cherry.heldPreviewMounted && !cherry.heldPreviewInteractive;
    }
    function widthFor(target) {
        return Math.max(1, Math.min(target, cherry.screen.width - 73) - 122);
    }
    function heightFor(target) {
        return Math.max(1, Math.min(target, cherry.screen.height - 90) - 70);
    }
    Timer {
        interval: 150; repeat: true; running: true
        onTriggered: {
            if (++witness.attempts > 80) { witness.check(false, "deadline"); return; }
            const editor = cherry.legacyDraftEditor;
            let frame = editor;
            while (frame && frame.objectName !== "hyperVoicePanel") frame = frame.parent;
            const cube = witness.find(frame, "managedHeaderCube");
            const menu = witness.find(frame, "tesseractMenu");
            const slider = witness.find(menu, "tesseractSizeSlider");
            if (!cherry.geometryReady || !cube || (witness.phase > 0 && !menu) || !cherry.screen || !frame
                    || frame.width !== cherry.readerFootprint.width - 20) return;
            if (!witness.check(witness.quiet(), "all voice, mic and preview work remains inactive")) return;
            switch (witness.phase) {
            case 0:
                if (!witness.check(!menu, "Tesseract is unconstructed before first use")) return;
                if (!witness.check(cherry.sizeTick === 33 && fixtureStore.writes === 0
                        && cherry.readerFootprint.width === witness.widthFor(1000)
                        && cherry.readerFootprint.height === witness.heightFor(800),
                        "existing Expanded record restored exactly with no write")) return;
                editor.text = "Synthetic unsaved Cherry sizing draft";
                input.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,20);
                break;
            case 1:
                if (!slider?.visible || !menu.open || !menu.dimensionEnabled) return;
                if (!witness.check(slider.maximumValue === 100
                        && menu.ownerResizeStops.map(n=>n.tick).join(",") === "0,33,67,100",
                        "actual four-notch 0–100 control")) return;
                slider.valueRequested(50);
                break;
            case 2: {
                const ew = witness.widthFor(1000), eh = witness.heightFor(800);
                const ww = Math.round((ew + witness.widthFor(cherry.viewportWidth)) / 2);
                const wh = Math.round((eh + witness.heightFor(cherry.viewportHeight)) / 2);
                if (!witness.check(cherry.sizeTick === 50 && cherry.readerFootprint.width === Math.round((ew + ww)/2)
                        && cherry.readerFootprint.height === Math.round((eh + wh)/2)
                        && cherry.effectiveBottom === 80 && fixtureStore.writes === 0
                        && editor.text === "Synthetic unsaved Cherry sizing draft"
                        && !cherry.saveGeometry(false) && !cherry.geometrySaveAvailable,
                        "custom size interpolates, keeps anchor/draft and cannot persist as a preset")) return;
                input.mouseWheel(cube,cube.width/2,cube.height/2,0,120);
                break;
            }
            case 3:
                if (!witness.check(cherry.sizeTick === 67 && !cherry.geometrySaveAvailable,
                        "wheel lands on session-only fourth notch")) return;
                cherry.requestLocks(false,true);
                if (!witness.check(cherry.dimensionLocked && !cherry.requestSizeTick(100)
                        && !cherry.requestChassisLevel("fullscreen"),
                        "size lock blocks presets and continuous changes")) return;
                cherry.requestLocks(false,false);
                cherry.requestSizeTick(100);
                break;
            case 4:
                if (!witness.check(cherry.sizeTick === 100
                        && cherry.readerFootprint.width === witness.widthFor(cherry.viewportWidth)
                        && cherry.readerFootprint.height === witness.heightFor(cherry.viewportHeight)
                        && cherry.geometrySaveAvailable && cherry.saveGeometry(false)
                        && fixtureStore.writes === 1 && fixtureStore.lastSave.level === "large",
                        "fullscreen retains exact footprint and saves as existing legacy Large")) return;
                cherry.requestClose(true);
                if (!witness.check(!cherry.menuOpen && !cherry.requestSizeTick(0)
                        && fixtureStore.writes === 1, "closed reader refuses geometry requests")) return;
                console.warn("CHERRY_TESSERACT_NATIVE_PASS", cherry.screen.width, cherry.screen.height);
                Qt.callLater(() => Qt.quit());
                break;
            }
            ++witness.phase;
        }
    }
}
