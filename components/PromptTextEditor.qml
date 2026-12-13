import QtQuick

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
    property string accessibleName: ""
    property string accessibleDescription: ""

    implicitHeight: field.implicitHeight
    contentWidth: width
    contentHeight: Math.max(height, field.implicitHeight)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick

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
        font.pixelSize: 16
        color: Colors.magenta
        selectionColor: Colors.magenta
        selectedTextColor: Colors.black
        cursorVisible: activeFocus
        cursorDelegate: Item { width: 0; height: 0; visible: false }
        onCursorRectangleChanged: if (activeFocus) prompt.revealCursor()
        onActiveFocusChanged: if (activeFocus) prompt.revealCursor()
        Accessible.name: prompt.accessibleName
        Accessible.description: prompt.accessibleDescription
    }
    AnimatedTextCursor {
        input: field
        multiline: true
    }
}
