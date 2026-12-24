import QtQuick
QtObject {
    required property var shellBindings
    property bool menuOpen: false
    Component.onCompleted: shellBindings.mounts++
}
