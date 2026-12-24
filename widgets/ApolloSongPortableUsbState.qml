import QtQuick

// Both origins share the same session-only physical pose. Only an observed
// attachment has a backing-device identity/observed mount status.
QtObject {
    required property string deviceId
    property bool observedDevice: false
    property string mountState: "unknown"
    property bool presentKnown: !observedDevice
    property point position
    property var tip: null
    property real angle: 180
    property bool noseExtended: false
    property var output: null
}
