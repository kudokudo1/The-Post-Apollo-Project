import QtQuick
import QtQuick.Window
import "../../components" as Shared

Window {
    width: 240
    height: 160
    visible: true
    color: "#121212"
    Shared.DockButton {
        objectName: "probeDock"
        x: 60
        y: 50
        width: 120
        height: 60
        interactive: false
        contentGlowEnabled: false
        borderEnabled: true
        borderGlowEnabled: false
        normalBorderColor: "#00ffff"
        normalDockGlowColor: "#00ffff"
        softGlowEnabled: false
        wideGlowEnabled: false
    }
}
