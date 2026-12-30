import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format
import "CreationStationPickerIcons.js" as PickerIcons
import "../components/SurfaceContourGeometry.js" as Contour

// The actual shared WidgetHashText used by WidgetChrome. This is a
// presentation specimen only: no close/reload/management buttons or actions.
// WidgetChrome's real 12px inset, 34px row, 6px divider gap and 1px divider
// are scaled with the assembly; large corners keep ink inside the contour.
Item {
    id: decoration
    required property var shape
    required property real previewScale
    required property color ink
    readonly property var format: Format.normalize(shape?.format)
    readonly property string placement: format?.headerPlacement ?? "off"
    readonly property bool headerVisible: placement!=="off"
    readonly property real contourSafeX: {
        if(!shape?.ellipse && !Contour.validSides(shape?.polygonSides) && !Contour.validStar(shape?.starPoints,shape?.starInner))return 0;
        const ys=headerVisible?[rowTop,rowTop+rowHeight]:[height/2];
        if(format?.dividerVisible) {
            const thickness=Math.max(1,(format?.dividerThickness??1)*previewScale);
            const dividerHeight=format?.dividerPattern==="solid"&&format?.endpoint==="none"?
                thickness:Math.max(thickness*3,12*previewScale);
            const dividerY=Math.max(safeY,Math.min(height-safeY-dividerHeight,separatorY));
            ys.push(dividerY,Math.min(height,dividerY+dividerHeight));
        }
        const spans=ys.map(y=>Contour.horizontalBounds(width,height,shape.ellipse===true,shape.polygonSides||0,y,shape.starPoints||0,shape.starInner||453,shape.starCurved!==false));
        return Math.max(0,...spans.map(span=>span?Math.max(span.left,width-span.right):width/2));
    }
    readonly property real safeX: Math.min(width/2,Math.max((format?.headerInset ?? 12)*previewScale,
        (shape.cornerRadius ?? 0)*previewScale,(shape.chamferCut ?? 0)*previewScale,
        contourSafeX+Format.borderWidth(shape,previewScale,1),
        Format.borderWidth(shape,previewScale,1)))
    readonly property real safeY: Math.min(height/2,Math.max((format?.headerInset ?? 12)*previewScale,
        Format.borderWidth(shape,previewScale,1)))
    readonly property real rowHeight: Math.max(0,Math.min(Math.max(20,(format?.headerSize ?? 16)+18)*previewScale,height-2*safeY))
    readonly property real rowTop: placement==="bottom"?height-safeY-rowHeight:safeY
    readonly property real separatorY: Math.max(safeY,Math.min(height-safeY-1,
        !headerVisible?height/2:placement==="bottom"?rowTop-(format?.headerGap ?? 6)*previewScale:rowTop+rowHeight+(format?.headerGap ?? 6)*previewScale))
    visible: !!format && (headerVisible || format.dividerVisible || !!format.subheaders?.length || !!format.verticalDividers?.length)
    z: 5
    clip: true
    WidgetHashText {
        objectName:"creationStationFormatHeading_"+decoration.shape.id
        x: decoration.safeX; y: decoration.rowTop
        width: Math.max(0,decoration.width-2*x)
        height: decoration.rowHeight
        visible: decoration.headerVisible && width>0 && height>0
        ownerGlowActive: visible
        text: "WIDGET //"
        textFormat: Text.PlainText
        color: decoration.ink
        font.pixelSize: Math.max(1,Math.round((decoration.format?.headerSize ?? 16)*decoration.previewScale))
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    readonly property var subheaderRows:Format.subheaderLayout(format,height,previewScale,safeY,rowTop,rowHeight,rule.y,rule.height)
    function subheaderSpan(y,h) {
        const inset=Math.min(width/2,Math.max((format?.headerInset??12)*previewScale,
            (shape.cornerRadius??0)*previewScale,(shape.chamferCut??0)*previewScale,
            Format.borderWidth(shape,previewScale,1)));
        let left=inset,right=width-inset;
        if(shape?.ellipse || Contour.validSides(shape?.polygonSides) || Contour.validStar(shape?.starPoints,shape?.starInner)) {
            const border=Format.borderWidth(shape,previewScale,1);
            // Intersect spans across each physical scanline, including
            // sharp/concave contour valleys inside the text row.
            const steps=Math.max(1,Math.ceil(h));
            for(let n=0;n<=steps;n++){
                const at=y+h*n/steps;
                const span=Contour.horizontalBounds(width,height,shape.ellipse===true,shape.polygonSides||0,at,
                    shape.starPoints||0,shape.starInner||453,shape.starCurved!==false);
                if(!span)return {left:width/2,right:width/2};
                left=Math.max(left,span.left+border);right=Math.min(right,span.right-border);
            }
        }
        return {left:left,right:Math.max(left,right)};
    }
    Repeater {
        model:decoration.subheaderRows
        delegate: Item {
            id:subhead
            required property var modelData
            readonly property var span: modelData.visible?decoration.subheaderSpan(modelData.y,modelData.height):({left:0,right:0})
            objectName:"creationStationFormatSubheader_"+decoration.shape.id+"_"+modelData.row.id
            x:span.left;y:modelData.y;width:Math.max(0,span.right-span.left);height:modelData.height
            visible:modelData.visible&&width>0
            GohuText {
                objectName:subhead.objectName+"_title"
                anchors.left:parent.left;anchors.right:parent.right
                y:subhead.modelData.row.placement==="bottom"?subhead.modelData.line:0
                height:subhead.modelData.rowHeight
                text:subhead.modelData.row.title;textFormat:Text.PlainText
                color:decoration.ink;font.pixelSize:Math.max(1,Math.round(subhead.modelData.row.size*decoration.previewScale))
                verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight
            }
            Rectangle {
                objectName:subhead.objectName+"_divider"
                width:parent.width;height:subhead.modelData.line
                y:subhead.modelData.row.placement==="top"?subhead.modelData.rowHeight:0
                color:decoration.ink;visible:height>0
            }
        }
    }
    DividerRule {
        id:rule
        objectName:"creationStationFormatDivider_"+decoration.shape.id
        recipe:decoration.format
        color:decoration.ink
        scaleFactor:decoration.previewScale
        width:Math.max(0,decoration.width-2*decoration.safeX)*(recipe?.dividerLength??100)/100
        x:(decoration.width-width)/2
        y:Math.max(decoration.safeY,Math.min(decoration.height-decoration.safeY-height,decoration.separatorY))
        visible:!!recipe&&recipe.dividerVisible&&width>0
    }
    Repeater {
        model:decoration.format?.verticalDividers?.length??0
        delegate:Item {
            id:vertical
            required property int index
            readonly property var modelData:decoration.format?.verticalDividers?.[index]??Format.verticalDefaults("vertical-1")
            objectName:"creationStationFormatVertical_"+decoration.shape.id+"_"+modelData.id
            readonly property real inset:Math.max(decoration.safeY,Format.borderWidth(decoration.shape,decoration.previewScale,1))
            readonly property real available:Math.max(0,decoration.height-2*inset)
            readonly property real extent:available*modelData.dividerLength/100
            width:verticalRule.height;height:extent
            x:Math.max(0,Math.min(decoration.width-width,decoration.width*modelData.position/100-width/2))
            y:inset+(available-extent)*modelData.offset/100
            visible:height>0
            DividerRule {
                id:verticalRule
                recipe:vertical.modelData
                color:recipe.color??decoration.ink
                scaleFactor:decoration.previewScale
                width:vertical.height
                anchors.centerIn:parent
                rotation:90
            }
        }
    }
    component DividerRule: Item {
        id:rule
        required property var recipe
        required property color color
        required property real scaleFactor
        readonly property real thickness:Math.max(1,(recipe?.dividerThickness??1)*scaleFactor)
        height:recipe?.dividerPattern==="solid"&&recipe?.endpoint==="none"?thickness:Math.max(thickness*3,12*scaleFactor)
        Rectangle {
            anchors.centerIn:parent;width:parent.width;height:rule.thickness;color:rule.color
            visible:rule.recipe?.dividerPattern==="solid" && rule.recipe?.endpoint==="none"
        }
        PrismBorderGlow {
            anchors.fill:parent;divider:true;compact:true;strength:.7
            visible:rule.recipe?.dividerGlow===true
        }
        Canvas {
            id: pattern
            anchors.fill:parent
            visible:recipe?.dividerPattern!=="solid" || recipe?.endpoint!=="none"
            contextType:"2d"; renderTarget:Canvas.Image
            readonly property var recipe: rule.recipe
            onRecipeChanged:requestPaint()
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onVisibleChanged:if(visible)requestPaint()
            Connections {target:rule;function onColorChanged(){pattern.requestPaint()}}
            onPaint:{
                const c=getContext("2d");c.clearRect(0,0,width,height);
                if(!recipe || width<=0 || height<=0)return;
                const t=rule.thickness, mid=height/2, n=recipe.repeatCount;
                const cap=recipe.endpoint==="none"?0:Math.min(height*.36,width*.08);
                const start=cap,end=width-cap,span=Math.max(0,end-start),step=span/n;
                const size=recipe.markSize/100;
                c.strokeStyle=rule.color;c.fillStyle=rule.color;c.lineWidth=t;
                function line(x1,y1,x2,y2){c.beginPath();c.moveTo(x1,y1);c.lineTo(x2,y2);c.stroke()}
                function star(x,y,r){PickerIcons.fillSolarStar(c,x,y,r,rule.color)}
                switch(recipe.dividerPattern){
                case "solid":line(start,mid,end,mid);break;
                case "double":line(start,mid-t,end,mid-t);line(start,mid+t,end,mid+t);break;
                case "dash":for(let i=0;i<n;i++)line(start+i*step,mid,start+(i+size)*step,mid);break;
                case "dot":for(let i=0;i<n;i++){c.beginPath();c.arc(start+(i+.5)*step,mid,Math.min(step*size/2,height*.35,t*1.5),0,Math.PI*2);c.fill()}break;
                case "star":for(let i=0;i<n;i++)star(start+(i+.5)*step,mid,Math.min(step*size/2,height*.43));break;
                case "wave":case "zigzag":
                    c.beginPath();c.moveTo(start,mid);for(let i=1;i<=n*12;i++){const f=i/(n*12),v=recipe.dividerPattern==="wave"?Math.sin(f*n*2*Math.PI):1-4*Math.abs((f*n+.25)%1-.5);c.lineTo(start+f*span,mid+v*height*.32*size)}c.stroke();break;
                }
                for(const x of [cap,width-cap]){
                    if(recipe.endpoint==="star")star(x,mid,cap*.9);
                    else if(recipe.endpoint==="diamond"){c.beginPath();c.moveTo(x-cap*.9,mid);c.lineTo(x,mid-cap*.9);c.lineTo(x+cap*.9,mid);c.lineTo(x,mid+cap*.9);c.closePath();c.fill()}
                    else if(recipe.endpoint==="cap")line(x,mid-cap*.9,x,mid+cap*.9);
                }
            }
        }
    }
}
