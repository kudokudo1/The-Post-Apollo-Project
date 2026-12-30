import QtQuick
import "CreationStationWearPolicy.js" as Wear

Item {
    id:root
    objectName:"creationStationEffectsWearSpecimen"
    required property var effects
    readonly property var config:Wear.recipe(effects.recipe.wear.material)
    readonly property var grid:Wear.simulated(config,effects.wearStep,effects.recipe.wear.exposureSteps)
    readonly property real totalWear:Wear.total(grid)
    QtObject {
        id:local
        readonly property string selectedMaterial:root.config.material
        readonly property var recipe:root.config
        readonly property var wearMask:({grid:root.grid,strength:recipe.strength/100})
        function press(x,y){return false;}
        function rub(x0,y0,x1,y1){return false;}
    }
    CreationStationWearSpecimen {anchors.fill:parent;draft:local;enabled:false}
}
