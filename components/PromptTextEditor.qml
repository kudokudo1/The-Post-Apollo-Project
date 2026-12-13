import QtQuick
import QtQuick.Window

// Shared Post Apollo multiline prompt. Callers own draft state and submission;
// the editor owns only text presentation, selection, scrolling and cursor.
Flickable {
    id: prompt
    property alias editor: field
    property alias text: field.text
    property alias editorObjectName: field.objectName
    property alias textColor: field.color
    property alias selectionColor: field.selectionColor
    property alias selectedTextColor: field.selectedTextColor
    property int fontPixelSize: 16
    property Item focusBoundary: Window.window ? Window.window.contentItem : prompt
    property string accessibleName: ""
    property string accessibleDescription: ""

    implicitHeight: field.implicitHeight
    contentWidth: width
    contentHeight: Math.max(height, field.implicitHeight)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick

    // A window-scoped observer sees the press before the underlying control.
    // Reject the press explicitly, so the original button receives it.
    function releaseInputFocus() {
        if (field.activeFocus) field.focus = false;
    }
    signal editingEscape()
    property MouseArea outsidePressObserver: MouseArea {
        parent: prompt.focusBoundary
        anchors.fill: parent
        z: 100000
        enabled: prompt.visible && prompt.enabled && field.activeFocus
        hoverEnabled: false
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: function(mouse) {
            const local = prompt.mapFromItem(parent, mouse.x, mouse.y);
            mouse.accepted = false;
            if (!prompt.contains(local)) prompt.releaseInputFocus();
        }
    }

    function clampScroll() {
        contentY = Math.max(0, Math.min(contentY, Math.max(0, contentHeight - height)));
    }
    function revealCursor() {
        const r = field.cursorRectangle;
        let y = contentY;
        if (r.y < y) y = r.y;
        else if (r.y + r.height > y + height) y = r.y + r.height - height;
        contentY = y;
        clampScroll();
    }
    onContentHeightChanged: {
        clampScroll();
        if (field.activeFocus) revealCursor();
    }
    onHeightChanged: {
        clampScroll();
        if (field.activeFocus) revealCursor();
    }

    TextEdit {
        id: field
        width: prompt.width
        height: Math.max(prompt.height, implicitHeight)
        textFormat: TextEdit.PlainText
        wrapMode: TextEdit.Wrap
        verticalAlignment: TextEdit.AlignTop
        selectByMouse: true
        clip: true
        font.family: "GohuFont 11 Nerd Font Mono"
        font.pixelSize: prompt.fontPixelSize
        color: Colors.magenta
        selectionColor: Colors.magenta
        selectedTextColor: Colors.black
        cursorVisible: activeFocus
        cursorDelegate: Item { width: 0; height: 0; visible: false }
        onCursorRectangleChanged: if (activeFocus) prompt.revealCursor()
        onActiveFocusChanged: if (activeFocus) prompt.revealCursor()
        Keys.onEscapePressed: function(event) {
            event.accepted = true;
            prompt.releaseInputFocus();
            prompt.editingEscape();
        }
        Accessible.name: prompt.accessibleName
        Accessible.description: prompt.accessibleDescription
    }
    AnimatedTextCursor {
        input: field
        multiline: true
    }
}
