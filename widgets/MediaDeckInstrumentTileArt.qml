import QtQuick
import "../components"
import "MediaDeckUtilityCaps.js" as Model

// Physical portable piece: its square molded base travels with the cap and
// exact function legend. No input here; a real socket or loose owner drives it.
Item {
    id: tile
    required property var cap
    property var material: Colors.shelfPlastic
    property bool active: false
    property bool hovered: false
    readonly property var shell: material || Colors.shelfPlastic
    readonly property bool longTile: cap?.fit==="key2"
    readonly property bool smallTile: cap?.fit==="key-small"
    implicitWidth: Model.portableSize(cap).width
    implicitHeight: Model.portableSize(cap).height
    Rectangle {
        objectName: "mediaDeckLooseInstrumentTileBase"
        anchors.fill: parent
        radius: tile.longTile ? 7 : 5
        border.color: tile.active ? Colors.magenta : tile.hovered ? Colors.orange : tile.shell.edge
        gradient: Gradient {
            GradientStop { position:0; color:Qt.tint(tile.shell.base,Qt.alpha(tile.shell.highlight,.20)) }
            GradientStop { position:.35; color:Qt.lighter(tile.shell.base,1.28) }
            GradientStop { position:1; color:tile.shell.recess }
        }
        Rectangle {
            anchors.fill: parent; anchors.margins: 1.3
            color:"transparent"; radius: Math.max(1,parent.radius-1)
            border.color:Qt.alpha(tile.shell.highlight,.38)
        }
    }
    Rectangle {
        id: capTop
        objectName: "mediaDeckLooseInstrumentTileCap"
        anchors.centerIn: parent
        width: parent.width-(tile.smallTile?10:7)
        height: tile.longTile ? parent.height-10 : width
        radius: tile.longTile ? 11 : width/2
        readonly property color ink: tile.smallTile && tile.cap?.origin==="px1" ? Qt.tint(tile.shell.recess,Qt.alpha(Colors.magenta,.38))
            : tile.cap?.origin==="px2"&&tile.cap?.family!=="note" ? (tile.cap.family==="mode"?"#625e6a":"#504d57") : tile.shell.base
        border.color: tile.active ? Colors.magenta : Qt.alpha(tile.shell.edge,.8)
        gradient: Gradient {
            GradientStop { position:0; color:Qt.tint(capTop.ink,Qt.alpha(tile.shell.highlight,.36)) }
            GradientStop { position:.45; color:capTop.ink }
            GradientStop { position:1; color:Qt.darker(capTop.ink,1.17) }
        }
        GohuText {
            anchors.fill: parent; anchors.margins: 2
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            font.pixelSize: text.length>5?7:10; elide:Text.ElideRight
            text: tile.cap?.engraving ?? tile.cap?.label ?? ""
            color: tile.cap?.label==="REC"?"#ff8e9c":tile.cap?.family==="mode"?Colors.cyan:Colors.white
        }
    }
}
