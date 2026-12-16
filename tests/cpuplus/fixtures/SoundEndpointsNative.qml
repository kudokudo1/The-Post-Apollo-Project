import QtQuick
import Quickshell
import "widgets/cpuplus"

ShellRoot {
    id: fixture
    QtObject {
        id: playback
        property int type: 5
        property int nodeId: 19
        property bool isStream: false
        property bool ready: true
        property string name: "output.speaker"
        property string description: "Speakers"
        property string nickname: "Fixture Speaker"
        property var properties: ({})
        property QtObject audio: QtObject { property real volume: 2.60; property bool muted: false }
    }
    QtObject {
        id: microphone
        property int type: 6
        property bool isStream: false
        property bool ready: true
        property string name: "input.microphone"
        property string description: "Fixture Microphone"
        property string nickname: ""
        property var properties: ({"device.profile.name":"fixture profile", "port.name":"fixture port"})
        property QtObject audio: QtObject { property real volume: 0.39; property bool muted: false }
    }
    QtObject {
        id: fakeStream
        property int type: 5
        property bool isStream: true
    }
    QtObject {
        id: replacement
        property int type: playback.type
        property int nodeId: playback.nodeId
        property bool isStream: false
        property bool ready: true
        property string name: playback.name
        property string description: playback.description
        property string nickname: playback.nickname
        property var properties: ({})
        property QtObject audio: QtObject { property real volume: 0.77; property bool muted: false }
    }
    QtObject {
        id: fakeBackend
        property bool ready: true
        property var defaultAudioSink: null
        property var defaultAudioSource: null
        property var preferredDefaultAudioSink: null
        property var preferredDefaultAudioSource: null
        property QtObject nodes: QtObject { property var values: [playback, fakeStream, microphone] }
    }
    CpuPlusAudioEndpointState { id: selection; backend: fakeBackend; sinkType: 5; sourceType: 6 }
    FloatingWindow {
        visible: true
        implicitWidth: 380
        implicitHeight: 340
        Row {
            anchors.fill: parent
            spacing: 3
            CpuPlusSettingsSoundPane { id: left; area: "overview"; owner: selection; width: 120; height: parent.height }
            CpuPlusSettingsSoundPane { id: middle; area: "subjects"; owner: selection; width: 120; height: parent.height }
            CpuPlusSettingsSoundPane { id: right; area: "details"; owner: selection; width: 120; height: parent.height }
        }
    }
    function find(root, predicate) {
        if (predicate(root)) return root;
        for (const child of root.children || []) {
            const candidate = find(child, predicate);
            if (candidate) return candidate;
        }
        return null;
    }
    function check(ok, reason) { if (!ok) throw new Error(reason); }
    Timer {
        interval: 150
        running: true
        onTriggered: {
            try {
                const speaker = fixture.find(middle, item => item.label === "OUT // Fixture Speaker");
                const mic = fixture.find(middle, item => item.label === "MIC // Fixture Microphone");
                const volume = fixture.find(left, item => item.objectName === "soundGainSlider");
                const readout = fixture.find(left, item => item.objectName === "soundLivePercent");
                const mute = fixture.find(left, item => item.objectName === "soundMuteButton");
                const make = fixture.find(right, item => item.objectName === "soundMakeDefaultButton");
                const status = fixture.find(right, item => item.objectName === "soundDefaultReadout");
                fixture.check(speaker && mic && volume && readout && mute && make && status, "mounted narrow UI");
                fixture.check(selection.endpoints.length === 2 && !selection.selected && !mute.available
                    && playback.audio.volume === 2.60 && !fakeBackend.preferredDefaultAudioSink, "mount must not write");
                speaker.leftClicked(null);
                fixture.check(readout.text.includes("260%") && playback.audio.volume === 2.60
                    && !fakeBackend.preferredDefaultAudioSink, "select must preserve boosted gain and default");
                volume.valueRequested(54);
                mute.leftClicked(null);
                make.leftClicked(null);
                fixture.check(playback.audio.volume === 0.54 && playback.audio.muted
                    && fakeBackend.preferredDefaultAudioSink === playback && !fakeBackend.defaultAudioSink,
                    "speaker change / preference differs from actual");
                fixture.check(status.text.includes("ACTIVE DEFAULT // Not reported") && status.text.includes("PREFERRED // Fixture Speaker"), "truthful defaults");
                volume.stepGestureActive = true;
                mic.leftClicked(null);
                volume.valueRequested(5);
                volume.stepGestureActive = false;
                fixture.check(microphone.audio.volume === 0.39 && playback.audio.volume === 0.54,
                    "old slider gesture must not mutate a new selected node");
                volume.valueRequested(70);
                mute.leftClicked(null);
                make.leftClicked(null);
                fixture.check(microphone.audio.volume === 0.70 && microphone.audio.muted
                    && fakeBackend.preferredDefaultAudioSource === microphone, "mic controls and default");
                speaker.leftClicked(null);
                fakeBackend.nodes.values = [replacement, microphone];
                volume.valueRequested(5);
                mute.leftClicked(null);
                make.leftClicked(null);
                fixture.check(!selection.selected && !selection.setPercent(playback, 12)
                    && replacement.audio.volume === 0.77 && !replacement.audio.muted,
                    "disconnect/reused node ID must not write");
                const soundFilter = fixture.find(middle, item => item.objectName === "soundFilterSound");
                const hardwareFilter = fixture.find(middle, item => item.objectName === "soundFilterHardware");
                const footer = fixture.find(middle, item => item.objectName === "soundFilterFooter");
                fixture.check(footer && soundFilter && hardwareFilter && soundFilter.visible
                    && hardwareFilter.visible && soundFilter.selected && !hardwareFilter.selected
                    && footer.y + footer.height === middle.height && footer.columns === 1,
                    "both filters are visible in the fixed narrow footer");
                const beforeY = footer.y;
                const before = [playback.audio.volume, microphone.audio.volume, playback.audio.muted,
                    microphone.audio.muted, fakeBackend.preferredDefaultAudioSink, fakeBackend.preferredDefaultAudioSource];
                hardwareFilter.leftClicked(null);
                fixture.check(selection.hardwareDetails && hardwareFilter.selected && !soundFilter.selected
                    && soundFilter.visible && hardwareFilter.visible && footer.y === beforeY, "hardware filter keeps footer fixed");
                soundFilter.leftClicked(null);
                fixture.check(!selection.hardwareDetails && soundFilter.selected && !hardwareFilter.selected
                    && soundFilter.visible && hardwareFilter.visible && footer.y === beforeY, "sound filter keeps footer fixed");
                const after = [playback.audio.volume, microphone.audio.volume, playback.audio.muted,
                    microphone.audio.muted, fakeBackend.preferredDefaultAudioSink, fakeBackend.preferredDefaultAudioSource];
                fixture.check(before.every((value,index) => value === after[index]), "filter navigation must not write audio");
                console.info("SOUND_ENDPOINTS_NATIVE_PASS");
            } catch (err) {
                console.error("SOUND_ENDPOINTS_NATIVE_FAIL", err);
            }
            Qt.quit();
        }
    }
}
