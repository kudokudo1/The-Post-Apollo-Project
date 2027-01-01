import QtQuick
import QtQuick.Controls.Basic as Controls
import "../components" as Shared

FocusScope {
    id: root
    implicitWidth: 96
    implicitHeight: 28

    // Owned by the enclosing Mixer pane. This component never changes playback.
    property var sourceRows: []
    property var inventoryRows: []
    property bool active: true
    property real maximumPopupWidth: 392
    property real maximumPopupHeight: 260
    readonly property bool opened: popup.opened
    signal sourceModeRequested(string key, string mode)

    onActiveChanged: if (!active) popup.close()

    Shared.ActionButton {
        anchors.fill: parent
        objectName: "mixer-source-launcher"
        label: "SOURCES"
        available: root.active
        selected: popup.opened
        acceptedButtons: Qt.LeftButton
        Accessible.name: "Available audio devices, players and app channels"
        onLeftClicked: {
            if (popup.opened)
                popup.close()
            else
                popup.open()
        }
    }

    Controls.Popup {
        id: popup
        objectName: "apolloMixerSourcesPopup"
        // The launcher toggles on release. Its own press must not dismiss
        // the popup first or the release will open it again.
        parent: root
        x: root.width - width
        y: -height - 6
        width: Math.min(root.maximumPopupWidth, 392)
        height: Math.min(root.maximumPopupHeight, Math.max(98, 82 + root.sourceRows.length * 50 + root.inventoryRows.length * 29))
        padding: 8
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent

        background: Rectangle {
            color: "#16151c"
            border.color: "#366977"
            border.width: 1
        }

        contentItem: Column {
            spacing: 4

            Text {
                width: parent.width
                color: "#ffffff"
                text: "AVAILABLE AUDIO SOURCES"
                font.pixelSize: 13
            }

            Text {
                width: parent.width
                color: "#c9c8d1"
                text: "Choose output with OUT, or input in APOLLO CONSOLE Sound. Pin keeps app strips visible while idle."
                wrapMode: Text.WordWrap
                font.pixelSize: 10
            }

            Item {
                width: parent.width
                height: Math.max(24, parent.height - y)
                ListView {
                    id: listing
                    objectName: "mixer-sourcepicker-list"
                    anchors.fill: parent
                    model: root.inventoryRows.concat(root.sourceRows.map(row => ({
                        kind: "APP", label: row.label, key: row.key, mode: row.mode,
                        liveCount: row.liveCount
                    })))
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        visible: listing.count === 0
                        color: "#c9c8d1"
                        text: "No available audio devices, players or known apps."
                        font.pixelSize: 11
                    }

                    delegate: Item {
                        id: source
                        required property var modelData
                        width: Math.max(0, ListView.view.width - listingRail.reservedExtent)
                        height: modelData.kind === "APP" ? 50 : 29

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            color: "#ffffff"
                            elide: Text.ElideRight
                            text: source.modelData.kind + "  ·  " + source.modelData.label
                                + "  ·  " + (source.modelData.kind !== "APP"
                                    ? source.modelData.detail : source.modelData.liveCount > 0
                                        ? source.modelData.liveCount + " connected" : "Not connected")
                            font.pixelSize: 11
                            textFormat: Text.PlainText
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 5
                            spacing: 5
                            visible: source.modelData.kind === "APP"

                            Repeater {
                                model: ["auto", "pin", "hide"]

                                Controls.Button {
                                    required property string modelData
                                    width: Math.min(55, Math.max(0, (source.width - 10) / 3))
                                    height: 27
                                    text: modelData.toUpperCase()
                                    checkable: false
                                    highlighted: source.modelData.mode === modelData
                                    Accessible.name: text + " " + source.modelData.label
                                    onClicked: root.sourceModeRequested(source.modelData.key, modelData)
                                }
                            }
                        }
                    }
                }
                Shared.NeonScrollBar {
                    id: listingRail
                    objectName: "mixer-sourcepicker-rail"
                    flickable: listing
                    geometryMode: "viewport"
                    accountForContentOrigin: true
                }
            }
        }
    }
}
