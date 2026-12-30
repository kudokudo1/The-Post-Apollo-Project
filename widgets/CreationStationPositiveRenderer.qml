import QtQuick
import "../components"

// Real additive fills on one registered chassis surface. The nested contours
// default to inherited geometry, or use an individual authoring contour; no holes, raised physical relief,
// optical simulation, or global theme mutation.
Item {
    id: renderer
    clip: true
    required property var layers
    required property string shapeId
    property var paletteDraft:null
    property real cornerRadius: 0
    property real chamferCut: 0
    property bool ellipse: false
    property int polygonSides: 0
    property int starPoints: 0
    property int starInner: 453
    property bool starCurved: true
    readonly property var textureRevisions:{
        const result=[];
        for(let i=0;i<layerRepeater.count;i++)result.push(layerRepeater.itemAt(i)?.textureRevision??null);
        return result;
    }
    Repeater {
        id:layerRepeater
        model:renderer.layers.length
        SurfaceFrame {
            id:layerFace
            required property int index
            readonly property var record:renderer.layers[index]||null
            objectName:record?"creationStationPositiveSpecimen_"+renderer.shapeId+"_"+record.id:""
            readonly property real insetX:record?renderer.width*record.insetX/1000:0
            readonly property real insetY:record?renderer.height*record.insetY/1000:0
            readonly property real inheritedInset:Math.min(insetX,insetY)
            x:renderer.width*(record?.centerX??500)/1000-width/2
            y:renderer.height*(record?.centerY??500)/1000-height/2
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
            readonly property bool textured:record?.textureEnabled===true&&!!record.appliedTexture
            readonly property var textureRevision:textureHost.item?[textureHost.item.generation,textureHost.item.acceptedRevision,textureHost.item.ready]:null
            fillColor:record?record.color:"transparent"
            fillOpacity:record?record.opacity/1000:0
            fillVisible:!textured
            borderVisible:false
            Loader {
                id:textureHost
                anchors.fill:parent
                active:layerFace.textured && layerFace.record.opacity>0
                opacity:layerFace.record?layerFace.record.opacity/1000:0
                // Group the opaque material and fill before applying layer opacity.
                layer.enabled:active && opacity<1
                sourceComponent:CreationStationNegativeSurface {
                    objectName:"creationStationPositiveTexture_"+renderer.shapeId+"_"+layerFace.record.id
                    ellipseClip:layerFace.elliptical
                    polygonClipSides:layerFace.effectivePolygonSides
                    starClipPoints:layerFace.starPoints
                    starClipInner:layerFace.starInner
                    starClipCurved:layerFace.starCurved
                    roundedClipRadius:layerFace.radius
                    chamferClipCut:layerFace.effectiveChamferCut
                    appearanceRevision:[layerFace.record,renderer.paletteDraft?.document]
                    Rectangle {anchors.fill:parent;color:layerFace.record.color}
                    CreationStationTextureRenderer {
                        objectName:"creationStationPositiveTextureRenderer_"+renderer.shapeId+"_"+layerFace.record.id
                        anchors.fill:parent;recipe:layerFace.record.appliedTexture;paletteDraft:renderer.paletteDraft
                        // Exact contour applied by owning mask after composition.
                    }
                }
            }
        }
    }
}
