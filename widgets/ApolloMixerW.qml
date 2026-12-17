import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../components"
import "weather/StationChassisSizePolicy.js" as ChassisSize
import "ApolloMixerSizePolicy.js" as CustomSize

// The pane observes existing PipeWire audio objects; the chassis owns layout.
PanelWindow {
    id: mixer
    objectName: "apolloMixerWindow"
    property bool menuOpen: false
    property int sizeTick: 0
    readonly property int chassisTopInset: 9
    readonly property int chassisBottomGap: 8
    readonly property int viewportWidth: screen ? screen.width : 2560
    readonly property int viewportHeight: screen ? screen.height : 1440
    readonly property var sizeKnots: ChassisSize.levels.map((level, index) => {
        const right = index === ChassisSize.levels.length - 1 ? 0 : 20;
        const frame = ChassisSize.frame(level, viewportWidth, viewportHeight,
            chassisTopInset, chassisBottomGap, right);
        return { width: frame.width, height: frame.height, right: right };
    })
    readonly property var chassisFrame: CustomSize.frameAt(sizeTick, sizeKnots)
    property var sizeBeforeDrag: null
    property bool restorePending: true
    property bool choseSize: false
    function toggle() { menuOpen = !menuOpen; }
    onMenuOpenChanged: if (!menuOpen) cancelResize()

    function persistTick() {
        choseSize = true;
        resizeFile.setText(JSON.stringify({version: 2, tick: sizeTick}) + "\n");
    }
    function requestSizeTick(tick) {
        if (!menuOpen || sizeBeforeDrag || !CustomSize.validTick(tick) || tick === sizeTick)
            return false;
        sizeTick = tick;
        persistTick();
        return true;
    }
    function beginResize(rightDistance, topDistance) {
        if (!menuOpen || sizeBeforeDrag) return false;
        sizeBeforeDrag = {rightDistance: rightDistance, topDistance: topDistance, tick: sizeTick};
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
        sizeBeforeDrag = null;
        if (changed) persistTick();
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

    anchors { top: true; right: true }
    margins { top: mixer.chassisTopInset; right: mixer.chassisFrame.right }
    implicitWidth: chassisFrame.width
    implicitHeight: chassisFrame.height
    color: "transparent"
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: menuOpen
    visible: menuOpen

    Item {
        anchors.fill: parent
        WindowPanelFrame {
            objectName: "apolloMixerFrame"
            anchors.fill: parent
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
            widgetName: "Apollo Mixer"
            widgetHeading: "APOLLO MIXER //"
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            tesseractResizeProgress: mixer.sizeTick
            tesseractResizeStops: ChassisSize.levels.map((level, index) => ({ tick: CustomSize.stops[index], label: level.toUpperCase() }))
            soulExplanation: "Apollo Mixer is the standalone audio mixing panel. It adjusts the current default output and individual live playback streams."
            prismExplanation: "Cyan identifies the mixer chassis; magenta identifies its title. Cyan readouts show current output and stream volumes."
            onManagedResizeProgressRequested: tick => mixer.requestSizeTick(tick)
            onManagedCloseRequested: mixer.menuOpen = false

            managedBody: Component {
                ApolloMixerVolumePane {
                    objectName: "apolloMixerVolumePane"
                    anchors.fill: parent
                    monitoring: mixer.menuOpen
                }
            }
        }
        // Only the visible bottom chassis border accepts the resize gesture.
        // Plain right clicks propagate; no standalone resize icon or grave path.
        MouseArea {
            id: chassis
            objectName: "apolloMixerBottomChassis"
            z: 100
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 8
            visible: mixer.menuOpen
            acceptedButtons: Qt.RightButton
            preventStealing: true
            cursorShape: pressed && mixer.sizeBeforeDrag ? Qt.SizeBDiagCursor : Qt.ArrowCursor
            function sample(event) {
                const point = mapToItem(parent, event.x, event.y);
                return {right: parent.width - point.x + mixer.chassisFrame.right, top: point.y};
            }
            onPressed: event => {
                if ((event.modifiers & Qt.MetaModifier) === 0
                        || (event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier)) !== 0) {
                    event.accepted = false;
                    return;
                }
                const point = sample(event);
                event.accepted = mixer.beginResize(point.right, point.top);
            }
            onPositionChanged: event => {
                if (!pressed || !mixer.sizeBeforeDrag) return;
                const point = sample(event);
                mixer.previewResize(point.right, point.top);
            }
            onReleased: event => {
                if (!mixer.sizeBeforeDrag) return;
                const point = sample(event);
                mixer.previewResize(point.right, point.top);
                mixer.finishResize();
            }
            onCanceled: mixer.cancelResize()
        }
    }
}
