import QtQuick
import QtQuick.Controls

// Opt-in text context menu: the caller keeps document/draft ownership.
// Only the selected local text target is touched, by an explicit menu action.
Item {
    id: root
    property var textTarget: null
    property bool allowCopyWhole: false
    readonly property bool isEditable: !!textTarget && textTarget.enabled && !textTarget.readOnly
    readonly property bool hasSelection: !!textTarget && textTarget.enabled && textTarget.selectedText.length > 0
    readonly property bool hasText: !!textTarget && textTarget.enabled && textTarget.text.length > 0
    readonly property bool menuOpen: menu.opened
    function openAt(x, y) {
        if (!textTarget || !root.enabled)
            return;
        menu.popup(x, y);
    }
    function closeMenu() { if (menu) menu.dismiss(); }
    onEnabledChanged: if (!enabled) closeMenu()
    onVisibleChanged: if (!visible) closeMenu()
    onTextTargetChanged: closeMenu()
    Connections {
        target: root.textTarget
        function onTextChanged() { if (menu.opened) root.closeMenu(); }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        enabled: !!root.textTarget && root.enabled
        onClicked: function(mouse) { root.openAt(mouse.x, mouse.y); }
    }
    Binding {
        target: root.textTarget
        property: "persistentSelection"
        value: true
        when: !!root.textTarget && menu.visible
        restoreMode: Binding.RestoreBindingOrValue
    }
    Menu {
        id: menu
        objectName: "postApolloTextMenu"
        // Use the existing window rather than a native system menu.
        popupType: Popup.Item
        width: 154
        padding: 4
        background: Rectangle {
            color: Colors.black
            border.color: Colors.cyan
            border.width: 1
        }
        delegate: MenuItem {
            id: entry
            objectName: "postApolloTextAction_" + text.replace(/ /g, "")
            font.family: "GohuFont 11 Nerd Font Mono"
            font.pixelSize: 11
            implicitHeight: 27
            contentItem: GohuText {
                text: entry.text
                font: entry.font
                verticalAlignment: Text.AlignVCenter
                color: !entry.enabled ? Colors.blue : entry.highlighted ? Colors.black : Colors.white
            }
            background: Rectangle {
                color: entry.highlighted && entry.enabled ? Colors.magenta : "transparent"
            }
        }
        Action {
            text: "UNDO"
            enabled: root.isEditable && root.textTarget.canUndo
            onTriggered: if (root.isEditable) root.textTarget.undo()
        }
        Action {
            text: "REDO"
            enabled: root.isEditable && root.textTarget.canRedo
            onTriggered: if (root.isEditable) root.textTarget.redo()
        }
        Action {
            text: "CUT"
            enabled: root.isEditable && root.hasSelection
            onTriggered: if (root.isEditable && root.hasSelection) root.textTarget.cut()
        }
        Action {
            text: "COPY"
            enabled: root.hasSelection
            onTriggered: if (root.hasSelection) root.textTarget.copy()
        }
        Action {
            text: "PASTE"
            enabled: root.isEditable && root.textTarget.canPaste
            onTriggered: if (root.isEditable && root.textTarget.canPaste) root.textTarget.paste()
        }
        Action {
            text: "SELECT ALL"
            enabled: root.hasText && !root.allowCopyWhole
            onTriggered: if (root.textTarget) {
                root.textTarget.forceActiveFocus();
                root.textTarget.selectAll();
            }
        }
        // For elided surface labels, there is no truthful visible hit-map for
        // the hidden characters. An explicit whole-text copy is still useful.
        Action {
            text: "COPY WHOLE"
            enabled: root.allowCopyWhole && root.hasText
            onTriggered: if (root.allowCopyWhole && root.hasText) {
                root.textTarget.selectAll();
                root.textTarget.copy();
                root.textTarget.deselect();
            }
        }
    }
}
