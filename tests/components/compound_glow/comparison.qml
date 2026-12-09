import QtQuick
import QtQuick.Window
import "../../../components" as Shared

Window {
    id: scene
    width: 280
    height: 180
    visible: true
    color: "#121212"
    property bool combined: false
    property real tight: 0.40
    property real wide: 0.07
    property real tightSpread: 3
    property real wideSpread: 10
    property color haloColor: "#00ffff"
    property bool opened: false
    property bool framed: true
    property real dockWidth: 120
    property real dockHeight: 50

    Shared.DockButton {
        id: referenceDock
        anchors.centerIn: parent
        width: scene.dockWidth
        height: scene.dockHeight
        interactive: false
        open: scene.opened
        contentGlowEnabled: false
        borderEnabled: scene.framed
        normalBorderColor: scene.haloColor
        normalDockGlowColor: scene.haloColor
        openGlowColor: scene.haloColor
        softGlowEnabled: !scene.combined && scene.tight > 0
        wideGlowEnabled: !scene.combined && scene.wide > 0
        softGlowSpread: scene.tightSpread
        wideGlowSpread: scene.wideSpread
        softGlowIdleOpacity: scene.tight
        softGlowOpenOpacity: scene.tight
        wideGlowIdleOpacity: scene.wide
        wideGlowOpenOpacity: scene.wide
    }
    ShaderEffect {
        id: compound
        visible: scene.combined
        anchors.centerIn: referenceDock
        z: -4
        readonly property real padding: Math.max(scene.tightSpread, scene.wideSpread) + 10
        width: referenceDock.width + 2 * padding
        height: referenceDock.height + 2 * padding
        property vector2d faceSize: Qt.vector2d(referenceDock.width, referenceDock.height)
        property vector2d renderSize: Qt.vector2d(width, height)
        property color glowColor: scene.haloColor
        property real tightSpread: scene.tightSpread
        property real wideSpread: scene.wideSpread
        property real tightOpacity: scene.tight
        property real wideOpacity: scene.wide
        fragmentShader: "compound.frag.qsb"
    }
}
