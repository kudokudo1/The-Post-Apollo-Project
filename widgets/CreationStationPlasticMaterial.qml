import QtQuick
import "../components"

// Existing authored Post Apollo plastic material: actual Colors.forestPlastic
// substrate and shared PlasticGrain, with independent draft parameters.
SurfaceFrame {
    id: material
    required property var parameters
    property real cornerCut:0
    property real roundedRadius:0
    readonly property var sourceMaterial:Colors.forestPlastic(parameters.pattern==="plastic-purple"?"apollo-purple":"post-apollo-black")
    fillColor:sourceMaterial.base
    fillOpacity:1
    borderVisible:false
    chamferCut:cornerCut
    radius:roundedRadius
    PlasticGrain {
        objectName:"creationStationPlasticSourceGrain_"+material.parameters.id
        anchors.fill:parent
        density:material.parameters.density/1000
        strength:material.parameters.strength/1000
        mottleStrength:material.parameters.mottle/1000
        straightCornerCut:material.cornerCut
        roundedCornerRadius:material.roundedRadius
    }
}
