import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// This preview owns only the panel. Audio remains with its existing owners.
PanelWindow {
    id: mixer
    objectName: "apolloMixerWindow"
    property bool menuOpen: false
    property string chassisSize: "compact"
    readonly property var material: Colors.forestPlastic("post-apollo-black")

    function toggle() { menuOpen = !menuOpen; }

    anchors { top: true; right: true }
    margins { top: 74; right: 20 }
    implicitWidth: Math.max(1, Math.min(chassisSize === "expanded" ? 660 : 440,
                                      screen ? screen.width - 40 : 440))
    implicitHeight: Math.max(1, Math.min(chassisSize === "expanded" ? 325 : 235,
                                       screen ? screen.height - 94 : 235))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: menuOpen

    WindowPanelFrame {
        objectName: "apolloMixerFrame"
        anchors.fill: parent
        fillColor: mixer.material.base
        borderColor: mixer.material.edge
        managed: true
        widgetName: "Apollo Mixer"
        widgetHeading: "APOLLO MIXER //"
        managedHeadingColor: Colors.cyan
        managedDividerColor: Colors.cyan
        managedHeaderPlasticMaterial: mixer.material
        managedInteriorGlowEnabled: true
        sizeOptions: [{ id: "compact", label: "COMPACT" },
                      { id: "expanded", label: "EXPANDED" }]
        currentSize: mixer.chassisSize
        soulExplanation: "Apollo Mixer is the future standalone audio mixing panel. This preview does not connect to audio."
        prismExplanation: "Cyan identifies the mixer display. No playback or output state is shown in this preview."
        onManagedSizeRequested: level => {
            if (level === "compact" || level === "expanded") mixer.chassisSize = level;
        }
        onManagedCloseRequested: mixer.menuOpen = false

        managedBody: Component {
            Rectangle {
                anchors.fill: parent
                anchors.margins: 12
                radius: 7
                color: mixer.material.recess
                border.color: mixer.material.edge
                GohuText {
                    anchors.centerIn: parent
                    text: "CHASSIS PREVIEW"
                    color: Colors.cyan
                }
            }
        }
    }
}
