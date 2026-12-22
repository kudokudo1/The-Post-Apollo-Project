import QtQuick
import Quickshell
import Quickshell.Io
import "MediaDeckPxSwayBody.js" as SwayBody

// Native xdg-toplevel. Nothing in this wrapper owns the face or applies
// compositor placement commands. The supplied face remains owned by its dock.
FloatingWindow {
    id: detached
    required property string moduleName
    required property int panelWidth
    required property int panelHeight
    readonly property alias faceHost: faceTray
    property bool bareChassis: false
    // A WM close is a request to tuck the instrument back into its deck,
    // not to hide a still-detached owner. Existing non-deck clients opt out.
    property bool closeReturnsToDock: false
    signal tuckRequested()
    property rect moveGrip: Qt.rect(0, 0, 0, 0)
    property rect dockSeat: Qt.rect(0, 0, 0, 0)
    // The deck supplies measured geometry only when both guide pairs fit.
    property var dockGuideCapture: null
    readonly property int dockReturnVerticalReach: dockGuideCapture
        ? Math.max(16, dockGuideCapture.inset + dockGuideCapture.main
            + dockGuideCapture.gap + dockGuideCapture.companion - dockGuideCapture.contact + 2) : 16
    readonly property bool nativeDockPreview: !!dockGuideCapture && nativeDockTracking && lostPointer
        && witnessId > 0 && observedNativeBody?.id === witnessId
        && SwayBody.matchesDock(observedNativeBody, moveTicket.seat, dockGuideCapture)
    readonly property int nameplateHeight: bareChassis ? 0 : 40
    readonly property bool canTrackNativeDock: bareChassis && visible && !!Quickshell.env("SWAYSOCK")
        && !!screen?.name && dockSeat.width > 0 && dockSeat.height > 0
    readonly property bool nativeDockTracking: moveTicket !== null && !returned
    property var dockOccluders: []
    // Some sidecars have essential tabs beyond the move grip. Check their
    // combined envelope only at map time; the actual dock gesture is unchanged.
    property rect initialPlacementRegion: moveGrip
    // While mapping at the compositor default, the real face is still docked.
    property bool stagedDockMap: false
    property var stagedMapTarget: null
    property var stagedBufferAtDock: () => null
    property var acceptStagedWitness: witness => {}
    signal stagedMapFinished(bool positioned)
    function finishStagedMap(positioned) {
        initialPlacementPending = false;
        stagedMapTarget = null;
        stagedMapFinished(positioned);
    }
    property int placementAttempts: 0
    property bool initialPlacementPending: false
    property var observedNativeBody: null
    property var nativeBodyFromWitness: witness => witness
    property var nativeStartBody: () => null
    property var moveTicket: null
    property bool lostPointer: false
    property bool returned: false
    property int witnessId: 0
    property var moveOrigin: null
    property int gestureSerial: 0
    function cancelTracking() {
        moveTicket = null;
        returned = false;
        lostPointer = false;
        witnessId = 0;
        moveOrigin = null;
        observedNativeBody = null;
        dockDeadline.stop();
    }
    onVisibleChanged: {
        if (!visible) {
            stagedMapTarget = null;
            initialPlacementPending = false;
            cancelTracking();
        } else if (bareChassis && (stagedDockMap || dockOccluders.length)) {
            placementAttempts = 0;
            initialPlacementPending = true;
        }
    }
    onDockSeatChanged: if (moveTicket) cancelTracking()
    onScreenChanged: if (moveTicket) cancelTracking()
    function beginNativeMove() {
        // An actual user grab always takes precedence over the first-map hint.
        initialPlacementPending = false;
        cancelTracking();
        if (canTrackNativeDock) {
            moveTicket = {serial: ++gestureSerial, output: screen.name, seat: dockSeat};
            // Accessory hosts already have a fresh exact body before the
            // physical grab. Preserve that evidence when the first process
            // launched during a short return runs only after it reaches dock.
            const start = nativeStartBody();
            if (start?.output === moveTicket.output && start.width === dockSeat.width
                    && start.height === dockSeat.height && Number.isInteger(start.id)
                    && Number.isFinite(start.x) && Number.isFinite(start.y))
                moveOrigin = start;
            dockDeadline.restart();
        }
        if (!startSystemMove()) {
            cancelTracking();
            console.warn(moduleName + ": compositor refused native move");
            return;
        }
        readNativeBody();
    }
    function notifyDockPointerReturn() {
        if (!moveTicket || !lostPointer || returned) return;
        // Sway clears pointer focus for the xdg move. It rebases pointer
        // focus only when the move grab ends, either over this grip or across
        // the docked layer surface. Qt MouseArea release is not delivered.
        returned = true;
        readNativeBody();
    }
    function readNativeBody() {
        if (!canTrackNativeDock || !moveTicket || compositorGeometry.running) return;
        requestGeometry({ticket: moveTicket.serial, afterReturn: returned, placement: false});
    }
    function requestGeometry(sample) {
        compositorGeometry.sample = sample;
        compositorGeometry.exec(["swaymsg", "-r", "-t", "get_tree"]);
    }
    function requestInitialPlacement() {
        if (!initialPlacementPending || !visible || moveTicket) return;
        if (++placementAttempts > (stagedDockMap ? 18 : 8)) {
            if (stagedDockMap) finishStagedMap(false);
            else initialPlacementPending = false;
            return;
        }
        if (!canTrackNativeDock || compositorGeometry.running || moveGrip.width < 8) return;
        requestGeometry({placement: true});
    }
    function placeIfObscured(body) {
        if (!initialPlacementPending || !visible || moveTicket || !body
                || body.output !== screen?.name) return;
        const viewport = Qt.rect(screen.x, screen.y, screen.width, screen.height);
        if (stagedDockMap) {
            const target = stagedBufferAtDock(viewport);
            if (!target) { finishStagedMap(false); return; }
            if (stagedMapTarget && (stagedMapTarget.id !== body.id
                    || stagedMapTarget.x !== target.x || stagedMapTarget.y !== target.y)) {
                finishStagedMap(false);
                return;
            }
            if (Math.abs(body.x-target.x) <= 1 && Math.abs(body.y-target.y) <= 1) {
                acceptStagedWitness(body);
                finishStagedMap(true);
                return;
            }
            if (!stagedMapTarget) {
                stagedMapTarget = {id: body.id, x: target.x, y: target.y};
                moveInitialBody(body, target);
            }
            return;
        }
        initialPlacementPending = false;
        const position = SwayBody.uncoveredPosition(body, viewport, initialPlacementRegion, dockOccluders, dockSeat);
        if (!position) return;
        // Own process, exact title, unique floating container, same screen,
        // and only for a new window whose sole grip the dock covers.
        moveInitialBody(body, position);
    }
    function moveInitialBody(body, position) {
        initialMove.exec(["swaymsg", "[con_id=" + body.id + "]",
            "move absolute position " + position.x + " px " + position.y + " px"]);
    }
    Process { id: initialMove }
    Timer {
        running: detached.initialPlacementPending
        interval: 90
        repeat: true
        onTriggered: detached.requestInitialPlacement()
    }
    function acceptNativeBody(request, body) {
        if (!moveTicket || request?.ticket !== moveTicket.serial) return;
        if (body && body.output === moveTicket.output) {
            observedNativeBody = body;
            const distance = Math.max(Math.abs(body.x - moveTicket.seat.x),
                                      Math.abs(body.y - moveTicket.seat.y));
            const matches = SwayBody.matchesDock(body, moveTicket.seat, dockGuideCapture);
            // A chassis can already be floating within the guides after a
            // failed return. Real movement from its verified starting pose
            // also arms docking; a stationary grip click never does.
            const movedFromOrigin = moveOrigin?.id === body.id
                && Math.max(Math.abs(body.x - moveOrigin.x), Math.abs(body.y - moveOrigin.y)) >= 5;
            if (!witnessId && (movedFromOrigin || (!moveOrigin && !request.afterReturn
                    && !returned && distance >= 30 && !matches)))
                witnessId = body.id;
            if (request.afterReturn) {
                const dock = witnessId === body.id && matches;
                cancelTracking();
                if (dock) dockRequested();
                return;
            }
        } else {
            observedNativeBody = null;
            if (request.afterReturn) {
                cancelTracking();
                return;
            }
        }
        // Steer around a geometry read that started before the return edge.
        if (returned) Qt.callLater(readNativeBody);
    }
    Process {
        id: compositorGeometry
        property var sample: null
        stdout: StdioCollector { id: geometryReply }
        onExited: (code, _) => {
            const witness = code === 0
                ? SwayBody.read(geometryReply.text, Quickshell.processId, detached.title,
                    detached.implicitWidth, detached.implicitHeight) : null;
            if (sample?.placement) detached.placeIfObscured(witness);
            else detached.acceptNativeBody(sample, witness ? detached.nativeBodyFromWitness(witness) : null);
        }
    }
    Timer { running: detached.nativeDockTracking; interval: 125; repeat: true; onTriggered: detached.readNativeBody() }
    Timer { id: dockDeadline; interval: 16000; onTriggered: detached.cancelTracking() }
    signal dockRequested()

    title: moduleName + " | Post Apollo"
    visible: false
    color: bareChassis ? "transparent" : "#16051f"
    implicitWidth: Math.max(1, panelWidth)
    implicitHeight: Math.max(1, panelHeight) + nameplateHeight
    minimumSize: Qt.size(implicitWidth, implicitHeight)
    maximumSize: minimumSize

    Item {
        id: nativeHostSurface
        anchors.fill: parent
        readonly property var nativeWindow: Window.window
        function removeNativeChrome() {
            if (detached.bareChassis && nativeWindow
                    && !(nativeWindow.flags & Qt.FramelessWindowHint))
                nativeWindow.flags = nativeWindow.flags | Qt.FramelessWindowHint;
        }
        onNativeWindowChanged: removeNativeChrome()
        Component.onCompleted: removeNativeChrome()
        Connections {
            target: nativeHostSurface.nativeWindow
            ignoreUnknownSignals: true
            function onClosing(event) {
                if (!detached.closeReturnsToDock) return;
                event.accepted = false;
                detached.tuckRequested();
            }
        }
        Item {
            id: faceTray
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom }
            anchors.topMargin: detached.nameplateHeight
            clip: true
        }
        MediaDeckNameplateGrip {
            objectName: "px6DetachedNameplateGrip"
            moduleName: detached.moduleName
            attached: false
            rightClickTucks: detached.closeReturnsToDock && !detached.stagedDockMap
            visible: detached.bareChassis && width > 0 && height > 0
            x: detached.moveGrip.x
            y: detached.moveGrip.y
            width: detached.moveGrip.width
            height: detached.moveGrip.height
            onPressed: mouse => { if (mouse.button === Qt.LeftButton) detached.beginNativeMove(); }
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && rightClickTucks && !detached.nativeDockTracking)
                    detached.tuckRequested();
            }
            onExited: if (detached.moveTicket) detached.lostPointer = true
            onEntered: detached.notifyDockPointerReturn()
            onReleased: mouse => { if (mouse.button === Qt.LeftButton) detached.notifyDockPointerReturn(); }
        }
        Rectangle {
            visible: !detached.bareChassis
            height: detached.nameplateHeight
            anchors { left: parent.left; right: parent.right; top: parent.top }
            color: "#282130"
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.top: parent.top
                anchors.topMargin: 5
                text: detached.moduleName + " / DRAG TO MOVE"
                color: "#92ecfc"
                font.pixelSize: 11
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                text: "PORTS STAY ON THE DECK"
                color: "#e8bb8f"
                font.pixelSize: 10
            }
            MouseArea {
                anchors { left: parent.left; right: dockButton.left; top: parent.top; bottom: parent.bottom }
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.SizeAllCursor
                onPressed: (mouse) => {
                    if (!detached.startSystemMove())
                        console.warn("PX sidecar: compositor refused native move");
                }
            }
            Rectangle {
                id: dockButton
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 58
                color: dockMouse.containsMouse ? "#523148" : "#382942"
                Text { anchors.centerIn: parent; text: "DOCK"; color: "white"; font.pixelSize: 11 }
                MouseArea {
                    id: dockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: detached.dockRequested()
                }
            }
        }
    }
}
