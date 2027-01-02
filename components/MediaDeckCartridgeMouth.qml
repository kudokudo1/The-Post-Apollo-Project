import QtQuick
import QtQuick.Shapes
import "MediaDeckCartridgeGestures.js" as Cartridge

// PX-7's actual lower loading bed and rail plus their common gestures.
// Hosts retain receipt, staging, media fit, and replay authority.
Item {
    id: mouth
    property bool outwardUp: false
    property bool fusedLips: false
    property bool preview: false
    property bool exposeDarkOpening: false
    // Optional material inlay, independent of feed/receipt state. Existing
    // PX-7 and Optical mouths preserve their original uncolored trim.
    property color inlayInk: "transparent"
    property real sideClearance: 3
    property real openingInset: 1
    property real openingDepth: 4
    property real bedHeight: 9
    // PX-7 already sandwiches its moving cassette between the two
    // hardware planes; other hosts can keep both planes in this item.
    property Item bedParent: null
    property real bedZ: -1
    property string bedName: "mediaDeckCartridgeLoadingBed"
    property var actionReceipt: null
    property bool insertEnabled: false
    property int insertButton: Qt.MiddleButton
    property int alternateInsertButton: Qt.NoButton
    property bool ejectEnabled: false
    property bool cycleEnabled: false
    property string actionLabel: ""
    property real hitLeft: 0
    property real hitTop: 0
    property var actionHitMask: null
    property real hitWidth: width
    property real hitHeight: height
    signal actionRequested(var exact, int button)
    height: 9
    readonly property var profile: Cartridge.profile(bedHeight,openingDepth,openingInset,outwardUp)
    readonly property real chassisInset: profile.insideChassis
    readonly property real openingWidth: Math.max(0,width-2*sideClearance)
    readonly property real openingTop: profile.openingTop
    readonly property point mouthCenter: Qt.point(x+width/2,y+openingTop+openingDepth/2)

    Shape {
        id: bed
        objectName: mouth.bedName
        parent: mouth.bedParent ?? mouth
        visible: mouth.visible && !mouth.fusedLips
        x: (mouth.bedParent ? mouth.x : 0)-1
        y: (mouth.bedParent ? mouth.y : 0)+mouth.profile.bedY
        width: mouth.width+2
        height: mouth.bedHeight
        z: mouth.bedZ
        rotation: mouth.outwardUp ? 180 : 0
        ShapePath {
            strokeWidth: .65
            strokeColor: "#51465b"
            startX: 1; startY: 1.5
            PathLine { x: bed.width-1; y: 1.5 }
            PathLine { x: bed.width-.6; y: bed.height-3 }
            PathLine { x: bed.width-4; y: bed.height-.6 }
            PathLine { x: 4; y: bed.height-.6 }
            PathLine { x: .6; y: bed.height-3 }
            PathLine { x: 1; y: 1.5 }
            fillGradient: LinearGradient {
                x1: 0; y1: 2
                x2: 0; y2: bed.height
                GradientStop { position: 0; color: "#141019" }
                GradientStop { position: .7; color: "#3b3142" }
                GradientStop { position: 1; color: "#66546a" }
            }
        }
    }
    Shape {
        id: rail
        visible: !mouth.fusedLips
        anchors.fill: parent
        readonly property real unit: height/9
        objectName: "mediaDeckCartridgeLoadingRail"
        rotation: mouth.outwardUp ? 180 : 0
        ShapePath {
            strokeWidth: .7
            strokeColor: mouth.preview ? "#c36aa9" : "#6c5b70"
            startX: 3; startY: .5*rail.unit
            PathLine { x: rail.width-3; y: .5*rail.unit }
            PathLine { x: rail.width; y: 5*rail.unit }
            PathLine { x: rail.width-1.5; y: 8*rail.unit }
            PathLine { x: 1.5; y: 8*rail.unit }
            PathLine { x: 0; y: 5*rail.unit }
            PathLine { x: 3; y: .5*rail.unit }
            fillGradient: LinearGradient {
                x1: 0; y1: .5*rail.unit; x2: 0; y2: 8*rail.unit
                GradientStop { position: 0; color: "#342a3c" }
                GradientStop { position: .46; color: "#24202c" }
                GradientStop { position: 1; color: "#100d15" }
            }
        }
        ShapePath {
            strokeWidth: 1
            strokeColor: mouth.inlayInk.a > 0 ? mouth.inlayInk : "#95859b"
            fillColor: "transparent"
            startX: 3; startY: 1.1*rail.unit
            PathLine { x: rail.width-3; y: 1.1*rail.unit }
        }
    }
    // Opening geometry is the same throat used by the fit/gesture owner.
    // Render this optional dark aperture above the lower grazing highlight,
    // so an outward-up mouth reads as a slot rather than a white line.
    Rectangle {
        objectName: "mediaDeckCartridgeDarkOpening"
        visible: mouth.exposeDarkOpening && !mouth.fusedLips
        x:mouth.sideClearance
        y:mouth.openingTop+.35
        width:mouth.openingWidth
        height:Math.max(0,mouth.openingDepth-.7)
        radius:Math.min(1,height/2)
        color:mouth.preview ? "#34162d" : "#09070d"
        border.width:.35
        border.color:mouth.preview ? "#bb579f" : "#221925"
    }
    Item {
        id: trim
        parent: mouth.bedParent ?? mouth
        visible: mouth.visible && !mouth.fusedLips
        x: mouth.bedParent ? mouth.x : 0
        y: (mouth.bedParent ? mouth.y : 0) +
            (mouth.outwardUp ? mouth.height-5-height : 5)
        width: mouth.width
        height: 3
        z: mouth.bedZ+.01
        rotation: mouth.outwardUp ? 180 : 0
        Rectangle {
            x: mouth.sideClearance; width: Math.max(0,parent.width-2*mouth.sideClearance); height: 1
            color: mouth.preview ? "#bb579f" : "#100b15"
        }
        Rectangle {
            x: Math.round((parent.width-width)/2); width: Math.min(46,parent.width); height: 3; radius: 1
            color: "#0c090f"; border.color: "#5b505e"
        }
    }
    // The docked Optical case has no separate underbody behind its bay.
    // Carry both rounded lips on one dark housing, across the chassis seam.
    Loader {
        active: mouth.fusedLips
        width: mouth.width
        height: mouth.height + 3
        y: -1
        sourceComponent: Rectangle {
            objectName: "mediaDeckCartridgeFusedHousing"
            radius: 3
            color: "#130e19"
            border.width: 0.6
            border.color: "#57485e"
            component MoldedLip: Rectangle {
                x: 1
                width: Math.max(0,parent.width-2)
                height: 5
                radius: 2.5
                gradient: Gradient {
                    GradientStop { position: 0; color: "#514359" }
                    GradientStop { position: 0.52; color: "#322a3c" }
                    GradientStop { position: 1; color: "#211a29" }
                }
            }
            MoldedLip { y: 1 }
            MoldedLip { y: parent.height-height-1 }
            Rectangle {
                objectName: "mediaDeckCartridgeFusedOpening"
                x: mouth.sideClearance
                y: mouth.openingTop + 1 + (mouth.openingDepth-height)/2
                width: mouth.openingWidth
                height: 3
                radius: 1.5
                color: "#09070d"
                border.width: 0.5
                border.color: mouth.preview ? "#c36aa9" : "#64566c"
            }
        }
    }
    component SlotActionArea: MouseArea {
        property bool ejectOnly: false
        enabled: !!mouth.actionReceipt && (allowed.feed || allowed.eject || allowed.cycle)
        acceptedButtons: (allowed.feed ? (mouth.insertButton | mouth.alternateInsertButton) : Qt.NoButton)
            | (allowed.eject ? Qt.RightButton : Qt.NoButton)
            | (allowed.cycle ? Qt.LeftButton : Qt.NoButton)
        readonly property var buttons: ({feed:mouth.insertButton,feedAlternate:mouth.alternateInsertButton,eject:Qt.RightButton,cycle:Qt.LeftButton})
        readonly property var allowed: ({feed:!ejectOnly && mouth.insertEnabled,
            eject:mouth.ejectEnabled,cycle:!ejectOnly && mouth.cycleEnabled})
        property var heldAction: null
        property bool moved: false
        Accessible.role: Accessible.Button
        Accessible.ignored: ejectOnly
        Accessible.name: mouth.actionLabel
        Accessible.onPressAction: {
            if (mouth.actionReceipt && enabled)
                mouth.actionRequested(mouth.actionReceipt, mouth.insertEnabled ? mouth.insertButton
                    : mouth.ejectEnabled ? Qt.RightButton : Qt.LeftButton);
        }
        onPressed: mouse => {
            heldAction=Cartridge.press(mouth.actionReceipt,mouse.button,mouse.x,mouse.y,buttons,allowed);
            moved=false;
        }
        onPositionChanged: mouse => {
            if (pressed && Cartridge.exceedsDrag(heldAction,mouse.x,mouse.y)) moved=true;
        }
        onCanceled: heldAction=null
        onClicked: mouse => {
            const pressed=heldAction;
            heldAction=null;
            if (Cartridge.release(pressed,mouth.actionReceipt,mouse.button,buttons,allowed,
                    moved || Cartridge.exceedsDrag(pressed,mouse.x,mouse.y))) {
                mouth.actionRequested(pressed.receipt,mouse.button);
            }
        }
    }
    SlotActionArea {
        objectName: "mediaDeckCartridgeGestureTarget"
        x: mouth.hitLeft
        y: mouth.hitTop
        containmentMask: mouth.actionHitMask
        width: mouth.hitWidth
        height: mouth.hitHeight
    }
    // Eject from either the visible media or any part of the fixed rail.
    // The wider rail does not acquire feed/cycle or any empty-slot action.
    SlotActionArea {
        objectName: "mediaDeckCartridgeRailEject"
        width: mouth.width
        height: mouth.height
        ejectOnly: true
        z: 1
    }
}
