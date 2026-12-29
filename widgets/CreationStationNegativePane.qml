import QtQuick
import "../components"

SectionFrame {
    id:pane
    objectName:"creationStationNegativeTools"
    required property var draft
    inset:6;fillColor:Colors.black;fillOpacity:.4
    borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    Column {
        anchors.fill:parent;spacing:4
        GohuText {text:"NEGATIVE // THROUGH HOLES";color:Colors.white;font.pixelSize:10}
        Row {
            id:shapeRail
            width:parent.width;height:23;spacing:3
            Repeater {
                model:pane.draft.shapes.length
                ModeButton {
                    required property int index
                    readonly property string shapeId:pane.draft.shapes[index]?.id||"base"
                    objectName:"creationStationNegativeShape_"+shapeId
                    width:(shapeRail.width-shapeRail.spacing*(pane.draft.shapes.length-1))/pane.draft.shapes.length
                    height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                    labelText:index===0?"Base":shapeId.slice(6)
                    selected:pane.draft.selectedShapeId===shapeId
                    Accessible.name:"Select chassis "+shapeId
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:pane.draft.selectShape(shapeId)
                    Keys.onSpacePressed:pane.draft.selectShape(shapeId)
                    onTriggered:pane.draft.selectShape(shapeId)
                }
            }
        }
        Row {
            id:holes
            width:parent.width;height:24;spacing:3
            ModeButton {
                objectName:"creationStationNegativeRemoveHole"
                width:25;height:parent.height;textOnly:true;bordered:false;labelText:"−"
                enabled:!!pane.draft.selectedNegativeHole;opacity:enabled?1:.35
                Accessible.name:"Remove selected hole"
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.removeNegativeHole()
                Keys.onSpacePressed:pane.draft.removeNegativeHole()
                onTriggered:pane.draft.removeNegativeHole()
            }
            Repeater {
                model:pane.draft.negativeHoles.length
                ModeButton {
                    required property int index
                    readonly property var record:pane.draft.negativeHoles[index]||null
                    objectName:record?"creationStationNegativeHole_"+record.id:""
                    width:Math.max(1,(holes.width-70-holes.spacing*(pane.draft.negativeHoles.length+1))/Math.max(1,pane.draft.negativeHoles.length))
                    height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                    labelText:record?record.id.slice(9):""
                    selected:!!record&&pane.draft.selectedNegativeId===record.id
                    Accessible.name:record?"Select hole "+record.id:""
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:if(record) pane.draft.selectNegativeHole(record.id)
                    Keys.onSpacePressed:if(record) pane.draft.selectNegativeHole(record.id)
                    onTriggered:if(record) pane.draft.selectNegativeHole(record.id)
                }
            }
            ModeButton {
                objectName:"creationStationNegativeAddHole"
                width:45;height:parent.height;textOnly:true;bordered:false;labelText:"+ Hole";labelFontSize:10
                enabled:pane.draft.negativeHoles.length<pane.draft.maxNegativeHoles;opacity:enabled?1:.35
                Accessible.name:"Add through hole"
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.addNegativeHole()
                Keys.onSpacePressed:pane.draft.addNegativeHole()
                onTriggered:pane.draft.addNegativeHole()
            }
        }
        Row {
            width:parent.width;height:24;spacing:3
            visible:!!pane.draft.selectedNegativeHole
            Repeater {
                model:[{id:"radius",label:"Radius"},{id:"chamfer",label:"Chamfer"},{id:"ellipse",label:"Ellipse"}]
                ModeButton {
                    required property var modelData
                    objectName:"creationStationNegativeKind_"+modelData.id
                    width:(parent.width-parent.spacing*2)/3;height:parent.height
                    textOnly:true;bordered:false;labelFontSize:10;labelText:modelData.label
                    selected:pane.draft.selectedNegativeHole?.kind===modelData.id
                    Accessible.name:modelData.label+" hole"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:pane.draft.setNegativeParameter("kind",modelData.id)
                    Keys.onSpacePressed:pane.draft.setNegativeParameter("kind",modelData.id)
                    onTriggered:pane.draft.setNegativeParameter("kind",modelData.id)
                }
            }
        }
        Repeater {
            model:[{id:"centerX",label:"X",min:0,max:1000},{id:"centerY",label:"Y",min:0,max:1000},
                {id:"width",label:"Width",min:25,max:1000},{id:"height",label:"Height",min:25,max:1000},
                {id:"radius",label:"Radius",min:0,max:500},{id:"cut",label:"Cut",min:0,max:500}]
            Item {
                id:row
                required property var modelData
                readonly property int value:pane.draft.selectedNegativeHole?.[modelData.id]||0
                visible:!!pane.draft.selectedNegativeHole&&(modelData.id!=="radius"||pane.draft.selectedNegativeHole.kind==="radius")&&(modelData.id!=="cut"||pane.draft.selectedNegativeHole.kind==="chamfer")
                width:parent.width;height:visible?25:0
                GohuText {width:46;height:parent.height;text:row.modelData.label;verticalAlignment:Text.AlignVCenter;color:Colors.white;font.pixelSize:10}
                SelectorSlider {
                    objectName:"creationStationNegativeSlider_"+row.modelData.id
                    x:49;width:Math.max(1,parent.width-86);height:parent.height
                    selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                    minimumValue:row.modelData.min;maximumValue:row.modelData.max;valueStep:5
                    currentValue:row.value;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9
                    accentColor:Colors.cyan
                    Accessible.name:row.modelData.label+" relative to shape, percent"
                    onValueRequested:value=>pane.draft.setNegativeParameter(row.modelData.id,value)
                }
                GohuText {anchors.right:parent.right;width:35;height:parent.height;text:Math.round(row.value/10)+"%";color:Colors.cyan;font.pixelSize:10;horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter}
            }
        }
    }
}
