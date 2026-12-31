import QtQuick

// Canonical checkbox-only four-point contour: hollow false, solid true.
// Keep the solar picker and Favorite/scrollbar artwork independent.
// Presentation only, no input area or state mutation.
Canvas {
    id: root
    property bool checked: false
    property color uncheckedColor: Colors.white
    property color checkedColor: Colors.magenta
    property real outlineWidth: 1.4
    // Geometry inset only: the star has no separate black edge or backing.
    property real edgePadding: 0
    implicitWidth: 18
    implicitHeight: 18
    onCheckedChanged: requestPaint()
    onUncheckedColorChanged: requestPaint()
    onCheckedColorChanged: requestPaint()
    onOutlineWidthChanged: requestPaint()
    onEdgePaddingChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    function traceStar(ctx, radius) {
        const x=width/2, y=height/2, valley=radius*.265;
        ctx.beginPath();
        ctx.moveTo(x,y-radius);
        ctx.lineTo(x+valley,y-valley);
        ctx.lineTo(x+radius,y);
        ctx.lineTo(x+valley,y+valley);
        ctx.lineTo(x,y+radius);
        ctx.lineTo(x-valley,y+valley);
        ctx.lineTo(x-radius,y);
        ctx.lineTo(x-valley,y-valley);
        ctx.closePath();
    }
    onPaint: {
        const ctx=getContext("2d");
        ctx.reset();
        const radius=Math.max(0,Math.min(width,height)/2-1-Math.max(0,edgePadding));
        if(radius<=0)return;
        // Fill the exact pointed silhouette rather than rounding its tips
        // with a thick stroke. A scaled cutout forms the hollow face.
        traceStar(ctx,radius);
        ctx.fillStyle=checked?checkedColor:uncheckedColor;
        ctx.fill();
        if(!checked){
            const inner=Math.max(0,radius-2*outlineWidth);
            if(inner>0){
                ctx.globalCompositeOperation="destination-out";
                traceStar(ctx,inner);ctx.fillStyle="black";ctx.fill();
                ctx.globalCompositeOperation="source-over";
            }
        }
    }
}
