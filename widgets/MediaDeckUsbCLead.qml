import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckCordGeometry.js" as Cord

// A mechanical USB-C demonstration. No registration with the analog patchbay.
PanelWindow {
    id: lead
    required property var sourceScreen
    required property var ports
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
    readonly property point cordDirection: Qt.point(0,-1)
    readonly property var route: a.visible && b.visible
        ? Cord.solve(a.tail,cordDirection,b.tail,cordDirection) : null
    MediaDeckRubberLead {
        objectName: "mediaDeckDigitalRubberLead"
        z: -1
        readonly property var crop: Cord.bounds(lead.route, 5)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(lead.route,x,y)
        startScale: lead.scaleFactor; endScale: startScale
        heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
    }
    function port(key) { return ports.find(p=>p.key===key && p.visible) ?? null; }
    function nearest(seat, mate) {
        let best = null, range = 13;
        for (const p of ports) {
            if (!p.visible || p.key===mate) continue;
            const distance = Math.hypot(seat.x-p.seat.x,seat.y-p.seat.y);
            if (distance < range) { best = p; range = distance; }
        }
        return best;
    }
    Plug { id: a; objectName: "mediaDeckDigitalPlugA"; mate: b; socketKey: "px7"; isFirst: true }
    Plug { id: b; objectName: "mediaDeckDigitalPlugB"; mate: a }
    component Plug: MediaDeckJackPullArea {
        id: plug
        required property Item mate
        property bool isFirst: false
        property string socketKey: ""
        property bool parked: false
        property point parkedSeat
        property point startSeat
        property point movingSeat
        property var magnet: null
        readonly property var fitted: lead.port(socketKey)
        readonly property var initial: lead.port("px7") ?? lead.port("px6")
        readonly property point seat: pulled ? (magnet?.seat ?? movingSeat)
            : fitted?.seat ?? (parked ? parkedSeat : initial
                ? Qt.point(Math.min(lead.width-width,initial.seat.x + width*1.65),initial.seat.y-height*.65)
                : Qt.point(-1,-1))
        readonly property point tail: Qt.point(seat.x,seat.y-height)
        readonly property bool contacting: pulled ? !!magnet : !!fitted
        x: seat.x-width/2
        y: seat.y-height
        width: 27 * lead.scaleFactor
        height: 62 * lead.scaleFactor
        visible: !!initial && (socketKey === "" || !!fitted) && x>=0 && y>=0
        enabled: visible
        pickupAllowed: lead.captured===null
        pointerSpace: lead.contentItem
        Accessible.role: Accessible.Graphic
        Accessible.name: "Visual USB-C plug " + (isFirst ? "one" : "two")
        onPullArmed: { lead.captured=plug; startSeat=seat; movingSeat=seat; magnet=null; }
        onPullMoved: delta => {
            movingSeat=Qt.point(Math.max(width/2,Math.min(lead.width-width/2,startSeat.x+delta.x)),
                Math.max(height,Math.min(lead.height-4,startSeat.y+delta.y)));
            magnet=lead.nearest(movingSeat,mate.socketKey);
        }
        onPullEnded: (_position,dropped) => {
            if (lead.captured===plug) lead.captured=null;
            if (dropped) {
                socketKey=magnet?.key ?? "";
                parked=!socketKey;
                parkedSeat=movingSeat;
            }
            magnet=null;
        }
        MediaDeckUsbCPlugHousing {
            anchors.fill: parent
            scaleFactor: lead.scaleFactor
            pressed: plug.pressed
            hovered: plug.containsMouse
            contacting: plug.contacting
        }
    }
}
