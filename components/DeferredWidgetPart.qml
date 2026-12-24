import QtQuick
import Quickshell

// A deferred part is not the owner of its interface or its state. Instantiate
// synchronously on first demand, then retain it: hiding shader-backed content
// is safe, but destroying it on close is not qualified on the native backend.
LazyLoader {
    id: part
    property bool requested: false
    property bool retained: false
    active: requested || retained
    onActiveChanged: if (active) retained = true

    // Querying a cold LazyLoader.item can itself instantiate the component.
    readonly property Item instance: active ? item : null
}
