import QtQuick

// Three inexpensive inside strokes: no texture capture, blur, or pointer region.
Item {
    id: root
    property color tint: "white"
    property real corner: 0
    clip: true

    Repeater {
        model: [0.22, 0.12, 0.055]
        delegate: Rectangle {
            required property int index
            required property real modelData
            anchors.fill: parent
            anchors.margins: index + 1
            visible: width > 0 && height > 0
            radius: Math.max(0, root.corner - index - 1)
            color: "transparent"
            border.width: 1
            border.color: root.tint
            opacity: modelData
        }
    }
}
