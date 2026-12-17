import QtQuick
import Quickshell

// The preview and the live workbench occupy the same compositor rectangle.
PanelWindow {
    readonly property int chassisInset: 12
    readonly property int managedHeaderHeight: 56
    implicitWidth: 834
    implicitHeight: 674 + managedHeaderHeight
    anchors { top: true; left: true }
    margins { top: -3; left: 2 }
    color: "transparent"
    surfaceFormat.opaque: false
}
