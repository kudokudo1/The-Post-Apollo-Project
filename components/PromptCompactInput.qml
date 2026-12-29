import QtQuick

// Native compact entry shared by the prompt chassis and scoped query fields.
// Names reject line separators; existing query owners may explicitly admit
// their original native bytes without a hidden TextEdit normalization step.
TextInput {
    id: input
    property bool rejectLineSeparators: true
    property bool localTextMenu: false
    property bool captureEscape: false
    property string accessibleName: ""
    property string accessibleDescription: ""
    signal escapeRequested()

    clip: true
    selectByMouse: true
    cursorVisible: activeFocus
    cursorDelegate: Item { width: 0; height: 0; visible: false; opacity: 0 }
    color: Colors.magenta
    selectionColor: Colors.magenta
    selectedTextColor: Colors.black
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
