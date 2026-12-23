import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../components"
import "../services/media/MprisExactStreamSelection.js" as Exact
import "ApolloMixerAppIdentity.js" as StreamIdentity

FocusScope {
    id: gain
    property var insetPlastic: null
    property color gripColor: Colors.white
    property color levelLightColor: "transparent"
    property bool deckVolumeLighting: false
    property bool deckPointerInside: false
    property bool facetedGrip: false
    property var volumeActionPlastic: null
    property var player: null
    property bool playerPickerEnabled: false
    // An optional existing physical cap can own the picker gesture without
    // moving the exact stream/audio-app selection authority into that cap.
    property Item externalPlayerPickerAnchor: null
    readonly property bool canOpenPlayerPicker: playerPickerEnabled
        && (players.length > 0 || (audioAppPickerEnabled && graphReady))
    function togglePlayerPicker() {
        if (!canOpenPlayerPicker) return false;
        if (playerPopup.opened) playerPopup.close();
        else { popup.close(); audioAppPopup.close(); streamOutput.close(); playerPopup.open(); }
        return true;
    }
    onExternalPlayerPickerAnchorChanged: playerPopup?.close()
    property bool audioAppPickerEnabled: false
    property bool devicePickerEnabled: false
    property bool muteKeyEnabled: false
    property color muteKeyPlastic: volumeActionPlastic?.base ?? Colors.black
    property var players: []
    signal playerRequested(var target)
    signal audioOnlyRequested()
    function playerCaption(target) {
        const app = String(target?.identity || "Media player");
        const endpoint = String(target?.dbusName || "").replace(/^org[.]mpris[.]MediaPlayer2[.]/, "");
        return (endpoint && endpoint.toLowerCase() !== app.toLowerCase() ? app + " / " + endpoint : app)
            .replace(/[<>]/g, " ").slice(0, 80);
    }
    function pickPlayer(target) {
        if (!playerPopup.opened || !target || players.indexOf(target) < 0) return false;
        playerPopup.close();
        if (target !== player) playerRequested(target);
        return true;
    }
    readonly property string playerBus: player ? String(player.dbusName || "") : ""
    readonly property string trackIdentity: {
        const id = player ? String(player.metadata?.["mpris:trackid"] || "") : "";
        return id === "/org/mpris/MediaPlayer2/TrackList/NoTrack" ? "" : id;
    }
    readonly property string selection: player && Number.isInteger(player.uniqueId)
        ? JSON.stringify([playerBus, player.uniqueId, trackIdentity]) : ""
    property var ticket: null
    property var gestureTicket: null
    property var pending: null
    property var graphEpoch: ({})
    property string notice: ""
    readonly property bool graphReady: Pipewire.ready
    readonly property var allStreams: graphReady ? Pipewire.nodes.values.filter(node =>
        node && node.type === PwNodeType.AudioOutStream && node.isStream) : []
    readonly property var rows: allStreams.map(node => ({
        kind: "audio-out-stream", node: node,
        serial: node.properties && node.properties["object.serial"]
    }))
    readonly property bool audioOnly: ticket?.mode === "AUDIO_ONLY"
    readonly property var tracked: popup.opened || audioAppPopup.opened
        ? allStreams : ticket && ticket.node ? [ticket.node] : []
    readonly property var chosen: !ticket ? null : audioOnly ? Exact.revalidateAudioOnly(snapshot(""), ticket)
        : Exact.revalidate(snapshot(ticket.identity.owner), ticket)
    readonly property var audio: chosen && chosen.audio ? chosen.audio : null
    readonly property bool playableSelection: !!selection && /^(?::[A-Za-z0-9_.-]+|org\.mpris\.MediaPlayer2\.[A-Za-z0-9_.-]+)$/.test(playerBus)
    readonly property bool sliderHasFocus: slider.activeFocus
    readonly property bool canChoose: graphReady && !pending && (playableSelection || audioAppPickerEnabled)
    readonly property bool canMute: !!audio && typeof audio.muted === "boolean" && !pending
    readonly property bool canSetVolume: !!audio && Number.isFinite(audio.volume) && audio.volume >= 0 && !pending
    readonly property bool muted: !!audio && audio.muted === true
    readonly property string statusText: notice || (audioOnly && !!audio
        ? "AUDIO APP // " + Math.round(audio.volume * 100) + "% / NO TRANSPORT"
        : !playableSelection ? "SELECT AN EMPRESS PLAYER"
        : !graphReady ? "AUDIO GRAPH UNAVAILABLE"
        : audio ? "MANUAL STREAM // " + Math.round(audio.volume * 100) + "%"
        : "NO VERIFIED MATCH / CHOOSE STREAM")

    function snapshot(owner) {
        // Stock MPRIS and the graph provide no tab-to-stream binding.
        // An existing verified-direct policy is not evidence by itself.
        return { graphEpoch: graphEpoch, session: {
            uniqueOwner: owner, selection: selection, directAttribution: false
        }, nodes: rows };
    }
    function caption(node) {
        const props = (node && node.properties) || {};
        const namedPlayback = StreamIdentity.dedicatedPlaybackLabel(props, node ? node.name : "");
        if (namedPlayback)
            return namedPlayback;
        const app = String(props["application.name"] || "PLAYBACK");
        const detail = String(props["media.name"] || props["node.name"] || "");
        return (app + (detail && detail !== app ? " / " + detail : ""))
            .replace(/[<>\x00-\x1f\x7f]/g, " ").slice(0, 64);
    }
    function invalidate() {
        ticket = null;
        gestureTicket = null;
        pending = null;
        popup.close();
    }
    onPlayerChanged: invalidate()
    onSelectionChanged: invalidate()
    Connections {
        target: gain.player
        ignoreUnknownSignals: true
        function onMetadataChanged() {
            if (!gain.trackIdentity) gain.invalidate();
        }
    }
    onGraphReadyChanged: {
        graphEpoch = {};
        invalidate();
    }
    onChosenChanged: if (ticket && !chosen) {
        ticket = null;
        gestureTicket = null;
    }

    function resolve(request) {
        if (!playableSelection || !graphReady || ownerLookup.running || pending)
            return false;
        pending = Object.assign(request, {player: player, selection: selection, graph: graphEpoch});
        ownerLookup.exec(["/usr/bin/busctl", "--user", "--timeout=1s", "call", "org.freedesktop.DBus",
            "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetNameOwner", "s", playerBus]);
        return true;
    }
    function openAudioApps() {
        if (!audioAppPickerEnabled || !graphReady) return false;
        playerPopup.close();
        popup.close();
        audioAppPopup.open();
        return true;
    }
    function chooseStream() {
        playerPopup.close();
        if (!canChoose) return false;
        if (audioAppPickerEnabled && (audioOnly || !playableSelection)) return openAudioApps();
        else popup.open();
        return true;
    }
    function audioApps() {
        return rows.filter(row => {
            const p = row.node?.properties ?? {};
            const identity = String(p["application.id"] || p["application.name"] || "");
            const name = String(p["node.name"] || "");
            return !!identity && row.node.ready && !!row.node.audio && !!Exact.serial(row.serial)
                && p["media.class"] === "Stream/Output/Audio"
                && !/^post-apollo-|(?:^|[._ -])(?:loopback|monitor)(?:$|[._ -])/i.test(name);
        });
    }
    function pickAudioApp(node) {
        if (!audioAppPickerEnabled || !audioAppPopup.opened || !audioApps().some(row => row.node === node)) return false;
        const exact = Exact.chooseAudioOnly(snapshot(""), node);
        if (!exact) return false;
        audioOnlyRequested();
        Qt.callLater(() => {
            if (!audioAppPickerEnabled || !audioAppPopup.opened || gain.player
                    || !Exact.revalidateAudioOnly(snapshot(""), exact)) return;
            ticket = exact;
            gestureTicket = null;
            notice = "";
            audioAppPopup.close();
        });
        return true;
    }
    function toggleMute() {
        if (!canMute) return false;
        if (audioOnly) {
            const exact = Exact.revalidateAudioOnly(snapshot(""), ticket);
            if (!exact || typeof exact.audio.muted !== "boolean") return false;
            exact.audio.muted = !exact.audio.muted;
            return true;
        }
        return resolve({kind: "mute", ticket: ticket, wasMuted: muted});
    }
    function pick(node) {
        if (!popup.opened || !node || !node.ready || !Exact.serial(node.properties["object.serial"]))
            return false;
        return resolve({kind: "pick", node: node});
    }
    function setGain(amount) {
        if (!canSetVolume || !Number.isFinite(amount) || amount < 0
                || amount > Math.max(100, Math.ceil(audio.volume * 100))
                || (slider.stepGestureActive && gestureTicket !== ticket))
            return false;
        if (audioOnly) {
            const exact = Exact.revalidateAudioOnly(snapshot(""), ticket);
            if (!exact || !Number.isFinite(exact.audio.volume)
                    || amount > Math.max(100, Math.ceil(exact.audio.volume * 100))) return false;
            if (Math.abs(exact.audio.volume - amount / 100) > .0001)
                exact.audio.volume = amount / 100;
            return true;
        }
        return resolve({kind: "set", ticket: ticket, amount: amount});
    }

    PwObjectTracker { objects: gain.tracked }
    Process {
        id: ownerLookup
        stdout: StdioCollector { id: ownerOutput }
        onExited: (exitCode, exitStatus) => {
                const request = gain.pending;
                gain.pending = null;
                if (!request || request.player !== gain.player || request.selection !== gain.selection
                        || request.graph !== gain.graphEpoch) return;
                const found = exitCode === 0 && /^s "(:[0-9]+\.[0-9]+)"$/.exec(ownerOutput.text.trim());
                if (!found) {
                    gain.invalidate();
                    gain.notice = "PLAYER UNAVAILABLE";
                    return;
                }
                const snapshot = gain.snapshot(found[1]);
                if (request.kind === "pick") {
                    if (!popup.opened) return;
                    const selected = Exact.chooseExplicit(snapshot, request.node);
                    if (!selected) return;
                    gain.ticket = selected;
                    gain.notice = "";
                    popup.close();
                    return;
                }
                const node = request.ticket === gain.ticket ? Exact.revalidate(snapshot, request.ticket) : null;
                if (!node || !node.audio) {
                    gain.invalidate();
                    gain.notice = "RESELECT STREAM";
                    return;
                }
                if (request.kind === "mute") {
                    if (typeof node.audio.muted !== "boolean" || node.audio.muted !== request.wasMuted) {
                        gain.notice = "MUTE STATE CHANGED / TRY AGAIN";
                        return;
                    }
                    node.audio.muted = !request.wasMuted;
                    gain.notice = "";
                } else if (request.kind === "set" && Number.isFinite(node.audio.volume)
                        && request.amount <= Math.max(100, Math.ceil(node.audio.volume * 100))) {
                    if (Math.abs(node.audio.volume - request.amount / 100) > .0001)
                        node.audio.volume = request.amount / 100;
                    gain.notice = "";
                }
                // Live audio.volume/muted provide readback; never substitute a neighbor.
        }
    }
    MediaDeckHushMuteKey {
        id: muteKey
        objectName: "mediaDeckEmpressAudio_mute"
        visible: gain.muteKeyEnabled
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        target: gain.audio && typeof gain.audio.muted === "boolean" ? gain.ticket : null
        muted: gain.muted
        shownMuted: gain.pending?.kind === "mute" && gain.pending.ticket === gain.ticket
            ? !gain.pending.wasMuted : muted
        canMute: gain.canMute
        muteKeyPlastic: gain.muteKeyPlastic
        volumeActionPlastic: gain.volumeActionPlastic
        onToggleRequested: (requestedTarget, previousMuted) => gain.toggleMute()
    }
    SelectorSlider {
        insetPlastic: gain.insetPlastic
        handleColor: gain.gripColor
        valueFillColor: gain.levelLightColor.a > 0 ? gain.levelLightColor : accentColor
        frameColor: gain.levelLightColor.a > 0 ? gain.levelLightColor : accentColor
        horizontalGrooveGlowColor: gain.levelLightColor
        insetFrameGlowColor: gain.deckVolumeLighting && gain.deckPointerInside ? Colors.omnitrix : "transparent"
        horizontalHandleHoverGlowColor: gain.deckVolumeLighting ? Colors.orange : "transparent"
        focusBorderColor: gain.deckVolumeLighting && gain.deckPointerInside ? Colors.omnitrix : Colors.cyan
        facetedJoystickGrip: gain.facetedGrip
        handleGlowColor: gain.levelLightColor.a > 0 ? gain.levelLightColor : accentColor
        handlePressedGlowColor: gain.facetedGrip ? Colors.magenta : "transparent"
        id: slider
        objectName: "mpris-explicit-volume-slider"
        anchors {
            top: parent.top; bottom: parent.bottom
            left: muteKey.visible ? muteKey.right : parent.left
            leftMargin: muteKey.visible ? 4 : 0
            right: selector.left; rightMargin: 8
        }
        selectorProfile: "step"
        horizontalLayout: true
        enabledSlider: !!gain.audio && Number.isFinite(gain.audio.volume) && gain.audio.volume >= 0
        currentValue: enabledSlider ? gain.audio.volume * 100 : 0
        minimumValue: 0
        maximumValue: enabledSlider ? Math.max(100, Math.ceil(gain.audio.volume * 100)) : 100
        Accessible.name: "Volume of manually selected playback stream"
        onStepGestureActiveChanged: gain.gestureTicket = stepGestureActive ? gain.ticket : null
        onValueRequested: value => gain.setGain(value)
    }
    MediaDeckVolumeAction {
        id: playerSelector
        objectName: "mpris-choose-player"
        moldedVolumePlastic: gain.volumeActionPlastic
        visible: gain.playerPickerEnabled && !gain.externalPlayerPickerAnchor
        anchors { right: parent.right; verticalCenter: slider.verticalCenter }
        width: Math.min(112, Math.floor(gain.width * .34))
        height: selector.height
        label: "CHOOSE PLAYER"
        selected: playerPopup.opened
        available: visible && gain.canOpenPlayerPicker
        Accessible.name: "Choose external media player"
        Accessible.description: gain.player ? "Current: " + gain.playerCaption(gain.player) : "None selected"
        onLeftClicked: gain.togglePlayerPicker()
    }
    Controls.Popup {
        id: playerPopup
        objectName: "mpris-player-popup"
        parent: gain.externalPlayerPickerAnchor || playerSelector
        x: parent.width - width
        y: -height - 5
        width: Math.min(300, gain.width)
        height: Math.min(230, 35 + (gain.audioAppPickerEnabled ? 25 : 0) + Math.max(1, playerList.count) * 31)
        padding: 7
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
        background: Rectangle { color: Colors.dark; border.color: Colors.cyan }
        contentItem: Column {
            spacing: 4
            GohuText {
                width: parent.width
                text: "PLAYER / PLAYBACK CONTROLS"
                font.pixelSize: 9
                color: Colors.cyan
            }
            ActionButton {
                objectName: "mediaDeckEmpressOpenAudioApps"
                visible: gain.audioAppPickerEnabled
                width: parent.width
                height: visible ? 22 : 0
                label: "AUDIO APPS"
                accentColor: Colors.cyan
                available: visible && gain.graphReady
                Accessible.description: "Choose an exact audio stream without granting playback controls."
                onTriggered: gain.openAudioApps()
            }
            ListView {
                id: playerList
                width: parent.width
                height: Math.max(20, parent.height - y)
                spacing: 3
                clip: true
                model: gain.players
                GohuText { visible: playerList.count === 0; text: "NO MEDIA PLAYERS"; color: Colors.white }
                delegate: ActionButton {
                    required property var modelData
                    width: ListView.view.width
                    height: 28
                    accentColor: Colors.cyan
                    labelPixelSize: 9
                    label: gain.playerCaption(modelData)
                    selected: gain.player === modelData
                    onLeftClicked: gain.pickPlayer(modelData)
                }
            }
        }
    }
    Controls.Popup {
        id: audioAppPopup
        objectName: "mediaDeckEmpressAudioApps"
        width: gain.width
        height: Math.min(245, Math.max(86, 72 + audioList.count * 29))
        y: -height - 5
        padding: 7
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
        background: Rectangle { color: Colors.dark; border.color: Colors.cyan }
        contentItem: Column {
            spacing: 4
            GohuText {
                width: parent.width
                text: "AUDIO APPS / CHOOSE AN EXACT STREAM"
                font.pixelSize: 9
                color: Colors.cyan
                elide: Text.ElideRight
            }
            GohuText {
                width: parent.width
                text: "VOLUME, MUTE, OUTPUT / NO TRANSPORT"
                font.pixelSize: 8
                color: Colors.orange
                elide: Text.ElideRight
            }
            Row {
                width: parent.width
                height: gain.devicePickerEnabled || gain.audioOnly ? 20 : 0
                spacing: 3
                ActionButton {
                    objectName: "mediaDeckEmpressAudioAppOutput"
                    visible: gain.devicePickerEnabled
                    width: gain.audioOnly ? (parent.width - parent.spacing) / 2 : parent.width
                    height: parent.height
                    label: "OUTPUT DEVICE"
                    labelPixelSize: 8
                    available: visible && gain.audioOnly && streamOutput.available
                    onTriggered: { audioAppPopup.close(); streamOutput.openForStream(); }
                }
                ActionButton {
                    objectName: "mediaDeckEmpressClearAudioApp"
                    visible: gain.audioOnly
                    width: (gain.devicePickerEnabled ? (parent.width - parent.spacing) / 2 : parent.width)
                    height: parent.height
                    label: "CLEAR STREAM"
                    labelPixelSize: 8
                    onTriggered: gain.invalidate()
                }
            }
            ListView {
                id: audioList
                width: parent.width
                height: Math.max(19, parent.height - y)
                spacing: 3
                clip: true
                model: gain.audioApps()
                GohuText {
                    visible: audioList.count === 0
                    text: "NO ELIGIBLE PLAYBACK STREAMS"
                    color: Colors.white
                }
                delegate: ActionButton {
                    required property var modelData
                    objectName: "mediaDeckEmpressPickAudioApp_" + Exact.serial(modelData.serial)
                    width: ListView.view.width; height: 27
                    labelPixelSize: 9
                    label: gain.caption(modelData.node) + "  #" + Exact.serial(modelData.serial)
                    selected: gain.audioOnly && gain.chosen === modelData.node
                    onTriggered: gain.pickAudioApp(modelData.node)
                }
            }
        }
    }

    MediaDeckEmpressOutput {
        id: streamOutput
        parent: gain
        selectedStream: gain.devicePickerEnabled && gain.chosen ? Exact.serial(gain.ticket?.serial) : ""
        streamContext: selectedStream ? JSON.stringify([gain.selection, gain.ticket.identity]) : ""
    }

    MediaDeckVolumeAction {
        id: selector
        moldedVolumePlastic: gain.volumeActionPlastic
        objectName: "mpris-explicit-volume-choose"
        anchors {
            right: playerSelector.visible ? playerSelector.left : parent.right
            rightMargin: playerSelector.visible ? 4 : 0
            verticalCenter: slider.verticalCenter
        }
        width: playerSelector.visible ? Math.min(moldedVolumeWidth, Math.floor(gain.width * .38))
             : moldedVolumePlastic ? moldedVolumeWidth : 130
        height: 25
        label: gain.audio ? "STREAM // " + Math.round(gain.audio.volume * 100) + "%" : (gain.notice || "CHOOSE STREAM")
        selected: popup.opened || audioAppPopup.opened
        available: gain.canChoose
        Accessible.name: "Manually choose a live playback stream; not automatically associated with this player"
        Accessible.description: gain.devicePickerEnabled
            ? "Choose a stream, then open Output Device here to move only that stream."
            : ""
        onRightClicked: if (streamOutput.available) {
            popup.close();
            audioAppPopup.close();
            playerPopup.close();
            streamOutput.openForStream();
        }
        onLeftClicked: {
            streamOutput.close();
            playerPopup.close();
            if (popup.opened) popup.close();
            else if (audioAppPopup.opened) audioAppPopup.close();
            else gain.chooseStream();
        }
    }
    Controls.Popup {
        id: popup
        objectName: "mpris-explicit-volume-popup"
        width: gain.width
        height: Math.min(254, Math.max(86, 49 + (gain.devicePickerEnabled ? 26 : 0) + list.count * 31))
        y: -height - 5
        padding: 7
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
        background: Rectangle { color: Colors.dark; border.color: Colors.cyan }
        contentItem: Column {
            spacing: 4
            GohuText {
                width: parent.width
                text: "MANUAL STREAM // MAY INCLUDE MULTIPLE TABS"
                textFormat: Text.PlainText
                font.pixelSize: 9
                color: Colors.cyan
            }
            ActionButton {
                width: parent.width
                height: 22
                label: "CLEAR STREAM"
                accentColor: Colors.cyan
                available: !!gain.ticket
                onLeftClicked: gain.invalidate()
            }
            ActionButton {
                objectName: "mediaDeckEmpressOpenOutput"
                visible: gain.devicePickerEnabled
                width: parent.width
                height: visible ? 22 : 0
                label: "OUTPUT DEVICE"
                accentColor: Colors.cyan
                available: visible && streamOutput.available
                onTriggered: {
                    popup.close();
                    streamOutput.openForStream();
                }
            }
            ListView {
                id: list
                width: parent.width
                height: Math.max(20, parent.height - y)
                spacing: 3
                clip: true
                model: gain.rows.filter(row => row.node.ready && row.node.audio && Exact.serial(row.serial))
                GohuText {
                    text: "NO LIVE PLAYBACK STREAMS"
                    visible: list.count === 0
                    color: Colors.white
                }
                delegate: ActionButton {
                    required property var modelData
                    width: ListView.view.width
                    height: 28
                    accentColor: Colors.cyan
                    labelPixelSize: 9
                    label: gain.caption(modelData.node) + "  #" + Exact.serial(modelData.serial)
                    selected: gain.chosen === modelData.node
                    available: !gain.pending
                    onLeftClicked: gain.pick(modelData.node)
                }
            }
        }
    }
}
