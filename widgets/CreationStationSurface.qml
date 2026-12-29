import QtQuick
import "../components"

// Empty instrument chassis; ownership for actual creative tools is not implied.
WindowPanelFrame {
    id: surface
    objectName: "creationStationWidgetFrame"
    property bool menuOpen: false
    signal closeRequested()
    visible: menuOpen
    focus: menuOpen
    Keys.onEscapePressed: event => {
        if (!surface.dismissMenus()) surface.closeRequested();
        event.accepted = true;
    }
    fillColor: Colors.black
    fillOpacity: 0.95
    borderColor: Colors.white
    borderWidth: 1
    clipContent: true
    managed: true
    widgetName: "CREATION STATION"
    reloadSupported: false
    currentSize: "compact"
    sizeOptions: [{id: "compact", label: "COMPACT"}]
    soulExplanation: "Creation Station is the workshop for creating Post Apollo instruments and themes. Its tools have not been connected yet."
    prismExplanation: "The chair identifies the creative workshop. The shared chassis and header remain reusable."
    onManagedCloseRequested: closeRequested()
}
