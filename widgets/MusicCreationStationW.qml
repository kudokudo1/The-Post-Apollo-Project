import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

PanelWindow {
    id: root
    objectName: "musicCreationStationWindow"
    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    property color frameColor: Colors.white
    function toggle() { menuOpen = !menuOpen; }
    readonly property int gutter: 10
    // Mirrored horizontal instrument. The compact Cherry footprint remains
    // reserved even when closed; wider/fullscreen layouts may cover it.
    property real reservedRight: 643
    readonly property real outputWidth: screen ? screen.width : 1440
    readonly property real rightOffset: Math.max(0, Math.min(reservedRight, Math.max(12, outputWidth - 332)))
    readonly property real availableWidth: Math.max(1, outputWidth - rightOffset - 12)
    implicitWidth: Math.max(1, Math.min(880, availableWidth))
    implicitHeight: Math.max(1, Math.min(260, screen ? screen.height - 165 : 260))
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"music-creation-station";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        footprint:({width:root.implicitWidth,height:root.implicitHeight})
        usableArea:root.screen?({x:0,y:0,width:root.screen.width,height:Math.max(0,root.screen.height-80)}):null
        defaultOrigin:Qt.point(root.outputWidth-root.rightOffset-root.implicitWidth,(root.screen?.height??root.implicitHeight+80)-80-root.implicitHeight)
        allowedLevels:["fixed"];storedLevel:"fixed";restoreLevel:level=>level==="fixed"
    }
    anchors { bottom: true; right: true }
    margins {
        bottom:placement.custom?Math.max(0,(screen?.height??0)-implicitHeight-placement.top):80
        right:placement.custom?Math.max(0,root.outputWidth-implicitWidth-placement.left):root.rightOffset
    }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: menuOpen
    color: "transparent"
    surfaceFormat.opaque: false
    visible: true
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
    }
    MusicCreationStationSurface {
        id: panel
        anchors.fill: parent
        anchors.margins: root.gutter
        menuOpen: root.menuOpen
        borderColor: root.frameColor
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"music-creation-stationPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        currentSize:"fixed";sizeOptions:[{id:"fixed",label:"FIXED"}]
        onCloseRequested: root.menuOpen = false
    }
}
