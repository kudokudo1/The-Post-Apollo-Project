import QtQuick

// Ordinary displayed text is selectable by default in this audited primitive.
// GohuText remains the low-level renderer for legacy/control/decorative uses.
// Callers must explicitly classify actual control conflicts and protected text;
// scope admission can disable selection without changing the rendered glyph.
GohuText {
    id: surface
    property bool surfaceSelectable: true
    property string surfaceRole: "ordinary"
    property var selectedTextDraftHandoff: null
    readonly property bool selectionAdmitted: surfaceSelectable && surfaceRole === "ordinary"
    documentSelectionRole:selectionAdmitted?"auto":"exclude"
    documentSelectionDraftEligible:typeof selectedTextDraftHandoff==="function"
    textFormat: Text.PlainText
    readonly property bool selectionFits: !surface.truncated
        && surface.contentHeight <= surface.height + 1
        && surface.contentWidth <= surface.width + 1
        && surface.lineHeightMode === Text.ProportionalHeight
        && surface.lineHeight === 1
    // Narrowly admit ordinary LTR paragraph text with a native proof.
    // Newlines/tabs, mixed direction, nonstandard metrics, and rich source
    // remain explicit COPY WHOLE or their existing specialized renderer.
    readonly property bool spacingCandidate: lineHeightMode === Text.ProportionalHeight
        && lineHeight === 1.25 && wrapMode === Text.Wrap
        && horizontalAlignment === Text.AlignLeft && verticalAlignment === Text.AlignTop
        && leftPadding === 0 && rightPadding === 0 && topPadding === 0 && bottomPadding === 0
        && text.length <= 2048 && /^[ -~ -ÿ‐-‟•←-↓]+$/.test(text)
        && !truncated && contentHeight <= height + 1 && contentWidth <= width + 1
    readonly property var surfaceEditor: selectionLayer.item
        ? selectionLayer.item.editor : null

    Loader {
        id: selectionLayer
        anchors.fill: parent
        active: surface.selectionAdmitted && !surface.automaticSelectionAdmitted && !surface.manualDocumentSelectionCount && surface.enabled && surface.visible
            && surface.textFormat === Text.PlainText && surface.text.length > 0
            && surface.width > 0 && surface.height > 0
        sourceComponent: Component {
            Item {
                id: overlay
                property var editor: spaced.item && spaced.item.proven ? spaced.item.editor : selection
                readonly property bool spacedProven: spaced.item && spaced.item.proven
                function copyPlainSelected() {
                    if (!spacedProven || !editor.selectedText.length) return;
                    selection.select(editor.selectionStart, editor.selectionEnd);
                    selection.copy();
                    selection.deselect();
                }
                Loader {
                    id: spaced
                    anchors.fill: parent
                    active: surface.spacingCandidate
                    source: active ? Qt.resolvedUrl("SpacedReadonlyText.qml") : ""
                    onLoaded: {
                        item.surface = surface;
                        item.copySelection = overlay.copyPlainSelected;
                    }
                }
                Connections {
                    target: spaced.item ? spaced.item.editor : null
                    function onActiveFocusChanged() {
                        if (!spaced.item.editor.activeFocus && !contextMenu.menuOpen)
                            spaced.item.editor.deselect();
                    }
                }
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
                    textTarget: overlay.editor
                    copySelection: overlay.spacedProven
                        ? overlay.copyPlainSelected : null
                    allowCopyWhole: !surface.selectionFits && !overlay.spacedProven
                    selectedTextDraftHandoff: surface.selectionAdmitted ? surface.selectedTextDraftHandoff : null
                }
            }
        }
    }
}
