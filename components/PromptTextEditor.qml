import QtQuick
import QtQuick.Window

// Shared Post Apollo prompt, multiline by default. Callers own draft state and submission;
// the editor owns only text presentation, selection, scrolling and cursor.
Flickable {
    id: prompt
    property string documentSelectionRole:"exclude"
    // Keep the existing multiline TextEdit and text alias intact. Compact
    // clients opt into a real native TextInput, not a clipped TextEdit.
    property bool singleLine: false
    property int maximumLength: 32767
    property bool localTextMenu: false
    readonly property Item editor: singleLine && compactLoader.item ? compactLoader.item : field
    property alias text: field.text
    property string editorObjectName: ""
    property alias textColor: field.color
    property alias selectionColor: field.selectionColor
    property alias selectedTextColor: field.selectedTextColor
    property int fontPixelSize: 16
    property string fontFamily: "GohuFont 11 Nerd Font Mono"
    property Item focusBoundary: Window.window ? Window.window.contentItem : prompt
    property string accessibleName: ""
    property string accessibleDescription: ""

    implicitHeight: editor.implicitHeight
    contentWidth: width
    contentHeight: singleLine ? height : Math.max(height, field.implicitHeight)
    interactive: !singleLine
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick

    // A window-scoped observer sees the press before the underlying control.
    // Reject the press explicitly, so the original button receives it.
    function releaseInputFocus() {
        if (editor.activeFocus) editor.focus = false;
    }
    signal editingEscape()
    signal accepted()
    property bool syncingCompact: false
    // Native TextInput otherwise accepts pasted line breaks. Reject those
    // at user edit time via its validator. Explicit programmatic transfer
    // from multiline to compact flattens each line separator into a space.
    function singleLineValue(value) {
        return value.replace(/\r\n|[\r\n\u0085\u2028\u2029]/g, " ");
    }
    function syncCompact(value) {
        if (!singleLine || !compactLoader.item || syncingCompact) return;
        syncingCompact = true;
        const clean = singleLineValue(value);
        if (compactLoader.item.text !== clean) compactLoader.item.text = clean;
        if (field.text !== compactLoader.item.text) field.text = compactLoader.item.text;
        syncingCompact = false;
    }
    onTextChanged: syncCompact(text)
    onMaximumLengthChanged: syncCompact(text)
    onSingleLineChanged: {
        contentY = 0;
        if (singleLine) {
            field.focus = false;
            syncCompact(text);
        }
    }
    property MouseArea outsidePressObserver: MouseArea {
        parent: prompt.focusBoundary
        anchors.fill: parent
        z: 100000
        enabled: prompt.visible && prompt.enabled && prompt.editor.activeFocus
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
        if (!singleLine && field.activeFocus) revealCursor();
    }
    onHeightChanged: {
        clampScroll();
        if (!singleLine && field.activeFocus) revealCursor();
    }

    TextEdit {
        id: field
        objectName: prompt.singleLine ? "" : prompt.editorObjectName
        visible: !prompt.singleLine
        width: prompt.width
        height: Math.max(prompt.height, implicitHeight)
        textFormat: TextEdit.PlainText
        wrapMode: TextEdit.Wrap
        verticalAlignment: TextEdit.AlignTop
        selectByMouse: true
        clip: true
        font.family: prompt.fontFamily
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
        visible: !prompt.singleLine && field.activeFocus
    }

    Loader {
        id: compactLoader
        active: prompt.singleLine
        width: prompt.width
        height: prompt.height
        // An inactive compact mode must not make the original lean
        // multiline bundle parse or package another native component.
        source: active ? Qt.resolvedUrl("PromptCompactInput.qml") : ""
        onLoaded: {
            item.objectName = Qt.binding(function(){return prompt.editorObjectName;});
            item.verticalAlignment = TextInput.AlignVCenter;
            item.font.family = Qt.binding(function(){return field.font.family;});
            item.font.pixelSize = Qt.binding(function(){return prompt.fontPixelSize;});
            item.color = Qt.binding(function(){return prompt.textColor;});
            item.selectionColor = Qt.binding(function(){return prompt.selectionColor;});
            item.selectedTextColor = Qt.binding(function(){return prompt.selectedTextColor;});
            item.maximumLength = Qt.binding(function(){return prompt.maximumLength;});
            item.localTextMenu = Qt.binding(function(){return prompt.localTextMenu;});
            item.accessibleName = Qt.binding(function(){return prompt.accessibleName;});
            item.accessibleDescription = Qt.binding(function(){return prompt.accessibleDescription;});
            item.captureEscape = true;
            prompt.syncCompact(prompt.text);
        }
    }
    Connections {
        target: compactLoader.item
        function onTextChanged() { prompt.syncCompact(compactLoader.item.text); }
        function onAccepted() { prompt.accepted(); }
        function onEscapeRequested() {
            prompt.releaseInputFocus();
            prompt.editingEscape();
        }
    }
    Loader {
        active: prompt.singleLine && !!compactLoader.item
        sourceComponent: AnimatedTextCursor {
            objectName: "compactPromptCaret"
            input: compactLoader.item
        }
    }
}
