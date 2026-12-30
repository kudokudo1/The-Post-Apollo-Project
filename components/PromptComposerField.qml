import QtQuick

// Original Forest prompt chassis and shared editor. The caller supplies
// its own action controls, draft binding and authorization callbacks.
Rectangle {
    id: frame
    property string documentSelectionRole:"exclude"
    property alias editor: viewport.editor
    property alias viewport: viewport
    property alias text: viewport.text
    property alias editorObjectName: viewport.editorObjectName
    property alias viewportObjectName: viewport.objectName
    property alias accessibleName: viewport.accessibleName
    property alias accessibleDescription: viewport.accessibleDescription
    property alias singleLine: viewport.singleLine
    property alias maximumLength: viewport.maximumLength
    property alias localTextMenu: viewport.localTextMenu
    property alias fontPixelSize: viewport.fontPixelSize
    property alias fontFamily: viewport.fontFamily
    property alias textColor: viewport.textColor
    property alias selectionColor: viewport.selectionColor
    property alias selectedTextColor: viewport.selectedTextColor
    signal accepted()
    signal editingEscape()
    property Item trailingControl: null
    property int leftInset: 11
    property int rightInset: 6
    property int verticalInset: 4
    property int bottomInset: verticalInset
    property bool recessedDisplay: false
    property color promptSurfaceColor: Colors.black
    property color promptRecessColor: Colors.black
    property string placeholder: ""
    property color placeholderColor: Colors.magenta
    property int placeholderPixelSize: 11
    property color idleBorderColor: Colors.cyan
    property color hoverBorderColor: Colors.orange
    property color focusBorderColor: Colors.magenta
    property int idleBorderWidth: 1
    property int focusBorderWidth: 2
    // The owning workspace can draw its surrounding divider instead.
    property bool flatPresentation: false
    readonly property color promptBorderColor:
        editor.activeFocus ? focusBorderColor
        : promptHover.hovered ? hoverBorderColor : idleBorderColor
    color: flatPresentation ? "transparent" : promptSurfaceColor
    border.width: flatPresentation ? 0 : editor.activeFocus ? focusBorderWidth : idleBorderWidth
    border.color: promptBorderColor
    HoverHandler {
        id: promptHover
        enabled: frame.enabled
    }
    // Passive screen pocket, painted before the original editor and cursor.
    Rectangle {
        visible: frame.recessedDisplay
        anchors.fill: viewport
        anchors.margins: -3
        color: frame.promptRecessColor
        border.color: frame.promptBorderColor
        border.width: 1
        radius: 1
    }
    PromptTextEditor {
        id: viewport
        onAccepted: frame.accepted()
        onEditingEscape: frame.editingEscape()
        anchors.left: parent.left
        anchors.leftMargin: frame.leftInset
        anchors.right: frame.trailingControl ? frame.trailingControl.left : parent.right
        anchors.rightMargin: frame.rightInset
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: frame.verticalInset
        anchors.bottomMargin: frame.bottomInset
    }
    GohuText {
        anchors.left: viewport.left
        anchors.right: viewport.right
        anchors.verticalCenter: viewport.verticalCenter
        height: viewport.height
        verticalAlignment: Text.AlignVCenter
        visible: frame.placeholder !== "" && frame.text.length === 0
            && !frame.editor.activeFocus
        text: frame.placeholder
        color: frame.placeholderColor
        opacity: 0.74
        font.family:frame.fontFamily
        font.pixelSize: frame.placeholderPixelSize
        elide: Text.ElideRight
    }
}
