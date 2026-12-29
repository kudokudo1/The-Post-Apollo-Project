import QtQuick

// A reversible opt-in companion, not a replacement for the display primitive.
// The original GohuText remains the renderer and layout authority. Only an
// intentionally selectable, plain, non-interactive surface gets a text layer.
GohuText {
    id: surface
    property bool surfaceSelectable: false
    readonly property bool selectionFits: !surface.truncated
        && surface.contentHeight <= surface.height + 1
        && surface.contentWidth <= surface.width + 1
        && surface.lineHeightMode === Text.ProportionalHeight
        && surface.lineHeight === 1
    readonly property var surfaceEditor: selectionLayer.item
        ? selectionLayer.item.editor : null

    Loader {
        id: selectionLayer
        anchors.fill: parent
        active: surface.surfaceSelectable && surface.enabled && surface.visible
            && surface.textFormat === Text.PlainText && surface.text.length > 0
            && surface.width > 0 && surface.height > 0
        sourceComponent: Component {
            Item {
                property alias editor: selection
                TextEdit {
                    id: selection
                    objectName: "postApolloSurfaceSelection"
                    anchors.fill: parent
                    // Only draw selection. Inactive visual/layout behavior
                    // belongs solely to GohuText; do not double-paint glyphs.
                    visible: surface.selectionFits
                    text: surface.text
                    textFormat: TextEdit.PlainText
                    readOnly: true
                    selectByMouse: true
                    activeFocusOnPress: true
                    activeFocusOnTab: false
                    cursorVisible: false
                    clip: true
                    font: surface.font
                    color: "transparent"
                    opacity: selectedText.length > 0 ? 1 : 0
                    selectionColor: Colors.magenta
                    selectedTextColor: Colors.black
                    horizontalAlignment: surface.horizontalAlignment
                    verticalAlignment: surface.verticalAlignment
                    wrapMode: surface.wrapMode === Text.NoWrap ? TextEdit.NoWrap
                        : surface.wrapMode === Text.WordWrap ? TextEdit.WordWrap
                        : surface.wrapMode === Text.WrapAnywhere ? TextEdit.WrapAnywhere
                        : TextEdit.Wrap
                    leftPadding: surface.leftPadding
                    rightPadding: surface.rightPadding
                    topPadding: surface.topPadding
                    bottomPadding: surface.bottomPadding
                    onActiveFocusChanged: if (!activeFocus && !contextMenu.menuOpen) deselect()
                    onTextChanged: deselect()
                    onVisibleChanged: if (!visible) {
                        deselect();
                        focus = false;
                    }
                    Keys.onEscapePressed: function(event) {
                        deselect();
                        focus = false;
                        event.accepted = true;
                    }
                }
                TextInteractionMenu {
                    id: contextMenu
                    anchors.fill: parent
                    textTarget: selection
                    allowCopyWhole: !surface.selectionFits
                }
            }
        }
    }
}
