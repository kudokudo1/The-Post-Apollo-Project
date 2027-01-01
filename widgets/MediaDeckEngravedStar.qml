import QtQuick
import "../components/MediaDeckCelestialStar.js" as CelestialStar

// Same sharply recessed upper wall, reflected lower lip and translucent
// colored floor as CredenzaEngravedText. The existing authored four-point
// path is kept exactly; this brand mark has no emission or input semantics.
Canvas {
    id: cut
    required property color ink
    required property color recess
    required property color highlight
    property bool luminousCut: false
    readonly property real radius: Math.max(0, Math.min(width,height)/2-.5)
    readonly property real wallOffset: Math.min(.5,radius*.12)
    readonly property color upperWall: Qt.darker(recess,1.30)
    readonly property real faceStrength: luminousCut ? .58 : .48
    readonly property real innerStrength: luminousCut ? .50 : .32
    clip:true
    antialiasing:true
    onInkChanged:requestPaint()
    onRecessChanged:requestPaint()
    onHighlightChanged:requestPaint()
    onLuminousCutChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onAvailableChanged:if(available)requestPaint()
    onPaint:{
        const ctx=getContext("2d");
        ctx.reset();
        if(radius<=0)return;
        const x=width/2,y=height/2;
        ctx.globalAlpha=.62;
        CelestialStar.fill(ctx,x,y+wallOffset,radius,highlight);
        ctx.globalAlpha=1;
        CelestialStar.fill(ctx,x,y-wallOffset,radius,upperWall);
        ctx.globalAlpha=faceStrength;
        CelestialStar.fill(ctx,x,y,radius,ink);
        // Light inside the lower wall, never beyond the authored silhouette.
        ctx.save();ctx.beginPath();ctx.rect(0,y,width,height-y);ctx.clip();
        ctx.globalAlpha=innerStrength;
        CelestialStar.fill(ctx,x,y,radius,ink);
        ctx.restore();ctx.globalAlpha=1;
    }
}
