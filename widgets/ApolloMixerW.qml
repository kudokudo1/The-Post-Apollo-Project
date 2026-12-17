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
    property string chassisLevel: "compact"
    // Share Weather's geometry without instantiating any Weather owner.
    readonly property int chassisTopInset: 9
    readonly property int chassisBottomGap: 8
    readonly property int chassisRightMargin:
        chassisLevel === "fullscreen" ? 0 : 20
    readonly property int viewportWidth: screen ? screen.width : 2560
    readonly property int viewportHeight: screen ? screen.height : 1440
    readonly property var customBounds: ChassisSize.frame(
        "fullscreen", viewportWidth, viewportHeight,
        chassisTopInset, chassisBottomGap, 20)
    property var customSize: null
    property var sizeBeforeDrag: null
    property var resizePreview: null
    property var lastSavedSize: null
    property bool restorePending: true
    property bool choseSize: false
    property bool resizeKeyHeld: false
    readonly property var chassisFrame: resizePreview
        || (chassisLevel === "custom" && customSize
            ? CustomSize.clamp(customSize.width, customSize.height, customBounds)
            : ChassisSize.frame(chassisLevel, viewportWidth, viewportHeight,
                chassisTopInset, chassisBottomGap, chassisRightMargin))

    function toggle() { menuOpen = !menuOpen; }
    function handleResizeKey(key, modifiers, pressed, repeat) {
        if (key !== Qt.Key_QuoteLeft) return false;
        if (!pressed) {
            if (!resizeKeyHeld) return false;
            if (!repeat) {
                resizeKeyHeld = false;
                finishCustomResize();
            }
            return true;
        }
        if (!menuOpen || chassisLevel === "fullscreen" || modifiers !== Qt.NoModifier)
            return false;
        if (!repeat) resizeKeyHeld = true;
        return resizeKeyHeld;
    }
    onMenuOpenChanged: if (!menuOpen) {
        resizeKeyHeld = false;
        cancelCustomResize();
    }

    function requestChassisSize(level) {
        if (!menuOpen || sizeBeforeDrag || level === chassisLevel
                || (level !== "custom" && ChassisSize.levels.indexOf(level) < 0))
            return false;
        choseSize = true;
        if (level === "custom" && !customSize) {
            customSize = CustomSize.clamp(chassisFrame.width,
                                          chassisFrame.height, customBounds);
        }
        chassisLevel = level;
        return true;
    }

    function requestCustomSize(width, height) {
        if (!menuOpen || sizeBeforeDrag) return false;
        const next = CustomSize.clamp(width, height, customBounds);
        if (!next || (next.width === chassisFrame.width
                   && next.height === chassisFrame.height)) return false;
        choseSize = true;
        customSize = next;
        chassisLevel = "custom";
        if ((!lastSavedSize || lastSavedSize.width !== next.width
                            || lastSavedSize.height !== next.height))
            resizeFile.setText(JSON.stringify(next) + "\n");
        return true;
    }

    function beginCustomResize(rightDistance, topDistance) {
        if (!menuOpen || sizeBeforeDrag || chassisLevel === "fullscreen") return false;
        sizeBeforeDrag = { rightDistance: rightDistance, topDistance: topDistance,
                           width: chassisFrame.width, height: chassisFrame.height };
        return true;
    }

    function previewCustomResize(rightDistance, topDistance) {
        if (!sizeBeforeDrag) return;
        resizePreview = CustomSize.drag(rightDistance, topDistance, sizeBeforeDrag, customBounds);
    }

    function cancelCustomResize() {
        sizeBeforeDrag = null;
        resizePreview = null;
    }

    function finishCustomResize() {
        const next = resizePreview;
        cancelCustomResize();
        return !!next && requestCustomSize(next.width, next.height);
    }

    function nudgeCustomSize(key, largeStep) {
        if (chassisLevel === "fullscreen") return false;
        const step = largeStep ? 64 : 16;
        const dx = key === Qt.Key_Left ? step : key === Qt.Key_Right ? -step : 0;
        const dy = key === Qt.Key_Down ? step : key === Qt.Key_Up ? -step : 0;
        return (dx !== 0 || dy !== 0)
            && requestCustomSize(chassisFrame.width + dx, chassisFrame.height + dy);
    }

    // One small preference owned by this lazily loaded widget. Nothing is
    // written during drag; the shared geometry schema cannot store custom extents.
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
            const size = CustomSize.savedSize(text());
            if (!size) return;
            mixer.lastSavedSize = size;
            if (!mixer.choseSize) {
                mixer.customSize = size;
                mixer.chassisLevel = "custom";
            }
        }
        onLoadFailed: mixer.restorePending = false
        onSaved: mixer.lastSavedSize = mixer.customSize
        onSaveFailed: console.warn("Apollo Mixer custom size was not saved")
    }

    anchors { top: true; right: true }
    margins { top: mixer.chassisTopInset; right: mixer.chassisRightMargin }
    implicitWidth: chassisFrame.width
    implicitHeight: chassisFrame.height
    color: "transparent"
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: menuOpen
    visible: menuOpen

    FocusScope {
        id: gestureScope
        anchors.fill: parent
        focus: mixer.menuOpen
        onActiveFocusChanged: if (!activeFocus && mixer.resizeKeyHeld) {
            mixer.resizeKeyHeld = false;
            mixer.cancelCustomResize();
        }
        Keys.onPressed: event => {
            if (mixer.handleResizeKey(event.key, event.modifiers, true, event.isAutoRepeat))
                event.accepted = true;
        }
        Keys.onReleased: event => {
            if (mixer.handleResizeKey(event.key, event.modifiers, false, event.isAutoRepeat))
                event.accepted = true;
        }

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
            sizeOptions: ChassisSize.levels.concat(["custom"]).map(level => ({ id: level, label: level.toUpperCase() }))
            currentSize: mixer.chassisLevel
            soulExplanation: "Apollo Mixer is the standalone audio mixing panel. It adjusts the current default output and individual live playback streams."
            prismExplanation: "Cyan identifies the mixer chassis; magenta identifies its title. Cyan readouts show current output and stream volumes."
            onManagedSizeRequested: level => mixer.requestChassisSize(level)
            onManagedCloseRequested: mixer.menuOpen = false

            managedBody: Component {
                ApolloMixerVolumePane {
                    objectName: "apolloMixerVolumePane"
                    anchors.fill: parent
                    monitoring: mixer.menuOpen
                }
            }
        }
        // Bottom-left grip: the top/right edges stay anchored.
        MouseArea {
            id: grip
            objectName: "apolloMixerResizeGrip"
            z: 100
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: mixer.resizeKeyHeld ? parent.width : 31
            height: mixer.resizeKeyHeld ? 8 : 31
            onVisibleChanged: if (!visible) mixer.cancelCustomResize()
            visible: mixer.menuOpen && mixer.chassisLevel !== "fullscreen"
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: Qt.SizeBDiagCursor
            preventStealing: true
            activeFocusOnTab: visible
            Accessible.role: Accessible.Button
            Accessible.name: "Resize Apollo Mixer"
            Accessible.description: "Drag the bottom-left corner or use the arrow keys. Hold backtick while Mixer has keyboard focus to drag the bottom chassis. Shift uses a larger arrow-key step."

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                color: "transparent"
                border.color: mixer.resizeKeyHeld || grip.activeFocus || grip.containsMouse
                              ? Colors.cyan : "transparent"
            }

            GohuText {
                anchors.centerIn: parent
                text: mixer.resizeKeyHeld ? "" : "↙"
                color: Colors.cyan
            }

            // Measure both distances in the same configured item. Do not mix
            // surface-local events with the next width requested from layer-shell.
            function sample(event) {
                const point = mapToItem(parent, event.x, event.y);
                return { right: parent.width - point.x, top: point.y };
            }

            onPressed: event => {
                const point = sample(event);
                if (!mixer.beginCustomResize(point.right, point.top)) {
                    event.accepted = false;
                    return;
                }
                forceActiveFocus(Qt.MouseFocusReason);
            }
            onPositionChanged: event => {
                if (!pressed) return;
                const point = sample(event);
                mixer.previewCustomResize(point.right, point.top);
            }
            onReleased: event => {
                // Qt may coalesce the last move. Commit the actual release point.
                if (!mixer.sizeBeforeDrag) return;
                const point = sample(event);
                mixer.previewCustomResize(point.right, point.top);
                mixer.finishCustomResize();
            }
            onCanceled: mixer.cancelCustomResize()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                        || event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                    mixer.nudgeCustomSize(event.key, !!(event.modifiers & Qt.ShiftModifier));
                    event.accepted = true;
                }
            }
        }

    }
}
