import QtQuick

// Native compact entry shared by the prompt chassis and caller-owned fields.
// Strict names reject separators; existing query or metadata owners may
// admit original bytes without hidden TextEdit normalization. Callers own
// their palette, native/decorative caret and submission.
TextInput {
    id: input
    property bool rejectLineSeparators: true
    property bool localTextMenu: false
    property bool captureEscape: false
    property bool useNativeCaret: false
    property string accessibleName: ""
    property string accessibleDescription: ""
    signal escapeRequested()

    clip: true
    selectByMouse: true
    cursorVisible: activeFocus
    cursorDelegate: useNativeCaret ? null : hiddenCursor
    Component {
        id: hiddenCursor
        Item { width: 0; height: 0; visible: false; opacity: 0 }
    }
    validator: rejectLineSeparators ? strictLineValidator : null
    RegularExpressionValidator {
        id: strictLineValidator
        regularExpression: /^[^\r\n\x{0085}\x{2028}\x{2029}]*$/
    }
    Accessible.name: accessibleName
    Accessible.description: accessibleDescription
    Keys.onEscapePressed: function(event) {
        if (!input.captureEscape) {
            event.accepted = false;
            return;
        }
        event.accepted = true;
        input.escapeRequested();
    }
    Loader {
        anchors.fill: parent
        active: input.localTextMenu && input.enabled
        source: active ? Qt.resolvedUrl("TextInteractionMenu.qml") : ""
        onLoaded: item.textTarget = input
    }
}
