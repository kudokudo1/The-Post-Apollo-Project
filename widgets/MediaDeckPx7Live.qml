import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

Item {
    id: live
    required property bool allowed
    property bool microphoneEnabled: true
    required property var material
    property Item controlsHost: null

    property string observedMic: ""
    property string verifiedMic: ""
    property int observationEpoch: 0
    readonly property bool micReady: !!observedMic && !!verifiedMic
    function probeMic() {
        if (!observedMic || observation.running) return;
        observation.epoch = observationEpoch;
        observation.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/px7_live_feed.py"),
                          "--mic-status", observedMic]);
    }
    onObservedMicChanged: {
        observationEpoch++;
        verifiedMic = "";
        micExpiry.stop();
        probeMic();
    }
    Timer { id: micExpiry; interval: 1900; onTriggered: live.verifiedMic = "" }
    Timer { interval: 950; repeat: true; running: !!live.observedMic; onTriggered: live.probeMic() }
    Process {
        id: observation
        property int epoch: -1
        stdout: SplitParser {
            onRead: function (line) {
                if (!live.observedMic || live.observationEpoch !== observation.epoch) return;
                try {
                    const result = JSON.parse(line);
                    if (result.state !== "mic-status" || result.request !== live.observedMic) return;
                    live.verifiedMic = typeof result.serial === "string"
                        && /^[1-9][0-9]{0,19}$/.test(result.serial) ? result.serial : "";
                    if (live.verifiedMic) micExpiry.restart();
                } catch (_) {}
            }
        }
        onExited: (code, status) => {
            if (live.observationEpoch !== observation.epoch) Qt.callLater(live.probeMic);
            else if (code || status) live.verifiedMic = "";
        }
    }


    property var choices: []
    property string selected: ""
    property bool target: false
    property bool recMuted: false
    property string phase: "off"
    property string failure: ""
    readonly property var chosen: choices.find(device => device.serial === selected) || null
    readonly property bool working: feed.running || phase === "starting" || phase === "live" || phase === "stopping"
    readonly property string headline: phase === "live" ? "LIVE FEED\nPX-6 REC"
        : phase === "starting" ? "LIVE MODE\nCONNECTING"
        : phase === "stopping" ? "LIVE MODE\nSTOPPING"
        : !microphoneEnabled ? "LIVE MODE\nMIC DISABLED" : "LIVE MODE\nFEED OFF"

    // Both the legacy controls and cap-clearance Orb view must read this
    // one owner projection rather than invent their own enabled state.
    readonly property string liveStatusText: !microphoneEnabled ? "PX-7 MICROPHONE DISABLED"
        : failure || (phase === "live" ? "REC FADER / USE HEADPHONES"
            : !target ? "ENABLE THE PX-6 MIX FIRST"
            : !recMuted ? "MUTE REC BEFORE ENABLING" : "MIC → PX-6 REC / STARTS MUTED")
    readonly property string feedActionLabel: phase === "stopping" ? "STOPPING FEED"
        : working ? "DISABLE FEED" : "ENABLE FEED"
    readonly property bool feedActionAvailable: allowed && microphoneEnabled && phase !== "stopping"
        && (working || (!!chosen && target && recMuted))

    function list() {
        if (!allowed || !microphoneEnabled || working || listProcess.running) return;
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
        if (!allowed || !microphoneEnabled || !chosen || !target || !recMuted) return;
        failure = "";
        phase = "starting";
        feed.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/px7_live_feed.py"), "--mic", selected]);
    }
    function stop() {
        if (!working || phase === "stopping") return;
        phase = "stopping";
        // The existing helper watches stdin even during source discovery,
        // then closes only its owned feed and connection on return.
        feed.write("stop\n");
    }
    onMicrophoneEnabledChanged: {
        if (microphoneEnabled) list();
        else stop();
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

    Timer { interval: 1200; repeat: true; running: live.allowed && live.microphoneEnabled && !live.working; onTriggered: live.list() }

    Process {
        id: listProcess
        stdout: SplitParser {
            onRead: function (line) {
                if (!live.allowed || !live.microphoneEnabled || live.working) return;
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
                if (!live.allowed || !live.microphoneEnabled || live.phase === "off" || live.phase === "stopping") return;
                try {
                    const data = JSON.parse(line);
                    if (data.state === "live" && live.phase === "starting") live.phase = "live";
                    else if (data.state === "failed" && typeof data.reason === "string") live.failure = data.reason;
                } catch (_) {}
            }
        }
        onExited: {
            if (live.allowed && live.phase !== "off" && live.phase !== "stopping" && !live.failure)
                live.failure = "LIVE FEED STOPPED";
            live.phase = "off";
            Qt.callLater(live.list);
        }
    }

    Column {
        visible: live.allowed && !live.controlsHost
        anchors.centerIn: parent
        width: parent.width
        spacing: 4

        GohuText {
            width: parent.width
            text: live.liveStatusText
            color: !live.microphoneEnabled ? Colors.red : live.failure ? Colors.orange : Colors.cyan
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
            label: live.feedActionLabel
            labelPixelSize: 9
            Accessible.name: live.working ? "Disable PX-7 live microphone feed"
                                          : "Enable selected microphone to the muted PX-6 REC channel"
            available: live.feedActionAvailable
            plasticMaterial: live.material
            moldedInkStates: true
            onTriggered: live.toggleFeed()
        }
    }
    Item {
        id: liveFace
        parent: live.controlsHost ?? live
        anchors.fill: parent
        visible: live.allowed && !!live.controlsHost
        readonly property real guard: live.controlsHost?.capClearance ?? 0
        readonly property real band: Math.max(0,height/2-guard)
        readonly property var orbSurface:live.controlsHost?.orbSurface ?? null
        MediaDeckPx7OrbCurvedText {
            id: liveStatusInk
            surfaceProjection:statusProjection
            font.family:"GohuFont 11 Nerd Font Mono"
            transform: MediaDeckPx7OrbSurfaceTransform { id: statusProjection; targetItem:liveStatusInk; surface:liveFace.orbSurface }
            opacity: statusProjection.surfaceOpacity
            width: parent.width
            height: liveFace.band*.53
            text: live.liveStatusText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: !live.microphoneEnabled ? Colors.red : live.failure ? Colors.orange : Colors.cyan
            font.pixelSize: Math.max(6,Math.min(9,height*.67))
            elide: Text.ElideRight
        }
        MediaDeckPx7OrbTextAction {
            objectName: "mediaDeckPx7OrbLiveChooseMic"
            orbSurface:liveFace.orbSurface
            width: parent.width
            y: liveFace.band*.53
            height: liveFace.band*.47
            label: live.chosen?.name || "CHOOSE MIC"
            Accessible.name: live.chosen ? "Choose next microphone, currently " + live.chosen.name : "Choose microphone"
            available: live.allowed && !live.working && live.choices.length > 0
            onTriggered: live.nextMic()
        }
        MediaDeckPx7OrbTextAction {
            objectName: "mediaDeckPx7OrbLiveEnable"
            orbSurface:liveFace.orbSurface
            width: parent.width
            y: parent.height-liveFace.band
            height: liveFace.band*.75
            label: live.feedActionLabel
            Accessible.name: live.working ? "Disable PX-7 live microphone feed"
                                          : "Enable selected microphone to the muted PX-6 REC channel"
            available: live.feedActionAvailable
            onTriggered: live.toggleFeed()
        }
    }

}
