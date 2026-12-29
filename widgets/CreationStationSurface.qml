import QtQuick
import "../components"

// General workshop navigation and local draft Palette; no theme application authority.
ProjectorPanelFrame {
    id: surface
    objectName: "creationStationWidgetFrame"
    property bool menuOpen: false
    // The musical workshop inherits the physical chassis, not these modes.
    property bool modeRailEnabled: true
    readonly property var workshopModes: [
        {id: "palette", label: "Palette"},
        {id: "surface", label: "Canvas"},
        {id: "actions", label: "Machine"},
        {id: "textures", label: "Magick"},
        {id: "saved", label: "Library"}
    ]
    property string selectedModeId: "palette"
    function selectWorkshopMode(modeId) {
        if (!modeRailEnabled || !workshopModes.some(mode => mode.id === modeId))
            return false;
        selectedModeId = modeId;
        return true;
    }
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
    clipContent: true
    managed: true
    widgetName: "CREATION STATION"
    reloadSupported: false
    currentSize: "compact"
    sizeOptions: [{id: "compact", label: "COMPACT"}]
    soulExplanation: "Creation Station is the workshop for creating Post Apollo instruments and themes. Palette edits are local to an unsaved draft; other creative tools have not been connected yet."
    prismExplanation: "The chair identifies the creative workshop. The shared chassis and header remain reusable."
    onManagedCloseRequested: closeRequested()
    managedBody: modeRailEnabled ? workshopBody : null
    // Kept for this instrument's lifetime; switching tabs or closing the
    // surface does not discard the unsaved in-memory draft. Music opts out.
    property Loader paletteDraftLoader: Loader {
        active: surface.modeRailEnabled
        sourceComponent: CreationStationPaletteDraft {}
    }

    Component {
        id: workshopBody
        Item {
            id: workspace
            objectName: "creationStationWorkshopBody"
            Flickable {
                id: rail
                objectName: "creationStationMainModeRail"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(38, workspace.height)
                contentWidth: Math.max(width, surface.workshopModes.length * 72
                                                + modeRow.spacing * (surface.workshopModes.length - 1))
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth > width
                clip: interactive // keep ordinary mode-button halos uncut at normal width
                Row {
                    id: modeRow
                    width: rail.contentWidth
                    height: rail.height
                    spacing: 6
                    Repeater {
                        model: surface.workshopModes
                        // Same main-mode grammar and ordinary selection feedback
                        // as Projector. No bespoke hardware or action buttons.
                        ModeButton {
                            required property var modelData
                            objectName: "creationStationMode_" + modelData.id
                            width: Math.max(0, (modeRow.width - modeRow.spacing *
                                               (surface.workshopModes.length - 1))
                                               / surface.workshopModes.length)
                            height: rail.height
                            textOnly: true
                            labelText: modelData.label
                            labelFontSize: 12
                            bordered: false
                            selected: surface.selectedModeId === modelData.id
                            activeFocusOnTab: visible && enabled
                            keyboardActive: activeFocus
                            keyboardSelected: activeFocus
                            Accessible.name: modelData.label
                            onActiveFocusChanged: if (activeFocus) {
                                // Keep focused modes in view on narrow panels.
                                if (x < rail.contentX) rail.contentX = x;
                                else if (x + width > rail.contentX + rail.width)
                                    rail.contentX = x + width - rail.width;
                            }
                            Keys.onReturnPressed: surface.selectWorkshopMode(modelData.id)
                            Keys.onSpacePressed: surface.selectWorkshopMode(modelData.id)
                            onTriggered: surface.selectWorkshopMode(modelData.id)
                        }
                    }
                }
            }
            // Only Palette currently has draft tools. Other selected modes
            // remain intentionally empty; no saving or theme application.
            Item {
                objectName: "creationStationModeContent"
                anchors.top: rail.bottom
                anchors.topMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                readonly property string modeId: surface.selectedModeId
                Loader {
                    anchors.fill: parent
                    active: surface.selectedModeId === "palette" && !!surface.paletteDraftLoader.item
                    sourceComponent: CreationStationPalettePane { draft: surface.paletteDraftLoader.item }
                }
            }
        }
    }
}
