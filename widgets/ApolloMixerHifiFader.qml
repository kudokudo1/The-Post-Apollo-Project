import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../services/media/MprisExactStreamSelection.js" as Exact
import "../components"

Item {
    id: strip
    property var insetPlastic: null
    property string muteRoute: ""
    property string muteRouteLabel: ""
    property color muteKeyPlastic: Colors.black
    // Bind to one live stream instance. A duplicate, teardown, or route
    // change clears the target rather than borrowing volume from a neighbor.
    readonly property var muteMatches: muteRoute && Pipewire.ready ? Pipewire.nodes.values.filter(node =>
        !!node && node.type === PwNodeType.AudioOutStream && node.isStream
        && (node.properties?.["node.name"] || node.name) === muteRoute) : []
    readonly property var muteNode: muteMatches.length === 1 ? muteMatches[0] : null
    // Tracking populates node metadata; defer it past the graph binding
    // so metadata refresh cannot re-enter the candidate calculation.
    property var trackedMuteNodes: []
    function refreshMuteTracking() {
        const node = muteNode;
        trackedMuteNodes = node ? [node] : [];
    }
    onMuteNodeChanged: Qt.callLater(refreshMuteTracking)
    PwObjectTracker { objects: strip.trackedMuteNodes }
    readonly property var muteTarget: {
        const node = muteNode;
        const serial = Exact.serial(node?.properties?.["object.serial"]);
        if (!node?.ready || !serial || typeof node.audio?.muted !== "boolean")
            return null;
        return { node, serial, audio: node.audio, route: muteRoute };
    }
    readonly property bool dedicatedMuted: !!muteTarget && muteTarget.audio.muted === true

    function toggleDedicatedMute(target, previousMuted) {
        if (target !== muteTarget || !target || !Pipewire.ready || !visible
                || muteMatches.length !== 1 || muteMatches[0] !== target.node
                || target.route !== muteRoute || !target.node.ready
                || target.node.audio !== target.audio
                || Exact.serial(target.node.properties?.["object.serial"]) !== target.serial
                || target.audio.muted !== previousMuted)
            return false;
        target.audio.muted = !previousMuted;
        return true;
    }
    property color gripColor: Colors.white
    property color levelLightColor: "transparent"
    property bool deckVolumeLighting: false
    property bool deckPointerInside: false
    property bool facetedGrip: false
    property var volumeActionPlastic: null
    property bool rightActionVisible: false
    property bool rightActionAvailable: false
    property string rightActionLabel: ""
    property string rightActionObjectName: ""
    property string rightActionAccessibleName: ""
    property int rightActionPreferredWidth: 0
    signal rightActionRequested()
    required property bool monitoring
    property bool horizontalPresentation: false
    property bool dedicatedRouteOnly: false
    property string dedicatedOwnerPeer: ""
    property bool dedicatedDeckRadioRoute: false
    property bool requireDedicatedPeer: false
    property bool dedicatedRouteSelected: Quickshell.env("POST_APOLLO_HIFI_DECK_OWNED") === "1"
    readonly property bool observesOwner: monitoring && (!dedicatedRouteOnly || dedicatedRouteSelected)
        && (!(requireDedicatedPeer || dedicatedDeckRadioRoute) || dedicatedOwnerPeer !== "")
    readonly property bool sliderHasFocus: scale.activeFocus
    property string epoch: ""
    property string gestureEpoch: ""
    property int gain: -1
    property string operation: ""
    property string requestPeer: ""
    property int targetGeneration: 0
    property int requestGeneration: -1
    property string note: "VERIFYING OWNER"
    property bool steadyGainControl: false
    readonly property bool gainVerified: observesOwner && epoch.length === 32 && gain >= 0
    readonly property bool available: gainVerified && (steadyGainControl || !command.running)
    property bool gainReplySettled: true
    property var deferredGain: null

    function finishGainCommand() {
        if (command.running || !gainReplySettled || !observesOwner) return;
        if (requestPeer !== dedicatedOwnerPeer || requestGeneration !== targetGeneration) {
            Qt.callLater(refresh);
            return;
        }
        const deferred = deferredGain;
        deferredGain = null;
        if (deferred && deferred.peer === dedicatedOwnerPeer && deferred.generation === targetGeneration
                && deferred.epoch === epoch && gainVerified)
            setGain(deferred.value);
    }

    function gainCommand(operation) {
        const args = ["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/media_controller_cli.py")];
        if (dedicatedRouteSelected && dedicatedDeckRadioRoute) {
            if (!dedicatedOwnerPeer) return [];
            args.push("--owned-deck-radio","--owned-deck-radio-peer",dedicatedOwnerPeer);
        } else if (dedicatedRouteSelected) {
            args.push("--owned-hifi");
            if (dedicatedOwnerPeer) args.push("--owned-hifi-peer",dedicatedOwnerPeer);
        }
        args.push(operation);
        return args;
    }

    function refresh() {
        if (!observesOwner || command.running || !gainReplySettled)
            return;
        operation = "read";
        requestPeer = dedicatedOwnerPeer;
        requestGeneration = targetGeneration;
        gainReplySettled = false;
        command.exec(gainCommand("hifi-gain-read"));
    }
    function setGain(value) {
        if (!available || !Number.isInteger(value) || value < 0 || value > 100
                || (scale.stepGestureActive && strip.gestureEpoch !== epoch))
            return;
        if (command.running || !gainReplySettled) {
            if (steadyGainControl)
                deferredGain = { value, peer: dedicatedOwnerPeer, generation: targetGeneration, epoch };
            return;
        }
        if (value === gain) return;
        operation = "set";
        requestPeer = dedicatedOwnerPeer;
        requestGeneration = targetGeneration;
        gainReplySettled = false;
        command.exec(gainCommand("hifi-gain-set").concat([epoch, String(value)]));
    }
    onDedicatedOwnerPeerChanged: invalidateTarget()
    onDedicatedDeckRadioRouteChanged: invalidateTarget()
    function invalidateTarget() {
        ++targetGeneration;
        deferredGain = null;
        epoch = "";
        gain = -1;
        gestureEpoch = "";
        if (command.running) command.running = false;
        else if (observesOwner) Qt.callLater(refresh);
    }
    Component.onCompleted: refresh()
    onObservesOwnerChanged: {
        ++targetGeneration;
        deferredGain = null;
        if (observesOwner) refresh();
        else {
            epoch = "";
            gain = -1;
            gestureEpoch = "";
            note = "VERIFYING OWNER";
            command.running = false;
        }
    }

    Process {
        id: command
        onExited: Qt.callLater(strip.finishGainCommand)
        stdout: StdioCollector {
            onStreamFinished: {
                strip.gainReplySettled = true;
                Qt.callLater(strip.finishGainCommand);
                if (!strip.observesOwner || strip.requestPeer !== strip.dedicatedOwnerPeer
                    || strip.requestGeneration !== strip.targetGeneration) return;
                try {
                    const result = JSON.parse(text);
                    const current = result && result.ok && result.result;
                    if (!current || !/^[0-9a-f]{32}$/.test(current.epoch)
                            || !Number.isInteger(current.percent) || current.percent < 0 || current.percent > 100
                            || (strip.operation === "set" && current.epoch !== strip.epoch))
                        throw Error("unverified");
                    strip.epoch = current.epoch;
                    strip.gain = current.percent;
                    strip.note = "OWNED GAIN";
                } catch (_) {
                    strip.epoch = "";
                    strip.gain = -1;
                    strip.note = "OWNER UNAVAILABLE";
                }
            }
        }
    }

    GohuText {
        id: icon
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        height: 28
        visible: !strip.horizontalPresentation
        text: "♫"
        font.pixelSize: 22
        color: Colors.cyan
    }
    GohuText {
        id: title
        anchors.top: icon.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !strip.horizontalPresentation
        text: "HI-FI DECK"
        color: Colors.white
    }
    GohuText {
        id: status
        anchors.top: title.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !strip.horizontalPresentation
        text: strip.note
        color: Colors.cyan
        font.pixelSize: 9
    }
    MediaDeckHushMuteKey {
        id: muteKey
        objectName: "mediaDeckDedicatedAudio_mute"
        visible: strip.horizontalPresentation && strip.visible
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        target: strip.muteTarget
        targetLabel: strip.muteRouteLabel || "dedicated Hi-Fi stream"
        muted: strip.dedicatedMuted
        canMute: !!strip.muteTarget
        muteKeyPlastic: strip.muteKeyPlastic
        volumeActionPlastic: strip.volumeActionPlastic
        onToggleRequested: (target, previousMuted) => strip.toggleDedicatedMute(target, previousMuted)
    }
    SelectorSlider {
        insetPlastic: strip.insetPlastic
        handleColor: strip.gripColor
        valueFillColor: strip.levelLightColor.a > 0 ? strip.levelLightColor : accentColor
        frameColor: strip.levelLightColor.a > 0 ? strip.levelLightColor : accentColor
        horizontalGrooveGlowColor: strip.levelLightColor
        insetFrameGlowColor: strip.deckVolumeLighting && strip.deckPointerInside ? Colors.omnitrix : "transparent"
        horizontalHandleHoverGlowColor: strip.deckVolumeLighting ? Colors.orange : "transparent"
        focusBorderColor: strip.deckVolumeLighting && strip.deckPointerInside ? Colors.omnitrix : Colors.cyan
        facetedJoystickGrip: strip.facetedGrip
        handleGlowColor: strip.facetedGrip
            ? (strip.levelLightColor.a > 0 ? strip.levelLightColor : accentColor) : Colors.magenta
        handlePressedGlowColor: strip.facetedGrip ? Colors.magenta : "transparent"
        id: scale
        objectName: "hifi-owned-volume-fader"
        anchors.top: strip.horizontalPresentation ? parent.top : status.bottom
        anchors.topMargin: strip.horizontalPresentation ? 0 : 5
        anchors.bottom: strip.horizontalPresentation ? parent.bottom : refreshButton.top
        anchors.bottomMargin: strip.horizontalPresentation ? 0 : 5
        anchors.horizontalCenter: strip.horizontalPresentation ? undefined : parent.horizontalCenter
        anchors.left: strip.horizontalPresentation ? muteKey.right : undefined
        anchors.leftMargin: strip.horizontalPresentation ? 4 : 0
        anchors.right: strip.horizontalPresentation ? refreshButton.left : undefined
        anchors.rightMargin: strip.horizontalPresentation ? 8 : 0
        width: 39
        selectorProfile: "step"
        compactVerticalStep: !strip.horizontalPresentation
        horizontalLayout: strip.horizontalPresentation
        responsiveHardware: true
        enabledSlider: strip.available
        currentValue: Math.max(0, strip.gain)
        minimumValue: 0
        maximumValue: 100
        Accessible.name: "Dedicated Hi-Fi Deck volume"
        onStepGestureActiveChanged: strip.gestureEpoch = stepGestureActive ? strip.epoch : ""
        onValueRequested: value => strip.setGain(value)
    }
    MediaDeckVolumeAction {
        id: rightButton
        objectName: strip.rightActionObjectName
        visible: strip.horizontalPresentation && strip.rightActionVisible
        anchors { right: parent.right; verticalCenter: refreshButton.verticalCenter }
        width: strip.rightActionPreferredWidth > 0
            ? Math.min(strip.rightActionPreferredWidth, Math.floor(strip.width * 0.40))
            : Math.min(70, Math.max(46, Math.floor(strip.width * 0.20)))
        height: refreshButton.height
        moldedVolumePlastic: strip.volumeActionPlastic
        label: strip.rightActionLabel
        available: visible && strip.rightActionAvailable
        Accessible.name: strip.rightActionAccessibleName
        onLeftClicked: if (available) strip.rightActionRequested()
    }
    MediaDeckVolumeAction {
        id: refreshButton
        moldedVolumePlastic: strip.horizontalPresentation ? strip.volumeActionPlastic : null
        objectName: "hifi-owned-refresh"
        anchors.bottom: strip.horizontalPresentation && moldedVolumePlastic ? undefined : parent.bottom
        anchors.verticalCenter: strip.horizontalPresentation && moldedVolumePlastic ? scale.verticalCenter : undefined
        anchors.horizontalCenter: strip.horizontalPresentation ? undefined : parent.horizontalCenter
        anchors.right: strip.horizontalPresentation
            ? (rightButton.visible ? rightButton.left : parent.right) : undefined
        anchors.rightMargin: rightButton.visible ? 4 : 0
        width: strip.horizontalPresentation ? moldedVolumeWidth : 86
        height: 25
        label: strip.horizontalPresentation
            ? (strip.gain >= 0 ? "HI-FI // " + strip.gain + "%"
                : moldedVolumePlastic && strip.observesOwner ? "VERIFY HI-FI" : "HI-FI UNAVAILABLE")
            : (strip.gain < 0 ? "VERIFY" : strip.gain + "% // SYNC")
        available: strip.observesOwner && !command.running
        Accessible.name: "Verify the dedicated Hi-Fi owner and current gain"
        onLeftClicked: strip.refresh()
    }
}
