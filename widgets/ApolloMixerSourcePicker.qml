import QtQuick
import QtQuick.Controls.Basic as Controls
import "../components" as Shared

FocusScope {
    id: root
    implicitWidth: 96
    implicitHeight: 28

    // Owned by the enclosing Mixer pane. This component never changes playback.
    property var sourceRows: []
    property bool active: true
    property real maximumPopupWidth: 392
    property real maximumPopupHeight: 260
    readonly property bool opened: popup.opened
    signal sourceModeRequested(string key, string mode)

    onActiveChanged: if (!active) popup.close()

    Shared.ActionButton {
        anchors.fill: parent
        label: "SOURCES"
        available: root.active
        selected: popup.opened
        acceptedButtons: Qt.LeftButton
        Accessible.name: "Choose which app channels to show"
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
        x: root.width - width
        y: -height - 6
        width: Math.min(root.maximumPopupWidth, 392)
        height: Math.min(root.maximumPopupHeight, Math.max(98, 64 + listing.count * 50))
        padding: 8
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside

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
                text: "SHOW APP CHANNELS"
                font.pixelSize: 13
            }

            Text {
                width: parent.width
                color: "#c9c8d1"
                text: "Auto shows connected streams. Pin keeps idle apps visible."
                wrapMode: Text.WordWrap
                font.pixelSize: 10
            }

            ListView {
                id: listing
                width: parent.width
                height: Math.max(24, parent.height - y)
                model: root.sourceRows
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    visible: listing.count === 0
                    color: "#c9c8d1"
                    text: "No verified playback apps seen yet."
                    font.pixelSize: 11
                }

                delegate: Item {
                    id: source
                    required property var modelData
                    width: ListView.view.width
                    height: 50

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        color: "#ffffff"
                        elide: Text.ElideRight
                        text: source.modelData.label + (source.modelData.liveCount > 0
                              ? "  ·  " + source.modelData.liveCount + " connected"
                              : "  ·  Not connected")
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        spacing: 5

                        Repeater {
                            model: ["auto", "pin", "hide"]

                            Controls.Button {
                                required property string modelData
                                width: 55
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
        }
    }
}
