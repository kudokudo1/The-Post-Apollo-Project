import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Fields

Column {
    id: controls
    required property var draft
    objectName:"creationStationMaterialTintControls"
    spacing:4
    readonly property var tint:draft.selectedTint
    readonly property var palette:draft.paletteDraft
    GohuText {
        width:parent.width;text:"PALETTE // MATERIAL PIGMENT"
        color:Colors.white;font.pixelSize:10
    }
    Flow {
        width:parent.width;spacing:3
        Repeater {
            model:controls.palette?.swatchNames||[]
            CreationStationSwatchButton {
                required property string modelData
                objectName:"creationStationMaterialTint_"+modelData
                width:Math.max(27,(controls.width-3*5)/6);height:22
                swatchInk:controls.palette.colorFor(modelData)
                accentColor:swatchInk
                selected:controls.tint?.swatchId===modelData
                acceptedButtons:Qt.LeftButton
                Accessible.name:"Material pigment "+controls.palette.labelFor(modelData)
                onLeftClicked:{forceActiveFocus();controls.draft.chooseTint(modelData)}
                CreationStationColorSwatch {anchors.fill:parent;anchors.margins:2;ink:parent.swatchInk;maximumGlyphSize:15}
            }
        }
    }
    Row {
        width:parent.width;height:24;spacing:3
        ModeButton {
            objectName:"creationStationMaterialTintFixed";width:(parent.width-6)/3;height:parent.height
            textOnly:true;bordered:false;labelText:"Fixed";labelFontSize:10;enabled:!!controls.tint
            selected:controls.tint?.mode==="fixed";onTriggered:{forceActiveFocus();controls.draft.setTintMode("fixed")}
        }
        ModeButton {
            objectName:"creationStationMaterialTintLinked";width:(parent.width-6)/3;height:parent.height
            textOnly:true;bordered:false;labelText:"Linked";labelFontSize:10;enabled:controls.draft.tintCanLink()
            selected:controls.tint?.mode==="linked";onTriggered:{forceActiveFocus();controls.draft.setTintMode("linked")}
        }
        ModeButton {
            objectName:"creationStationMaterialTintClear";width:(parent.width-6)/3;height:parent.height
            textOnly:true;bordered:false;labelText:"Clear";labelFontSize:10;enabled:!!controls.tint
            onTriggered:{forceActiveFocus();controls.draft.clearTint()}
        }
    }
    GohuText {
        width:parent.width;height:18;elide:Text.ElideRight
        text:!controls.tint?"SOURCE MATERIAL // NO PALETTE TINT":controls.tint.swatchId.toUpperCase()+" // "+controls.tint.color+" // "+
            (controls.tint.mode==="fixed"?"FIXED":controls.draft.tintSourceAvailable?"LINKED":"LINKED FALLBACK")
        color:Colors.cyan;font.pixelSize:9
    }
    Rectangle {
        width:parent.width;height:controls.tint?18:0;visible:!!controls.tint
        border.width:1;border.color:Colors.white
        gradient:Gradient {
            GradientStop{position:0;color:controls.tint?Qt.rgba(...Fields.palettePigment(controls.draft.selectedResolvedLayer,0),1):Colors.dark}
            GradientStop{position:1;color:controls.tint?Qt.rgba(...Fields.palettePigment(controls.draft.selectedResolvedLayer,1),1):Colors.dark}
        }
    }
    Repeater {
        model:[{id:"brightness",label:"Brightness",min:-70,max:70},{id:"variation",label:"Gradient",min:0,max:40}]
        Item {
            id: row
            required property var modelData
            width:parent.width;height:visible?24:0;visible:!!controls.tint
            GohuText {width:60;height:parent.height;text:row.modelData.label;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
            SelectorSlider {
                objectName:"creationStationMaterialTintSlider_"+row.modelData.id
                x:64;width:Math.max(1,parent.width-110);height:parent.height
                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                minimumValue:row.modelData.min;maximumValue:row.modelData.max
                valueStep:1;currentValue:controls.tint?.[row.modelData.id]??0;showIndexReadout:false
                responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                Accessible.name:"Material-only "+row.modelData.label
                onValueRequested:v=>controls.draft.setTintParameter(row.modelData.id,v)
            }
            GohuText {
                anchors.right:parent.right;width:40;height:parent.height;color:Colors.cyan;font.pixelSize:10
                text:(controls.tint?.[row.modelData.id]??0)+"%";horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
            }
        }
    }
}

