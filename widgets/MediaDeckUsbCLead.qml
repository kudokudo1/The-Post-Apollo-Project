import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckCordGeometry.js" as Cord

// A mechanical USB-C demonstration. No registration with the analog patchbay.
PanelWindow {
    id: lead
    required property var sourceScreen
    required property string cordId
    property var registry: null
    property string initialSocket: ""
    property var initialA: null
    property var initialB: null
    Component.onCompleted: if (initialSocket) registry?.reserveStock(initialSocket, a.headId, "usb-c")
    Component.onDestruction: {
        registry?.release(cordId + ":a"); registry?.release(cordId + ":b");
        if (registry?.activeHead === cordId + ":a" || registry?.activeHead === cordId + ":b")
            registry.activeHead = "";
    }
    required property real hardwareScale
    readonly property real scaleFactor: Math.max(.6, hardwareScale)
    property Item captured: null
    screen: sourceScreen
    visible: !!sourceScreen && (a.visible || b.visible)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        HeadRegion { head: a }
        HeadRegion { head: b }
    }
    component HeadRegion: Region {
        required property Item head
        x: Math.floor(head.x)
        y: Math.floor(head.y)
        width: head.visible ? Math.ceil(head.width) : 0
        height: head.visible ? Math.ceil(head.height) : 0
        intersection: Intersection.Combine
    }
    MediaDeckVisualPatchRegistry { id: steering }
    // A covered socket hides its head, not the attached cable or its claim.
    readonly property var route: (a.visible || b.visible) && a.cordEnd && b.cordEnd
        ? Cord.solve(a.cordEnd.point,a.cordEnd.axis,b.cordEnd.point,b.cordEnd.axis) : null
    MediaDeckRubberLead {
        objectName: "mediaDeckDigitalRubberLead"
        z: -1
        readonly property var crop: Cord.bounds(lead.route, 5)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(lead.route,x,y)
        startScale: lead.scaleFactor; endScale: startScale
        heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
    }
    Plug { id: a; objectName: lead.initialSocket ? "mediaDeckDigitalPlugA" : headId
        socketKey: lead.initialSocket; isFirst: true; looseHome: lead.initialA }
    Plug { id: b; objectName: lead.initialSocket ? "mediaDeckDigitalPlugB" : headId
        looseHome: lead.initialB }
    component Plug: MediaDeckJackPullArea {
        id: plug
        z: pressed || pulled ? 3 : 0
        readonly property string headId: lead.cordId + (isFirst ? ":a" : ":b")
        property var looseHome: null
        property bool isFirst: false
        property string socketKey: ""
        property bool parked: false
        property point parkedSeat
        property real parkedAngle: 0
        property var lastCoveredEnd: null
        readonly property bool hasClaim: !!socketKey && lead.registry?.claims?.[socketKey] === headId
        function rememberFitted() {
            if (!fitted || pulled) return;
            lastCoveredEnd = {key:socketKey, screen:lead.sourceScreen,
                point:Qt.point(fitted.seat.x, Math.max(2, fitted.seat.y - 2)),
                axis:Qt.point(0,-1)};
        }
        onFittedChanged: rememberFitted()
        Component.onCompleted: { rememberFitted(); rememberLooseHome(); }
        readonly property var cordEnd: visible ? {point:tail, axis}
            : hasClaim && lastCoveredEnd?.key === socketKey && lastCoveredEnd.screen === lead.sourceScreen
                ? lastCoveredEnd : null
        property point startSeat
        property point movingSeat
        property var magnet: null
        property var approach: null
        readonly property var fitted: lead.registry?.seated(socketKey, "usb-c", headId) ?? null
        readonly property var initial: lead.registry?.rows.find(row => row.visible && row.kind === "usb-c") ?? null
        property var savedLooseHome: null
        function rememberLooseHome() {
            if (!looseHome && !savedLooseHome && initial && !socketKey)
                savedLooseHome = Qt.point(Math.min(lead.width - 27*lead.scaleFactor,
                    initial.seat.x + 45*lead.scaleFactor), initial.seat.y - 40*lead.scaleFactor);
        }
        onInitialChanged: rememberLooseHome()
        readonly property point seat: pulled ? (magnet?.seat ?? movingSeat)
            : fitted?.seat ?? (parked ? parkedSeat : looseHome ?? savedLooseHome ?? (initial
                ? Qt.point(Math.min(lead.width-width,initial.seat.x + width*1.65),initial.seat.y-height*.65)
                : Qt.point(-1,-1)))
        property var motion: null
        property real freeAim: 0
        readonly property real wantedAngle: pulled ? (approach ? 0 : freeAim)
            : !fitted && parked ? parkedAngle : 0
        property real drawAngle: wantedAngle
        Behavior on drawAngle { RotationAnimation { duration: 85; direction: RotationAnimation.Shortest } }
        readonly property point axis: Qt.point(Math.sin(drawAngle * Math.PI / 180),
            -Math.cos(drawAngle * Math.PI / 180))
        // Join a few painted pixels inside the overmold; rotating head and
        // rope use one transformed tip/axis instead of disconnected offsets.
        readonly property real reliefJoin: height - 3 * lead.scaleFactor
        readonly property point tail: Qt.point(seat.x + axis.x * reliefJoin, seat.y + axis.y * reliefJoin)
        readonly property bool contacting: pulled ? !!magnet : !!fitted
        x: seat.x-width/2
        y: seat.y-height
        width: 27 * lead.scaleFactor
        height: 62 * lead.scaleFactor
        visible: (pickedOrPaintable && (!socketKey || !!fitted || pulled))
        readonly property bool pickedOrPaintable: pulled || (parked || !!looseHome || !!savedLooseHome || !!initial)
            && x+width>0 && x<lead.width && y+height>0 && y<lead.height
        enabled: visible
        pickupAllowed: lead.captured===null && !lead.registry?.activeHead
        pointerSpace: lead.contentItem
        Accessible.role: Accessible.Graphic
        Accessible.name: "Visual USB-C plug " + (isFirst ? "one" : "two")
        onPullArmed: {
            lead.captured=plug;
            if (lead.registry) lead.registry.activeHead = headId;
            startSeat=seat; movingSeat=seat; magnet=null; approach=null;
            motion=steering.startingMotion(90);
            freeAim=0;
        }
        onPullMoved: delta => {
            movingSeat=Qt.point(Math.max(width/2,Math.min(lead.width-width/2,startSeat.x+delta.x)),
                Math.max(height,Math.min(lead.height-4,startSeat.y+delta.y)));
            motion=steering.followMotion(motion, delta);
            freeAim=motion.angle - 90;
            approach=lead.registry?.nearest(movingSeat,"usb-c",headId,26) ?? null;
            magnet=lead.registry?.nearest(movingSeat,"usb-c",headId) ?? null;
        }
        onPullEnded: (_position,dropped) => {
            const releaseAngle = drawAngle;
            const releaseSeat = magnet?.seat ?? movingSeat;
            if (lead.captured===plug) lead.captured=null;
            if (lead.registry?.activeHead === headId) lead.registry.activeHead = "";
            if (dropped) {
                socketKey=lead.registry?.commit(magnet?.key ?? "", "usb-c", headId) ?? "";
                parked=!socketKey;
                parkedSeat=releaseSeat;
                parkedAngle=releaseAngle;
                rememberFitted();
            }
            magnet=null; approach=null;
        }
        MediaDeckUsbCPlugHousing {
            anchors.fill: parent
            transform: Rotation { origin.x: plug.width / 2; origin.y: plug.height; angle: plug.drawAngle }
            scaleFactor: lead.scaleFactor
            pressed: plug.pressed
            hovered: plug.containsMouse
            contacting: plug.contacting
        }
    }
}
