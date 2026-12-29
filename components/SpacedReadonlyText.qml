import QtQuick

// Isolated native line-spacing probe for plain, left/top-aligned prose.
// HTML is generated solely to express Qt's native document line height;
// no source markup is accepted and clipboard/handoff use plain text.
Item {
    id: probe
    property Item surface: null
    property var copySelection: null
    readonly property alias editor: edit
    property bool proven: false
    property var rows: []
    property int proofEpoch: 0
    property int proofPhase: 0
    property bool proofReady: false
    readonly property real baselineDelta: surface ? surface.baselineOffset - edit.baselineOffset : 0

    function escaped(value) {
        return value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }
    function invalidate() {
        proven = false;
        if (!proofReady) return;
        edit.deselect();
        ++proofEpoch;
        proofPhase = 0;
        proofTimer.restart();
    }
    // Qt.callLater callbacks outlive Loader teardown. Keep both queued
    // stages on this owner's Timer instead; Qt cancels it on destruction.
    // A layout change resets the phase and invalidates the old epoch.
    Timer {
        id: proofTimer
        interval: 0
        repeat: false
        onTriggered: {
            if (!probe.proofReady || !probe.surface) return;
            const epoch = probe.proofEpoch;
            if (probe.proofPhase === 0) {
                probe.rows = [];
                measure.forceLayout();
                if (epoch !== probe.proofEpoch) return;
                probe.proofPhase = 1;
                restart();
            } else if (epoch === probe.proofEpoch) {
                probe.validate(epoch);
            }
        }
    }
    Component.onCompleted: {
        proofReady = true;
        invalidate();
    }
    function validate(epoch) {
        if (!surface || rows.length !== surface.lineCount || edit.lineCount !== surface.lineCount
                || edit.getText(0, edit.length) !== surface.text
                || !rows.length || !isFinite(baselineDelta) || Math.abs(baselineDelta) > 0.15
                || Math.abs(surface.contentHeight - edit.contentHeight) > 0.15
                || Math.abs(measure.contentWidth - surface.contentWidth) > 0.15)
            return;
        let nativeRows = [];
        // Bounded at the source admission. Verify every native caret's
        // row, then compare each line's extent and vertical placement.
        for (let i = 0; i <= edit.length; ++i) {
            const rect = edit.positionToRectangle(i);
            let row = nativeRows.find(r => Math.abs(r.y - rect.y) < 0.05);
            if (!row) {
                row = {y:rect.y, min:rect.x, max:rect.x};
                nativeRows.push(row);
            } else {
                row.min = Math.min(row.min, rect.x);
                row.max = Math.max(row.max, rect.x);
            }
        }
        if (nativeRows.length !== rows.length) return;
        for (let i = 0; i < rows.length; ++i) {
            const expected = rows[i], measured = nativeRows[i];
            if (!expected || Math.abs(expected.y - measured.y - (measure.baselineOffset - edit.baselineOffset)) > 0.15
                    || Math.abs(expected.x - measured.min) > 0.15
                    || Math.abs(expected.implicitWidth - (measured.max-measured.min)) > 0.15)
                return;
        }
        if (epoch === proofEpoch) proven = true;
    }

    onSurfaceChanged: invalidate()
    Connections {
        target: probe.surface
        function onTextChanged() { probe.invalidate(); }
        function onWidthChanged() { probe.invalidate(); }
        function onHeightChanged() { probe.invalidate(); }
        function onFontChanged() { probe.invalidate(); }
        function onVisibleChanged() { probe.invalidate(); }
    }
    // Connecting lineLaidOut to the visible Text changes Qt's baseline.
    // Measure a hidden twin instead; the actual renderer remains untouched.
    Text {
        id: measure
        visible: false
        width: probe.width
        text: probe.surface ? probe.surface.text : ""
        font: probe.surface ? probe.surface.font : Qt.font({})
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        lineHeight: 1.25
        onLineLaidOut: function(line) {
            if (line.number === 0) probe.rows = [];
            probe.rows[line.number] = {x:line.x, y:line.y, implicitWidth:line.implicitWidth};
        }
    }
    TextEdit {
        id: edit
        objectName: "postApolloSpacedSelection"
        x: 0
        y: probe.baselineDelta
        width: probe.width
        height: Math.max(0, probe.height - y)
        visible: probe.proven
        text: probe.surface ? "<p style='margin:0;line-height:125%;white-space:pre-wrap'>"
            + probe.escaped(probe.surface.text) + "</p>" : ""
        textFormat: TextEdit.RichText
        readOnly: true
        selectByMouse: true
        activeFocusOnPress: true
        activeFocusOnTab: false
        cursorVisible: false
        clip: true
        font: probe.surface ? probe.surface.font : Qt.font({})
        color: "transparent"
        opacity: selectedText.length > 0 ? 1 : 0
        selectionColor: Colors.magenta
        selectedTextColor: Colors.black
        wrapMode: TextEdit.Wrap
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignTop
        onTextChanged: probe.invalidate()
        onVisibleChanged: if (!visible) { deselect(); focus = false; }
        Keys.onEscapePressed: function(event) {
            deselect(); focus = false; event.accepted = true;
        }
        Keys.onPressed: function(event) {
            if (event.matches(StandardKey.Copy)) {
                if (typeof probe.copySelection === "function") probe.copySelection();
                event.accepted = true;
            }
        }
    }
}
