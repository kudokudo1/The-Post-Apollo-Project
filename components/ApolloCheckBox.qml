import QtQuick
import QtQuick.Controls as Controls

// Native checkbox state, keyboard, accessibility and nextCheckState remain Qt-owned.
Controls.CheckBox {
    id: box
    property color accentColor: Colors.white
    property color uncheckedColor: accentColor
    property color checkedColor: accentColor===Colors.white?Colors.magenta:accentColor
    property color textColor: Colors.white
    property real indicatorSize: 18
    property real labelPixelSize: 11
    padding: 2
    spacing: 6
    activeFocusOnTab: enabled
    indicator: StarCheckIndicator {
        objectName: "apolloCheckIndicator"
        x: box.leftPadding
        y: (box.height-height)/2
        width: box.indicatorSize
        height: width
        checked: box.checkState!==Qt.Unchecked
        uncheckedColor: box.uncheckedColor
        checkedColor: box.checkedColor
        opacity: box.enabled?1:.45
    }
    contentItem: GohuText {
        text: box.text
        color: box.textColor
        font.pixelSize: box.labelPixelSize
        leftPadding: box.indicator.width+box.spacing
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        opacity: box.enabled?1:.45
    }
    // A distinct keyboard focus border leaves the actual star face semantic.
    background: Rectangle {color:"transparent";border.width:box.activeFocus?1:0;border.color:Colors.yellow;radius:2}
}
