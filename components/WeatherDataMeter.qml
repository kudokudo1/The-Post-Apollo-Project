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
    property string fillObjectName: ""
    readonly property real normalizedFraction: Number.isFinite(fraction) ? Math.max(0,Math.min(1,fraction)) : 0
    readonly property int inset: height>=9 ? 3 : 2
    readonly property real interiorWidth: Math.max(0,width-inset*2)
    readonly property real interiorHeight: Math.max(0,height-inset*2)
    readonly property alias fillItem: fill

    color: "transparent"
    border.width: 1
    border.color: borderColor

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
