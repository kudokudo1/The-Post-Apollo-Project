import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

Item {
    id: live
    required property bool allowed
    required property var material

    property var choices: []
    property string selected: ""
    property bool target: false
    property bool recMuted: false
    property string phase: "off"
    property string failure: ""
    readonly property var chosen: choices.find(device => device.serial === selected) || null
    readonly property bool working: feed.running || phase === "starting" || phase === "live"
    readonly property string headline: phase === "live" ? "LIVE FEED\nPX-6 REC"
        : phase === "starting" ? "LIVE MODE\nCONNECTING" : "LIVE MODE\nFEED OFF"

    function list() {
        if (!allowed || working || listProcess.running) return;
        listProcess.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/px7_live_feed.py"), "--list"]);
    }
    function nextMic() {
        if (!allowed || working || !choices.length) return;
        const index = choices.findIndex(device => device.serial === selected);
        selected = choices[(index + 1) % choices.length].serial;
        failure = "";
    }
    function toggleFeed() {
        if (working) {
            stop();
            return;
        }
        if (!allowed || !chosen || !target || !recMuted) return;
        failure = "";
        phase = "starting";
        feed.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/px7_live_feed.py"), "--mic", selected]);
    }
    function stop() {
        if (!working) return;
        phase = "off";
        feed.running = false;
    }
    onAllowedChanged: {
        if (allowed) list();
        else {
            stop();
            selected = "";
            choices = [];
            target = false;
            recMuted = false;
            failure = "";
        }
    }

    Timer { interval: 1200; repeat: true; running: live.allowed && !live.working; onTriggered: live.list() }

    Process {
        id: listProcess
        stdout: SplitParser {
            onRead: function (line) {
                if (!live.allowed || live.working) return;
                try {
                    const data = JSON.parse(line);
                    if (data.state !== "choices" || !Array.isArray(data.devices)) return;
                    live.choices = data.devices.filter(item => typeof item.name === "string"
                        && typeof item.serial === "string" && /^[1-9][0-9]{0,19}$/.test(item.serial));
                    live.target = data.target === true;
                    live.recMuted = data.muted === true;
                    if (!live.chosen) live.selected = "";
                } catch (_) {}
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (live.allowed && !live.working && (exitCode !== 0 || exitStatus !== 0)) {
                live.target = false;
                live.choices = [];
            }
        }
    }

    Process {
        id: feed
        stdinEnabled: true
        stdout: SplitParser {
            onRead: function (line) {
                if (!live.allowed || live.phase === "off") return;
                try {
                    const data = JSON.parse(line);
                    if (data.state === "live" && live.phase === "starting") live.phase = "live";
                    else if (data.state === "failed" && typeof data.reason === "string") live.failure = data.reason;
                } catch (_) {}
            }
        }
        onExited: {
            if (live.allowed && live.phase !== "off" && !live.failure)
                live.failure = "LIVE FEED STOPPED";
            live.phase = "off";
            Qt.callLater(live.list);
        }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width
        spacing: 4

        GohuText {
            width: parent.width
            text: live.failure || (live.phase === "live" ? "REC FADER / USE HEADPHONES"
                : !live.target ? "ENABLE THE PX-6 MIX FIRST"
                : !live.recMuted ? "MUTE REC BEFORE ENABLING" : "MIC → PX-6 REC / STARTS MUTED")
            color: live.failure ? Colors.orange : Colors.cyan
            font.pixelSize: 8
            maximumLineCount: 2
            wrapMode: Text.WordWrap
        }

        ActionButton {
            objectName: "mediaDeckPx7LiveChooseMic"
            width: parent.width; height: 23
            label: live.chosen?.name || "CHOOSE MIC"
            labelPixelSize: 9
            Accessible.name: live.chosen ? "Choose next microphone, currently " + live.chosen.name : "Choose microphone"
            available: live.allowed && !live.working && live.choices.length > 0
            plasticMaterial: live.material
            moldedInkStates: true
            onTriggered: live.nextMic()
        }

        ActionButton {
            objectName: "mediaDeckPx7LiveEnable"
            width: parent.width; height: 23
            label: live.working ? "DISABLE FEED" : "ENABLE FEED"
            labelPixelSize: 9
            Accessible.name: live.working ? "Disable PX-7 live microphone feed"
                                          : "Enable selected microphone to the muted PX-6 REC channel"
            available: live.allowed && (live.working || (!!live.chosen && live.target && live.recMuted))
            plasticMaterial: live.material
            moldedInkStates: true
            onTriggered: live.toggleFeed()
        }
    }
}
