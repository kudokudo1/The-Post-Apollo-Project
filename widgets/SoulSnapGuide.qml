import QtQuick
import "../components"
import "SoulSnapGeometry.js" as Snap
import "CreationStationPickerIcons.js" as PickerIcons

// View-only guide layer, bounded to the visible canvas intersection.
Canvas{
    id:root
    objectName:"soulSnapGuide"
    required property var spec
    required property real documentWidth
    required property real documentHeight
    required property real zoom
    required property real offsetX
    required property real offsetY
    required property bool calibrating
    readonly property color anchorInk:Colors.magenta
    readonly property real anchorRadius:4
    renderTarget:Canvas.Image;enabled:false
    onSpecChanged:requestPaint();onDocumentWidthChanged:requestPaint();onDocumentHeightChanged:requestPaint()
    onZoomChanged:requestPaint();onOffsetXChanged:requestPaint();onOffsetYChanged:requestPaint();onCalibratingChanged:requestPaint()
    onWidthChanged:requestPaint();onHeightChanged:requestPaint();onVisibleChanged:if(visible)requestPaint()
    onPaint:{
        const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
        if(!visible||!spec||width<=0||height<=0||zoom<=0)return;
        const segments=Snap.guideSegments(spec,documentWidth,documentHeight,[offsetX/zoom,offsetY/zoom,(offsetX+width)/zoom,(offsetY+height)/zoom],zoom);
        c.lineWidth=1;c.strokeStyle=calibrating?"rgba(237,152,26,.85)":"rgba(82,224,239,.58)";c.beginPath();
        for(const segment of segments){
            c.moveTo(segment[0][0]*zoom-offsetX,segment[0][1]*zoom-offsetY);
            c.lineTo(segment[1][0]*zoom-offsetX,segment[1][1]*zoom-offsetY);
        }
        c.stroke();
        const vp=spec.mode===6?Snap.vanishingIntersection(spec.points,documentWidth,documentHeight):null;
        if(vp){const x=vp[0]*zoom-offsetX,y=vp[1]*zoom-offsetY;if(x>=-5&&y>=-5&&x<=width+5&&y<=height+5){c.beginPath();c.arc(x,y,4,0,Math.PI*2);c.stroke();}}
        for(const p of Snap.anchorPoints(spec)){
            const x=p[0]*documentWidth*zoom-offsetX,y=p[1]*documentHeight*zoom-offsetY;
            if(x<-anchorRadius||y<-anchorRadius||x>width+anchorRadius||y>height+anchorRadius)continue;
            PickerIcons.fillSolarStar(c,x,y,anchorRadius,anchorInk);
        }

    }
}
