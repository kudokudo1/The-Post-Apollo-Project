import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Fields

// Existing authored Post Apollo plastic material: actual Colors.forestPlastic
// substrate and shared PlasticGrain, with independent draft parameters.
SurfaceFrame {
    id: material
    required property var parameters
    property real cornerCut:0
    property real roundedRadius:0
    readonly property var sourceMaterial:Colors.forestPlastic(parameters.pattern==="plastic-purple"?"apollo-purple":"post-apollo-black")
    fillColor:parameters.paletteTint?Qt.rgba(...Fields.palettePigment(parameters,.5),1):sourceMaterial.base
    fillOpacity:1
    borderVisible:false
    chamferCut:cornerCut
    radius:roundedRadius
    Canvas {
        anchors.fill:parent
        visible:!!material.parameters.paletteTint
        readonly property var tint:material.parameters.paletteTint
        readonly property real cut:material.cornerCut
        readonly property real corner:material.roundedRadius
        onCutChanged:requestPaint()
        onCornerChanged:requestPaint()
        onTintChanged:requestPaint()
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onAvailableChanged:if(available)requestPaint()
        onPaint:{
            const c=getContext("2d"),w=width,h=height;
            c.reset();c.clearRect(0,0,w,h);if(!tint||w<=0||h<=0)return;
            const cut=Math.min(material.cornerCut,w/2,h/2),r=Math.min(material.roundedRadius,w/2,h/2);
            if(cut>0){c.beginPath();c.moveTo(cut,0);c.lineTo(w-cut,0);c.lineTo(w,cut);c.lineTo(w,h-cut);c.lineTo(w-cut,h);c.lineTo(cut,h);c.lineTo(0,h-cut);c.lineTo(0,cut);c.closePath();c.clip();}
            else if(r>0){c.beginPath();c.roundedRect(0,0,w,h,r,r);c.clip();}
            const g=c.createLinearGradient(0,0,0,h);
            g.addColorStop(0,Qt.rgba(...Fields.palettePigment(material.parameters,0),1));
            g.addColorStop(1,Qt.rgba(...Fields.palettePigment(material.parameters,1),1));
            c.fillStyle=g;c.fillRect(0,0,w,h);
        }
    }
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
