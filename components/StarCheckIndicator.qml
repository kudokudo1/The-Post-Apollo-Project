import QtQuick
import "../widgets/CreationStationPickerIcons.js" as PickerIcons

// Canonical solar-core contour; hollow means false, solid means true.
// Presentation only, no input area or state mutation.
Canvas {
    id: root
    property bool checked: false
    property color uncheckedColor: Colors.white
    property color checkedColor: uncheckedColor
    property real outlineWidth: 1.4
    property color contrastColor: "transparent"
    property real contrastPadding: contrastColor.a>0?.6:0
    implicitWidth: 18
    implicitHeight: 18
    onCheckedChanged: requestPaint()
    onUncheckedColorChanged: requestPaint()
    onCheckedColorChanged: requestPaint()
    onOutlineWidthChanged: requestPaint()
    onContrastColorChanged: requestPaint()
    onContrastPaddingChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx=getContext("2d");
        ctx.reset();
        // Reserve a narrow contrasting edge only on bright action faces.
        // The actual hollow/fill face remains white in every state.
        const halo=contrastColor.a>0?Math.max(0,contrastPadding):0;
        const radius=Math.max(0,Math.min(width,height)/2-outlineWidth/2-1-Math.max(0,contrastPadding));
        if(radius<=0)return;
        PickerIcons.traceSolarStar(ctx,width/2,height/2,radius);
        ctx.lineWidth=outlineWidth;
        ctx.lineJoin="round";
        if(halo){ctx.strokeStyle=contrastColor;ctx.lineWidth=outlineWidth+2*halo;ctx.stroke();ctx.lineWidth=outlineWidth;}
        ctx.strokeStyle=checked?checkedColor:uncheckedColor;
        if(checked){ctx.fillStyle=checkedColor;ctx.fill();}
        ctx.stroke();
    }
}
