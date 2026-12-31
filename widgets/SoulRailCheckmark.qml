import QtQuick

// Same physical line-weight family as the snap instrument (1.3px) and
// SoulDrawingToolIcon (~1.55px at 20px). No font fallback or second face.
Canvas {
    id:glyph
    property color ink:"white"
    property bool checked:false
    readonly property real lineWeight:Math.max(1.3,Math.min(2.2,width*.095))
    enabled:false
    onCheckedChanged:requestPaint()
    onInkChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onAvailableChanged:if(available)requestPaint()
    onPaint:{
        const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
        if(!checked||width<=0||height<=0)return;
        c.strokeStyle=ink;c.lineWidth=lineWeight;c.lineCap="butt";c.lineJoin="miter";
        c.beginPath();c.moveTo(width*.14,height*.52);c.lineTo(width*.39,height*.77);
        c.lineTo(width*.88,height*.23);c.stroke();
    }
}
