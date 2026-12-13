import QtQuick

// Shared Forest composer geometry. Owners mount their own draft and action
// items on these sibling guides; no signals or authority are transferred.
Item {
    id: row
    property bool primaryVisible: true
    readonly property real primaryWidth: primaryVisible
        ? Math.max(54, Math.min(86, Math.round(width * 0.21))) : 0
    property alias fieldGuide: fieldGuide
    property alias primaryGuide: primaryGuide
    Item {
        id: fieldGuide
        anchors.left: parent.left
        anchors.right: primaryGuide.left
        anchors.rightMargin: row.primaryVisible ? 6 : 0
        anchors.top: parent.top
        anchors.bottom: parent.bottom
    }
    Item {
        id: primaryGuide
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: row.primaryWidth
    }
}
