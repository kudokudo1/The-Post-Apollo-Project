import QtQuick

// Existing ModeButton ownership remains one-way: selected is the model's
// authoritative checked state, triggered requests the existing action.
ModeButton {
    id: root
    textOnly: true
    customArtwork: true
    property real indicatorSize: 17
    property color uncheckedColor: primaryColor
    property color checkedColor: primaryColor
    Accessible.role: Accessible.CheckBox
    Accessible.name: labelText
    Accessible.checked: selected
    Accessible.checkable: true
    Accessible.onPressAction: if(interactive&&enabled)triggered()
    activeFocusOnTab: interactive&&enabled
    keyboardActive: activeFocus
    keyboardSelected: activeFocus
    Keys.onSpacePressed: if(interactive&&enabled)triggered()
    Keys.onReturnPressed: if(interactive&&enabled)triggered()
    customPrimaryGlowSource: labelFace
    primaryGlowHost: labelFace.parent
    Row {
        anchors.centerIn: parent
        spacing: 4
        width: Math.min(parent.width-4,implicitWidth)
        StarCheckIndicator {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(root.indicatorSize,Math.max(0,parent.width))
            height: width
            checked: root.selected
            uncheckedColor: root.uncheckedColor
            checkedColor: root.checkedColor
        }
        GohuText {
            id:labelFace
            visible: root.labelText.length>0
            anchors.verticalCenter: parent.verticalCenter
            text: root.labelText
            font.pixelSize: root.labelFontSize
            color: root.primaryColor
            width: Math.min(implicitWidth,Math.max(0,parent.width-root.indicatorSize-4))
            elide: Text.ElideRight
        }
    }
}
