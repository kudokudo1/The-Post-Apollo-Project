import QtQuick
import "../components"

// Real additive fills on one registered chassis surface. The nested contours
// default to inherited geometry, or use an individual authoring contour; no holes, raised physical relief,
// optical simulation, or global theme mutation.
Item {
    id: renderer
    required property var layers
    required property string shapeId
    property real cornerRadius: 0
    property real chamferCut: 0
    property bool ellipse: false
    property int polygonSides: 0
    property int starPoints: 0
    property int starInner: 453
    property bool starCurved: true
    Repeater {
        model:renderer.layers.length
        SurfaceFrame {
            required property int index
            readonly property var record:renderer.layers[index]||null
            objectName:record?"creationStationPositiveSpecimen_"+renderer.shapeId+"_"+record.id:""
            readonly property real insetX:record?renderer.width*record.insetX/1000:0
            readonly property real insetY:record?renderer.height*record.insetY/1000:0
            readonly property real inheritedInset:Math.min(insetX,insetY)
            anchors.centerIn:parent
            width:Math.max(0,renderer.width-insetX*2)
            height:Math.max(0,renderer.height-insetY*2)
            readonly property string contour: record?.contour??"inherit"
            readonly property real shortest: Math.min(width,height)
            ellipse:contour==="inherit"?renderer.ellipse:contour==="ellipse"
            polygonSides:contour==="inherit"?renderer.polygonSides:contour==="polygon"?(record?.sides??6):0
            starPoints:contour==="inherit"?renderer.starPoints:contour==="star"?(record?.starPoints??4):0
            starInner:contour==="inherit"?renderer.starInner:(record?.starInner??453)
            starCurved:contour==="inherit"?renderer.starCurved:(record?.starCurved??true)
            radius:contour==="inherit"?Math.max(0,Math.min(renderer.cornerRadius-inheritedInset,width/2,height/2)):
                contour==="radius"?shortest*(record?.radius??150)/1000:0
            chamferCut:contour==="inherit"?Math.max(0,renderer.chamferCut-(2-Math.SQRT2)*inheritedInset):
                contour==="chamfer"?shortest*(record?.cut??150)/1000:0
            fillColor:record?record.color:"transparent"
            fillOpacity:record?record.opacity/1000:0
            borderVisible:false
        }
    }
}
