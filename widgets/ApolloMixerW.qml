import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as CordGeometry
import "weather/StationChassisSizePolicy.js" as ChassisSize
import "ApolloMixerSizePolicy.js" as CustomSize
import "ApolloSongGearCatalog.js" as Gear

// The pane observes existing PipeWire audio objects; the chassis owns layout.
PanelWindow {
    id: mixer
    objectName: "apolloMixerWindow"
    readonly property string displayName: "Malik’s Song // Apollo Mixer"
    property bool menuOpen: false
    property var geometryStore:null
    property var launcherOutput:null
    property rect launcherFace:Qt.rect(0,0,0,0)
    property real dockTopReservation:0
    readonly property real respectedDockTop:screen&&launcherOutput&&screen.name===launcherOutput.name?Math.max(0,dockTopReservation):0
    readonly property alias placementOwner:placement
    property bool gearDrawerOpen: false
    property var cordLayouts: null
    property bool layoutsOpen: false
    signal gearRequested(string gearType, rect landing)
    signal saveCardRequested(rect landing)
    readonly property rect audioPatchFace: Qt.rect(viewportWidth - margins.right - width + frame.x,
        margins.top + frame.y, frame.width, frame.height)
    readonly property bool systemMonitorRemovablePlug: true
    property real jackVisualScale: JackDimensions.normalScale
    function projectAnalogPort(socket,x,y) {
        const p=CordGeometry.mountedPoint(socket,frame.parent,x,y);
        return p ? Qt.point(viewportWidth - margins.right - width + p.x,margins.top + p.y) : null;
    }
    readonly property var systemMonitorJackPointFrame: menuOpen
        ? CordGeometry.mountedSocketFrame(systemMonitorJack,systemMonitorJack.contactCenter,
            (socket,x,y) => mixer.projectAnalogPort(socket,x,y)) : null
    readonly property real systemMonitorJackPointAngle: systemMonitorJackPointFrame?.angle ?? 90
    readonly property point systemMonitorJackPoint: menuOpen
        ? projectAnalogPort(systemMonitorJack,systemMonitorJack.acquisitionPoint.x,systemMonitorJack.acquisitionPoint.y) ?? Qt.point(-1,-1)
        : Qt.point(-1,-1)
    readonly property point systemMonitorJackLipPoint: systemMonitorJackPointFrame?.point ?? Qt.point(-1,-1)

    // Observe the monitor's actual sink and running playback links, not the
    // decorative SYS cable. No meter capture or routing is started here.
    readonly property var systemMonitorNode: {
        const node = menuOpen && Pipewire.ready ? Pipewire.defaultAudioSink : null;
        return node && !node.isStream && node.type === PwNodeType.AudioSink ? node : null;
    }
    readonly property var systemPlaybackLinks: systemMonitorLinks.linkGroups.filter(link =>
        link.target === systemMonitorNode && link.source?.isStream
        && link.source.type === PwNodeType.AudioOutStream)
    PwNodeLinkTracker { id: systemMonitorLinks; node: mixer.systemMonitorNode }
    PwObjectTracker {
        objects: mixer.systemMonitorNode ? [...new Set([mixer.systemMonitorNode,
            ...mixer.systemPlaybackLinks.map(link => link.source)])] : []
    }
    property bool patchPlugUnseated: false
    property var systemMonitorSharedStrip: null
    readonly property string systemMonitorLevelLight: {
        const output = systemMonitorNode;
        if (output?.ready !== true || typeof output.audio?.muted !== "boolean")
            return "idle";
        // Mute belongs to the verified sink itself, even with no active links.
        if (output.audio.muted)
            return "muted";
        if (output.audio.volume <= 0)
            return "idle";
        // Both SYS knobs can address the exact same default output. Reuse
        // PX-6's live sink reading rather than depending on a second topology
        // witness, but never copy a different node or a private mix input.
        if (systemMonitorSharedStrip?.systemMonitorSocketNode === output)
            return systemMonitorSharedStrip.socketLevel("system") === "live" ? "live" : "idle";
        return systemPlaybackLinks.some(link => link.state === PwLinkState.Active
            && link.source?.ready === true && link.source.audio?.muted === false
            && link.source.audio.volume > 0) ? "live" : "idle";
    }
    property int sizeTick: 0
    readonly property int chassisTopInset: 9
    readonly property int managedSocketOffset: 74
    // GitW/CPU++ use the mapped Notifications visible bottom. A reference
    // from another output is never valid, even when its dimensions match.
    property var notificationsReference: null
    readonly property bool matchingNotificationsOutput: !!screen && !!notificationsReference
        && !!notificationsReference.screen && screen.name === notificationsReference.screen.name
    readonly property int visualBottomY: CustomSize.visibleBottom(viewportHeight, chassisTopInset,
        matchingNotificationsOutput ? notificationsReference : null)
    readonly property int chassisBottomGap: viewportHeight - visualBottomY
    readonly property int viewportWidth: screen ? screen.width : 2560
    readonly property int viewportHeight: screen ? screen.height : 1440
    // Reuse the existing resize bleed for the socket, including at Full.
    readonly property int socketLeftGutter: 8
    readonly property var sizeKnots: ChassisSize.levels.map((level, index) => {
        const right = index === ChassisSize.levels.length - 1 ? 0 : 20;
        const frame = ChassisSize.frame(level, viewportWidth, viewportHeight,
            chassisTopInset, chassisBottomGap, right);
        return { width: Math.max(1, Math.min(frame.width, viewportWidth - right - socketLeftGutter)),
            height: frame.height, right: right };
    })
    readonly property var rawChassisFrame:CustomSize.frameAt(sizeTick,sizeKnots)
    readonly property var chassisFrame:sizeTick===100?rawChassisFrame:({width:rawChassisFrame.width,height:Math.max(1,Math.min(rawChassisFrame.height,viewportHeight-respectedDockTop-chassisTopInset-10)),right:rawChassisFrame.right})
    property var sizeBeforeDrag: null
    property bool restorePending: true
    property bool choseSize: false
    property bool resizeKeyHeld: false
    readonly property var resizePadding: CustomSize.padding(chassisFrame, viewportWidth,
        viewportHeight, chassisTopInset)
    // During explicit perimeter resizing, retain the actual right/top edge.
    // The inactive transparent tail on the right is never an input target.
    readonly property real resizeHitWidth: resizePadding.left + chassisFrame.width + resizePadding.right
    readonly property real resizeInsideX: Math.min(CustomSize.insideReach, chassisFrame.width / 2)
    readonly property real resizeInsideY: Math.min(CustomSize.insideReach, chassisFrame.height / 2)
    function handleResizeKey(key, modifiers, down, repeat) {
        if (key !== Qt.Key_QuoteLeft) return false;
        if (!down) {
            if (!resizeKeyHeld) return false;
            if (!repeat) {
                finishResize();
                resizeKeyHeld = false;
            }
            return true;
        }
        if (!menuOpen || modifiers !== Qt.NoModifier) return false;
        if (!repeat) resizeKeyHeld = true;
        return resizeKeyHeld;
    }
    function disarmResize() {
        resizeKeyHeld = false;
        cancelResize();
    }
    function toggle() { menuOpen = !menuOpen; }
    onMenuOpenChanged: if (!menuOpen) disarmResize()

    function persistTick() {
        choseSize = true;
        resizeFile.setText(JSON.stringify({version: 2, tick: sizeTick}) + "\n");
    }
    function requestSizeTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || sizeBeforeDrag || !CustomSize.validTick(tick) || tick === sizeTick)
            return false;
        const anchoring=placement.custom&&!placement.positionLocked?{right:margins.right,top:margins.top}:null;
        sizeTick = tick;
        restoreRightAnchor(anchoring);
        persistTick();
        return true;
    }
    function restoreRightAnchor(anchor){
        if(!anchor||!placement.movable||placement.positionLocked||!screen)return false;
        const right=Math.min(anchor.right,Math.max(0,viewportWidth-implicitWidth));
        return placement.request(screen.name,viewportWidth-implicitWidth-right,anchor.top);
    }
    function beginResize(rightDistance, topDistance, xSign, ySign) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !resizeKeyHeld || sizeBeforeDrag || (!xSign && !ySign)) return false;
        sizeBeforeDrag = {rightDistance: rightDistance, topDistance: topDistance,
                          surfaceWidth: scope.width, xSign: xSign, ySign: ySign, tick: sizeTick,
                          anchor:(placement.custom||placement.dockDefault?.ok)&&!placement.positionLocked?{right:margins.right,top:margins.top}:null};
        return true;
    }
    function previewResize(rightDistance, topDistance) {
        if (sizeBeforeDrag)
            sizeTick = CustomSize.dragTick(rightDistance, topDistance, sizeBeforeDrag, sizeKnots, sizeTick);
    }
    function cancelResize() {
        if (!sizeBeforeDrag) return;
        const tick = sizeBeforeDrag.tick;
        sizeBeforeDrag = null;
        sizeTick = tick;
    }
    function finishResize() {
        if (!sizeBeforeDrag) return false;
        const changed = sizeTick !== sizeBeforeDrag.tick;
        const anchor=sizeBeforeDrag.anchor;
        sizeBeforeDrag = null;
        if (changed) {restoreRightAnchor(anchor);persistTick();}
        return changed;
    }
    FileView {
        id: resizeFile
        path: Quickshell.dataDir + "/apollo-mixer-size.json"
        watchChanges: false
        atomicWrites: true
        blockWrites: true
        printErrors: false
        onLoaded: {
            if (!mixer.restorePending) return;
            mixer.restorePending = false;
            const tick = CustomSize.restoredTick(text(), mixer.sizeKnots);
            if (tick !== null && !mixer.choseSize && !mixer.sizeBeforeDrag)
                mixer.sizeTick = tick;
        }
        onLoadFailed: mixer.restorePending = false
        onSaveFailed: console.warn("Apollo Mixer size tick was not saved")
    }

    ManagedTopLeftPlacement {
        id:placement
        widgetId:"mixer";geometryStore:mixer.geometryStore;outputScreen:mixer.screen;open:mixer.menuOpen
        movable:mixer.sizeTick!==100&&!mixer.restorePending
        retainPlacement:mixer.sizeTick!==100
        footprint:({width:mixer.implicitWidth,height:mixer.implicitHeight})
        usableArea:mixer.screen?({x:0,y:0,width:mixer.viewportWidth,height:Math.max(1,mixer.viewportHeight-(mixer.sizeTick===100?0:mixer.respectedDockTop))}):null
        useDockAnchor:mixer.sizeTick!==100;launcherOutput:mixer.launcherOutput;launcherFace:mixer.launcherFace
        defaultOrigin:Qt.point(mixer.viewportWidth-mixer.implicitWidth,0)
        // The existing apollo-mixer-size.json owner remains sole size writer.
        allowedLevels:["local-size-owner"];storedLevel:"local-size-owner"
        restoreLevel:level=>level==="local-size-owner"
    }
    anchors { top: true; right: true }
    margins {
        top:mixer.sizeBeforeDrag?.anchor?.top??placement.top
        right:Math.min(Math.max(0,mixer.viewportWidth-mixer.implicitWidth),
                mixer.sizeBeforeDrag?.anchor?.right??Math.max(0,mixer.viewportWidth-mixer.implicitWidth-placement.left))
    }
    implicitWidth: chassisFrame.width + resizePadding.left + chassisFrame.right
    implicitHeight: chassisTopInset + chassisFrame.height + resizePadding.bottom
    // Idle click-through outside the actual chassis. Expanding the real
    // Wayland input region while held makes the outside grab target reachable.
    mask: Region {
        x: mixer.resizeKeyHeld ? 0 : mixer.resizePadding.left
        y: mixer.resizeKeyHeld ? 0 : mixer.chassisTopInset
        width: !mixer.menuOpen ? 0 : (mixer.resizeKeyHeld ? Math.min(mixer.width, mixer.resizeHitWidth) : mixer.chassisFrame.width)
        height: !mixer.menuOpen ? 0 : (mixer.resizeKeyHeld ? mixer.height : mixer.chassisFrame.height)
    }
    color: "transparent"
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: menuOpen
    visible: menuOpen

    FocusScope {
        id: scope
        anchors.fill: parent
        focus: mixer.menuOpen
        onActiveFocusChanged: if (!activeFocus) mixer.disarmResize()
        Keys.onPressed: event => {
            if (mixer.handleResizeKey(event.key, event.modifiers, true, event.isAutoRepeat))
                event.accepted = true;
        }
        Keys.onReleased: event => {
            if (mixer.handleResizeKey(event.key, event.modifiers, false, event.isAutoRepeat))
                event.accepted = true;
        }
        WindowPanelFrame {
            id: frame
            objectName: "apolloMixerFrame"
            x: mixer.resizePadding.left
            y: mixer.chassisTopInset
            width: mixer.chassisFrame.width
            height: mixer.chassisFrame.height
            fillColor: Colors.black
            fillOpacity: 0.96
            borderColor: Colors.cyan
            borderWidth: 1
            radius: 0
            glowVisible: mixer.menuOpen
            glowColor: Colors.cyan
            closeGlowSpread: 4
            closeGlowOpacity: 0.30
            wideGlowSpread: 14
            wideGlowOpacity: 0.10
            managed: true
            tesseractResizeParent: true
            widgetName: mixer.displayName
            widgetHeading: mixer.displayName
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            tesseractResizeProgress: mixer.sizeTick
            tesseractResizeStops: ChassisSize.levels.map((level, index) => ({ tick: CustomSize.stops[index], label: level.toUpperCase() }))
            soulExplanation: mixer.displayName + " is the standalone audio mixing panel. It adjusts the current default output and individual live playback streams."
            prismExplanation: "Cyan identifies the mixer chassis; magenta identifies its title. Cyan readouts show current output and stream volumes."
            onManagedResizeProgressRequested: tick => mixer.requestSizeTick(tick)
            geometryReady:placement.ready
            positionSupported:placement.movable&&!mixer.resizeKeyHeld&&!mixer.sizeBeforeDrag
            geometryOutputName:mixer.screen?mixer.screen.name:""
            geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
            managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"mixerPositionDrag"
            managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
            positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
            lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
            onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
            onManagedPositionResetRequested:placement.reset()
            onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
            persistenceSupported:!!mixer.geometryStore;persistenceAvailable:placement.saveAvailable
            persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
            onManagedGeometrySaveRequested:replace=>placement.save(replace)
            onManagedCloseRequested: mixer.menuOpen = false

            // The shared monitor link is a control reference, never a signal input.
            MediaDeckJackSocket {
                id: systemMonitorJack
                objectName: "apolloMixerSystemMonitorSocket"
                visible: mixer.menuOpen
                levelLight: mixer.patchPlugUnseated ? "idle" : mixer.systemMonitorLevelLight
                // Same 6×22 collar and orientation as a horizontal plug
                // entering this chassis from the left.
                x: leftMountX
                z: 101
                y: Math.max(0, Math.min(frame.height - height,
                    mixer.managedSocketOffset + 5 - height / 2))
                portScale: mixer.jackVisualScale
                acquisitionPoint: Qt.point(seatGuideOffset,height/2)
                enabled: false
                Accessible.name: "System monitor control link"
            }

            managedBody: Component {
                Item {
                    Column {
                        id: gearDrawer
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 5
                        Row {
                            height: 28
                            spacing: gearDrawer.spacing
                            Controls.Button {
                                text: mixer.gearDrawerOpen ? "GEAR −" : "GEAR +"
                                width: 67; height: parent.height
                                onClicked: {
                                    mixer.gearDrawerOpen = !mixer.gearDrawerOpen;
                                    if (mixer.gearDrawerOpen) mixer.layoutsOpen = false;
                                }
                            }
                            Controls.Button {
                                text: "CORD LAYOUTS"
                                visible: !mixer.gearDrawerOpen
                                width: 109; height: parent.height
                                enabled: !!mixer.cordLayouts
                                onClicked: {
                                    mixer.layoutsOpen = !mixer.layoutsOpen;
                                    if (mixer.layoutsOpen) mixer.cordLayouts.perform("list");
                                }
                            }
                        }
                        Flow {
                            id: gearButtons
                            visible: mixer.gearDrawerOpen
                            width: gearDrawer.width
                            spacing: gearDrawer.spacing
                            readonly property int columnCount: Math.max(1, Math.floor((width + spacing) / (90 + spacing)))
                            readonly property real buttonWidth: Math.floor((width - (columnCount - 1) * spacing) / columnCount)
                            Controls.Button {
                                width: gearButtons.buttonWidth
                                height: 28
                                text: "SAVE SD card"
                                Accessible.name: "Take out the session-only SAVE card visual"
                                onClicked: {
                                    const r=outputPane.gearLandingRect(mixer.contentItem);
                                    mixer.saveCardRequested(Qt.rect(mixer.viewportWidth-mixer.width+r.x,r.y,r.width,r.height));
                                }
                            }
                            Repeater {
                                model: gearButtons.visible ? Gear.entries : []
                                Controls.Button {
                                    required property var modelData
                                    width: gearButtons.buttonWidth
                                    height: 28
                                    text: modelData.label
                                    Accessible.name: "Spawn loose " + modelData.label + " (visual only)"
                                    onClicked: {
                                        const r = outputPane.gearLandingRect(mixer.contentItem);
                                        mixer.gearRequested(modelData.type,
                                            Qt.rect(mixer.viewportWidth - mixer.margins.right - mixer.width + r.x,mixer.margins.top+r.y,r.width,r.height));
                                    }
                                }
                            }
                        }
                    }
                    ApolloMixerCordLayoutsPane {
                        id: layoutsPane
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: gearDrawer.bottom
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        visible: mixer.layoutsOpen
                        height: visible ? Math.min(parent.height * .44, implicitHeight + 7) : 0
                        controller: mixer.cordLayouts
                    }
                    ApolloMixerVolumePane {
                        id: outputPane
                        objectName: "apolloMixerVolumePane"
                        anchors.top: layoutsPane.bottom
                        anchors.topMargin: 5
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        monitoring: mixer.menuOpen
                    }
                }
            }
        }
        Rectangle {
            anchors.fill: frame
            visible: mixer.resizeKeyHeld
            color: "transparent"
            border.color: Colors.cyan
            opacity: 0.65
            z: 98
        }
        Repeater {
            // Keep the active MouseArea alive while Sway reconfigures the
            // surface. Replacing a geometry-array model destroys its grab.
            model: 4
            delegate: MouseArea {
                id: chassis
                required property int index
                readonly property bool horizontal: index < 2
                readonly property bool farEdge: index % 2 === 1
                objectName: "apolloMixerResizePerimeter"
                z: 100
                x: horizontal || !farEdge ? 0 : frame.x + frame.width - mixer.resizeInsideX
                y: horizontal
                    ? (farEdge ? frame.y + frame.height - mixer.resizeInsideY : 0)
                    : frame.y + mixer.resizeInsideY
                width: horizontal ? mixer.resizeHitWidth
                    : (farEdge ? mixer.resizeHitWidth - x : frame.x + mixer.resizeInsideX)
                height: horizontal
                    ? (farEdge ? scope.height - y : frame.y + mixer.resizeInsideY)
                    : Math.max(0, frame.height - 2 * mixer.resizeInsideY)
                enabled: mixer.menuOpen && mixer.resizeKeyHeld
                acceptedButtons: Qt.LeftButton
                preventStealing: true
                cursorShape: Qt.SizeAllCursor
                function sample(event) {
                    const point = mapToItem(scope, event.x, event.y);
                    return {
                        // Sway keeps implicit-grab motion in the surface coordinate
                        // frame from the press. Do not add subsequent width configures.
                        right: (mixer.sizeBeforeDrag ? mixer.sizeBeforeDrag.surfaceWidth : scope.width) - point.x,
                        top: point.y,
                        axes: CustomSize.perimeterAxes(point.x - frame.x, point.y - frame.y,
                            frame.width, frame.height)
                    };
                }
                onPressed: event => {
                    const point = sample(event);
                    event.accepted = point.axes.hit
                        && mixer.beginResize(point.right, point.top, point.axes.x, point.axes.y);
                }
                onPositionChanged: event => {
                    if (!pressed || !mixer.sizeBeforeDrag) return;
                    const point = sample(event);
                    mixer.previewResize(point.right, point.top);
                }
                // A Wayland button release has no position. Sway may rebase
                // pointer coordinates as the grab ends; commit last actual motion.
                onReleased: mixer.finishResize()
                onCanceled: mixer.cancelResize()
            }
        }
    }
}
