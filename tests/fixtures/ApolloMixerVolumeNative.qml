// Stage at the checkout root and replace ../../widgets with widgets for Quickshell's config resolver.
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../widgets"

ShellRoot {
    QtObject { id: outputAudio; property real volume: 1.15 }
    QtObject { id: firstAudio; property real volume: 0.6 }
    QtObject { id: secondAudio; property real volume: 0.3 }
    QtObject { id: otherAudio; property real volume: 0.4 }
    QtObject { id: output; property int type: PwNodeType.AudioSink; property bool isStream: false; property bool ready: true; property var audio: outputAudio; property string nickname: "Fixture speakers" }
    QtObject { id: first; property int streamNumber: 11; property int type: PwNodeType.AudioOutStream; property bool isStream: true; property bool ready: true; property var audio: firstAudio; property var properties: ({"application.name": "Same app"}) }
    QtObject { id: second; property int streamNumber: 12; property int type: PwNodeType.AudioOutStream; property bool isStream: true; property bool ready: true; property var audio: secondAudio; property var properties: ({"application.name": "Same app"}) }
    QtObject { id: capture; property int type: PwNodeType.AudioInStream; property bool isStream: true; property bool ready: true; property var audio: otherAudio }
    QtObject { id: inventory; property var values: [output, first, second, capture] }
    QtObject { id: observer; property bool ready: true; property var nodes: inventory; property var defaultAudioSink: output }
    FloatingWindow {
        implicitWidth: 230
        implicitHeight: 300
        visible: true
        ApolloMixerVolumePane {
            id: pane
            anchors.fill: parent
            backend: observer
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
                check(pane.rows.length === 2, "only playback streams, siblings distinct");
                check(pane.displayVolume(outputAudio) === "115%", "boost not clamped on read");
                find(pane,"master-volume-down").leftClicked(null);
                check(near(outputAudio.volume,1.1), "actual button lowers boost without snap");
                const button = find(pane,"stream-volume-up");
                check(!!button, "narrow playback row mounted");
                button.leftClicked(null);
                check(near(firstAudio.volume,0.65) && near(secondAudio.volume,0.3), "only addressed stream changed");
                inventory.values = [output,second,capture];
                check(!pane.step(first,firstAudio,false,-5), "removed object refused");
                observer.defaultAudioSink = null;
                check(!pane.step(output,outputAudio,true,-5), "changed default refused");
                observer.ready = false;
                check(!pane.step(second,secondAudio,false,-5), "disconnected backend refused");
                console.warn("MIXER_VOLUME_PASS");
            } catch (err) {
                console.error("MIXER_VOLUME_FAIL " + err);
            }
            Qt.quit();
        }
    }
}
