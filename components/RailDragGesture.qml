import QtQuick

// Shared pointer gesture only. Callers own stable IDs, target geometry,
// cancellation and persistence; a short normal click is not a drag.
DragHandler {
    id: gesture
    target: null
    acceptedButtons: Qt.LeftButton
    acceptedModifiers: Qt.NoModifier
    dragThreshold: 6
    grabPermissions: PointerHandler.CanTakeOverFromItems
        | PointerHandler.CanTakeOverFromHandlersOfDifferentType
        | PointerHandler.ApprovesCancellation
    signal began(point position)
    signal moved(point position)
    signal dropped(point position)
    signal aborted()
    property bool transactionActive:false
    // Paint-only witness from the actual exclusive pointer grab. Callers
    // additionally gate this by their current admitted owner/source ID.
    readonly property bool held:active&&transactionActive
    onActiveChanged: if(active) {
        transactionActive=true
        began(centroid.position)
    }
    onActiveTranslationChanged: if(active && transactionActive) moved(centroid.position)
    onGrabChanged: (transition, point) => {
        if (!transactionActive) return
        if (transition === PointerDevice.CancelGrabExclusive) {
            transactionActive=false
            aborted()
        } else if (transition === PointerDevice.UngrabExclusive) {
            transactionActive=false
            // Grab-change point is scene-relative after ungrab; the
            // centroid has already reset. Return actual parent-local point.
            dropped(parent.mapFromItem(null,point.scenePosition.x,point.scenePosition.y))
        }
    }
    Component.onDestruction: if(transactionActive) aborted()
}
