import QtQuick
import Quickshell
import "../components"
import QtQuick.Layouts
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell.Services.Pipewire
import qs.services.notifications

DockButton {
    id: volumebarDock
    // Semantic border // follows the live % text color
    borderEnabled: true
    normalBorderColor: Colors.white
    // Shared dock palette: the owner window also clears selection on header X.
    open: !!mixerWindow && mixerWindow.menuOpen
    openFillColor: Colors.yellow
    openForegroundColor: Colors.magenta
    openGlowColor: Colors.magenta

    property int contentEdgePadding: 2

    implicitHeight: 50
    // Keep the established 130px baseline, but grow when a wider state
    // (notably MUTE / NOT READY) needs more room. This preserves the
    // existing typography while guaranteeing a small edge buffer.
    implicitWidth: Math.max(130, Math.ceil(root.implicitWidth) + (contentEdgePadding * 2))

    // P3-A: owner-routed Hub action seam. This is the SAME tracked
    // PipeWire.defaultAudioSink used by the dock, not another observer.
    // Snapshot reports observed state, not a claimed mutation outcome.
    property string hubAudioRequestStatus: "NO ACTION REQUESTED"
    readonly property var hubOutputSnapshot: ({
        state: root.ready ? "ready" : "unavailable",
        volumePercent: root.ready ? root.vol : -1,
        muted: root.ready ? root.muted : false,
        outputName: "DEFAULT OUTPUT",
        requestStatus: hubAudioRequestStatus
    })

    function requestHubVolumePercent(percent) {
        if (!root.ready) {
            hubAudioRequestStatus = "NO OUTPUT // REQUEST REFUSED";
            return false;
        }
        if (typeof percent !== "number" || !isFinite(percent)
                || !Number.isInteger(percent) || percent < 0 || percent > 300) {
            hubAudioRequestStatus = "INVALID VOLUME // REQUEST REFUSED";
            return false;
        }
        root.sink.audio.volume = percent / 100;
        hubAudioRequestStatus = "VOLUME REQUESTED // OBSERVE SINK";
        return true;
    }

    function requestHubMute(muted) {
        if (!root.ready || typeof muted !== "boolean") {
            hubAudioRequestStatus = "MUTE REQUEST REFUSED // OUTPUT UNAVAILABLE";
            return false;
        }
        root.sink.audio.muted = muted;
        hubAudioRequestStatus = (muted ? "MUTE" : "UNMUTE")
                                + " REQUESTED // OBSERVE SINK";
        return true;
    }

    contentGlowEnabled: false

    normalDockGlowColor:
        !root.ready
        ? Colors.blue
        : root.muted
        ? Colors.yellow
        : root.glowColor
    hoverDockGlowColor: normalDockGlowColor
    pressedDockGlowColor: normalDockGlowColor

    softGlowIdleOpacity: 0.40
    softGlowHoverOpacity: 0.50
    softGlowPressedOpacity: 0.60

    wideGlowIdleOpacity: 0.07
    wideGlowHoverOpacity: 0.09
    wideGlowPressedOpacity: 0.12

    // Observe the exact default-sink ready flag already used by this dock.
    // This does not query, redirect or control the audio graph.
    AudioOutputHealthNotificationProducer {
        outputReady: root.ready
    }

    RowLayout {
        id: root

        spacing: 8
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: 1

        property var sink: Pipewire.defaultAudioSink
        // readonly property bool ready: false
        readonly property bool ready: sink && sink.ready
        readonly property bool muted: ready && sink.audio.muted
        readonly property int vol: ready ? Math.round(sink.audio.volume * 100) : 0

        readonly property color volumeColor: {
            if (root.vol <= 15)
                return Colors.white;

            if (root.vol <= 125)
                return Colors.cyan;

            if (root.vol <= 165) {
                var t = (root.vol - 125) / 40;

                return Qt.rgba(Colors.cyan.r + (Colors.orange.r - Colors.cyan.r) * t, Colors.cyan.g + (Colors.orange.g - Colors.cyan.g) * t, Colors.cyan.b + (Colors.orange.b - Colors.cyan.b) * t, 1);
            }

            if (root.vol <= 250) {
                var t = (root.vol - 165) / 85;

                return Qt.rgba(Colors.orange.r + (Colors.magenta.r - Colors.orange.r) * t, Colors.orange.g + (Colors.magenta.g - Colors.orange.g) * t, Colors.orange.b + (Colors.magenta.b - Colors.orange.b) * t, 1);
            }

            if (root.vol <= 300) {
                var t = (root.vol - 250) / 50;

                return Qt.rgba(Colors.magenta.r + (Colors.red.r - Colors.magenta.r) * t, Colors.magenta.g + (Colors.red.g - Colors.magenta.g) * t, Colors.magenta.b + (Colors.red.b - Colors.magenta.b) * t, 1);
            }

            return Colors.red;
        }

        readonly property color glowColor: {
            if (root.vol <= 125)
                return Colors.cyan;

            if (root.vol <= 165) {
                var t = (root.vol - 125) / 40;

                return Qt.rgba(Colors.cyan.r + (Colors.orange.r - Colors.cyan.r) * t, Colors.cyan.g + (Colors.orange.g - Colors.cyan.g) * t, Colors.cyan.b + (Colors.orange.b - Colors.cyan.b) * t, 1);
            }

            if (root.vol <= 250) {
                var t = (root.vol - 165) / 85;

                return Qt.rgba(Colors.orange.r + (Colors.magenta.r - Colors.orange.r) * t, Colors.orange.g + (Colors.magenta.g - Colors.orange.g) * t, Colors.orange.b + (Colors.magenta.b - Colors.orange.b) * t, 1);
            }

            if (root.vol <= 300) {
                var t = (root.vol - 250) / 50;

                return Qt.rgba(Colors.magenta.r + (Colors.red.r - Colors.magenta.r) * t, Colors.magenta.g + (Colors.red.g - Colors.magenta.g) * t, Colors.magenta.b + (Colors.red.b - Colors.magenta.b) * t, 1);
            }

            return Colors.red;
        }

        readonly property string icon: {
            if (!ready)
                return "ᓬ(｡•́︿•̀｡)";

            if (muted)
                return "⊹˖(ᴗ˳ᴗ)ᶻ𝗓";

            if (vol === 0)
                return "░░░░░░░";

            if (vol <= 15)
                return "█░░░░░░";

            if (vol <= 30)
                return "██░░░░░";

            if (vol <= 45)
                return "███░░░░";

            if (vol <= 60)
                return "████░░░";

            if (vol <= 75)
                return "█████░░";

            if (vol <= 99)
                return "██████░";

            return "███████";
        }

        Item {
            id: volumebarIconContainer

            implicitWidth: volumebarIcon.implicitWidth
            implicitHeight: volumebarIcon.implicitHeight

            // Original single-run face metrics + independently white ornaments.
            // Both mute stars and all face parentheses remain white.
            GohuText {
                id: volumebarIcon
                objectName: "volume-dock-face"
                anchors.fill: parent
                textFormat: Text.StyledText
                text: {
                    if (!root.ready)
                        return "ᓬ<font color='" + Colors.white + "'>(</font>｡•́︿•̀｡<font color='" + Colors.white + "'>)</font>";
                    if (root.muted)
                        return "<font color='" + Colors.white + "'>⊹˖(</font>ᴗ˳ᴗ<font color='" + Colors.white + "'>)</font>ᶻ𝗓";
                    return root.icon;
                }
                font.pixelSize: 20
                color: volumebarDock.open ? volumebarDock.foregroundColor
                       : !root.ready
                       ? Colors.blue
                       : root.muted
                       ? Colors.yellow
                       : root.volumeColor
            }

            SafeDropShadow {
                id: iconGlow
                objectName: "volume-dock-face-glow"

                anchors.fill: volumebarIcon
                safeSource: volumebarIcon
                horizontalOffset: 0
                verticalOffset: 0

                radius: 14
                samples: 15

                z: 2

                opacity: volumebarDock.pressed ? 1.0 : volumebarDock.hovered ? 0.95 : 0.75

                color: volumebarDock.open ? volumebarDock.contentGlowColor
                       : !root.ready ? Colors.blue : root.muted ? Colors.yellow : root.vol <= 15 ? Colors.cyan : root.volumeColor

                transparentBorder: true
            }
        }

        // The numeric value and its structural-white percent again share the
        // original single Text metrics; one glow samples the readout cluster.
        Item {
            id: volumebarTextContainer
            implicitWidth: volumebarText.implicitWidth
            implicitHeight: volumebarText.implicitHeight

            Text {
                id: volumebarText
                objectName: "volume-dock-readout"
                anchors.fill: parent
                textFormat: Text.StyledText
                text: {
                    if (!root.ready)
                        return "ᕒ";
                    if (root.muted)
                        return " ࣪ ˖ ";
                    return root.vol.toString() + "<font color='" + (volumebarDock.open
                        ? volumebarDock.openForegroundColor : Colors.white) + "'>%</font>";
                }
                font.pixelSize: 20
                color: root.ready && root.muted ? Colors.white
                       : volumebarDock.open ? volumebarDock.foregroundColor
                       : !root.ready ? Colors.blue : root.volumeColor
            }

            SafeDropShadow {
                id: textGlow
                objectName: "volume-dock-readout-glow"
                anchors.fill: volumebarText
                safeSource: volumebarText
                horizontalOffset: 0
                verticalOffset: 0
                radius: 14
                samples: 15
                z: 2
                opacity: volumebarDock.pressed ? 1.0 : volumebarDock.hovered ? 0.95 : 0.75
                color: volumebarDock.open ? volumebarDock.contentGlowColor
                       : !root.ready ? Colors.blue : root.muted ? Colors.yellow : root.vol <= 15 ? Colors.cyan : root.volumeColor
                transparentBorder: true
            }
        }
    }

    PwObjectTracker {
        objects: [root.sink]
    }

    // The existing dock delegates only left-click to the preview panel.
    // Right-click and wheel remain the existing audio mutations below.
    property var mixerOutput: null
    property var mixerNotificationsReference: null
    readonly property var mixerWindow: mixerLoader.item
    function openMixer() {
        if (!mixerOutput) return false;
        if (mixerWindow) mixerWindow.menuOpen = true;
        else mixerLoader.active = true;
        return true;
    }
    Accessible.name: "Volume and Apollo Mixer"
    Accessible.description: "Left-click to open or close Apollo Mixer. Right-click to mute. Scroll to adjust volume."

    onLeftClicked: {
        if (mixerWindow) mixerWindow.toggle();
        else if (mixerOutput) mixerLoader.active = true;
    }

    Loader {
        id: mixerLoader
        active: false
        source: Quickshell.shellPath("widgets/ApolloMixerW.qml")
        onLoaded: {
            item.screen = Qt.binding(() => volumebarDock.mixerOutput);
            item.notificationsReference = Qt.binding(() => volumebarDock.mixerNotificationsReference);
            item.toggle();
        }
    }

    onRightClicked: {
        if (root.ready)
            root.sink.audio.muted = !root.sink.audio.muted;
    }

    onWheel: function(wheelEvent) {
        if (!root.ready)
            return;

        if (wheelEvent.angleDelta.y > 0)
            root.sink.audio.volume = root.sink.audio.volume + 0.05;
        else if (wheelEvent.angleDelta.y < 0)
            root.sink.audio.volume =
                Math.max(root.sink.audio.volume - 0.05, 0.0);
    }

}
