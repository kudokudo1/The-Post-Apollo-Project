import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Relief

Column {
    id: controls
    required property var draft
    property bool bodyAvailable:true
    readonly property bool bodyInspection:bodyAvailable&&draft.pattern==="waves"&&draft.waterGeometry==="body"
    spacing:3
    GohuText {
        width:parent.width
        text:controls.draft.pattern==="paint"?"PAINT // LOCAL LIGHT":controls.draft.pattern==="copper"?"COPPER // LOCAL FINISH":Relief.animalPrint(controls.draft.pattern)?"PRINT // FLAT SURFACE LIGHT":"RELIEF // SELECTED LAYER; INSPECTION ONLY"
        color:Colors.white;font.pixelSize:10
    }
    Repeater {
        model:[{id:"height",label:"Height",unit:"%"},{id:"tilt",label:"Tilt",unit:"°"},
            {id:"lightAngle",label:"Light Dir",unit:"°"},{id:"lightElevation",label:"Light Elev",unit:"°"},
            {id:"gloss",label:"Gloss",unit:"%"}]
        Item {
            id:row
            required property var modelData
            readonly property int value:controls.draft.reliefSettings[modelData.id]
            visible:controls.draft.pattern==="paint"?!["height","gloss"].includes(modelData.id):!(Relief.animalPrint(controls.draft.pattern)||controls.draft.pattern==="copper")||modelData.id!=="height"
            width:parent.width;height:visible?24:0
            GohuText {
                width:60;height:parent.height;text:row.modelData.id==="height"&&controls.bodyInspection?"Deform":row.modelData.label
                color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
            }
            SelectorSlider {
                objectName:"creationStationReliefSlider_"+row.modelData.id
                x:64;width:Math.max(1,parent.width-112);height:parent.height
                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                minimumValue:Relief.limits[row.modelData.id][0];maximumValue:Relief.limits[row.modelData.id][1]
                valueStep:1;currentValue:row.value;showIndexReadout:false
                responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                Accessible.name:(row.modelData.id==="height"&&controls.bodyInspection?"Signed body deformation":row.modelData.label)+" 3D specimen parameter"
                onValueRequested:value=>controls.draft.setReliefParameter(row.modelData.id,value)
            }
            GohuText {
                objectName:"creationStationReliefReadout_"+row.modelData.id
                anchors.right:parent.right;width:44;height:parent.height
                text:(row.modelData.id==="height"&&row.value>0?"+":"")+row.value+row.modelData.unit
                color:Colors.cyan;font.pixelSize:10
                horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
            }
        }
    }
    CreationStationWaterMotionControls {
        width:parent.width;visible:controls.draft.pattern==="waves"
        draft:controls.draft;bodyAvailable:controls.bodyAvailable
    }
    GohuText {
        width:parent.width;wrapMode:Text.WordWrap
        text:controls.bodyInspection?"Deform: negative inward, zero smooth, positive outward. Analytic waterlike lighting, not a physical liquid solver.":controls.draft.pattern==="paint"?"Finite point light and analytic finish sheen on a flat plane; not measured paint reflectance.":controls.draft.pattern==="copper"?"Patina softens the analytic highlight; not physical metal reflectance.":Relief.animalPrint(controls.draft.pattern)?"Printed markings on a flat surface, not raised fur.":"Height: negative = recess (fibers become grooves), zero = flat, positive = raised. Gloss is a local highlight, not refraction or transmission."
        color:Colors.white;font.pixelSize:9
    }
}
