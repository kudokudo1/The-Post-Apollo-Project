import QtQuick
import Quickshell
import "../components"

ActionButton {
    id: launcher
    objectName: "apolloMixerLauncher"

    implicitWidth: 58
    implicitHeight: 50
    label: "MIXER"
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Apollo Mixer"
    property var selectedOutput: null
    readonly property var mixerWindow: mixerLoader.item
    selected: !!mixerWindow && mixerWindow.menuOpen

    onLeftClicked: {
        if (mixerWindow) mixerWindow.toggle();
        else if (selectedOutput) mixerLoader.active = true;
    }

    Loader {
        id: mixerLoader
        active: false
        source: Quickshell.shellPath("widgets/ApolloMixerW.qml")
        onLoaded: {
            item.screen = Qt.binding(() => launcher.selectedOutput);
            item.toggle();
        }
    }
}
