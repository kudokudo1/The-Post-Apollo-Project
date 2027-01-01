import QtQuick
import "../components"
import "CreationStationColorMath.js" as ColorMath
import "CreationStationPickerIcons.js" as PickerIcons

// The hue ring and one of four mathematically interchangeable SV fields.
// Paint only on shape/hue/size changes; pointer markers are separate Items.
Item {
    id: wheel
    objectName: "creationStationColorWheel"
    required property var draft
    property Component colorFieldEffect:null
    readonly property real centerX: width/2
    readonly property real centerY: height/2
    readonly property real outerRadius: Math.max(1,Math.min(width,height)/2-2)
    readonly property real ringInnerRadius: outerRadius*.80
    readonly property real fieldRadius: outerRadius*.73
    readonly property real ringMarkerRadius: (outerRadius+ringInnerRadius)/2
    readonly property var marker: ColorMath.pointFor(draft.pickerShape,draft.saturation,draft.brightness)
    readonly property var hueMarker: ColorMath.huePoint(draft.hue)
    property string dragging: ""
    Component.onDestruction: if (draft && draft.gestureBefore!==null) draft.endEditGesture()
    function updateRing(px,py) {
        draft.editHsv(ColorMath.hueAt(px-centerX,py-centerY),draft.saturation,draft.brightness);
    }
    function updateField(px,py,clampDrag) {
        const sv=ColorMath.svAt(draft.pickerShape,(px-centerX)/fieldRadius,
                                (py-centerY)/fieldRadius,clampDrag,draft.saturation);
        if(sv) draft.editHsv(draft.hue,sv.s,sv.v);
        return !!sv;
    }
    Canvas {
        id: swatchField
        objectName: "creationStationColorField"
        anchors.fill: parent
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
        layer.enabled:!!wheel.colorFieldEffect&&visible
        layer.effect:wheel.colorFieldEffect
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: wheel.draft
            function onHueChanged() { swatchField.requestPaint(); }
            function onPickerShapeChanged() { swatchField.requestPaint(); }
        }
        onPaint: {
            const ctx=getContext("2d");
            const w=Math.max(1,Math.round(width)),h=Math.max(1,Math.round(height));
            ctx.clearRect(0,0,w,h);
            // Match Post Apollo's native Canvas vector path instead of
            // putImageData, which does not paint reliably under Qt software.
            const cx=wheel.centerX,cy=wheel.centerY,r=wheel.fieldRadius;
            const hue=wheel.draft.hue,shape=wheel.draft.pickerShape;
            const count=180,turn=Math.PI*2/count;
            ctx.lineWidth=wheel.outerRadius-wheel.ringInnerRadius;
            ctx.lineCap="butt";
            for(let i=0;i<count;i++) {
                ctx.beginPath();
                ctx.arc(cx,cy,wheel.ringMarkerRadius,i*turn-.005,(i+1)*turn+.005);
                ctx.strokeStyle=Qt.hsva((i+.5)/count,1,1,1);
                ctx.stroke();
            }
            const q=ColorMath.q,k=ColorMath.k;
            ctx.save();ctx.beginPath();
            let top=-1,bottom=1;
            if(shape==="square") {
                top=-q;bottom=q;
                ctx.rect(cx-r*q,cy-r*q,2*r*q,2*r*q);
            } else if(shape==="circle") {
                ctx.arc(cx,cy,r,0,Math.PI*2);
            } else if(shape==="star") {
                PickerIcons.traceSolarStar(ctx,cx,cy,r);
            } else {
                top=-.5;
                ctx.moveTo(cx-r*k,cy-r*.5);
                ctx.lineTo(cx+r*k,cy-r*.5);
                ctx.lineTo(cx,cy+r);ctx.closePath();
            }
            ctx.clip();
            // Render exact horizontal gradients for square and triangle;
            // the circular bijection has a smoothly varying scanline.
            // Sample its gradient at 24 fixed stops and use the same HSV
            // mapping as the actual pointer hit/marker math.
            for(let y=Math.floor(cy+top*r);y<Math.ceil(cy+bottom*r);y++) {
                const ny=ColorMath.clamp((y+.5-cy)/r,top,bottom);
                const half=shape==="square"?q:shape==="circle"
                    ? Math.sqrt(Math.max(0,1-ny*ny)):shape==="star"
                    ? ColorMath.starHalfWidth(ny):k*ColorMath.unit((1-ny)/1.5);
                if(half<1e-8) continue;
                const grad=ctx.createLinearGradient(cx-r*half,y,cx+r*half,y);
                const steps=shape==="circle"||shape==="star"?24:1;
                for(let i=0;i<=steps;i++) {
                    const t=i/steps;
                    const sv=ColorMath.svAt(shape,(2*t-1)*half,ny,true,0);
                    grad.addColorStop(t,Qt.hsva(hue,sv.s,sv.v,1));
                }
                ctx.fillStyle=grad;
                // The exact curve clips a full scanline, including the
                // sub-pixel shoulder where width varies within the row.
                if(shape==="star")ctx.fillRect(cx-r,y,2*r,1.05);
                else ctx.fillRect(cx-r*half,y,2*r*half,1.05);
            }
            ctx.restore();
        }
    }
    component PickerCursor: Rectangle {
        required property real markX
        required property real markY
        width: 9;height: 9;radius: width/2
        x: markX-width/2;y: markY-height/2
        color: "transparent";border.width: 1;border.color: Colors.white
        Rectangle { anchors.fill: parent;anchors.margins: 1;radius: width/2;color:"transparent";border.width:1;border.color:"#08040C" }
    }
    PickerCursor { objectName:"creationStationHueMarker";markX:wheel.centerX+wheel.hueMarker.x*wheel.ringMarkerRadius;markY:wheel.centerY+wheel.hueMarker.y*wheel.ringMarkerRadius }
    PickerCursor { objectName:"creationStationSvMarker";markX:wheel.centerX+wheel.marker.x*wheel.fieldRadius;markY:wheel.centerY+wheel.marker.y*wheel.fieldRadius }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        hoverEnabled: true
        cursorShape: Qt.CrossCursor
        Accessible.name: "Hue ring and saturation brightness field"
        onPressed: mouse => {
            wheel.draft.beginEditGesture();
            const x=mouse.x-wheel.centerX,y=mouse.y-wheel.centerY,d=Math.sqrt(x*x+y*y);
            if(d>=wheel.ringInnerRadius-2&&d<=wheel.outerRadius+2) {
                wheel.dragging="hue";wheel.updateRing(mouse.x,mouse.y);
            } else if(wheel.updateField(mouse.x,mouse.y,false)) wheel.dragging="sv";
            else wheel.dragging="";
        }
        onPositionChanged: mouse => {
            if(!pressed) return;
            if(wheel.dragging==="hue") wheel.updateRing(mouse.x,mouse.y);
            else if(wheel.dragging==="sv") wheel.updateField(mouse.x,mouse.y,true);
        }
        onReleased: { wheel.dragging=""; wheel.draft.endEditGesture(); }
        onCanceled: { wheel.dragging=""; wheel.draft.endEditGesture(); }
    }
}
