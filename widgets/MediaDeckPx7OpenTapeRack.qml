import QtQuick
import "../components"

// Fixed chassis pocket, not a second copy of the hinged face. The caller
// supplies the existing read-only magazine receipts and still owns custody.
Item {
    id: rack
    required property var receipts
    required property int capacity
    required property real wellRadius
    property var selected: null
    property bool hoveredSelected: false
    signal tapeSelected(string exactId)
    signal closeRequested()
    readonly property Item selectedFace: {
        for (let i=0;i<slots.count;i++) {
            const slot=slots.itemAt(i);
            if (slot && !!selected && slot.receipt===selected) return slot.tapeFace;
        }
        return null;
    }
    width: wellRadius*2
    height: width

    // The shared fixed circular recess remains visible behind the rack.
    // Do not cover it with a second flat disc or separately drawn rim.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton
        containmentMask: QtObject {
            function contains(point: point): bool {
                return Math.hypot(point.x-rack.width/2,point.y-rack.height/2)<rack.wellRadius;
            }
        }
        onClicked: rack.closeRequested()
    }
    Repeater {
        id: slots
        model: rack.capacity
        delegate: Rectangle {
            id: pocket
            required property int index
            readonly property var receipt: rack.receipts[index] ?? null
            readonly property bool selected: !!receipt && receipt===rack.selected
            readonly property alias tapeFace: faceAnchor
            objectName: "mediaDeckPx7OpenTapePocket"+index
            width: rack.width*.31
            height: rack.height*.243
            x: rack.width*(index%2 ? .522 : .168)
            y: rack.height*(index<2 ? .233 : .506)
            color: "#160e20"
            radius: 3
            border.color: selected ? (rack.hoveredSelected ? Colors.cyan : "#a560a9") : "#51415b"
            // The same molded recessed-inset family used for the device's
            // hardware seats. Keep the real four pockets, face and hits.
            PlasticEngravedInset {
                anchors.fill: parent
                anchors.margins: .8
                material: Colors.shelfPlastic
                shallow: true
                ink: Qt.alpha(pocket.border.color,.52)
            }

            Item {
                id: faceAnchor
                width: pocket.receipt ? parent.width*.90 : 0
                height: width*132.5/225.5
                anchors.horizontalCenter:parent.horizontalCenter
                y: Math.max(2,(parent.height-height)/4)
                visible: !!pocket.receipt
                Item {
                    width: pocket.receipt?.width ?? 0
                    height: pocket.receipt?.height ?? 0
                    transformOrigin: Item.TopLeft
                    scale: width>0 ? faceAnchor.width/width : 1
                    MediaCassettePhysicalFace { physicalCassette: pocket.receipt }
                }
            }
            Text {
                anchors { left:parent.left; right:parent.right; bottom:parent.bottom; margins: 2 }
                color: pocket.receipt ? Colors.white : "#897799"
                text: pocket.receipt?.label ?? "EMPTY"
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.pixelSize: Math.max(6,Math.min(9,pocket.height*.22))
            }
            MouseArea {
                anchors.fill: parent
                enabled: !!pocket.receipt
                acceptedButtons: Qt.LeftButton
                activeFocusOnTab: enabled
                Accessible.role: Accessible.Button
                Accessible.name: pocket.receipt ? "Select cassette "+pocket.receipt.label : "Empty cassette pocket"
                Accessible.onPressAction: if (enabled) rack.tapeSelected(pocket.receipt.id)
                Keys.onReturnPressed: if (enabled) rack.tapeSelected(pocket.receipt.id)
                Keys.onSpacePressed: if (enabled) rack.tapeSelected(pocket.receipt.id)
                onClicked: rack.tapeSelected(pocket.receipt.id)
            }
        }
    }
    Text {
        width: parent.width*.67
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height*.12
        text: "TAPE MAGAZINE  "+rack.receipts.length+"/"+rack.capacity
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        color: Colors.cyan
        font.pixelSize: Math.max(7,Math.min(11,parent.width*.055))
    }
}
