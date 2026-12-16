import QtQuick
import Quickshell
import "widgets/cpuplus"

ShellRoot {
    id: fixture
    QtObject {
        id: owner
        property var smallMode: ({width: 1280, height: 720, refresh: 59940})
        property var fullMode: ({width: 1920, height: 1080, refresh: 60000})
        property var first: ({name: "DP-1", rect: {x: -1920, y: 0, width: 1920, height: 1080},
            scale: 1, currentMode: fullMode, modes: [fullMode, smallMode]})
        property var second: ({name: "DP-2", rect: {x: 0, y: 0, width: 1920, height: 1080},
            scale: 1, currentMode: fullMode, modes: [fullMode]})
        property var outputs: [first, second]
        property bool busy: false
        property bool previewActive: false
        property bool previewAvailable: false
        property int previewRemainingSeconds: 0
        property string previewOutputName: ""
        property string statusText: ""
        property int trials: 0
        property int keeps: 0
        property int reverts: 0
        function previewMode(output, mode) {
            if (output !== first.name || mode.width !== smallMode.width || mode.refresh !== smallMode.refresh)
                fixture.fail("wrong mode payload");
            ++trials;
            previewOutputName = output;
            previewRemainingSeconds = 12;
            previewActive = true;
        }
        function keep() { ++keeps; previewActive = false; }
        function revert() { ++reverts; previewActive = false; }
        function refresh() {}
    }
    FloatingWindow {
        visible: true
        implicitWidth: 340
        implicitHeight: 530
        CpuPlusSwayOutputEditor { id: editor; anchors.fill: parent; controller: owner; outputName: "DP-1" }
    }
    function named(root, name) {
        if (root.objectName === name)
            return root;
        for (const child of root.children || []) {
            const hit = named(child, name);
            if (hit)
                return hit;
        }
        return null;
    }
    function fail(reason) { throw new Error(reason); }
    function check(ok, reason) { if (!ok) fail(reason); }
    Timer {
        interval: 150
        running: true
        onTriggered: {
            try {
                const preview = fixture.named(editor, "swayModePreviewButton");
                const keep = fixture.named(editor, "swayModeKeepButton");
                const revert = fixture.named(editor, "swayModeRevertButton");
                const status = fixture.named(editor, "swayModePreviewStatus");
                const map = fixture.named(editor, "swayModeProposedLayout");
                fixture.check(preview && keep && revert && status && map, "mounted controls missing");
                editor.modeKey = editor.keyFor(owner.smallMode);
                fixture.check(editor.proposal.gaps[0] === "DP-2" && map.visible, "proposal missing gap");
                preview.leftClicked(null);
                fixture.check(owner.trials === 0 && !keep.available && !revert.available, "unavailable capability");
                owner.previewAvailable = true;
                preview.leftClicked(null);
                fixture.check(owner.trials === 1 && status.text.includes("12s"), "mode dispatch/countdown");
                keep.leftClicked(null);
                fixture.check(owner.keeps === 1 && !owner.previewActive, "explicit Keep");
                preview.leftClicked(null);
                owner.previewRemainingSeconds = 0;
                keep.leftClicked(null);
                fixture.check(owner.keeps === 1 && !keep.available && revert.available, "expired Keep");
                revert.leftClicked(null);
                fixture.check(owner.reverts === 1 && !owner.previewActive, "explicit Revert");
                preview.leftClicked(null);
                owner.outputs = [owner.second];
                keep.leftClicked(null);
                fixture.check(!keep.available && owner.keeps === 1 && revert.available, "disconnected preview target");
                revert.leftClicked(null);
                fixture.check(owner.reverts === 2 && !preview.available, "disconnect recovery");
                console.info("SCREENS_MODE_NATIVE_PASS");
            } catch (err) {
                console.error("SCREENS_MODE_NATIVE_FAIL", err);
            }
            Qt.quit();
        }
    }
}
