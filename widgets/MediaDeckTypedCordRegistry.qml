import QtQuick
import "MediaDeckTypedCordPolicy.js" as Policy

QtObject {
    property var rows: []
    property var claims: ({})
    property string activeHead: ""
    // Only stock defaults reserve an endpoint while its provider is closed.
    function reserveStock(key, head, kind) {
        if (!key || claims[key] || !rows.some(p => p.key === key && p.kind === kind)) return;
        claims = Object.assign({}, claims, {[key]: head});
    }
    function seated(key, kind, head) {
        return claims[key] === head ? Policy.admitted(rows, claims, key, kind, head) : null;
    }
    function nearest(p, kind, head, limit = 13) {
        return Policy.nearest(rows, claims, p, kind, head, limit);
    }
    function drop(p, kind, head) {
        const socket = nearest(p, kind, head);
        const next = Policy.unseat(claims, head);
        if (socket) next[socket.key] = head;
        claims = next;
        return socket?.key ?? "";
    }
    function release(head) { claims = Policy.unseat(claims, head); }
}
