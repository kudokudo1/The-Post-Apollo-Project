import QtQuick
import Quickshell
import "SpatialRequestPolicy.js" as Policy

// Single shell-owned dispatcher. The backend is deliberately not switchable
// until a native handoff protocol exists; no parallel or fallback executor.
Scope {
    id: router
    property var prismOwner: null
    property var companyOwner: null
    readonly property string backendName: "quickshell"
    function request(widget, operation, args) {
        return Policy.dispatch(Policy.localBackend(prismOwner, companyOwner),
                               widget, operation, args);
    }
}
