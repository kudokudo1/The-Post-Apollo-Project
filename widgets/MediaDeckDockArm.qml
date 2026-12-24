import QtQuick
import "MediaDeckConnectedRail.js" as Rail
import "MediaDeckElevationLighting.js" as ElevationLighting

// Passive paired/docked guide art. Endpoint coordinates are in the mount
// owner's content layer; this item never owns a drag, overlap mask or route.
Item {
    id: arm
    required property point dockPoint
    required property point modulePoint
    property bool horizontal: false
    property bool companion: false
    property real thickness: 20
    property real gap: 0
    property int seatOverlap: 4
    property int mainSpan: 7
    property int smallSpan: 3
    property int smallInnerSpan: 1
    property int rodGap: 3
    property real extension: 0
    property var dragOwner: null
    readonly property bool draggable: visible && !!dragOwner && dragOwner.enabled
    readonly property var dragSegments: draggable ? Rail.exposedSegments(dockPoint,modulePoint,
        horizontal?thickness:groupWidth,horizontal,seatOverlap) : []
    readonly property real groupWidth: mainSpan + rodGap + smallSpan
    readonly property point leftPoint: dockPoint.x <= modulePoint.x ? dockPoint : modulePoint
    readonly property point rightPoint: dockPoint.x <= modulePoint.x ? modulePoint : dockPoint
    readonly property var vertical: Rail.frame(modulePoint.x - dockPoint.x,
        Math.max(0, modulePoint.y - dockPoint.y))
    readonly property real armExtension: extension + vertical.addedLength
    x: horizontal ? leftPoint.x : dockPoint.x - groupWidth / 2
    y: horizontal ? leftPoint.y : dockPoint.y
    width: horizontal ? Math.hypot(rightPoint.x-leftPoint.x, rightPoint.y-leftPoint.y) : groupWidth
    height: horizontal ? thickness : vertical.length
    transform: Rotation {
        origin.x: arm.horizontal ? 0 : arm.groupWidth / 2
        angle: arm.horizontal ? Math.atan2(arm.rightPoint.y-arm.leftPoint.y,
            arm.rightPoint.x-arm.leftPoint.x) * 180 / Math.PI : arm.vertical.angle
    }
    MediaDeckElevationShadow {
        objectName: "mediaDeckDockArmElevationCast"
        readonly property int pad: 4
        x: -pad; y: -pad
        width: arm.width + 2 * pad
        height: arm.height + 2 * pad
        body: Qt.rect(pad, pad, arm.width, arm.height)
        elevation: ElevationLighting.elevation(arm.horizontal ? arm.gap : arm.armExtension, false) * .45
    }
    MouseArea {
        objectName: arm.objectName+"Grip"
        z:5
        x:arm.horizontal?arm.seatOverlap:0
        y:arm.horizontal?0:arm.seatOverlap
        width:arm.horizontal?Math.max(0,arm.width-2*arm.seatOverlap):arm.width
        height:arm.horizontal?arm.height:Math.max(0,arm.height-2*arm.seatOverlap)
        enabled:arm.draggable && width>0 && height>0
        hoverEnabled:enabled; preventStealing:true
        cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
        property bool ownsGesture:false
        onPressed:mouse=>{
            ownsGesture=arm.dragOwner.beginAt(mapToItem(null,mouse.x,mouse.y));
            if(!ownsGesture)mouse.accepted=false;
        }
        onPositionChanged:mouse=>{if(ownsGesture&&pressed)arm.dragOwner.updateAt(mapToItem(null,mouse.x,mouse.y));}
        onReleased:mouse=>{if(ownsGesture)arm.dragOwner.finishAt(mapToItem(null,mouse.x,mouse.y));ownsGesture=false;}
        onCanceled:{if(ownsGesture)arm.dragOwner.cancelDrag();ownsGesture=false;}
    }
    readonly property real seatShadowAlpha: 1 - .28 * ElevationLighting.elevation(
        horizontal ? gap : armExtension, false)

    component KeyboardGuide: Rectangle {
        property bool companion: false
        radius: companion ? 2 : 3
        border.color: "#42354e"
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#9e91a8" }
            GradientStop { position: .28; color: "#685c76" }
            GradientStop { position: .70; color: "#3e334d" }
            GradientStop { position: 1; color: "#21172c" }
        }
        Rectangle {
            anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: parent.companion ? 1 : 2; color: "#231830"; opacity: .8
        }
    }
        KeyboardGuide {
            visible: !arm.horizontal
            width: arm.mainSpan
            height: Math.max(0,arm.height-arm.armExtension)
        }
        KeyboardGuide {
            visible: !arm.horizontal
            companion: true
            x: arm.mainSpan + arm.rodGap
            width: arm.smallSpan
            height: Math.max(0,arm.height-arm.armExtension)
        }
        KeyboardGuide {
            visible: !arm.horizontal && arm.armExtension > 0
            x: 1
            y: Math.max(0,arm.height-arm.armExtension-5)
            width: Math.max(1,arm.mainSpan-2)
            height: arm.height-y
        }
        KeyboardGuide {
            visible: !arm.horizontal && arm.armExtension > 0
            companion: true
            x: arm.mainSpan + arm.rodGap + 1
            y: Math.max(0,arm.height-arm.armExtension-5)
            width: Math.max(1,Math.min(arm.smallSpan - 1,arm.smallInnerSpan))
            height: arm.height-y
        }
            Rectangle {
                anchors.fill: parent
                visible: arm.horizontal
                radius: 2
                border.color: "#42354e"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#9e91a8" }
                    GradientStop { position: 0.28; color: "#685c76" }
                    GradientStop { position: 0.70; color: "#3e334d" }
                    GradientStop { position: 1; color: "#21172c" }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                    height: arm.companion ? 1 : 2
                    color: "#231830"
                    opacity: 0.8
                }
                // Both shells occlude the guides, but leave a lit piece of
                // brushed metal in the gap. The right-hand cast reaches
                // farther onto it, opposite the deck's upper-right light.
                Rectangle {
                    objectName: "mediaDeckSlideLinkLeftSeatShadow"
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    anchors.topMargin: 1
                    anchors.bottomMargin: 1
                    opacity: arm.seatShadowAlpha
                    width: arm.seatOverlap + Math.min(7, arm.gap * 0.32)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#dc16051f" }
                        GradientStop { position: 0.42; color: "#aa16051f" }
                        GradientStop { position: 1; color: "#0016051f" }
                    }
                }
                Rectangle {
                    objectName: "mediaDeckSlideLinkRightSeatShadow"
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                    anchors.topMargin: 1
                    anchors.bottomMargin: 1
                    opacity: arm.seatShadowAlpha
                    width: arm.seatOverlap + Math.min(11, arm.gap * 0.43)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#0016051f" }
                        GradientStop { position: 0.63; color: "#b816051f" }
                        GradientStop { position: 1; color: "#ee16051f" }
                    }
                }
            }
}
