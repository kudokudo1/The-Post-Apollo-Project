import QtQuick

// A contextual management body on the SAME chassis as process information.
// The host supplies real options and owns all window mutations.
SoulPopup {
    id: root
    objectName: "tesseractMenu"
    property string widgetName: ""
    property var sizeOptions: []
    property string currentSize: ""
    signal sizeRequested(string level)

    title: "TESSERACT // " + widgetName
    titleColor: Colors.magenta
    resizeObjectName: "tesseractMenuSize"
    closeObjectName: "tesseractMenuClose"
    naturalHeight: 2 * inset + headerHeight + bodyGap + controls.implicitHeight
    minimumReadableHeight: naturalHeight
    onOpenChanged: if (open) { sizeLevel = 0; scroll.contentY = 0 }

    Item {
        id: viewportHost
        width: parent.width
        height: Math.max(0, root.height - 2 * root.inset - root.headerHeight - root.bodyGap)
        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.rightMargin: contentHeight > height ? 18 : 0
            contentWidth: width
            contentHeight: controls.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            onHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            Column {
                id: controls
                width: scroll.width
                spacing: root.gap
                SoulPopupText {
                    width: parent.width
                    text: "DIMENSIONS"
                    color: Colors.yellow
                    font.pixelSize: 12
                }
                Row {
                    id: sizeRow
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: root.sizeOptions
                        delegate: ActionButton {
                            required property var modelData
                            width: Math.max(0, (sizeRow.width - (root.sizeOptions.length - 1) * sizeRow.spacing)
                                / Math.max(1, root.sizeOptions.length))
                            height: 30
                            label: String(modelData.label)
                            labelPixelSize: 10
                            accentColor: Colors.yellow
                            acceptedButtons: Qt.LeftButton
                            keyboardActivationSignal: "leftClicked"
                            selected: root.currentSize === modelData.id
                            Accessible.name: "Set widget size to " + modelData.label
                            onLeftClicked: root.sizeRequested(modelData.id)
                        }
                    }
                }
                SoulPopupText {
                    width: parent.width
                    text: "LEFT / RIGHT: SIZE  •  SCROLL: SIZE\nMIDDLE / HOLD LEFT: MENU"
                    color: Colors.cyan
                    wrapMode: Text.Wrap
                    font.pixelSize: 10
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Colors.magenta
                }
                SoulPopupText {
                    width: parent.width
                    text: "POSITION / LIFECYCLE"
                    color: Colors.magenta
                    font.pixelSize: 12
                }
                SoulPopupText {
                    width: parent.width
                    text: "Movement, lock and respawn controls are not connected for this widget yet."
                    color: Colors.white
                    wrapMode: Text.Wrap
                }
            }
        }
        NeonScrollBar {
            flickable: scroll
            geometryMode: "box"
            geometryHost: viewportHost
            visible: scrollable
            railColor: Colors.cyan
            handleColor: Colors.magenta
            wheelEnabled: false
        }
    }
}
