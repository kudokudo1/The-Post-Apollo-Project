import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format
// Uses the actual shared chassis renderer, not a separately painted clone.
WindowPanelFrame {
    id: specimen
    objectName:"creationStationCanvasLookSpecimen"
    required property var look
    required property var palette
    property real cornerCut:0
    property bool ellipseContour:false
    property int polygonContourSides:0
    property int starContourPoints:0
    property int starContourInner:453
    property bool starContourCurved:true
    property var textureRecipe:null
    property var formatShape:null
    property real formatScale:1
    fillColor:palette[look.canvas.fillRole]
    fillOpacity:look.canvas.fillOpacity
    fillVisible:look.canvas.fillVisible
    borderColor:Format.borderColor(formatShape,palette[look.canvas.borderRole])
    borderWidth:Format.borderWidth(formatShape,formatScale,look.canvas.borderWidth)
    borderOpacity:look.canvas.borderOpacity
    borderVisible:look.canvas.borderVisible
    surfaceOpacity:look.canvas.surfaceOpacity
    clipContent:look.canvas.clipContent
    managedInteriorGlowEnabled:look.canvas.interiorGlowEnabled
    glowVisible:look.fx.chassisHalo.visible
    glowColor:palette[look.fx.chassisHalo.colorRole]
    closeGlowSpread:look.fx.chassisHalo.closeSpread
    closeGlowOpacity:look.fx.chassisHalo.closeOpacity
    wideGlowSpread:look.fx.chassisHalo.wideSpread
    wideGlowOpacity:look.fx.chassisHalo.wideOpacity
    Binding {target:specimen.surfaceItem;property:"chamferCut";value:specimen.cornerCut}
    Binding {target:specimen.surfaceItem;property:"ellipse";value:specimen.ellipseContour}
    Binding {target:specimen.surfaceItem;property:"polygonSides";value:specimen.polygonContourSides}
    Binding {target:specimen.surfaceItem;property:"starPoints";value:specimen.starContourPoints}
    Binding {target:specimen.surfaceItem;property:"starInner";value:specimen.starContourInner}
    Binding {target:specimen.surfaceItem;property:"starCurved";value:specimen.starContourCurved}
    Loader {
        anchors.fill:parent
        active:specimen.textureRecipe!==null
        sourceComponent:CreationStationTextureRenderer {
            recipe:specimen.textureRecipe
            paletteDraft:specimen.palette
            chamferCut:specimen.surfaceItem.effectiveChamferCut
            roundedRadius:specimen.surfaceItem.chamfered?0:specimen.radius
        }
    }
}
