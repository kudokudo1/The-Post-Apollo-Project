import QtQuick
import "SpatialWidgetRegistryPolicy.js" as Policy

// Mount next to the actual widget. One declaration enrolls it in the shared
// registry and Atlas, and destruction removes only this exact instance.
QtObject {
    id: entry
    required property var registry
    required property var owner
    required property string widgetId
    required property string displayName
    property string geometryMode: "layer"
    readonly property var observation: Policy.observe(widgetId,displayName,owner,geometryMode)
    Component.onCompleted: if (registry) registry.enroll(entry)
    Component.onDestruction: if (registry) registry.remove(entry)
}
