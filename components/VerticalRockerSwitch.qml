import QtQuick

// Derived from Post-Apollo-CRT-TV/ReceiverDeck.qml @ 533f84baa45eee1188c065dd80593a880d509e91.
// Original Post-Apollo family code: PolyForm Noncommercial 1.0.0; see LICENSE.md.
// Extracted for shared use; original CRT source remains unchanged.
Item {
    id: rocker

    property bool topActive: true
    property bool available: true
    property string accessibleLabel: "Rocker switch"
    property string topText: ""
    property string bottomText: ""
    property color plastic: "#19171F"
    property color plasticEdge: "#3D3746"
    property color plasticHighlight: "#5E5867"
    property color offwhite: "#DCF3FA"
    property alias topArtwork: topHost.data
    property alias bottomArtwork: bottomHost.data
    signal selectionRequested(bool top)
    // Selection remains host-owned; never overwrite a bound state.
    activeFocusOnTab: available
    Accessible.role: Accessible.CheckBox
    Accessible.name: accessibleLabel
    Accessible.checked: topActive
    Accessible.onPressAction: if (available && enabled) selectionRequested(!topActive)
    opacity: available ? 1 : 0.45
    Keys.onPressed: event => {
        if (!available || event.isAutoRepeat) return;
        if (event.key===Qt.Key_Up || event.key===Qt.Key_Down) {
            selectionRequested(event.key===Qt.Key_Up); event.accepted=true;
        } else if ([Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].includes(event.key)) {
            selectionRequested(!topActive); event.accepted=true;
        }
    }
    property real uiScale: 1.0

    implicitWidth: 44 * uiScale
    implicitHeight: 88 * uiScale

    Item {
        width: 44
        height: 88
        scale: rocker.uiScale
        transformOrigin: Item.TopLeft

        Rectangle {
            anchors.centerIn: parent
            width: 36
            height: 76
            color: "#07010A"

            border {
                width: 1
                color: "#281D30"
            }

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 3
                }
                height: 31
                color: rocker.topActive ? rocker.plastic : "#09060B"
                clip: true

                border {
                    width: 1
                    color: rocker.plasticEdge
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        leftMargin: 3
                        rightMargin: 3
                        topMargin: 2
                    }
                    height: 2
                    color: rocker.plasticHighlight
                    opacity: rocker.topActive ? 0.60 : 0.16
                }

                PlasticGrain {
                    anchors.fill: parent
                    anchors.margins: 2
                    strength: 0.10
                    density: 0.075
                    mottleStrength: 0.035
                }
                Item { id: topHost; anchors.centerIn: parent; width: 24; height: 24 }
                Text { anchors.centerIn: parent; visible: topHost.children.length===0; text: rocker.topText; color: rocker.offwhite; font.pixelSize: 10 }
                MouseArea {
                    anchors.fill: parent
                    enabled: rocker.available
                    acceptedButtons: Qt.LeftButton
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onPressed: rocker.forceActiveFocus()
                    onClicked: if (rocker.available) rocker.selectionRequested(true)
                }
            }

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    margins: 3
                }
                height: 31
                color: rocker.topActive ? "#09060B" : rocker.plastic
                clip: true

                border {
                    width: 1
                    color: rocker.plasticEdge
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        leftMargin: 3
                        rightMargin: 3
                        topMargin: 2
                    }
                    height: 2
                    color: rocker.plasticHighlight
                    opacity: rocker.topActive ? 0.16 : 0.60
                }

                PlasticGrain {
                    anchors.fill: parent
                    anchors.margins: 2
                    strength: 0.10
                    density: 0.075
                    mottleStrength: 0.035
                }
                Item { id: bottomHost; anchors.centerIn: parent; width: 24; height: 24 }
                Text { anchors.centerIn: parent; visible: bottomHost.children.length===0; text: rocker.bottomText; color: rocker.offwhite; font.pixelSize: 10 }
                MouseArea {
                    anchors.fill: parent
                    enabled: rocker.available
                    acceptedButtons: Qt.LeftButton
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onPressed: rocker.forceActiveFocus()
                    onClicked: if (rocker.available) rocker.selectionRequested(false)
                }
            }
        }
    }
}
