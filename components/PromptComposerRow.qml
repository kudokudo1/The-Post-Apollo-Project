import QtQuick
import QtQuick.Effects

// Shared Forest composer geometry. Owners mount their own draft and action
// items on these sibling guides; no signals or authority are transferred.
Item {
    id: row
    property bool primaryVisible: true
    property real primaryWidthOverride: 0
    readonly property bool mechanicalDeck: !!speechModeField && speechModeField.mechanicalDeck === true
    Rectangle {
        visible: row.mechanicalDeck
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: row.mechanicalDeck ? row.speechModeField.deckHeight : 0
        color: row.mechanicalDeck ? row.speechModeField.plasticMaterial.base : Colors.black
        border.color: row.mechanicalDeck ? row.speechModeField.plasticMaterial.edge : Colors.black
    }
    readonly property real primaryWidth: primaryVisible
        ? (primaryWidthOverride > 0 ? primaryWidthOverride : Math.max(54, Math.min(86, Math.round(width * 0.21)))) : 0
    property alias fieldGuide: fieldGuide
    property alias primaryGuide: primaryGuide
    // A shared status row outside the clipped prompt field. Callers pass
    // their own dial instance; the row never dispatches audio.
    property Item speechModeDial: null
    property Item speechModeField: null
    property string speechModeLampPrefix: "forestSpeechModeLamp"
    readonly property int speechModeTopClearance: speechModeDial && !mechanicalDeck ? 9 : 0
    Grid {
        objectName: row.speechModeLampPrefix+"s"
        visible: !!row.speechModeDial && !!row.speechModeField && row.speechModeDial.visible
        columns: row.mechanicalDeck ? 1 : 3
        x: visible ? row.speechModeField.x + row.speechModeDial.x + (row.mechanicalDeck ? 6 : (row.speechModeDial.width-width)/2) : 0
        y: visible ? row.speechModeField.y + row.speechModeDial.y + (row.mechanicalDeck ? (row.speechModeDial.height-height)/2 : -height-3) : 0
        spacing: 6
        z: 3
        Repeater {
            model: [Colors.cyan,Colors.white,Colors.omnitrix]
            Rectangle {
                required property int index
                required property color modelData
                objectName: row.speechModeLampPrefix+index
                readonly property bool selected: !!row.speechModeDial && row.speechModeDial.currentIndex===index
                width:6; height:6; radius:3
                color:selected?modelData:Qt.darker(modelData,4)
                layer.enabled:selected
                layer.effect:MultiEffect {
                    shadowEnabled:true
                    shadowColor:modelData
                    shadowOpacity:0.9
                    shadowBlur:0.65
                }
            }
        }
    }
    Item {
        id: fieldGuide
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: row.primaryVisible && !row.mechanicalDeck ? row.primaryWidth + VisualLanguage.forestComposerActionGap : 0
        anchors.top: parent.top
        anchors.bottom: parent.bottom
    }
    Item {
        id: primaryGuide
        z: 2
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: row.mechanicalDeck ? row.speechModeField.deckHeight : VisualLanguage.forestPrimaryActionHeight
        width: row.primaryWidth
    }
}
