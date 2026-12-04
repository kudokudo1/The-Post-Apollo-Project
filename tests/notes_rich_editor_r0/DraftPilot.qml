import QtQuick
import QtQuick.Window
import QtQuick.Controls
import "ChecklistPolicy.js" as Policy
Window {
    id: root
    width: 680; height: 480; visible: true
    property string openedId: "fixture-note"
    property int openedRevision: 7
    property string openedTitle: "Synthetic report"
    property string openedBody: "# Report\n\n- [ ] Same\n  - [ ] Same\n\n```md\n- [ ] Example\n```\n"
    property string draft: openedBody
    property bool editorOpen: true
    property bool readMode: true
    property bool discardArmed: false
    property string pendingAction: ""
    property string feedback: ""
    readonly property bool dirty: draft !== openedBody
    readonly property bool writable: editorOpen && pendingAction === "" && !store.busy && !store.locked
    readonly property var rows: Policy.project(draft)
    readonly property int completed: rows.filter(r => r.checked).length
    property alias fixture: store
    property int probeIndex: -1
    readonly property var probeItem: probeIndex >= 0 && probeIndex < tasks.count ? tasks.itemAt(probeIndex) : null
    readonly property point probeCenter: probeItem ? probeItem.mapToItem(null, probeItem.width/2, probeItem.height/2) : Qt.point(-1,-1)
    // Synthetic adapter, matches current saveNote(id, expectedRevision, title, body)
    // Boolean means accepted for dispatch, NOT durable completion.
    QtObject {
        id: store
        property int revision: 7
        property string body: root.openedBody
        property int calls: 0
        property bool busy: false
        property bool locked: false
        property string submitted: ""
        property string lastRejection: ""
        signal finished(bool ok, bool uncertain)
        function saveNote(id, expectedRevision, title, body) {
            calls++
            if (busy || locked || id !== root.openedId || expectedRevision !== revision) {
                lastRejection = "REVISION_OR_STATE"
                return false
            }
            submitted = body
            busy = true
            return true
        }
        function complete(ok, uncertain) {
            if (!busy) return
            if (ok && !uncertain) { body = submitted; revision++ }
            busy = false
            locked = uncertain
            finished(ok && !uncertain, uncertain)
        }
    }
    Connections {
        target: store
        function onFinished(ok, uncertain) {
            if (root.pendingAction !== "update") return
            root.pendingAction = ""
            if (ok) {
                root.openedBody = store.body
                root.openedRevision = store.revision
                root.feedback = "SAVED"
            } else root.feedback = uncertain ? "UNKNOWN // HOLD" : "SAVE FAILED"
        }
    }
    function edit(value) {
        if (!writable || typeof value !== "string" || value.length > 65536) return false
        draft = value
        discardArmed = false
        return true
    }
    function toggle(expected, offset, checked) {
        if (!writable || !readMode) return false
        const r = Policy.toggle(draft, expected, offset, checked)
        return r.ok && edit(r.source)
    }
    function save() {
        if (!writable || !dirty) return
        pendingAction = "update"
        discardArmed = false
        if (!store.saveNote(openedId, openedRevision, openedTitle, draft)) {
            pendingAction = ""
            feedback = "SAVE REJECTED"
        }
    }
    function back() {
        if (!writable) return
        if (dirty && !discardArmed) {
            discardArmed = true
            feedback = "PRESS BACK AGAIN TO DISCARD"
            return
        }
        draft = openedBody
        editorOpen = false
        discardArmed = false
    }
    function reopen() {
        if (store.busy || store.locked || editorOpen) return
        openedBody = store.body
        openedRevision = store.revision
        draft = openedBody
        editorOpen = true
        discardArmed = false
        feedback = ""
    }
    // Test controls for deterministic synthetic adapter responses.
    property int command: 0
    onCommandChanged: {
        if (command === 1) store.complete(true,false)
        else if (command === 2) store.complete(false,false)
        else if (command === 3) store.complete(false,true)
        else if (command === 4) store.revision++
        else if (command === 5) reopen()
    }
    readonly property int saveCalls: store.calls
    readonly property string storedBody: store.body
    readonly property int storedRevision: store.revision
    Row {
        x: 10; y: 8; spacing: 8
        Button { width: 90; height: 36; text: root.readMode ? "SOURCE" : "READ"; enabled: root.editorOpen; onClicked: root.readMode = !root.readMode }
        Button { width: 90; height: 36; text: "SAVE"; enabled: root.writable && root.dirty; onClicked: root.save() }
        Button { width: 90; height: 36; text: "BACK"; enabled: root.writable; onClicked: root.back() }
        Text { text: root.feedback }
    }
    TextEdit {
        id: source
        x: 10; y: 55; width: 640; height: 400
        visible: root.editorOpen && !root.readMode
        readOnly: !root.writable
        text: root.draft
        onTextChanged: if (visible && text !== root.draft) root.edit(text)
        textFormat: TextEdit.PlainText
    }
    Column {
        x: 10; y: 55; spacing: 4
        visible: root.editorOpen && root.readMode
        Text { text: root.completed + " / " + root.rows.length }
        // Bounded pilot renders source lines interleaved with actionable tasks.
        // Non-task lines are inert plain text, not yet a complete rich renderer.
        Repeater {
            id: tasks
            model: root.rows
            delegate: CheckBox {
                required property var modelData
                width: 420; height: 34
                x: modelData.indent * 8
                text: modelData.label
                enabled: root.writable
                checked: modelData.checked
                property string expected: root.draft
                onClicked: root.toggle(expected, modelData.offset, checked)
            }
        }
        Text { width: 620; wrapMode: Text.Wrap; text: root.draft; textFormat: Text.PlainText }
    }
}
