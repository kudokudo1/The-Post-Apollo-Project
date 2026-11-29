import QtQuick
import Quickshell
import "SpatialWidgetRegistryPolicy.js" as Policy

// One shell-local list of mounted registration objects; no persisted geometry
// copy or scan. Observation bindings follow changes in the original owners.
Scope {
    id: root
    property var entries: []
    readonly property var rows: Policy.rows(entries)

    function enroll(entry) {
        if (!entry || !Policy.validId(entry.widgetId) || entries.indexOf(entry)>=0) return false;
        entries = entries.concat([entry]);
        return true;
    }
    function remove(entry) {
        entries = entries.filter(item => item !== entry);
    }
    function ownerFor(id) {
        const entry = Policy.unique(entries,id);
        return entry ? entry.owner : null;
    }
}
