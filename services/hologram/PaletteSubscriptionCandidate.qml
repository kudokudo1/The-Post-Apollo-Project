import QtQuick
import "../../components" as Shared
import "PalettePolicy.js" as PalettePolicy

// H3 transport-neutral readback subscription. No filesystem, writer, app
// reload, widget mutation, or singleton activation. A trusted owner bridge
// connects resolveRequested to H2b's read-only resolve operation.
QtObject {
    id: subscription

    readonly property string status: _status
    readonly property int pendingRequest: _pendingRequest
    readonly property bool hasSelected: _selected !== null
    readonly property var appearanceRef: _selected ? _selected.appearanceRef : null
    readonly property var colorRef: _selected ? _selected.colorRef : null
    readonly property var selectedPalette: _selected ? _selected.palette : null
    readonly property bool hasPreview: _preview !== null

    property int _serial: 0
    property int _pendingRequest: 0
    property string _status: "ORIGINAL_FALLBACK"
    property var _selected: null
    property var _preview: null

    signal resolveRequested(int requestId)

    function requestSelected() {
        if (_serial >= 2147483647) return false;
        _pendingRequest = ++_serial;
        _status = "READING";
        resolveRequested(_pendingRequest);
        return true;
    }

    function fallback(name) {
        return PalettePolicy.names.indexOf(name) >= 0 ? Shared.Colors[name] : "transparent";
    }

    // Bindings invoking these functions react to the one immutable replacement.
    // A legacy v1 color record intentionally has no rose; the existing
    // default supplies that unsupported role, not an upgraded stored package.
    function color(name) {
        const palette = _selected ? _selected.palette.palette : null;
        return palette && Object.prototype.hasOwnProperty.call(palette,name)
            ? palette[name] : fallback(name);
    }

    function previewColor(name) {
        const palette = _preview ? _preview.palette : null;
        return palette && Object.prototype.hasOwnProperty.call(palette,name)
            ? palette[name] : color(name);
    }

    function previewDraft(document) {
        const result = PalettePolicy.normalize(document);
        if (!result.ok) return false;
        _preview = result.document;
        return true;
    }

    function clearPreview() {
        _preview = null;
    }

    function validReference(value, domain) {
        return PalettePolicy.exactKeys(value, ["domain","id","version","revision","sha256"])
            && value.domain === domain
            && typeof value.id === "string" && /^[a-z][a-z0-9-]{0,63}$/.test(value.id)
            && Number.isSafeInteger(value.version) && value.version > 0
            && Number.isSafeInteger(value.revision) && value.revision >= 0
            && typeof value.sha256 === "string" && /^[0-9a-f]{64}$/.test(value.sha256);
    }

    function sameReference(a, b) {
        return a.domain === b.domain && a.id === b.id && a.version === b.version
            && a.revision === b.revision && a.sha256 === b.sha256;
    }

    function fail(requestId) {
        if (_pendingRequest === 0 || requestId !== _pendingRequest) return false;
        _pendingRequest = 0;
        _status = _selected ? "LAST_KNOWN_GOOD" : "ORIGINAL_FALLBACK";
        return false;
    }

    // Only the read-only owner transport supplies this correlated JSON.
    // H2b has already revalidated the catalog, exact package digests and
    // referenced original seeds. This is defensive typed response checking,
    // not a second custody/authentication or arbitrary import mechanism.
    function receiveSelected(requestId, raw) {
        if (_pendingRequest === 0 || requestId !== _pendingRequest) return false;
        if (typeof raw !== "string" || raw.length === 0 || raw.length > 65536)
            return fail(requestId);
        let result;
        try { result = JSON.parse(raw); }
        catch (_) { return fail(requestId); }
        if (!PalettePolicy.exactKeys(result, ["ok","appearance","appearanceRef","colorRef","palette"])
                || result.ok !== true
                || !validReference(result.appearanceRef,"appearance")
                || !validReference(result.colorRef,"colors"))
            return fail(requestId);
        const appearance = result.appearance;
        const appearanceRef = result.appearanceRef;
        const colorRef = result.colorRef;
        if (!PalettePolicy.exactKeys(appearance,["version","id","revision","sections"])
                || appearance.version !== 1 || appearance.version !== appearanceRef.version
                || appearance.id !== appearanceRef.id || appearance.revision !== appearanceRef.revision
                || !PalettePolicy.exactKeys(appearance.sections,["color"])
                || !validReference(appearance.sections.color,"colors")
                || !sameReference(appearance.sections.color,colorRef))
            return fail(requestId);
        const normalized = PalettePolicy.normalize(result.palette);
        if (!normalized.ok || normalized.document.id !== colorRef.id
                || normalized.document.version !== colorRef.version
                || normalized.document.revision !== colorRef.revision)
            return fail(requestId);
        _selected = {appearanceRef: appearanceRef, colorRef: colorRef, palette: normalized.document};
        _pendingRequest = 0;
        _status = "SELECTED_READBACK";
        return true;
    }
}
