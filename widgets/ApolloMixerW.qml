import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "weather/StationChassisSizePolicy.js" as ChassisSize

// The pane observes existing PipeWire audio objects; the chassis owns layout.
PanelWindow {
    id: mixer
    objectName: "apolloMixerWindow"
    property bool menuOpen: false
    property string chassisLevel: "compact"
    // Share Weather's geometry without instantiating any Weather owner.
    readonly property int chassisTopInset: 9
    readonly property int chassisBottomGap: 8
    readonly property int chassisRightMargin:
        chassisLevel === "fullscreen" ? 0 : 20
    readonly property var chassisFrame: ChassisSize.frame(
        chassisLevel, screen ? screen.width : 2560,
        screen ? screen.height : 1440, chassisTopInset,
        chassisBottomGap, chassisRightMargin)

    function toggle() { menuOpen = !menuOpen; }
    function requestChassisSize(level) {
        if (!menuOpen || ChassisSize.levels.indexOf(level) < 0
                || level === chassisLevel)
            return false;
        chassisLevel = level;
        return true;
    }

    anchors { top: true; right: true }
    margins { top: mixer.chassisTopInset; right: mixer.chassisRightMargin }
    implicitWidth: chassisFrame.width
    implicitHeight: chassisFrame.height
    color: "transparent"
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: menuOpen

    WindowPanelFrame {
        objectName: "apolloMixerFrame"
        anchors.fill: parent
        fillColor: Colors.black
        fillOpacity: 0.96
        borderColor: Colors.cyan
        borderWidth: 1
        radius: 0
        glowVisible: mixer.menuOpen
        glowColor: Colors.cyan
        closeGlowSpread: 4
        closeGlowOpacity: 0.30
        wideGlowSpread: 14
        wideGlowOpacity: 0.10
        managed: true
        widgetName: "Apollo Mixer"
        widgetHeading: "APOLLO MIXER //"
        managedHeadingColor: Colors.magenta
        managedDividerColor: Colors.cyan
        sizeOptions: ChassisSize.levels.map(level => ({ id: level, label: level.toUpperCase() }))
        currentSize: mixer.chassisLevel
        soulExplanation: "Apollo Mixer is the standalone audio mixing panel. It adjusts the current default output and individual live playback streams."
        prismExplanation: "Cyan identifies the mixer chassis; magenta identifies its title. Cyan readouts show current output and stream volumes."
        onManagedSizeRequested: level => mixer.requestChassisSize(level)
        onManagedCloseRequested: mixer.menuOpen = false

        managedBody: Component {
            ApolloMixerVolumePane {
                objectName: "apolloMixerVolumePane"
                anchors.fill: parent
                monitoring: mixer.menuOpen
            }
        }
    }
}
