import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell.Io
import "../components"

// Hardware output assignments are local preparation only. This component
// never changes PipeWire defaults, stream targets, levels, or links.
Item {
    id: root
    property bool active: true
    property var options: []
    property string settingsPath: ""
    property real availableWidth: 160
    property real popupHeight: 260
    readonly property int slotLimit: 32
    readonly property int buttonWidth: 30
    readonly property int gap: 4
    readonly property int addWidth: 26
    readonly property bool opened: popup.opened
    readonly property alias deviceList: devices
    property var slots: [null, null, null]
    property int selectedSlot: -1
    property int confirmRemoval: -1
    // Keep A numbers stable: null is an empty slot; false is a vacant number.
    readonly property var visibleSlots: slots.map((slot,index) => slot === false ? -1 : index).filter(index => index >= 0)
    readonly property bool canAdd: active && settingsReady
        && (slots.length < slotLimit || slots.indexOf(false) >= 3)
    readonly property bool canRemove: active && settingsReady && opened
        && selectedSlot >= 3 && selectedSlot < slots.length && slots[selectedSlot] !== false
    property bool settingsReady: !settingsPath
    property string settingsError: ""
    readonly property var assignment: slots[selectedSlot] || null
    readonly property var knownOptions: options.filter(node => node && node.ready && !!node.audio
        && !!keyFor(node) && options.filter(other => keyFor(other) === keyFor(node)).length === 1)

    width: Math.min(availableWidth, visibleSlots.length * (buttonWidth + gap) + addWidth)
    height: 28

    function keyFor(node) {
        const name = String(node ? (node.properties || {})["node.name"] || node.name || "" : "");
        return /^(alsa_output|bluez_output)\.[^\s]{1,180}$/.test(name) ? name : "";
    }
    function labelFor(node) {
        return String(node.nickname || node.description || node.name || "Output device").slice(0, 180);
    }
    function openSlot(index) {
        if (!active || index < 0 || index >= slots.length || slots[index] === false) return;
        if (opened && selectedSlot === index) { popup.close(); return; }
        confirmRemoval = -1;
        selectedSlot = index;
        if (!popup.visible) popup.open();
    }
    function persist(next) {
        slots = next;
        if (settingsPath && settingsReady)
            settings.setText(JSON.stringify({version: 2, slots: next}) + "\n");
    }
    function addSlot() {
        if (!canAdd) return;
        const next = slots.slice();
        const vacant = next.indexOf(false);
        const index = vacant >= 3 ? vacant : next.length;
        next[index] = null;
        persist(next);
        Qt.callLater(() => {
            const row = visibleSlots.indexOf(index);
            if (row >= 0) buttons.positionViewAtIndex(row, ListView.Contain);
        });
        openSlot(index);
    }
    function removeSlot() {
        if (!canRemove) return;
        if (assignment && confirmRemoval !== selectedSlot) {
            confirmRemoval = selectedSlot;
            return;
        }
        const next = slots.slice();
        next[selectedSlot] = false;
        while (next.length > 3 && next[next.length-1] === false)
            next.pop();
        persist(next);
        popup.close();
        selectedSlot = -1;
        confirmRemoval = -1;
    }
    function assign(node) {
        if (!active || !settingsReady || !opened || selectedSlot < 0 || selectedSlot >= slots.length
                || slots[selectedSlot] === false || (node !== null && knownOptions.indexOf(node) < 0))
            return;
        confirmRemoval = -1;
        const next = slots.slice();
        next[selectedSlot] = node === null ? null : {key: keyFor(node), label: labelFor(node)};
        persist(next);
    }
    function loadRecord(text) {
        try {
            const record = JSON.parse(text);
            if (!record || ![1,2].includes(record.version) || !Array.isArray(record.slots)
                    || record.slots.length < 3 || record.slots.length > slotLimit
                    || !record.slots.every((entry,index) => entry === null
                        || (record.version === 2 && index >= 3 && entry === false) || (entry
                        && typeof entry.key === "string" && keyFor({name: entry.key}) === entry.key
                        && typeof entry.label === "string" && entry.label.length > 0 && entry.label.length <= 180)))
                return false;
            slots = record.slots.map(entry => !entry ? entry : {key: entry.key, label: entry.label});
            return true;
        } catch (_) { return false; }
    }

    onActiveChanged: if (!active) popup.close()
    FileView {
        id: settings
        path: root.settingsPath
        preload: !!root.settingsPath
        atomicWrites: true
        blockWrites: true
        printErrors: false
        onLoaded: {
            root.settingsReady = root.loadRecord(text());
            if (!root.settingsReady) root.settingsError = "OUTPUT SLOT SETTINGS NOT LOADED";
        }
        onLoadFailed: error => {
            root.settingsReady = error === FileViewError.FileNotFound;
            if (!root.settingsReady) root.settingsError = "OUTPUT SLOT SETTINGS NOT LOADED";
        }
        onSaveFailed: root.settingsError = "OUTPUT SLOT SETTINGS NOT SAVED"
    }

    ListView {
        id: buttons
        objectName: "mixer-hardware-slot-strip"
        anchors { top: parent.top; left: parent.left; right: add.left; rightMargin: root.gap; bottom: parent.bottom }
        clip: true
        model: root.visibleSlots
        spacing: root.gap
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.horizontal: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded; height: 4 }
        delegate: ActionButton {
            required property int modelData
            objectName: "mixer-hardware-slot-" + (modelData+1)
            label: "A" + (modelData+1)
            labelPixelSize: 11
            contentPadding: 3
            width: root.buttonWidth
            height: buttons.height
            available: root.active
            selected: root.opened && root.selectedSlot === modelData
            activeFocusOnTab: available
            Accessible.role: Accessible.Button
            Accessible.name: label + " hardware output assignment"
            Accessible.description: root.slots[modelData]?.label || "Unassigned. Does not route audio."
            Accessible.onPressAction: root.openSlot(modelData)
            onLeftClicked: root.openSlot(modelData)
            Keys.onReturnPressed: root.openSlot(modelData)
            Keys.onSpacePressed: root.openSlot(modelData)
        }
    }

    ActionButton {
        id: add
        objectName: "mixer-hardware-add-slot"
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        width: root.addWidth
        label: "+"
        labelPixelSize: 13
        contentPadding: 3
        available: root.canAdd
        activeFocusOnTab: available
        Accessible.role: Accessible.Button
        Accessible.name: "Add a hardware output slot"
        Accessible.description: !root.canAdd && root.settingsReady ? "No additional slot can be added" : "Adds an unassigned slot without routing audio."
        Accessible.onPressAction: root.addSlot()
        onLeftClicked: root.addSlot()
        Keys.onReturnPressed: root.addSlot()
        Keys.onSpacePressed: root.addSlot()
    }

    Controls.Popup {
        id: popup
        objectName: "mixer-hardware-slot-popup"
        parent: root
        x: root.width - width
        y: root.height + 4
        width: Math.max(112, Math.min(316, root.x+root.width))
        height: Math.min(root.popupHeight, Math.max(128, 104 + devices.count * 36 + (root.canRemove ? 28 : 0)))
        onClosed: root.confirmRemoval = -1
        padding: 8
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
        background: Rectangle { color: Colors.dark; border.color: Colors.cyan }
        contentItem: Column {
            spacing: 4
            GohuText {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: "A" + (root.selectedSlot+1) + " // " + (root.assignment?.label || "UNASSIGNED")
                color: Colors.white
            }
            GohuText {
                width: parent.width
                elide: Text.ElideRight
                text: root.settingsError || "ASSIGNMENT ONLY // NO AUDIO ROUTING"
                color: Colors.cyan
            }
            GohuText {
                width: parent.width
                visible: devices.count === 0 || (!!root.assignment
                    && !root.knownOptions.some(node => root.keyFor(node) === root.assignment.key))
                text: root.assignment ? "ASSIGNED DEVICE UNAVAILABLE" : "NO PHYSICAL OUTPUTS FOUND"
                elide: Text.ElideRight
                color: Colors.white
            }
            ActionButton {
                objectName: "mixer-hardware-clear"
                width: parent.width
                height: 24
                label: "CLEAR ASSIGNMENT"
                available: root.settingsReady && !!root.assignment
                activeFocusOnTab: available
                Accessible.role: Accessible.Button
                Accessible.name: "Clear hardware output assignment"
                Accessible.onPressAction: root.assign(null)
                Keys.onReturnPressed: root.assign(null)
                Keys.onSpacePressed: root.assign(null)
                onLeftClicked: root.assign(null)
            }
            ActionButton {
                objectName: "mixer-hardware-remove-slot"
                width: parent.width
                height: 24
                visible: root.selectedSlot >= 3
                available: root.canRemove
                label: (root.confirmRemoval === root.selectedSlot ? "CONFIRM REMOVE A" : "REMOVE A")
                    + (root.selectedSlot+1)
                accentColor: Colors.red
                activeFocusOnTab: available
                Accessible.role: Accessible.Button
                Accessible.name: label
                Accessible.description: "Removes this slot only. Does not route audio."
                Accessible.onPressAction: root.removeSlot()
                Keys.onReturnPressed: root.removeSlot()
                Keys.onSpacePressed: root.removeSlot()
                onLeftClicked: root.removeSlot()
            }
            Item {
                width: parent.width
                height: Math.max(0, parent.height - y)
                ListView {
                    id: devices
                    objectName: "mixer-hardwareoutputs-list"
                    anchors.fill: parent
                    clip: true
                    spacing: 4
                    model: root.knownOptions
                    delegate: ActionButton {
                        required property var modelData
                        objectName: "mixer-hardware-device"
                        width: Math.max(0, ListView.view.width - devicesRail.reservedExtent)
                        height: 32
                        label: root.labelFor(modelData)
                        selected: root.keyFor(modelData) === root.assignment?.key
                        available: root.active && root.settingsReady
                        activeFocusOnTab: available
                        Accessible.role: Accessible.Button
                        Accessible.name: "Assign " + root.labelFor(modelData)
                        Accessible.onPressAction: root.assign(modelData)
                        Keys.onReturnPressed: root.assign(modelData)
                        Keys.onSpacePressed: root.assign(modelData)
                        onLeftClicked: root.assign(modelData)
                    }
                }
                NeonScrollBar {
                    id: devicesRail
                    objectName: "mixer-hardwareoutputs-rail"
                    flickable: devices
                    geometryMode: "viewport"
                    accountForContentOrigin: true
                }
            }
        }
    }
}
