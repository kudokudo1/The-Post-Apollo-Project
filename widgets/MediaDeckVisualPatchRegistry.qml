import QtQuick

// Visual patching only. A fitted plug says nothing about routing authorization.
// Coordinates are in the owning deck's screen space, not a window's content.
QtObject {
    id: bank
    property var rows: []
    property var reservations: ({})

    function current(id) {
        if (!id) return null;
        const matches = rows.filter(s => s?.id === id);
        return matches.length === 1 ? matches[0] : null;
    }
    function reservedBy(id) {
        return Object.keys(reservations).find(plug => reservations[plug] === id) ?? "";
    }
    function available(socket, plug, kind) {
        if (!socket?.visible || !socket.id || socket.home === plug) return false;
        if (kind === "speaker" && socket.role !== "out") return false;
        if (kind === "mic" && socket.role !== "in") return false;
        const occupant = reservedBy(socket.id) || socket.occupant;
        return !occupant || occupant === plug;
    }
    function nearest(plug, pointer, tip, limit, kind) {
        let best = null, distance = limit;
        for (const row of rows) {
            if (!available(row, plug, kind) || current(row.id) !== row) continue;
            const d = Math.min(Math.hypot(pointer.x - row.point.x, pointer.y - row.point.y),
                Math.hypot(tip.x - row.point.x, tip.y - row.point.y));
            if (d < distance || (best && d === distance && row.id < best.id)) {
                best = row;
                distance = d;
            }
        }
        return best;
    }
    function attach(plug, id, kind) {
        if (!plug || !available(current(id), plug, kind)) return false;
        const next = Object.assign({}, reservations);
        next[plug] = id;
        reservations = next;
        return true;
    }
    function detach(plug) {
        if (!(plug in reservations)) return;
        const next = Object.assign({}, reservations);
        delete next[plug];
        reservations = next;
    }
    function fitted(plug) { return current(reservations[plug]); }

    function tipAt(origin, width, height, angle) {
        return Qt.point(origin.x + (angle === -90 ? 0 : angle === 90 ? width : width / 2),
            origin.y + (angle === 180 ? height : angle === 0 ? 0 : height / 2));
    }
    function pose(socket, diameter, length) {
        const angle = socket.angle;
        const side = angle === -90 || angle === 90;
        const width = side ? length : diameter, height = side ? diameter : length;
        const local = tipAt(Qt.point(0, 0), width, height, angle);
        return {x: socket.point.x - local.x, y: socket.point.y - local.y, width, height, angle};
    }
    function normal(angle) {
        return angle === 180 ? Qt.point(0,-1) : angle === -90 ? Qt.point(1,0)
            : angle === 90 ? Qt.point(-1,0) : Qt.point(0,1);
    }
}
