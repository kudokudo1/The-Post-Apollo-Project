import QtQuick

// Existing ModeButton ownership remains one-way: selected is the model's
// authoritative checked state, triggered requests the existing action.
ModeButton {
    id: root
    textOnly: true
    customArtwork: true
    property real indicatorSize: 17
    property color uncheckedColor: Colors.white
    property color checkedColor: uncheckedColor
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
        id: artwork
        anchors.centerIn: parent
        spacing: 4
        // Resolve the glyph from the available chassis width, not the
        // Row's own implicitWidth (which itself depends on the glyph).
        // This also preserves an actual 17px star for icon-only DCB cells.
        readonly property real availableWidth:Math.max(0,parent.width-4)
        readonly property real glyphWidth:Math.min(root.indicatorSize,availableWidth)
        readonly property real captionWidth:root.labelText.length?Math.min(labelFace.implicitWidth,Math.max(0,availableWidth-glyphWidth-spacing)):0
        width:glyphWidth+captionWidth+(captionWidth>0?spacing:0)
        StarCheckIndicator {
            anchors.verticalCenter: parent.verticalCenter
            objectName: "apolloModeCheckIndicator"
            width: artwork.glyphWidth
            height: width
            checked: root.selected
            uncheckedColor: root.uncheckedColor
            checkedColor: root.checkedColor
            contrastPadding:.6
            contrastColor: root.selected||root.hovered||root.pressed?Colors.black:"transparent"
        }
        GohuText {
            id:labelFace
            visible: artwork.captionWidth>0
            anchors.verticalCenter: parent.verticalCenter
            text: root.labelText
            font.pixelSize: root.labelFontSize
            color: root.primaryColor
            width: artwork.captionWidth
            elide: Text.ElideRight
        }
    }
}
