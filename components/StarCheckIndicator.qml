import QtQuick
import "../widgets/CreationStationPickerIcons.js" as PickerIcons

// Canonical solar-core contour; hollow means false, solid means true.
// Presentation only, no input area or state mutation.
Canvas {
    id: root
    property bool checked: false
    property color uncheckedColor: Colors.cyan
    property color checkedColor: uncheckedColor
    property real outlineWidth: 1.4
    implicitWidth: 18
    implicitHeight: 18
    onCheckedChanged: requestPaint()
    onUncheckedColorChanged: requestPaint()
    onCheckedColorChanged: requestPaint()
    onOutlineWidthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx=getContext("2d");
        ctx.reset();
        const radius=Math.max(0,Math.min(width,height)/2-outlineWidth/2-1);
        if(radius<=0)return;
        PickerIcons.traceSolarStar(ctx,width/2,height/2,radius);
        ctx.lineWidth=outlineWidth;
        ctx.lineJoin="round";
        ctx.strokeStyle=checked?checkedColor:uncheckedColor;
        if(checked){ctx.fillStyle=checkedColor;ctx.fill();}
        ctx.stroke();
    }
}
