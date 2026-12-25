import QtQuick

// Curved row outline projected from the actual sampled sphere perimeter,
// expressed in the real QML tangent item's local (input) coordinate system.
Canvas {
    id: paint
    required property var surfaceTransform
    required property color fillInk
    required property color borderInk
    anchors.fill:parent
    readonly property real padding: {
        const b=surfaceTransform.frame?.bounds;
        return b ? Math.ceil(Math.max(4,-b.x,-b.y,b.x+b.width-parent.width,b.y+b.height-parent.height))+2 : 4;
    }
    anchors.margins:-padding
    onPaddingChanged:requestPaint()
    visible:surfaceTransform.projected
    readonly property var outline:surfaceTransform.frame?.outline ?? []
    onOutlineChanged:requestPaint()
    onFillInkChanged:requestPaint()
    onBorderInkChanged:requestPaint()
    onAvailableChanged:if(available)requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        const c=getContext("2d");c.reset();
        if(outline.length<3)return;
        c.beginPath();c.moveTo(outline[0].x+padding,outline[0].y+padding);
        for(let i=1;i<outline.length;i++)c.lineTo(outline[i].x+padding,outline[i].y+padding);
        c.closePath();c.fillStyle=fillInk;c.fill();
        c.strokeStyle=borderInk;c.lineWidth=.7;c.stroke();
    }
}
