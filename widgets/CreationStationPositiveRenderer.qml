import QtQuick
import "../components"

// Real additive fills on one registered chassis surface. The nested contours
// inherit its geometry and remain inside it; no holes, raised physical relief,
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
            ellipse:renderer.ellipse
            polygonSides:renderer.polygonSides
            starPoints:renderer.starPoints
            starInner:renderer.starInner
            starCurved:renderer.starCurved
            radius:Math.max(0,Math.min(renderer.cornerRadius-inheritedInset,width/2,height/2))
            chamferCut:Math.max(0,renderer.chamferCut-(2-Math.SQRT2)*inheritedInset)
            fillColor:record?record.color:"transparent"
            fillOpacity:record?record.opacity/1000:0
            borderVisible:false
        }
    }
}
