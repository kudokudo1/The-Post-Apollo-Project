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
    // Existing uppercase instrument headlines stay unchanged. A launcher
    // can prefer the owner's explicitly authored human casing; unrelated
    // dynamic renames/acronyms are not title-cased or inferred.
    property string canonicalHumanName: ""
    readonly property string humanDisplayName: canonicalHumanName.length
        && (displayName === canonicalHumanName || displayName === canonicalHumanName.toUpperCase())
        ? canonicalHumanName : displayName
    property string geometryMode: "layer"
    readonly property var observation: Policy.observe(widgetId,displayName,owner,geometryMode)
    Component.onCompleted: if (registry) registry.enroll(entry)
    Component.onDestruction: if (registry) registry.remove(entry)
}
