import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "widgets"

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    readonly property int fixtureWidth: Number(Quickshell.env("PA_EMPRESS_WIDTH")) || 440
    readonly property var streams: Pipewire.ready ? Pipewire.nodes.values.filter(node =>
        node?.isStream && node.type === PwNodeType.AudioOutStream) : []
    PwObjectTracker { objects: root.streams }

    QtObject {
        id: syntheticTransportPlayer
        property string dbusName: "org.mpris.MediaPlayer2.Synthetic"
        property int uniqueId: 21
        property var metadata: ({})
    }

    FloatingWindow {
        visible: true
        implicitWidth: root.fixtureWidth
        implicitHeight: 330
        MediaDeckMprisStreamGain {
            id: gain
            width: parent.width - 22
            height: 31
            anchors.bottom: parent.bottom
            playerPickerEnabled: true
            audioAppPickerEnabled: true
            devicePickerEnabled: true
            player: syntheticTransportPlayer
            players: [syntheticTransportPlayer]
            onAudioOnlyRequested: gain.player = null
        }
    }

    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const result = find(child, name);
            if (result) return result;
        }
        return null;
    }

    function check(test, message) { if (!test) throw Error(message); }

    Timer {
        interval: 85
        repeat: true
        running: true
        onTriggered: try {
            root.check(++root.ticks < 160, "timeout " + root.phase);
            const a = root.streams.find(node => node.properties?.["node.name"] === "isolated-audio-app-alpha");
            const b = root.streams.find(node => node.properties?.["node.name"] === "isolated-audio-app-beta");
            if (root.phase === 0 && a?.audio && b?.audio) {
                const key = root.find(gain, "mpris-choose-player");
                root.check(key?.available, "Choose Player is available");
                key.leftClicked(null);
                root.check(gain.openAudioApps(), "open Audio Apps from the player chooser");
                root.phase++; return;
            }
            if (root.phase === 1 && a?.audio && b?.audio) {
                const choices = gain.audioApps();
                root.check(choices.length === 2 && !gain.ticket, "two exact rows and no default selection");
                root.check(gain.pickAudioApp(a), "explicitly choose alpha");
                root.phase++; return;
            }
            if (root.phase === 2 && gain.chosen === a) {
                root.check(gain.audioOnly && !gain.player && !gain.playableSelection, "audio ticket never grants MPRIS transport");
                root.check(Math.abs(a.audio.volume - 1) < .03 && Math.abs(b.audio.volume - 1) < .03,
                    "picking did not change audio");
                root.check(gain.setGain(40) && gain.toggleMute(), "selected exact stream can set volume and mute");
                root.phase++; return;
            }
            if (root.phase === 3 && Math.abs(a.audio.volume - .4) < .03 && a.audio.muted) {
                root.check(Math.abs(b.audio.volume - 1) < .03 && !b.audio.muted, "other same-named app stream untouched");
                console.info("AUDIO_APPS_DROP_ALPHA", root.fixtureWidth);
                root.phase++; return;
            }
            if (root.phase === 4 && !a) {
                root.check(!gain.ticket && !gain.setGain(27) && !gain.toggleMute(), "lost stream never retargets");
                root.check(Math.abs(b.audio.volume - 1) < .03 && !b.audio.muted, "remaining stream unchanged");
                console.info("AUDIO_APPS_NATIVE_PASS", root.fixtureWidth);
                Qt.quit();
            }
        } catch(error) {
            console.error("AUDIO_APPS_NATIVE_FAIL", error);
            Qt.exit(1);
        }
    }
}
