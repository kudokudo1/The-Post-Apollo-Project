import QtQuick
import "../components"
import "CreationStationTextureRecipe.js" as Recipe
import "CreationStationMaterialRelief.js" as Relief

Column {
    id:controls
    required property var draft
    spacing:3
    GohuText {
        width:parent.width;text:"PAINT // PIGMENT / FINISH"
        color:Colors.white;font.pixelSize:10
    }
    SectionFrame {
        width:parent.width;height:25;inset:3;fillOpacity:1
        readonly property var pigment:Relief.paintColor(controls.draft.selectedResolvedLayer)
        fillColor:Qt.rgba(...pigment,1);borderColor:Colors.white;borderWidth:1
        GohuText {
            anchors.centerIn:parent
            text:"SOLID PIGMENT"
            color:controls.draft.strength>550&&controls.draft.tintStrength<350?Colors.black:Colors.white
            font.pixelSize:9
        }
    }
    Repeater {
        model:[{id:"tintHue",label:"Hue",max:359,unit:"°"},{id:"tintStrength",label:"Saturation",max:1000,unit:"%"},
            {id:"strength",label:"Value",max:1000,unit:"%"},{id:"mottle",label:"Sheen",max:1000,unit:"%"}]
        Item {
            id:row
            required property var modelData
            readonly property int val:controls.draft[row.modelData.id]
            visible:!controls.draft.selectedTint||row.modelData.id==="mottle"
            width:parent.width;height:visible?24:0
            GohuText {
                width:60;height:parent.height;text:row.modelData.label
                color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
            }
            SelectorSlider {
                objectName:"creationStationPaintSlider_"+row.modelData.id
                x:64;width:Math.max(1,parent.width-112);height:parent.height
                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                minimumValue:0;maximumValue:row.modelData.max
                valueStep:1;currentValue:row.val;showIndexReadout:false
                responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                Accessible.name:row.modelData.label+" paint parameter"
                onValueRequested:value=>controls.draft.setParameter(row.modelData.id,value)
            }
            GohuText {
                anchors.right:parent.right;width:44;height:parent.height
                text:row.modelData.unit==="°"?row.val+"°":(row.val/10).toFixed(1)+"%"
                color:Colors.cyan;font.pixelSize:10;horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
            }
        }
    }
    Grid {
        id:finishes
        width:parent.width;columns:3;rows:2;spacing:3
        Repeater {
            model:Recipe.paintSheens
            ModeButton {
                required property var modelData
                objectName:"creationStationPaintSheen_"+modelData.value
                width:(finishes.width-6)/3;height:24
                textOnly:true;bordered:false;labelFontSize:9;labelText:modelData.label
                selected:controls.draft.mottle===modelData.value
                Accessible.name:modelData.label+" paint finish"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                function choose(){controls.draft.setParameter("mottle",modelData.value)}
                Keys.onReturnPressed:choose()
                Keys.onSpacePressed:choose()
                onTriggered:choose()
            }
        }
    }
    GohuText {
        width:parent.width;wrapMode:Text.WordWrap;font.pixelSize:9;color:Colors.cyan
        text:"Sheen affects moving local-light highlights in 3D; the pigment remains flat and grain-free."
    }
}
