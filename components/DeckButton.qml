import QtQuick
import QtQuick.Effects

// Derived from Post-Apollo-CRT-TV/ReceiverDeck.qml @ 533f84baa45eee1188c065dd80593a880d509e91.
// Original Post-Apollo family code: PolyForm Noncommercial 1.0.0; see LICENSE.md.
// Extracted for shared use; original CRT source remains unchanged.
Item {
    id: buttonRoot

    property string buttonText: ""
    property string accessibleLabel: buttonText
    property bool available: true
    property color plastic: "#19171F"
    property color plasticEdge: "#3D3746"
    property color plasticHighlight: "#5E5867"
    property color offwhite: "#DCF3FA"
    property string pixelFont: "GohuFont 11 Nerd Font Mono"
    property alias artwork: artworkHost.data
    // The wide Mini key stays unchanged; Hi-Fi uses the same switch and
    // artwork in a lower travel pocket sized by the existing transport grid.
    property var compactMaterial: null
    readonly property bool compact: compactMaterial !== null
    readonly property bool hovered: available && pointer.containsMouse
    property color artworkGlowColor: pressed ? Colors.magenta : Colors.yellow
    readonly property bool pressed: available && (pointer.pressed || keyHeld)
    property bool keyHeld: false
    signal triggered()
    signal pressStateChanged(bool down)
    onPressedChanged: pressStateChanged(pressed)
    onAvailableChanged: if (!available) keyHeld=false
    onActiveFocusChanged: if (!activeFocus) keyHeld=false
    activeFocusOnTab: available
    Accessible.role: Accessible.Button
    Accessible.name: accessibleLabel
    Accessible.onPressAction: if (available && enabled) triggered()
    opacity: available || compact ? 1 : 0.45
    Keys.onPressed: event => {
        if (available && [Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].includes(event.key)) {
            if (!event.isAutoRepeat) keyHeld=true;
            event.accepted=true;
        }
    }
    Keys.onReleased: event => {
        if ([Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].includes(event.key)) {
            if (!event.isAutoRepeat && keyHeld) {
                keyHeld=false;
                if (available && enabled) triggered();
            }
            event.accepted=true;
        }
    }
    property real uiScale: 1.0

    implicitWidth: 84 * uiScale
    implicitHeight: 62 * uiScale

    Item {
        width: buttonRoot.compact ? buttonRoot.width : 84
        height: buttonRoot.compact ? buttonRoot.height : 62
        scale: buttonRoot.compact ? 1 : buttonRoot.uiScale
        transformOrigin: Item.TopLeft

        Rectangle {
            anchors.fill: parent
            objectName: "mediaDeckTransportSocket"
            color: buttonRoot.compact ? buttonRoot.compactMaterial.recess : "#07010A"
            radius: buttonRoot.compact ? 3 : 0

            border {
                width: 1
                color: buttonRoot.compact ? buttonRoot.compactMaterial.edge : "#281B2E"
            }
            Rectangle {
                objectName: "mediaDeckTransportSocketLip"
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 4; rightMargin: 4; bottomMargin: 1 }
                height: 1
                visible: buttonRoot.compact
                color: !buttonRoot.compact ? "transparent"
                    : buttonRoot.pressed ? Colors.magenta
                    : buttonRoot.hovered ? Colors.cyan : buttonRoot.compactMaterial.highlight
                opacity: 0.58
            }
        }

        Rectangle {
            objectName: "mediaDeckTransportInsetCap"
            x: buttonRoot.compact ? 2 : 5
            y: buttonRoot.compact ? (buttonRoot.pressed ? 3 : 2) : (buttonRoot.pressed ? 8 : 5)
            width: parent.width - (buttonRoot.compact ? 4 : 10)
            height: buttonRoot.compact ? parent.height - 4 : 50
            radius: buttonRoot.compact ? 2 : 0

            color: buttonRoot.compact ? buttonRoot.compactMaterial.base : buttonRoot.plastic
            clip: true

            border {
                width: 1
                color: !buttonRoot.compact ? buttonRoot.plasticEdge
                    : buttonRoot.pressed ? Colors.magenta
                    : buttonRoot.hovered ? Colors.cyan : buttonRoot.compactMaterial.edge
            }

            // The button itself keeps a small physical drop because it is
            // meant to project from its dock.
            layer.enabled: !buttonRoot.compact
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowOpacity: buttonRoot.pressed ? 0.22 : 0.58
                shadowBlur: 0.20
                shadowVerticalOffset: 3
            }

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: 4
                    rightMargin: 4
                    topMargin: 3
                }
                height: buttonRoot.compact ? 1 : 3
                color: !buttonRoot.compact ? buttonRoot.plasticHighlight
                    : buttonRoot.pressed ? Colors.magenta : buttonRoot.compactMaterial.highlight
                opacity: buttonRoot.compact && buttonRoot.pressed ? 0.30 : 0.60
            }

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    leftMargin: 4
                    rightMargin: 4
                    bottomMargin: 3
                }
                height: buttonRoot.compact ? 2 : 5
                color: buttonRoot.compact ? buttonRoot.compactMaterial.recess : "#070609"
            }

            PlasticGrain {
                anchors.fill: parent
                anchors.margins: 2
                strength: 0.11
                density: 0.075
                mottleStrength: 0.040
            }

            Rectangle {
                objectName: "mediaDeckTransportHeldShade"
                anchors.fill: parent
                radius: parent.radius
                visible: buttonRoot.compact && buttonRoot.pressed
                color: Colors.black
                opacity: 0.34
            }

            Item {
                id: artworkHost
                anchors.centerIn: parent
                anchors.verticalCenterOffset: buttonRoot.compact ? -4 : 0
                width: buttonRoot.compact ? 24 : 36
                height: buttonRoot.compact ? 18 : 28
            }
            Loader {
                anchors.fill: artworkHost
                active: buttonRoot.compact && (buttonRoot.hovered || buttonRoot.pressed)
                sourceComponent: SafeDropShadow {
                    safeSource: artworkHost
                    color: buttonRoot.artworkGlowColor
                    radius: 5
                    samples: 11
                    opacity: 0.65
                }
            }
            Loader {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 1 }
                active: buttonRoot.compact && buttonRoot.buttonText.length > 0
                sourceComponent: Item {
                    width: transportInk.implicitWidth
                    height: transportInk.implicitHeight
                    GohuText {
                        objectName: "mediaDeckTransportLegendLip"
                        x: 0; y: 1
                        text: buttonRoot.buttonText
                        textFormat: Text.PlainText
                        font.pixelSize: 9
                        color: buttonRoot.compact ? buttonRoot.compactMaterial.highlight : "transparent"
                        opacity: buttonRoot.available ? 0.58 : 0.86
                    }
                    GohuText {
                        id: transportInk
                        objectName: "mediaDeckTransportInk"
                        text: buttonRoot.buttonText
                        textFormat: Text.PlainText
                        font.pixelSize: 9
                        color: !buttonRoot.available || buttonRoot.pressed ? Colors.black
                            : buttonRoot.hovered ? Colors.orange : Colors.white
                    }
                }
            }
            Text {
                visible: !buttonRoot.compact && artworkHost.children.length === 0
                anchors.centerIn: parent
                text: buttonRoot.buttonText
                color: buttonRoot.offwhite
                font {
                    family: buttonRoot.pixelFont
                    pixelSize: 10
                    bold: true
                }
            }
        }
    }
    MouseArea {
        id: pointer
        objectName: "transportKeyPointer"
        anchors.fill: parent
        hoverEnabled: buttonRoot.compact
        enabled: buttonRoot.available
        acceptedButtons: Qt.LeftButton
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: buttonRoot.forceActiveFocus()
        onClicked: if (buttonRoot.available) buttonRoot.triggered()
    }
}
