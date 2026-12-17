import QtQuick
import "../../../components" as Shared

// Disposable presentation rehearsal for the #4171 carrier. Not imported by
// TimeW. These supplied observations never prove SwayPX/C3e or grant authority.
Item {
    id: root
    property var target: null
    property var observation: null
    property int clockTick: 0
    property var pending: null
    property var preview: null
    property int sequence: 0
    signal confirmationRequested(var request)

    function rectValid(r) {
        return r && Number.isSafeInteger(r.x) && Number.isSafeInteger(r.y)
            && Number.isSafeInteger(r.width) && r.width > 0
            && Number.isSafeInteger(r.height) && r.height > 0;
    }
    function sameRect(a, b) {
        return rectValid(a) && rectValid(b) && a.x === b.x && a.y === b.y
            && a.width === b.width && a.height === b.height;
    }
    function textRect(r) { return r.x + ", " + r.y + " // " + r.width + " × " + r.height; }
    function clear() {
        pending = null;
        preview = null;
    }
    onTargetChanged: clear()
    onObservationChanged: clear()
    onClockTickChanged: if (observation && clockTick >= observation.expires) clear()
    onVisibleChanged: if (!visible) clear()
    readonly property var eligible: {
        const t = target, s = observation;
        if (!visible || !t || !s || t.checkpoint !== s.checkpoint || t.saved !== s.saved
                || !t.checkpoint || !t.saved || !rectValid(t.rect) || !s.seat || !s.session || !s.epoch
                || !s.id || !Number.isSafeInteger(s.expires) || clockTick >= s.expires
                || !Array.isArray(s.rows) || s.rows.length > 24)
            return [];
        const refs = new Set(), lifetimes = new Set(), ids = new Set();
        const result = [];
        for (const row of s.rows) {
            if (!row || !row.ref || !row.lifetime || !Number.isSafeInteger(row.generation)
                    || row.generation <= 0 || !Number.isSafeInteger(row.container) || row.container <= 0
                    || refs.has(row.ref) || lifetimes.has(row.lifetime) || ids.has(row.container))
                return [];
            refs.add(row.ref);
            lifetimes.add(row.lifetime);
            ids.add(row.container);
            if (row.floating === true && row.fullscreen === false && rectValid(row.rect)
                    && row.output === t.output && row.workspace === t.workspace && row.app === t.app)
                result.push(row);
        }
        return result;
    }

    function choose(ref) {
        const row = eligible.find(r => r.ref === ref), s = observation, t = target;
        if (!row || !s || !t) return;
        clear();
        pending = Object.freeze({
            nonce: ++sequence, scope: s.id, seat: s.seat, session: s.session, epoch: s.epoch,
            checkpoint: t.checkpoint, saved: t.saved, ref: row.ref, container: row.container,
            lifetime: row.lifetime, generation: row.generation,
            before: Object.freeze(Object.assign({}, row.rect)),
            after: Object.freeze(Object.assign({}, t.rect))
        });
        confirmationRequested(pending);
    }

    function acceptFixture(result) {
        if (!pending || !result || result.nonce !== pending.nonce) return false;
        const expected = pending;
        pending = null;
        const t = target, s = observation;
        const row = eligible.find(r => r.ref === expected.ref);
        if (!row || !s || !t || result.denyOnly !== true || result.restoreAllowed !== false
                || s.id !== expected.scope || s.epoch !== expected.epoch || s.seat !== expected.seat
                || s.session !== expected.session || t.checkpoint !== expected.checkpoint
                || t.saved !== expected.saved || row.container !== expected.container
                || row.lifetime !== expected.lifetime || row.generation !== expected.generation
                || !sameRect(row.rect, expected.before) || !sameRect(t.rect, expected.after)
                || !sameRect(result.before, expected.before) || !sameRect(result.after, expected.after)
                || ["scope", "epoch", "seat", "session", "checkpoint", "saved", "ref",
                    "container", "lifetime", "generation"].some(key => result[key] !== expected[key]))
            return false;
        preview = Object.freeze({
            output: t.output, workspace: t.workspace,
            current: expected.before, saved: expected.after
        });
        return true;
    }

    Column {
        anchors.fill: parent
        spacing: 5
        Shared.GohuText {
            width: parent.width
            text: "MATCH WINDOW // PRIVATE REHEARSAL"
            color: Shared.Colors.cyan
            elide: Text.ElideRight
        }
        Shared.GohuText {
            width: parent.width
            text: "READ ONLY // APPLY UNAVAILABLE"
            color: Shared.Colors.orange
            elide: Text.ElideRight
        }
        ListView {
            id: list
            width: parent.width
            height: Math.max(28, parent.height - 115)
            clip: true
            spacing: 4
            model: root.eligible
            delegate: Shared.ActionButton {
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 29
                objectName: "fixtureWindowRow" + index
                accentColor: Shared.Colors.cyan
                labelPixelSize: 10
                // Never render titles or private runtime identifiers.
                label: "WINDOW " + (index + 1) + " // " + root.textRect(modelData.rect)
                Accessible.name: "Preview window " + (index + 1) + ", " + root.textRect(modelData.rect)
                onLeftClicked: root.choose(modelData.ref)
            }
        }
        Shared.GohuText {
            width: parent.width
            objectName: "fixtureWindowComparison"
            text: root.preview ? root.preview.output + " / " + root.preview.workspace
                + "\nCURRENT // " + root.textRect(root.preview.current)
                + "\nSAVED // " + root.textRect(root.preview.saved) + "\nSWAY LOGICAL PX"
                : (root.pending ? "RECHECKING EXACT WINDOW" : "SELECT A WINDOW TO COMPARE")
            color: Shared.Colors.white
            font.pixelSize: 10
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }
}
