import QtQuick
import QtQuick.Controls
import QtQml.Models

// Opt-in text context menu: the caller keeps document/draft ownership.
// Only the selected local text target is touched, by an explicit menu action.
Item {
    id: root
    property string documentSelectionRole:"exclude"
    property var textTarget: null
    readonly property alias popupMenu: menu
    property bool pointerMenuEnabled: true
    property bool allowCopyWhole: false
    // A proved plain-source spaced editor uses a rich document only for
    // native line metrics. Copy through its exact plain companion.
    property var copySelection: null
    property var selectAllAction: null
    // Optional local structured copy owned by the source, never a draft route.
    property var copyLoadedTranscript: null
    readonly property bool canCopyLoadedTranscript: enabled && !targetProtected
        && typeof copyLoadedTranscript === "function"
    // The source owner supplies a destination callback only after admission.
    // No clipboard, service import, save, send, or global route is owned here.
    property var selectedTextDraftHandoff: null
    readonly property bool canDraftHandoff: enabled && hasSelection && !allowCopyWhole
        && typeof selectedTextDraftHandoff === "function"
    function requestSelectedTextDraft(destination) {
        if (!canDraftHandoff || (destination !== "notes" && destination !== "cherry"))
            return false;
        const selected = String(textTarget.selectedText);
        if (!selected.length) return false;
        try { return selectedTextDraftHandoff(destination, selected) === true; }
        catch (_) { return false; }
    }
    // Defense in depth: even an accidentally attached menu does not admit
    // a native password/no-echo field. Its original input behavior is untouched.
    readonly property bool targetProtected: !!textTarget
        && typeof textTarget.echoMode !== "undefined" && textTarget.echoMode !== TextInput.Normal
    readonly property bool isEditable: !!textTarget && !targetProtected && textTarget.enabled && !textTarget.readOnly
    readonly property bool hasSelection: !!textTarget && !targetProtected && textTarget.enabled && textTarget.selectedText.length > 0
    readonly property bool hasText: !!textTarget && !targetProtected && textTarget.enabled && textTarget.text.length > 0
    // A popup can steal focus before its opened signal. Retain an already
    // selected source from the right-press through that transition.
    property bool openingMenu: false
    readonly property bool menuOpen: openingMenu || menu.visible
    function openAt(x, y) {
        if (!textTarget || root.targetProtected || !root.enabled) {
            openingMenu = false;
            return;
        }
        openingMenu = true;
        menu.popup(x, y);
    }
    function closeMenu() {
        openingMenu = false;
        if (menu) menu.dismiss();
    }
    onEnabledChanged: if (!enabled) closeMenu()
    onVisibleChanged: if (!visible) closeMenu()
    onTextTargetChanged: closeMenu()
    onTargetProtectedChanged: if (targetProtected) closeMenu()
    Connections {
        target: root.textTarget
        function onTextChanged() { if (menu.opened) root.closeMenu(); }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        enabled: root.pointerMenuEnabled && !!root.textTarget && !root.targetProtected && root.enabled
        onPressed: root.openingMenu = true
        onReleased: if (!containsMouse && !menu.visible) root.openingMenu = false
        onCanceled: root.openingMenu = false
        onClicked: function(mouse) { root.openAt(mouse.x, mouse.y); }
    }
    Binding {
        target: root.textTarget
        property: "persistentSelection"
        value: true
        when: !!root.textTarget && root.menuOpen
        restoreMode: Binding.RestoreBindingOrValue
    }
    Menu {
        id: menu
        objectName: "postApolloTextMenu"
        onOpened: root.openingMenu = false
        onClosed: root.openingMenu = false
        // Use the existing window rather than a native system menu.
        popupType: Popup.Item
        width: root.canCopyLoadedTranscript ? 224 : 154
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
            onTriggered: if (root.hasSelection) {
                if (typeof root.copySelection === "function") root.copySelection();
                else root.textTarget.copy();
            }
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
                if (typeof root.selectAllAction === "function") root.selectAllAction();
                else {
                    root.textTarget.forceActiveFocus();
                    root.textTarget.selectAll();
                }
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
        Instantiator {
            model: root.canCopyLoadedTranscript ? [true] : []
            delegate: Action {
                text: "COPY LOADED TRANSCRIPT"
                enabled: root.canCopyLoadedTranscript
                onTriggered: if (root.canCopyLoadedTranscript) root.copyLoadedTranscript()
            }
            onObjectAdded: function(index,object){menu.addAction(object);}
            onObjectRemoved: function(index,object){menu.removeAction(object);}
        }
        Instantiator {
            model: root.canDraftHandoff ? ["notes", "cherry"] : []
            delegate: Action {
                required property string modelData
                text: modelData === "notes" ? "OPEN IN NOTES" : "ASK CHERRY"
                enabled: root.canDraftHandoff
                onTriggered: root.requestSelectedTextDraft(modelData)
            }
            onObjectAdded: function(index, object) { menu.addAction(object); }
            onObjectRemoved: function(index, object) { menu.removeAction(object); }
        }
    }
}
