// Stage at the checkout root and replace ../../widgets with widgets for Quickshell's config resolver.
import QtQuick
import QtTest
import Quickshell
import Quickshell.Services.Pipewire
import "../../widgets"

ShellRoot {
    TestEvent { id: pointer }
    QtObject { id: outputAudio; property real volume: 1.15; property bool muted: false }
    QtObject { id: firstAudio; property real volume: 0.6; property bool muted: false }
    QtObject { id: secondAudio; property real volume: 0.3; property bool muted: false }
    QtObject { id: otherAudio; property real volume: 0.4; property bool muted: false }
    QtObject { id: output; property int type: PwNodeType.AudioSink; property bool isStream: false; property bool ready: true; property var audio: outputAudio; property string nickname: "Fixture speakers"; property string name: "alsa_output.fixture_speakers" }
    QtObject { id: first; property int streamNumber: 11; property int type: PwNodeType.AudioOutStream; property bool isStream: true; property bool ready: true; property var audio: firstAudio; property var properties: ({"application.name": "Chromium", "application.process.binary": "ChatGPT"}) }
    QtObject { id: second; property int streamNumber: 12; property int type: PwNodeType.AudioOutStream; property bool isStream: true; property bool ready: true; property var audio: secondAudio; property var properties: ({"application.process.binary": "brave"}) }
    QtObject { id: capture; property int type: PwNodeType.AudioInStream; property bool isStream: true; property bool ready: true; property var audio: otherAudio }
    QtObject { id: micAudio; property real volume: 0.7; property bool muted: false }
    QtObject { id: input; property int type: PwNodeType.AudioSource; property bool isStream: false; property bool ready: true; property var audio: micAudio; property var properties: ({"media.class": "Audio/Source", "node.name": "alsa_input.fixture"}) }
    QtObject { id: monitor; property int type: PwNodeType.AudioSource; property bool isStream: false; property bool ready: true; property var audio: otherAudio; property var properties: ({"media.class": "Audio/Source", "node.name": "alsa_input.fixture.monitor"}) }
    QtObject { id: phones; property int type: PwNodeType.AudioSink; property bool isStream: false; property bool ready: true; property var audio: otherAudio; property string name: "bluez_output.fixture"; property string nickname: "Fixture headphones" }
    QtObject { id: virtualOutput; property int type: PwNodeType.AudioSink; property bool isStream: false; property bool ready: true; property var audio: otherAudio; property string name: "fixture_null_sink" }
    QtObject { id: inventory; property var values: [output, phones, virtualOutput, first, second, capture] }
    QtObject { id: observer; property bool ready: true; property var nodes: inventory; property var defaultAudioSink: output; property var preferredDefaultAudioSink: null; property var defaultAudioSource: input }
    FloatingWindow {
        implicitWidth: 230
        implicitHeight: 300
        visible: true
        ApolloMixerVolumePane {
            id: pane
            // Exercise a compact viewport even on a compositor that tiles
            // the fixture window to the entire output.
            width: Math.min(230, parent.width)
            height: Math.min(300, parent.height)
            backend: observer
            hardwareSettingsPath: Quickshell.env("MIXER_HARDWARE_TEST_PREFS")
            desktopApps: [
                {id: "chatgpt", name: "ChatGPT", command: ["chatgpt"], icon: "chatgpt"},
                {id: "brave-browser", name: "Brave", command: ["/usr/bin/brave-browser-stable"], icon: "brave-browser"}
            ]
        }
    }
    function check(value, label) {
        if (!value)
            throw new Error(label);
    }
    function near(a,b) { return Math.abs(a-b) < 0.0001; }
    function find(item,name) {
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const found = find(child,name);
            if (found) return found;
        }
        return null;
    }
    Timer {
        interval: 260
        running: true
        onTriggered: {
            try {
                const outputPicker = find(pane,"mixer-output-picker");
                const launcher = find(outputPicker,"mixer-output-launcher");
                check(launcher.width === launcher.height && launcher.label === "OUT" && outputPicker.x === 12,
                      "compact square OUT above first strip on left");
                check(pane.speakerOptions.length === 2 && pane.speakerOptions.indexOf(virtualOutput) < 0,
                      "physical speakers/headphones only");
                const hardware = find(pane,"mixer-hardware-output-slots");
                const slotStrip = find(hardware,"mixer-hardware-slot-strip");
                const addSlot = find(hardware,"mixer-hardware-add-slot");
                const click = item => pointer.mouseClick(item, item.width/2, item.height/2, Qt.LeftButton, Qt.NoModifier, 0);
                const restored = Quickshell.env("MIXER_HARDWARE_TEST_RESTORE") === "1";
                check(hardware.settingsReady && hardware.x >= outputPicker.x+outputPicker.width+8
                      && hardware.x+hardware.width <= pane.width-12 && hardware.knownOptions.length === 2,
                      "compact OUT stays put, new hardware strip fits and sees only physical outputs");
                if (restored) {
                    check(hardware.slots.length === 4 && hardware.slots[0]?.key === phones.name
                          && hardware.slots[3] === null && observer.preferredDefaultAudioSink === null,
                          "saved slots reopen with exact assignment and no writes");
                    console.warn("MIXER_HARDWARE_RESTORE_PASS");
                    Qt.quit(); return;
                }
                check(hardware.slots.length === 3 && hardware.slots.every(slot => slot === null)
                      && slotStrip.itemAtIndex(2).label === "A3" && addSlot.label === "+",
                      "A1–A3 start empty and plus is separate");
                check(click(slotStrip.itemAtIndex(0)) && hardware.opened && hardware.selectedSlot === 0,
                      "A1 pointer opens assignment");
                const devices = hardware.deviceList;
                check(devices && click(devices.itemAtIndex(1)) && hardware.slots[0]?.key === phones.name,
                      "A1 exact physical assignment by native click");
                check(observer.preferredDefaultAudioSink === null && observer.defaultAudioSink === output
                      && near(firstAudio.volume,0.6), "assigning A1 does not touch system or stream routes");
                pointer.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
                check(!hardware.opened && click(addSlot) && hardware.opened && hardware.selectedSlot === 3
                      && hardware.slots.length === 4 && hardware.slots[3] === null,
                      "plus creates and opens empty A4 without audio routing");
                pointer.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
                check(!hardware.opened && observer.preferredDefaultAudioSink === null,
                      "focused addon closes without route writes");
                console.warn("MIXER_HARDWARE_PASS");
                check(!pane.requestSpeaker(phones) && observer.preferredDefaultAudioSink === null,
                      "closed picker cannot write");
                const x = launcher.width / 2;
                const y = launcher.height / 2;
                const clickOut = () => check(pointer.mouseClick(launcher, x, y,
                    Qt.LeftButton, Qt.NoModifier, 0), "Qt delivered OUT click");
                clickOut();
                check(outputPicker.opened && observer.preferredDefaultAudioSink === null,
                      "opening is read-only");
                check(pointer.mousePress(launcher, x, y, Qt.LeftButton, Qt.NoModifier, 0),
                      "Qt delivered second OUT press");
                check(outputPicker.opened, "opener press must not dismiss as an outside press");
                check(pointer.mouseRelease(launcher,x,y,Qt.LeftButton,Qt.NoModifier,0),
                      "Qt delivered second OUT release");
                check(!outputPicker.opened && observer.preferredDefaultAudioSink === null,
                      "second OUT click closes and is read-only");
                clickOut();
                check(outputPicker.opened, "OUT can reopen once after a toggle");
                pointer.mouseClick(pane, pane.width - 4, 4, Qt.LeftButton, Qt.NoModifier, 0);
                check(!outputPicker.opened, "actual outside press still closes");
                clickOut();
                check(outputPicker.opened, "OUT can reopen after outside press");
                pointer.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
                check(!outputPicker.opened, "Escape still closes");
                clickOut();
                check(outputPicker.opened, "OUT can reopen after Escape");
                pane.monitoring = false;
                check(!outputPicker.opened && observer.preferredDefaultAudioSink === null,
                      "closing owner retires picker without selecting device");
                pane.monitoring = true;
                clickOut();
                check(outputPicker.opened, "owner can reopen OUT on next use");
                check(!pane.requestSpeaker(output) && !pane.requestSpeaker(virtualOutput), "current and virtual requests refused");
                inventory.values = [output, virtualOutput, first, second, capture];
                check(!pane.requestSpeaker(phones), "removed output object is refused");
                inventory.values = [output, phones, virtualOutput, first, second, capture];
                outputPicker.outputRequested(phones);
                check(observer.preferredDefaultAudioSink === phones && pane.output === output
                      && pane.speakerRequestStatus.includes("WAITING"), "request without actual ack does not relabel");
                check(!pane.requestSpeaker(phones), "duplicate preference is refused");
                const timeout = pane.data.find(item => item.objectName === "mixer-output-confirmation-timeout");
                timeout.triggered();
                check(pane.output === output && pane.speakerRequestStatus.includes("NOT CONFIRMED"),
                      "unacknowledged preference reports failure without relabeling");
                observer.defaultAudioSink = phones;
                check(pane.output === phones && pane.speakerRequestStatus.includes("CONFIRMED"), "observed default confirms request");
                observer.defaultAudioSink = output;
                clickOut();
                console.warn("MIXER_OUT_PASS toggle, outside, Escape, owner close, and output acknowledgement");
                check(pane.rows.length === 2, "only playback streams, siblings distinct");
                check(pane.displayVolume(outputAudio) === "115%", "boost not clamped on read");
                const master = find(pane,"master-volume-fader");
                const list = find(pane,"mixer-strip-list");
                list.positionViewAtIndex(2, ListView.Contain);
                list.forceLayout();
                const firstStrip = list.itemAtIndex(2);
                const app = firstStrip ? find(firstStrip,"stream-volume-fader") : null;
                check(!!master && !!app && !!list, "master and playback faders mounted");
                check(pane.input === input, "only exact current microphone is eligible");
                check(!outputAudio.muted && !micAudio.muted && !firstAudio.muted, "opening never writes mute");
                const muteButtons = [find(pane,"output-mute"), find(pane,"input-mute"), find(firstStrip,"stream-mute")];
                for (const button of muteButtons) {
                    check(button.redActionFace && Qt.colorEqual(button.color, button.idleFillColor)
                          && !button.selected && button.label === "MUTE" && button.washSafePerimeter
                          && !button.wideGlowEnabled, "black mute face uses a wash-safe red perimeter");
                    check(button.mapToItem(list.contentItem,0,button.height).y + 16 <= list.height,
                          "at least 16px inside the clipped viewport under the mute halo");
                    button.leftClicked(null);
                    check(button.selected && button.label === "UNMUTE"
                          && Qt.colorEqual(button.color, button.selectedFillColor), "canonical muted red face");
                }
                check(outputAudio.muted && micAudio.muted && firstAudio.muted && !secondAudio.muted,
                      "three distinct mute actions isolate exact endpoints and stream");
                check(near(outputAudio.volume,1.15) && near(micAudio.volume,0.7)
                      && near(firstAudio.volume,0.6), "mute preserves recorded gains");
                check(master.width === app.width && master.height === app.height, "identical instrument geometry");
                check(list.contentWidth > list.width, "compact viewport horizontally scrolls");
                master.requestStepDelta(-1);
                check(near(outputAudio.volume,1.14), "shared fader lowers boost without snap");
                app.requestStepDelta(1);
                check(near(firstAudio.volume,0.61) && near(secondAudio.volume,0.3), "only addressed stream changed");
                const microphone = list.itemAtIndex(1);
                const gain = find(microphone,"input-volume-fader");
                const meter = find(microphone,"microphone-peak-meter");
                check(gain.visible && meter.visible && meter.x + meter.width < gain.x,
                      "input meter and gain fader side by side at compact width");
                check(near(micAudio.volume,0.7) && pane.meterPeak === -1, "opening or muting does not touch gain");
                gain.requestStepDelta(1);
                check(near(micAudio.volume,0.71) && near(outputAudio.volume,1.14)
                      && near(firstAudio.volume,0.61) && pane.meterPeak === -1,
                      "explicit gain adjusts exact microphone only, not measured peak");
                gain.beginStepPreview(0);
                check(gain.stepGestureActive && near(micAudio.volume,0.71), "drag preview is not a write");
                observer.defaultAudioSource = monitor;
                check(!pane.setPercent(input,micAudio,"input",55)
                      && !pane.setPercent(monitor,otherAudio,"input",55)
                      && near(micAudio.volume,0.71), "lost source refuses a stale gain commit");
                check(pane.input === null && !pane.toggleMute(input,micAudio,"input")
                      && !pane.toggleMute(monitor,otherAudio,"input"), "stale and monitor inputs refused");
                check(pane.appIdentity(first).label === "ChatGPT" && pane.appIdentity(first).icon === "chatgpt", "verified installed desktop name and icon");
                const picker = find(pane, "mixer-source-picker");
                check(!!picker && pane.sourceRows.length === 2, "mounted picker seeded with verified sources");
                picker.sourceModeRequested("chatgpt", "hide");
                check(pane.stripRows.length === 3 && !pane.setPercent(first,firstAudio,"stream",5), "hidden source removed and refuses stale UI writes");
                picker.sourceModeRequested("chatgpt", "pin");
                inventory.values = [output,second,capture];
                check(pane.stripRows.length === 4 && pane.stripRows[3].retained.key === "chatgpt"
                      && pane.stripRows[3].node === null, "pinned idle strip retains identity without writable node");
                check(!pane.setPercent(first,firstAudio,"stream",5), "removed object refused");
                observer.defaultAudioSink = null;
                check(!pane.setPercent(output,outputAudio,"output",5), "changed default refused");
                observer.ready = false;
                check(!pane.setPercent(second,secondAudio,"stream",5), "disconnected backend refused");
                console.warn("MIXER_VOLUME_PASS");
            } catch (err) {
                console.error("MIXER_VOLUME_FAIL " + err);
            }
            Qt.quit();
        }
    }
}
