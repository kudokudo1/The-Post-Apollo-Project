import QtQuick

// Original Forest equipment-slot readout. The owner supplies labels,
// selection state and any clear authority. No model or preference writes.
Column {
    id: slots
    property var equipment: null
    property string smallLabel: "HELD"
    property string bigLabel: "HELD"
    property bool clearOffered: false
    property bool clearEnabled: false
    signal clearRequested(string slot)
    spacing: 1
    implicitHeight: 37
    Repeater {
        model: ["small", "big"]
        delegate: Item {
            required property string modelData
            width: slots.width
            height: 18
            readonly property string assignedName: slots.equipment
                ? String(slots.equipment[modelData] || "") : ""
            GohuText {
                anchors.left: parent.left
                anchors.right: clearEquipmentButton.visible ? clearEquipmentButton.left : parent.right
                anchors.rightMargin: clearEquipmentButton.visible ? 4 : 0
                anchors.verticalCenter: parent.verticalCenter
                text: parent.modelData.toUpperCase() + " // " +
                    (parent.modelData === "small" ? slots.smallLabel : slots.bigLabel)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 9
                color: parent.assignedName ? Colors.cyan : Colors.orange
            }
            Rectangle {
                id: clearEquipmentButton
                objectName: "forestClearEquipment-" + parent.modelData
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 19
                height: 16
                visible: slots.clearOffered
                color: Colors.black
                border.width: 1
                border.color: parent.assignedName ? Colors.red : Colors.dark
                Accessible.name: "Clear " + parent.modelData + " model slot"
                GohuText {
                    anchors.centerIn: parent
                    text: "×"
                    color: parent.parent.assignedName ? Colors.red : Colors.dark
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: slots.clearEnabled && clearEquipmentButton.visible
                        && clearEquipmentButton.parent.assignedName !== ""
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: slots.clearRequested(clearEquipmentButton.parent.modelData)
                }
            }
        }
    }
}
