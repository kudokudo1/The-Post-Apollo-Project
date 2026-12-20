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
    property rect moveGrip: Qt.rect(0, 0, 0, 0)
    property rect dockSeat: Qt.rect(0, 0, 0, 0)
    readonly property int nameplateHeight: bareChassis ? 0 : 40
    readonly property bool canTrackNativeDock: bareChassis && visible && !!Quickshell.env("SWAYSOCK")
        && !!screen?.name && dockSeat.width > 0 && dockSeat.height > 0
    readonly property bool nativeDockTracking: moveTicket !== null && !returned
    property var observedNativeBody: null
    property var nativeBodyFromWitness: witness => witness
    property var moveTicket: null
    property bool lostPointer: false
    property bool returned: false
    property int witnessId: 0
    property int gestureSerial: 0
    function cancelTracking() {
        moveTicket = null;
        returned = false;
        lostPointer = false;
        witnessId = 0;
        observedNativeBody = null;
        dockDeadline.stop();
    }
    onVisibleChanged: if (!visible) cancelTracking()
    onDockSeatChanged: if (moveTicket) cancelTracking()
    onScreenChanged: if (moveTicket) cancelTracking()
    function beginNativeMove() {
        cancelTracking();
        if (canTrackNativeDock) {
            moveTicket = {serial: ++gestureSerial, output: screen.name, seat: dockSeat};
            dockDeadline.restart();
        }
        if (!startSystemMove()) {
            cancelTracking();
            console.warn("PX-6: compositor refused native move");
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
        compositorGeometry.sample = {ticket: moveTicket.serial, afterReturn: returned};
        compositorGeometry.exec(["swaymsg", "-r", "-t", "get_tree"]);
    }
    function acceptNativeBody(request, body) {
        if (!moveTicket || request?.ticket !== moveTicket.serial) return;
        if (body && body.output === moveTicket.output) {
            observedNativeBody = body;
            const distance = Math.max(Math.abs(body.x - moveTicket.seat.x),
                                      Math.abs(body.y - moveTicket.seat.y));
            if (!request.afterReturn && !returned && distance >= 30 && !witnessId)
                witnessId = body.id;
            if (request.afterReturn) {
                const dock = witnessId === body.id && distance <= 15;
                cancelTracking();
                if (dock) dockRequested();
                return;
            }
        } else if (request.afterReturn) {
            cancelTracking();
            return;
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
            detached.acceptNativeBody(sample, witness ? detached.nativeBodyFromWitness(witness) : null);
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
        anchors.fill: parent
        readonly property var nativeWindow: Window.window
        function removeNativeChrome() {
            if (detached.bareChassis && nativeWindow
                    && !(nativeWindow.flags & Qt.FramelessWindowHint))
                nativeWindow.flags = nativeWindow.flags | Qt.FramelessWindowHint;
        }
        onNativeWindowChanged: removeNativeChrome()
        Component.onCompleted: removeNativeChrome()
        Item {
            id: faceTray
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom }
            anchors.topMargin: detached.nameplateHeight
            clip: true
        }
        MouseArea {
            objectName: "px6DetachedNameplateGrip"
            visible: detached.bareChassis && width > 0 && height > 0
            x: detached.moveGrip.x
            y: detached.moveGrip.y
            width: detached.moveGrip.width
            height: detached.moveGrip.height
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: Qt.SizeAllCursor
            Accessible.name: "Move detached PX-6"
            onPressed: detached.beginNativeMove()
            onExited: if (detached.moveTicket) detached.lostPointer = true
            onEntered: detached.notifyDockPointerReturn()
            onReleased: detached.notifyDockPointerReturn()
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
