import QtQuick

// Read-only normalized observation meter. The border and inner colored track
// are separate, so the gap stays transparent even at 100% fill. Small
// instruments retain at least one pixel of gap beyond their 1px border.
Rectangle {
    id: meter
    property real fraction: 0
    property color fillColor: Colors.orange
    property color borderColor: Colors.cyan
    property color trackColor: "transparent"
    property color glowColor: "transparent"
    property bool fillHashGlow:false
    property string fillObjectName: ""
    readonly property real normalizedFraction: Number.isFinite(fraction) ? Math.max(0,Math.min(1,fraction)) : 0
    readonly property int inset: height>=9 ? 3 : 2
    readonly property real interiorWidth: Math.max(0,width-inset*2)
    readonly property real interiorHeight: Math.max(0,height-inset*2)
    readonly property alias fillItem: fill

    color: "transparent"
    border.width: 1
    border.color: borderColor

    // Optional semantic halo outside the frame only. Never tint the
    // transparent inset or the exact measured fill. Geometry-only strokes
    // are also visible in the software renderer.
    Item {
        objectName: "weatherDataMeterGlow"
        visible: meter.glowColor.a>0 && meter.visible
        anchors.fill: parent
        z: -2
        Repeater {
            model: meter.glowColor.a>0?[0.20,0.10]:[]
            delegate: Item {
                required property int index
                required property real modelData
                anchors.fill: parent
                readonly property int distance: index+1
                Rectangle{x:-parent.distance;y:-parent.distance;width:parent.width+2*parent.distance;height:1;color:meter.glowColor;opacity:parent.modelData}
                Rectangle{x:-parent.distance;y:parent.height+parent.distance-1;width:parent.width+2*parent.distance;height:1;color:meter.glowColor;opacity:parent.modelData}
                Rectangle{x:-parent.distance;y:0;width:1;height:parent.height;color:meter.glowColor;opacity:parent.modelData}
                Rectangle{x:parent.width+parent.distance-1;y:0;width:1;height:parent.height;color:meter.glowColor;opacity:parent.modelData}
            }
        }
    }
    // A fill-only hash is clipped to the interior; the surrounding inset
    // remains transparent and no halo appears for a zero reading.
    Item {
        x:meter.inset;y:meter.inset;width:meter.interiorWidth;height:meter.interiorHeight;clip:true;z:-.5
        Loader{
            width:fill.width;height:fill.height
            active:meter.fillHashGlow && meter.visible && fill.width>0 && fill.height>0 && GraphicsInfo.api!==GraphicsInfo.Software
            sourceComponent:ArtworkHashGlow { safeSource:fill }
        }
    }
    Rectangle {
        id: fill
        objectName: meter.fillObjectName
        x: meter.inset
        y: meter.inset
        width: meter.interiorWidth*meter.normalizedFraction
        height: meter.interiorHeight
        color: meter.fillColor
    }
    Rectangle {
        z: -1
        x: meter.inset
        y: meter.inset
        width: meter.interiorWidth
        height: meter.interiorHeight
        color: meter.trackColor
    }
}
