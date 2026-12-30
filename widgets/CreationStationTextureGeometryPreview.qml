import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format

// Read-only preview of Canvas-owned geometry with the current Magick recipe.
// Uses the same SurfaceFrame, PositiveRenderer, NegativeSurface and Format
// decoration as Canvas; no shape writes,
// appliedTexture snapshot, appearance, or window operation.
Item {
    id:preview
    objectName:"creationStationTextureGeometryPreview"
    required property var canvas
    required property var recipe
    property var causticMotion:null
    required property string target
    readonly property var shapes:!canvas?[]:target==="shape"?[canvas.selectedShape]:canvas.shapes
    readonly property var bounds:!canvas?null:target==="shape"?{
        centerX:canvas.selectedShape.centerX,centerY:canvas.selectedShape.centerY,
        width:canvas.selectedShape.logicalWidth,height:canvas.selectedShape.logicalHeight
    }:canvas.bounds
    readonly property real fitScale:bounds?Math.max(0,Math.min(1,
        (width-8)/bounds.width,(height-8)/bounds.height)):0
    readonly property bool completeForm:target==="form"
    Repeater {
        model:preview.shapes.length
        CreationStationNegativeSurface {
            id:shapeSurface
            required property int index
            readonly property var modelData:preview.shapes[index]
            objectName:"creationStationTextureGeometryShape_"+modelData.id
            x:preview.width/2+(modelData.centerX-preview.bounds.centerX-modelData.logicalWidth/2)*preview.fitScale
            y:preview.height/2+(modelData.centerY-preview.bounds.centerY-modelData.logicalHeight/2)*preview.fitScale
            width:modelData.logicalWidth*preview.fitScale
            height:modelData.logicalHeight*preview.fitScale
            // Shape mode is silhouette only; Form uses the actual Canvas
            // composition, including shape-local alpha subtraction.
            negativeHoles:preview.completeForm?modelData.negativeHoles:[]
            ellipseClip:modelData.ellipse===true
            polygonClipSides:modelData.polygonSides||0
            readonly property bool independentPositive:preview.completeForm&&modelData.positiveLayers.some(layer=>(layer.contour&&layer.contour!=="inherit")||(layer.centerX??500)!==500||(layer.centerY??500)!==500)
            roundedClipRadius:(independentPositive||preview.completeForm&&modelData.format?.verticalDividers?.length)?modelData.cornerRadius*preview.fitScale:0
            chamferClipCut:(independentPositive||preview.completeForm&&modelData.format?.verticalDividers?.length)?modelData.chamferCut*preview.fitScale:0
            starClipPoints:modelData.starPoints||0
            starClipInner:modelData.starInner||453
            starClipCurved:modelData.starCurved!==false
            appearanceRevision:[modelData,preview.canvas?.paletteDraft?.document,preview.recipe,preview.completeForm,preview.fitScale,positivePreview.textureRevisions]
            motionRevision:preview.causticMotion
            readonly property real radius:shapeFrame.radius
            readonly property real chamferCut:shapeFrame.chamferCut
            readonly property bool elliptical:shapeFrame.elliptical
            readonly property int effectivePolygonSides:shapeFrame.effectivePolygonSides
            SurfaceFrame {
                id:shapeFrame
                objectName:"creationStationTextureGeometryFrame_"+shapeSurface.modelData.id
                anchors.fill:parent
                radius:shapeSurface.modelData.cornerRadius*preview.fitScale
                chamferCut:shapeSurface.modelData.chamferCut*preview.fitScale
                ellipse:shapeSurface.ellipseClip
                polygonSides:shapeSurface.polygonClipSides
                starPoints:shapeSurface.starClipPoints
                starInner:shapeSurface.starClipInner
                starCurved:shapeSurface.starClipCurved
                fillColor:Colors.dark;fillOpacity:1
                borderColor:preview.completeForm?Format.borderColor(shapeSurface.modelData,Colors.white):Colors.white
                borderWidth:preview.completeForm?Format.borderWidth(shapeSurface.modelData,preview.fitScale,1):1
                CreationStationTextureRenderer {
                    objectName:"creationStationTextureGeometryRecipe_"+shapeSurface.modelData.id
                    anchors.fill:parent
                    recipe:preview.recipe
                    paletteDraft:preview.canvas?.paletteDraft
                    causticMotion:preview.causticMotion
                    chamferCut:shapeFrame.effectiveChamferCut
                    roundedRadius:shapeFrame.chamfered?0:shapeFrame.radius
                }
                CreationStationPositiveRenderer {
                    id:positivePreview
                    anchors.fill:parent
                    shapeId:shapeSurface.modelData.id
                    paletteDraft:preview.canvas?.paletteDraft
                    layers:preview.completeForm?shapeSurface.modelData.positiveLayers:[]
                    ellipse:shapeFrame.elliptical
                    polygonSides:shapeFrame.effectivePolygonSides
                    starPoints:shapeSurface.starClipPoints
                    starInner:shapeSurface.starClipInner
                    starCurved:shapeSurface.starClipCurved
                    cornerRadius:shapeFrame.radius
                    chamferCut:shapeFrame.effectiveChamferCut
                }
                Loader {
                    anchors.fill:parent
                    active:preview.completeForm&&Format.hasDecoration(shapeSurface.modelData)
                    sourceComponent:CreationStationCanvasFormatDecoration {
                        shape:shapeSurface.modelData
                        previewScale:preview.fitScale
                        ink:shapeFrame.borderColor
                    }
                }
            }
        }
    }
}
