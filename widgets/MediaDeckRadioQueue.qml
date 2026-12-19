import QtQml

// The deck owns one of these, not one per browser mode. This is a list of
// explicit station selections, not MPD's playback queue or a transport.
QtObject {
    id: root

    readonly property var items: _rows
    readonly property int limit: 128
    property var _rows: []
    property int revision: 0

    function canAppend(item) {
        if (!item || !item.ref || item.ref.source !== "radio-browser"
                || item.ref.kind !== "station" || _rows.length >= limit)
            return false;
        const uuid = String(item.ref.id || "").trim().toLowerCase();
        if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(uuid))
            return false;
        for (let n = 0; n < _rows.length; ++n) {
            if (_rows[n].queueId === uuid)
                return false;
        }
        return true;
    }

    function append(item) {
        if (!canAppend(item)) return false;
        const uuid = String(item.ref.id).trim().toLowerCase();
        const title = typeof item.title === "string"
                ? item.title.trim().slice(0, 256) : "";
        const label = title && !/\b(?:https?|icy|rtsp):\/\//i.test(title)
                ? title : "Radio station";
        _rows = _rows.concat([{
            queueId: uuid,
            ref: { source: "radio-browser", kind: "station", id: uuid },
            title: label
        }]);
        revision++;
        return true;
    }

    function remove(queueId) {
        for (let n = 0; n < _rows.length; ++n) {
            if (_rows[n].queueId === queueId) {
                _rows = _rows.slice(0, n).concat(_rows.slice(n + 1));
                revision++;
                return true;
            }
        }
        return false;
    }
}
