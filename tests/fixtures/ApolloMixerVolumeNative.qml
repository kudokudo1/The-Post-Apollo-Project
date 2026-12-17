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
    QtObject { id: first; property int streamNumber: 11; property int type: PwNodeType.AudioOutStream; property bool isStream: true; property bool ready: true; property var audio: firstAudio; property var properties: ({"application.name": "Chromium", "application.process.binary": "ChatGPT"}) }
    QtObject { id: second; property int streamNumber: 12; property int type: PwNodeType.AudioOutStream; property bool isStream: true; property bool ready: true; property var audio: secondAudio; property var properties: ({"application.process.binary": "brave"}) }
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
                check(pane.rows.length === 2, "only playback streams, siblings distinct");
                check(pane.displayVolume(outputAudio) === "115%", "boost not clamped on read");
                const master = find(pane,"master-volume-fader");
                const app = find(pane,"stream-volume-fader");
                const list = find(pane,"mixer-strip-list");
                check(!!master && !!app && !!list, "master and playback faders mounted");
                check(master.width === app.width && master.height === app.height, "identical instrument geometry");
                check(list.contentWidth > list.width, "compact viewport horizontally scrolls");
                master.requestStepDelta(-1);
                check(near(outputAudio.volume,1.14), "shared fader lowers boost without snap");
                app.requestStepDelta(1);
                check(near(firstAudio.volume,0.61) && near(secondAudio.volume,0.3), "only addressed stream changed");
                check(pane.appIdentity(first).label === "ChatGPT" && pane.appIdentity(first).icon === "chatgpt", "verified installed desktop name and icon");
                const picker = find(pane, "mixer-source-picker");
                check(!!picker && pane.sourceRows.length === 2, "mounted picker seeded with verified sources");
                picker.sourceModeRequested("chatgpt", "hide");
                check(pane.stripRows.length === 2 && !pane.setPercent(first,firstAudio,false,5), "hidden source removed and refuses stale UI writes");
                picker.sourceModeRequested("chatgpt", "pin");
                inventory.values = [output,second,capture];
                check(pane.stripRows.length === 3 && pane.stripRows[2].retained.key === "chatgpt"
                      && pane.stripRows[2].node === null, "pinned idle strip retains identity without writable node");
                check(!pane.setPercent(first,firstAudio,false,5), "removed object refused");
                observer.defaultAudioSink = null;
                check(!pane.setPercent(output,outputAudio,true,5), "changed default refused");
                observer.ready = false;
                check(!pane.setPercent(second,secondAudio,false,5), "disconnected backend refused");
                console.warn("MIXER_VOLUME_PASS");
            } catch (err) {
                console.error("MIXER_VOLUME_FAIL " + err);
            }
            Qt.quit();
        }
    }
}
