import QtQuick
import "../components"

Item {
    id: bar
    property var insetPlastic: null
    property color gripColor: Colors.white
    property bool facetedGrip: false
    property bool showStripReadout: true
    readonly property string readout: hasProgress
        ? formatTime(scale.stepGestureActive ? scale.pendingStepValue : observedPosition)
            + " / " + formatTime(duration) + (seekable ? "" : " // READ ONLY")
        : "SEEK // UNAVAILABLE"
    required property bool exposed
    required property bool externalMode
    property var player: null
    property var localSession: null
    property var gesturePlayer: null
    property int gestureTrack: -1
    property real externalPosition: 0
    readonly property bool sliderHasFocus: scale.activeFocus
    readonly property string playerTrack: {
        const value = player && player.metadata && player.metadata["mpris:trackid"];
        if (!value) return "";
        const raw = String(value.path || value);
        // Qt exposes a DBus object path in QVariant form on current Qt 6.
        // Refuse other boxed values and validate the path below as usual.
        const boxed = /^QVariant\(QDBusObjectPath, QDBusObjectPath\("(\/[A-Za-z0-9_/]+)"\)\)$/.exec(raw);
        return boxed ? boxed[1] : raw;
    }
    readonly property bool validExternal: !!player && player.lengthSupported && player.positionSupported
        && Number.isFinite(player.length) && player.length >= 1
    readonly property bool validLocal: !!localSession && localSession.observed === true
        && localSession.ownedByController === true
        && !!localSession.current && localSession.current.ref?.source === "local-mpd" && (localSession.state === "play" || localSession.state === "pause")
        && localSession.duration !== null && localSession.elapsed !== null
        && Number.isFinite(Number(localSession.duration)) && Number(localSession.duration) >= 1
        && Number.isFinite(Number(localSession.elapsed)) && Number(localSession.elapsed) >= 0
    readonly property bool hasProgress: externalMode ? validExternal : validLocal
    readonly property bool seekable: exposed && externalMode && validExternal && player.canControl && player.canSeek
        && /^\/(?:[A-Za-z0-9_]+\/)*[A-Za-z0-9_]+$/.test(playerTrack)
        && playerTrack !== "/org/mpris/MediaPlayer2/TrackList/NoTrack"
        && Number.isInteger(player.uniqueId)
    readonly property real duration: hasProgress ? (externalMode ? player.length : Number(localSession.duration)) : 0
    readonly property real observedPosition:
        hasProgress ? Math.max(0, Math.min(duration, externalMode ? externalPosition : Number(localSession.elapsed))) : 0
    function formatTime(value) {
        if (!Number.isFinite(value)) return "--:--";
        const seconds = Math.floor(value);
        return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0");
    }
    function sample() {
        if (bar.exposed && bar.externalMode && bar.validExternal && !scale.stepGestureActive) {
            const value = Number(bar.player.position);
            bar.externalPosition = Number.isFinite(value) ? value : 0;
        }
    }
    function invalidate() {
        if (scale.stepGestureActive) scale.cancelStepPreview();
        bar.sample();
    }
    onPlayerChanged: invalidate()
    onPlayerTrackChanged: invalidate()
    onExternalModeChanged: invalidate()
    onExposedChanged: invalidate()
    onValidExternalChanged: sample()
    Connections {
        target: bar.player
        ignoreUnknownSignals: true
        enabled: bar.exposed && bar.externalMode
        function onUniqueIdChanged() { bar.invalidate(); }
        function onPositionChanged() { bar.sample(); }
    }
    Timer {
        interval: 1000
        repeat: true
        running: bar.exposed && bar.externalMode && bar.validExternal && bar.player.isPlaying
        onTriggered: bar.sample()
    }
    SelectorSlider {
        insetPlastic: bar.insetPlastic
        handleColor: bar.gripColor
        facetedJoystickGrip: bar.facetedGrip
        handleGlowColor: Colors.magenta
        horizontalHandleHoverGlowColor: bar.facetedGrip ? Colors.orange : "transparent"
        handlePressedGlowColor: bar.facetedGrip ? Colors.magenta : "transparent"
        id: scale
        objectName: "mediaDeckSeekScale"
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: parent.height - 12
        selectorProfile: "step"
        horizontalLayout: true
        frameColor: bar.seekable ? Colors.magenta : accentColor
        horizontalTickColor: bar.seekable ? Colors.white : railInk
        valueFillColor: bar.seekable ? Colors.magenta : Colors.cyan
        horizontalGrooveGlowColor: Colors.magenta
        enabledSlider: bar.seekable
        // While dragging, only the local preview moves; owner playback ticks
        // must not cancel the preview or issue a stream of seek requests.
        currentValue: bar.observedPosition
        minimumValue: 0
        maximumValue: Math.max(1, Math.ceil(bar.duration) - 1)
        valueStep: Math.max(1, Math.ceil(maximumValue / 1000))
        Accessible.name: bar.seekable ? "Playback position" : "Playback position unavailable for seeking"
        onStepGestureActiveChanged: {
            bar.gesturePlayer = stepGestureActive ? bar.player : null;
            bar.gestureTrack = stepGestureActive ? bar.player.uniqueId : -1;
            if (!stepGestureActive) bar.sample();
        }
        onValueRequested: value => {
            const p = bar.player;
            if (!bar.seekable || !p || !Number.isFinite(value) || value < 0 || value >= p.length
                    || (stepGestureActive && (bar.gesturePlayer !== p || bar.gestureTrack !== p.uniqueId)))
                return;
            // Quickshell position setter sends native SetPosition for the
            // current MPRIS track ID, not a relative Seek of a replacement.
            p.position = value;
        }
    }
    GohuText {
        objectName: "mediaDeckSeekReadout"
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        font.pixelSize: 9
        color: bar.hasProgress ? Colors.cyan : Colors.white
        visible: bar.showStripReadout
        text: bar.readout
    }
}
