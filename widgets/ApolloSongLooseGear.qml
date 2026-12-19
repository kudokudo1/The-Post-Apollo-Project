import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckCordGeometry.js" as Cord

// Transparent desktop overlay scoped to one piece. Only its detachable heads
// receive events. No service or socket reservation is created by spawning.
PanelWindow {
    id: gear
    required property var unit
    screen: unit.screen
    visible: !!screen
    anchors { top: true; left: true; right: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    property Item captured: null
    property string channelMode: unit.channelMode ?? "stereo"
    readonly property bool hasCord: unit.length === 2
    readonly property bool digital: unit.head === "digital"
    readonly property var route: hasCord ? Cord.solve(first.tail, Qt.point(0,1), second.tail, Qt.point(0,1)) : null
    mask: Region {
        HitRegion { head: first }
        HitRegion { head: second }
        Region {
            readonly property rect hit: modeSwitch.pointerBounds
            x: Math.floor(hit.x); y: Math.floor(hit.y)
            width: Math.ceil(hit.width); height: Math.ceil(hit.height)
            intersection: Intersection.Combine
        }
    }
    component HitRegion: Region {
        required property Item head
        x: Math.floor(head.x); y: Math.floor(head.y)
        width: head.visible ? Math.ceil(head.width) : 0
        height: head.visible ? Math.ceil(head.height) : 0
        intersection: Intersection.Combine
    }
    MediaDeckRubberLead {
        z: -1
        readonly property var crop: Cord.bounds(gear.route, 6)
        x:crop.x; y:crop.y; width:crop.width; height:crop.height
        run: Cord.svg(gear.route,x,y)
        startScale: .8; endScale: .8
        heldEnd: first.pulled ? 1 : second.pulled ? -1 : 0
    }
    MediaDeckInlineMode {
        id: modeSwitch
        objectName: gear.unit.id + "-mode"
        route: gear.route
        exposed: gear.unit.type === "analog" && !gear.captured
        outputSize: Qt.size(gear.width, gear.height)
        channelMode: gear.channelMode
        onSwitchRequested: mode => gear.channelMode = mode
    }
    Head { id: first; objectName: gear.unit.id + "-a"; startingX: gear.unit.position.x }
    Head {
        id: second
        objectName: gear.unit.id + "-b"
        startingX: gear.unit.position.x + 60
        visible: gear.hasCord
    }
    component Head: MediaDeckJackPullArea {
        id: grip
        required property real startingX
        x: startingX; y: gear.unit.position.y
        width: gear.unit.head === "speaker" ? 38 : gear.digital ? 22 : 24
        height: gear.digital ? 50 : gear.unit.head === "speaker" ? 56 : 51
        readonly property point tail: Qt.point(x + width/2, y + height - 3)
        property point before
        enabled: visible
        pickupAllowed: gear.captured === null
        pointerSpace: gear.contentItem
        Accessible.name: gear.unit.label + " loose " + (gear.hasCord ? "plug" : "module") + " (visual only)"
        onPullArmed: { gear.captured = grip; before = Qt.point(x,y); }
        onPullMoved: delta => {
            x = Math.max(0, Math.min(gear.width - width, before.x + delta.x));
            y = Math.max(0, Math.min(gear.height - height, before.y + delta.y));
        }
        onPullEnded: { if (gear.captured === grip) gear.captured = null; }
        MediaDeckJackContactPin { anchors.horizontalCenter: parent.horizontalCenter; visible: !gear.digital }
        MediaDeckJackBarrel {
            anchors.fill: parent; anchors.topMargin: 13
            visible: gear.unit.head === "analog"
        }
        MediaDeckDetachableSpeakerHousing {
            anchors.fill: parent; anchors.topMargin: 13
            visible: gear.unit.head === "speaker"
        }
        MediaDeckDetachableMicHousing {
            anchors.fill: parent; anchors.topMargin: 13
            held: grip.pressed
            visible: gear.unit.head === "microphone"
        }
        MediaDeckUsbCPlugHousing {
            anchors.fill: parent
            rotation: 180
            visible: gear.digital
            pressed: grip.pressed
            hovered: grip.containsMouse
        }
        MediaDeckJackAccent {
            anchors.fill: parent; anchors.topMargin: 13
            pressedPaint: true
            visible: grip.pressed && gear.unit.head === "analog"
        }
    }
}
