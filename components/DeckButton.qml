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
    // Alternate paint, same accessible switch, input and press lifecycle.
    property Component alternateFace: null
    readonly property bool hovered: available && pointer.containsMouse
    readonly property bool pressed: available && (pointer.pressed || keyHeld)
    property bool keyHeld: false
    signal triggered()
    signal activatedByDevice(string device)
    signal pressStateChanged(bool down)
    // Opt-in only for keys whose target can change while physically held.
    property bool pinActivation: false
    property var activationContext: null
    property var heldContext: null
    property string heldDevice: ""
    property int heldKey: 0
    signal contextTriggered(var context)

    function armActivation(device) {
        if (pinActivation && (!heldDevice || heldDevice === device) && activationContext) {
            heldDevice = device;
            heldContext = activationContext;
        }
    }
    function cancelActivation(device) {
        if (!device || device === heldDevice) {
            heldDevice = "";
            heldContext = null;
        }
    }
    function completeActivation(device) {
        if (!pinActivation) {
            triggered();
            activatedByDevice(device);
            return;
        }
        const context = heldDevice === device ? heldContext : null;
        cancelActivation(device);
        if (context && context === activationContext)
            contextTriggered(context);
    }

    onActivationContextChanged: cancelActivation()
    onEnabledChanged: if (!enabled) cancelActivation()
    onPressedChanged: pressStateChanged(pressed)
    onAvailableChanged: if (!available) {
        keyHeld = false;
        cancelActivation();
    }
    onActiveFocusChanged: if (!activeFocus) {
        keyHeld = false;
        cancelActivation("keyboard");
    }
    activeFocusOnTab: available
    Accessible.role: Accessible.Button
    Accessible.name: accessibleLabel
    Accessible.onPressAction: if (available && enabled) {
        // Accessibility invokes the currently announced target in one explicit
        // action, rather than borrowing a potentially stale pointer gesture.
        if (pinActivation) {
            if (activationContext) contextTriggered(activationContext);
        } else triggered();
    }
    opacity: available || alternateFace ? 1 : 0.45
    Keys.onPressed: event => {
        if (available && [Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].includes(event.key)) {
            if (pinActivation && event.modifiers !== Qt.NoModifier) return;
            if (!event.isAutoRepeat && (!pinActivation || !keyHeld)) {
                keyHeld = true;
                heldKey = event.key;
                armActivation("keyboard");
            }
            event.accepted=true;
        }
    }
    Keys.onReleased: event => {
        if ([Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].includes(event.key)) {
            if (!event.isAutoRepeat && keyHeld && (!pinActivation || heldKey === event.key)) {
                keyHeld = false;
                if (available && enabled && (!pinActivation || event.modifiers === Qt.NoModifier))
                    completeActivation("keyboard");
                else cancelActivation("keyboard");
            }
            event.accepted=true;
        }
    }
    property real uiScale: 1.0

    implicitWidth: 84 * uiScale
    implicitHeight: 62 * uiScale

    Item {
        visible: !buttonRoot.alternateFace
        width: 84
        height: 62
        scale: buttonRoot.uiScale
        transformOrigin: Item.TopLeft

        Rectangle {
            anchors.fill: parent
            color: "#07010A"

            border {
                width: 1
                color: "#281B2E"
            }
        }

        Rectangle {
            x: 5
            y: buttonRoot.pressed ? 8 : 5
            width: parent.width - 10
            height: 50

            color: buttonRoot.plastic
            clip: true

            border {
                width: 1
                color: buttonRoot.plasticEdge
            }

            // The button itself keeps a small physical drop because it is
            // meant to project from its dock.
            layer.enabled: true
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
                height: 3
                color: buttonRoot.plasticHighlight
                opacity: 0.60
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
                height: 5
                color: "#070609"
            }

            PlasticGrain {
                anchors.fill: parent
                anchors.margins: 2
                strength: 0.11
                density: 0.075
                mottleStrength: 0.040
            }

            Item {
                id: artworkHost
                anchors.centerIn: parent
                width: 36
                height: 28
            }
            Text {
                visible: artworkHost.children.length === 0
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
    Loader {
        anchors.fill: parent
        active: !!buttonRoot.alternateFace
        sourceComponent: buttonRoot.alternateFace
    }
    MouseArea {
        id: pointer
        objectName: "deckButtonPointer"
        hoverEnabled: !!buttonRoot.alternateFace
        anchors.fill: parent
        enabled: buttonRoot.available
        acceptedButtons: Qt.LeftButton
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: {
            buttonRoot.forceActiveFocus();
            buttonRoot.armActivation("pointer");
        }
        onCanceled: buttonRoot.cancelActivation("pointer")
        onReleased: if (buttonRoot.pinActivation)
            Qt.callLater(() => { if (!pointer.pressed) buttonRoot.cancelActivation("pointer"); });
        onClicked: if (buttonRoot.available) buttonRoot.completeActivation("pointer")
    }
}
