import QtQuick
import "../../components" as Shared
import "../../widgets" as Widgets

Window {
    width: 960
    height: 610
    visible: true
    color: "#100817"
    property bool projectorOpen: true
    property bool creationOpen: true
    property bool musicOpen: true

    // The real Projector owner uses Quickshell PanelWindow; render its exact
    // border, header geometry and shared visual chassis without compositor.
    Shared.ProjectorPanelFrame {
        objectName: "projectorWidgetFrame"
        x: 18; y: 18; width: 432; height: 570
        visible: projectorOpen
        fillColor: Shared.Colors.black
        fillOpacity: 0.95
        borderColor: Shared.Colors.white
        managed: true
        widgetName: "PROJECTOR"
        managedSpecialistHeaderOrder: true
        managedHeaderGap: 4
        managedHeaderTop: 11
        managedDividerTopGap: 11
        managedBodyGap: 8
        onManagedCloseRequested: projectorOpen = false
    }

    Widgets.CreationStationSurface {
        x: 472; y: 18; width: 470; height: 270
        // Probe actual empty Canvas mode, since the Palette has tools now.
        selectedModeId: "actions"
        menuOpen: creationOpen
        onCloseRequested: creationOpen = false
    }
    Widgets.MusicCreationStationSurface {
        x: 472; y: 318; width: 470; height: 270
        menuOpen: musicOpen
        onCloseRequested: musicOpen = false
    }
}
