import QtQuick
import qs.services.input
import "../../components"

Item {
    id: pane
    property string area: "subjects" // overview | subjects | details
    property string category: "all"
    property bool panelVisible: visible
    readonly property var subjects: HardwareInventory.matching(category)
    readonly property var selected: subjects.find(g => g.id === HardwareInventory.selectedId) || null
    onPanelVisibleChanged: {
        if (panelVisible && area === "subjects") HardwareInventory.refresh();
    }
    Component.onCompleted: {
        if (panelVisible && area === "subjects") HardwareInventory.refresh();
    }
    Flickable {
        id: scroll
        objectName: "cpuplusScrollHardwareInventoryPane"
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(height, body.implicitHeight + 12)
        Column {
            id: body
            width: Math.max(0, scroll.width - scrollRail.reservedExtent)
            spacing: 8
            GohuText {
                width: parent.width
                text: pane.area === "overview" ? "HARDWARE // OVERVIEW"
                    : pane.area === "subjects" ? "DEVICES" : "DEVICE // DETAILS"
                color: Colors.cyan
                wrapMode: Text.WordWrap
            }
            Column {
                visible: pane.area === "overview"
                width: parent.width
                spacing: 8
                GohuText {
                    width: parent.width
                    color: Colors.white
                    text: pane.subjects.length + " DEVICE GROUPS"
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    color: Colors.white
                    text: HardwareInventory.status === "reading" ? "Discovering hardware"
                        : HardwareInventory.status === "unavailable" ? "Discovery unavailable; previous results may be stale"
                        : HardwareInventory.status === "partial" ? "Partial discovery"
                        : HardwareInventory.status === "ok" ? "Discovery complete" : "Not yet scanned"
                    wrapMode: Text.WordWrap
                }
                LoadingActionButton {
                    objectName: "cpuHardwareInventoryRefresh"
                    width: parent.width
                    height: 32
                    label: "REFRESH"
                    loadingPhase: HardwareInventory.busy ? "running"
                        : HardwareInventory.discoveryLoadingPhase
                    unavailableOpacity: HardwareInventory.busy ? 1 : 0.34
                    available: !HardwareInventory.busy
                    onLeftClicked: HardwareInventory.refresh()
                }
            }
            Column {
                visible: pane.area === "subjects"
                width: parent.width
                spacing: 6
                Repeater {
                    model: pane.area === "subjects" ? pane.subjects : []
                    delegate: ActionButton {
                        required property var modelData
                        width: body.width
                        height: 44
                        label: modelData.name + " // " + modelData.endpoints.length
                        selected: HardwareInventory.selectedId === modelData.id
                        accentColor: Colors.cyan
                        onLeftClicked: HardwareInventory.select(modelData.id)
                    }
                }
            }
            Column {
                visible: pane.area === "details"
                width: parent.width
                spacing: 8
                GohuText {
                    width: parent.width
                    text: pane.selected ? pane.selected.name : "Select a device"
                    color: Colors.magenta
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: pane.selected ? pane.selected.transport.toUpperCase()
                        + " // " + pane.selected.endpoints.length + " INPUT ENDPOINTS" : ""
                    color: Colors.white
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: pane.category === "audio-candidate"
                        ? "Detected input interfaces only. Audio routing and controls are not connected."
                        : "Read-only hardware inventory"
                    color: Colors.white
                    wrapMode: Text.WordWrap
                }
                Repeater {
                    model: pane.area === "details" && pane.selected ? pane.selected.endpoints : []
                    delegate: Column {
                        required property var modelData
                        width: body.width
                        spacing: 3
                        Rectangle { width: parent.width; height: 1; color: Colors.cyan }
                        GohuText {
                            width: parent.width
                            text: modelData.name
                            color: Colors.white
                            wrapMode: Text.WordWrap
                        }
                        GohuText {
                            width: parent.width
                            text: modelData.event + (modelData.interface !== null ? " // USB " + modelData.interface : "")
                            color: Colors.orange
                            wrapMode: Text.WordWrap
                        }
                        GohuText {
                            width: parent.width
                            text: modelData.capabilities.length ? modelData.capabilities.join(", ")
                                : modelData.udev_available ? "No classified capability" : "Metadata unavailable"
                            color: Colors.white
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id: scrollRail
        objectName: "cpuplusRailHardwareInventoryPane"
        flickable: scroll
        geometryMode: "viewport"
        gutterContent: body
        visible: scroll.visible && scrollable
    }
}
