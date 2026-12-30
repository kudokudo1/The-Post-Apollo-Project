import QtQuick
import Quickshell
import "SpatialRequestPolicy.js" as Policy

// Single shell-owned dispatcher. The backend is deliberately not switchable
// until a native handoff protocol exists; no parallel or fallback executor.
Scope {
    id: router
    property var registry: null
    readonly property string backendName: "quickshell"
    function request(widget, operation, args) {
        return Policy.dispatch(Policy.localBackend(registry ? registry.ownerFor("projector") : null,
                                                 registry ? registry.ownerFor("company") : null,
                                                 registry ? registry.ownerFor("creation-station") : null,
                                                 registry ? registry.ownerFor("soul") : null),
                               widget, operation, args);
    }
}
