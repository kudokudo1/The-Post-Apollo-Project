import QtQuick

// Common information chassis. Consumers own content, context and authority.
// Body slot supports fixed sections and independent scroll bodies.
Rectangle {
    id: root
    default property alias bodyData: body.data
    property bool open: false
    property bool contextActive: true
    property string title: "SOUL // INFORMATION"
    property int titleFormat: Text.PlainText
    property color titleColor: Colors.yellow
    property string resizeObjectName: "soulPopupTesseract"
    property string closeObjectName: "soulPopupClose"
    property real compactTop: 0
    property real expandedTop: compactTop
    property real fullTop: expandedTop
    property real maximumHeight: 0
    property int sizeLevel: 0
    property real naturalHeight: 2 * inset + header.height + gap + body.implicitHeight
    property real minimumReadableHeight: 2 * inset + header.height + gap
    readonly property int inset: 7
    readonly property int gap: 6
    readonly property real headerHeight: header.height
    readonly property real availableHeight: Math.max(0, maximumHeight - Math.max(0, y - fullTop))
    y: sizeLevel === 2 ? fullTop : sizeLevel === 1 ? expandedTop : compactTop
    height: Math.max(0, Math.min(availableHeight,
        sizeLevel === 2 ? availableHeight
        : sizeLevel === 1 ? Math.max(minimumReadableHeight, availableHeight * 0.78)
        : Math.max(minimumReadableHeight, Math.min(naturalHeight, availableHeight * 0.55))))
    visible: contextActive && open && height > 0
    color: Colors.black
    border.color: Colors.yellow
    border.width: 1
    clip: true
    z: 400

    function resizeBy(delta) {
        sizeLevel = Math.max(0, Math.min(2, sizeLevel + delta))
    }
    function cycleSize() { sizeLevel = (sizeLevel + 1) % 3 }
    signal closeRequested()
    // Explicit data slots keep chassis children out of the consumer body.
    data: [
        MouseArea {
            anchors.fill: parent
            onWheel: function(wheel) { wheel.accepted = true }
        },
        Row {
            id: header
            x: root.inset
            y: root.inset
            width: Math.max(0, root.width - 2 * root.inset)
            height: 26
            spacing: 4
            SoulPopupText {
                width: Math.max(0, parent.width - cube.width - close.width - 2 * parent.spacing)
                height: parent.height
                text: root.title
                textFormat: root.titleFormat
                color: root.titleColor
                font.pixelSize: 12
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            ResizeCubeButton {
                id: cube
                objectName: root.resizeObjectName
                width: 26
                Accessible.name: "Cycle information size"
                onLeftClicked: root.cycleSize()
            }
            CloseButton {
                id: close
                objectName: root.closeObjectName
                width: 26
                height: 26
                onCloseRequested: root.closeRequested()
            }
        },
        Column {
            id: body
            x: root.inset
            y: header.y + header.height + root.gap
            width: Math.max(0, root.width - 2 * root.inset)
            spacing: root.gap
        }
    ]
}
