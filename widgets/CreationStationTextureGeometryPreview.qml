import QtQuick
import "../components"

// Read-only preview of Canvas-owned geometry with the current Magick recipe.
// Uses the same SurfaceFrame and texture renderer as Canvas; no shape writes,
// appliedTexture snapshot, appearance, or window operation.
Item {
    id:preview
    objectName:"creationStationTextureGeometryPreview"
    required property var canvas
    required property var recipe
    required property string target
    readonly property var shapes:!canvas?[]:target==="shape"?[canvas.selectedShape]:canvas.shapes
    readonly property var bounds:!canvas?null:target==="shape"?{
        centerX:canvas.selectedShape.centerX,centerY:canvas.selectedShape.centerY,
        width:canvas.selectedShape.logicalWidth,height:canvas.selectedShape.logicalHeight
    }:canvas.bounds
    readonly property real fitScale:bounds?Math.max(0,Math.min(1,
        (width-8)/bounds.width,(height-8)/bounds.height)):0
    required property bool formAvailable
    readonly property bool available:target==="shape" || formAvailable
    Repeater {
        model:preview.available?preview.shapes:[]
        SurfaceFrame {
            id:shapeSurface
            required property var modelData
            objectName:"creationStationTextureGeometryShape_"+modelData.id
            x:preview.width/2+(modelData.centerX-preview.bounds.centerX-modelData.logicalWidth/2)*preview.fitScale
            y:preview.height/2+(modelData.centerY-preview.bounds.centerY-modelData.logicalHeight/2)*preview.fitScale
            width:modelData.logicalWidth*preview.fitScale
            height:modelData.logicalHeight*preview.fitScale
            radius:modelData.cornerRadius*preview.fitScale
            chamferCut:modelData.chamferCut*preview.fitScale
            fillColor:Colors.dark;fillOpacity:1
            borderColor:Colors.white;borderWidth:1
            CreationStationTextureRenderer {
                objectName:"creationStationTextureGeometryRecipe_"+shapeSurface.modelData.id
                anchors.fill:parent
                recipe:preview.recipe
                chamferCut:shapeSurface.effectiveChamferCut
                roundedRadius:shapeSurface.chamfered?0:shapeSurface.radius
            }
        }
    }
    GohuText {
        anchors.centerIn:parent
        visible:!preview.available
        width:parent.width;wrapMode:Text.Wrap;horizontalAlignment:Text.AlignHCenter
        text:"FORM COMPOSITION NOT YET AVAILABLE"
        color:Colors.orange;font.pixelSize:10
    }
}
