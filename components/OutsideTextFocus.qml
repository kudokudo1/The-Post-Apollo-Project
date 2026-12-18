import QtQuick

// Opt in inside an owned surface. Never takes the underlying mouse press.
// A caller can protect popup/selection surfaces in addition to its editor.
MouseArea {
    id: observer
    required property Item editor
    property var protectedItems: [editor]
    anchors.fill: parent
    z: 100
    enabled: !!parent && !!editor && editor.visible && editor.enabled && editor.activeFocus
    acceptedButtons: Qt.LeftButton
    hoverEnabled: false

    onPressed: mouse => {
        mouse.accepted = false;
        for (const item of protectedItems) {
            if (item && item.visible && item.contains(item.mapFromItem(observer, mouse.x, mouse.y)))
                return;
        }
        if (editor.activeFocus)
            editor.focus = false;
    }
}
