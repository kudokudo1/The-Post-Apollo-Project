import QtQuick
import "../components"
import "CreationStationTextureRecipe.js" as Recipe

// Same bounded recipe preview in the material laboratory and Canvas. Layers
// blend as ordinary alpha, not unimplemented reflectance or optical physics.
Item {
    id: renderer
    required property var recipe
    property var paletteDraft:null
    property real chamferCut: 0
    property var causticMotion:null
    property var wearMask:null // optional specimen-only fiber attenuation
    property real roundedRadius: 0
    property string grainObjectName: "creationStationTextureGrain"
    readonly property var normalized: Recipe.resolve(recipe,paletteDraft)
    Repeater {
        model:renderer.normalized?renderer.normalized.layers.length:0
        Item {
            id: recipeLayer
            required property int index
            readonly property var parameters:renderer.normalized&&index>=0&&index<renderer.normalized.layers.length?renderer.normalized.layers[index]:null
            anchors.fill:parent
            opacity:parameters?parameters.opacity/1000:0
            Loader {
                anchors.fill:parent
                active:!!recipeLayer.parameters&&recipeLayer.opacity>0
                sourceComponent:recipeLayer.parameters&&recipeLayer.parameters.pattern==="grain"?grainLayer:recipeLayer.parameters&&Recipe.isPlasticVariant(recipeLayer.parameters.pattern)?sourcePlasticLayer:proceduralLayer
            }
            Component {
                id:grainLayer
                PlasticGrain {
                    objectName:renderer.grainObjectName+(recipeLayer.index===0?"":"_"+recipeLayer.parameters.id)
                    density:recipeLayer.parameters.density/1000
                    strength:recipeLayer.parameters.strength/1000
                    mottleStrength:recipeLayer.parameters.mottle/1000
                    straightCornerCut:renderer.chamferCut
                    roundedCornerRadius:renderer.roundedRadius
                }
            }
            Component {
                id:sourcePlasticLayer
                CreationStationPlasticMaterial {
                    objectName:"creationStationPlasticSource_"+recipeLayer.parameters.id
                    parameters:recipeLayer.parameters
                    cornerCut:renderer.chamferCut
                    roundedRadius:renderer.roundedRadius
                }
            }
            Component {
                id:proceduralLayer
                CreationStationTexturePattern {
                    objectName:"creationStationTexturePattern_"+recipeLayer.parameters.id
                    parameters:recipeLayer.parameters
                    wearMask:renderer.wearMask
                    causticMotion:renderer.causticMotion&&renderer.causticMotion.layerId===recipeLayer.parameters.id?renderer.causticMotion:null
                    chamferCut:renderer.chamferCut
                    roundedRadius:renderer.roundedRadius
                }
            }
        }
    }
}
