import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format

Item {
    id:editor
    objectName:"creationStationCanvasVerticalDividerPane"
    required property var formatPane
    readonly property var rows:formatPane.selectedFormat.verticalDividers||[]
    property string selectedId:""
    readonly property var selectedRow:rows.find(r=>r.id===selectedId)??null
    onRowsChanged:if(!selectedRow)selectedId=rows[0]?.id??""
    Connections {
        target:formatPane.draft
        function onSelectedShapeIdChanged(){editor.selectedId=editor.rows[0]?.id??""}
    }
    function add(){
        if(rows.length>=6)return;
        const id=[1,2,3,4,5,6].map(n=>"vertical-"+n).find(id=>!rows.some(r=>r.id===id));
        if(formatPane.updateFormat({verticalDividers:rows.concat([Format.verticalDefaults(id)])}))selectedId=id;
    }
    function remove(){
        if(!selectedRow)return;
        formatPane.updateFormat({verticalDividers:rows.filter(r=>r.id!==selectedId)});
    }
    function edit(change){
        if(!selectedRow)return;
        formatPane.updateFormat({verticalDividers:rows.map(r=>r.id===selectedId?Object.assign({},r,change):r)});
    }
    Flickable {
        id:view
        objectName:"creationStationFormatVerticalScroll"
        anchors.fill:parent;anchors.rightMargin:rail.reservedExtent+3
        contentWidth:width;contentHeight:fields.implicitHeight
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        function reveal(item){
            const y=item.mapToItem(fields,0,0).y;
            if(y<contentY)contentY=y;else if(y+item.height>contentY+height)contentY=y+item.height-height;
        }
        Column {
            id:fields
            width:view.width;spacing:3
            Row {
                width:parent.width;height:24;spacing:3
                Repeater {
                    model:["Add","Remove"]
                    ModeButton {
                        required property string modelData
                        objectName:"creationStationFormatVertical"+modelData
                        width:(fields.width-3)/2;height:24;textOnly:true;bordered:false
                        labelText:modelData==="Add"?"+ Divider":"− Selected";labelFontSize:10
                        enabled:modelData==="Add"?editor.rows.length<6:!!editor.selectedRow
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onActiveFocusChanged:if(activeFocus)view.reveal(this)
                        onTriggered:modelData==="Add"?editor.add():editor.remove()
                        Keys.onReturnPressed:modelData==="Add"?editor.add():editor.remove()
                        Keys.onSpacePressed:modelData==="Add"?editor.add():editor.remove()
                        onWheel:wheel=>rail.handleWheel(wheel)
                    }
                }
            }
            Flow {
                width:parent.width;spacing:3
                Repeater {
                    model:editor.rows
                    ModeButton {
                        required property var modelData
                        objectName:"creationStationFormatVerticalSelect_"+modelData.id
                        width:(fields.width-6)/3;height:24;textOnly:true;bordered:false
                        labelText:"Line "+modelData.id.split("-")[1];labelFontSize:10
                        selected:editor.selectedId===modelData.id
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onActiveFocusChanged:if(activeFocus)view.reveal(this)
                        onTriggered:editor.selectedId=modelData.id
                        Keys.onReturnPressed:editor.selectedId=modelData.id
                        Keys.onSpacePressed:editor.selectedId=modelData.id
                        onWheel:wheel=>rail.handleWheel(wheel)
                    }
                }
            }
            GohuText {visible:!editor.selectedRow;text:"No vertical dividers";color:Colors.white;font.pixelSize:10}
            Repeater {
                model:[{key:"position",label:"Position X",min:0,max:100,unit:"%"},
                    {key:"offset",label:"Position Y",min:0,max:100,unit:"%"},
                    {key:"dividerLength",label:"Length",min:10,max:100,unit:"%"},
                    {key:"dividerThickness",label:"Width",min:1,max:8,unit:"px"},
                    {key:"repeatCount",label:"Repeats",min:2,max:24,unit:""},
                    {key:"markSize",label:"Mark / gap",min:15,max:90,unit:"%"}]
                Item {
                    id:parameter
                    required property var modelData
                    width:fields.width;height:25;visible:!!editor.selectedRow
                    GohuText {width:72;height:parent.height;text:parameter.modelData.label;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                    SelectorSlider {
                        objectName:"creationStationFormatVertical_"+parameter.modelData.key
                        x:72;width:Math.max(1,parent.width-109);height:parent.height
                        selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                        minimumValue:parameter.modelData.min;maximumValue:parameter.modelData.max;valueStep:1
                        currentValue:editor.selectedRow?.[parameter.modelData.key]??parameter.modelData.min
                        showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9
                        accentColor:Colors.cyan;Accessible.name:parameter.modelData.label
                        onActiveFocusChanged:if(activeFocus)view.reveal(this)
                        onValueRequested:value=>{const c={};c[parameter.modelData.key]=value;editor.edit(c)}
                    }
                    GohuText {anchors.right:parent.right;width:34;height:parent.height;text:(editor.selectedRow?.[parameter.modelData.key]??0)+parameter.modelData.unit;color:Colors.cyan;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight}
                }
            }
            Repeater {
                model:[{key:"dividerPattern",label:"PATTERN",choices:["solid","dash","dot","wave","star","double","zigzag"]},
                    {key:"endpoint",label:"ENDPOINTS",choices:["none","diamond","star","cap"]}]
                Column {
                    id:choices
                    required property var modelData
                    width:fields.width;spacing:3;visible:!!editor.selectedRow
                    GohuText {text:choices.modelData.label;color:Colors.white;font.pixelSize:10}
                    Flow {
                        width:parent.width;spacing:3
                        Repeater {
                            model:choices.modelData.choices
                            ModeButton {
                                required property string modelData
                                objectName:"creationStationFormatVertical_"+choices.modelData.key+"_"+modelData
                                width:(fields.width-9)/4;height:24;textOnly:true;bordered:false;labelText:modelData;labelFontSize:9
                                selected:editor.selectedRow?.[choices.modelData.key]===modelData
                                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                function choose(){const c={};c[choices.modelData.key]=modelData;editor.edit(c)}
                                onTriggered:choose();Keys.onReturnPressed:choose();Keys.onSpacePressed:choose()
                                onActiveFocusChanged:if(activeFocus)view.reveal(this)
                                onWheel:wheel=>rail.handleWheel(wheel)
                            }
                        }
                    }
                }
            }
            ModeButton {
                objectName:"creationStationFormatVerticalGlow"
                visible:!!editor.selectedRow;width:parent.width;height:24;textOnly:true;bordered:false;labelText:"Prism glow";labelFontSize:10
                selected:editor.selectedRow?.dividerGlow===true
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                onTriggered:editor.edit({dividerGlow:!selected})
                Keys.onReturnPressed:editor.edit({dividerGlow:!selected})
                onActiveFocusChanged:if(activeFocus)view.reveal(this)
                onWheel:wheel=>rail.handleWheel(wheel)
            }
            GohuText {visible:!!editor.selectedRow;text:"COLOR";color:Colors.white;font.pixelSize:10}
            Flow {
                width:parent.width;spacing:3;visible:!!editor.selectedRow
                Repeater {
                    model:editor.formatPane.swatches
                    CreationStationSwatchButton {
                        swatchInk:modelData.hex??Colors.white;swatchStyled:modelData.hex!==null
                        required property var modelData
                        objectName:"creationStationFormatVerticalColor_"+modelData.id
                        width:modelData.id==="default"?48:22;height:24
                        label:modelData.id==="default"?"Frame":"";labelPixelSize:9;contentPadding:2
                        accentColor:modelData.hex??Colors.white;idleForegroundColor:accentColor
                        idleFillColor:modelData.hex===null?Colors.black:art.faceFill
                        contentGlowSource:modelData.hex===null?labelItem:art.glyphItem
                        trackCustomGlowLocally:modelData.hex!==null
                        CreationStationColorSwatch {id:art;anchors.fill:parent;anchors.margins:1;visible:modelData.hex!==null;ink:modelData.hex??Colors.white}
                        selected:editor.selectedRow?.color===modelData.hex
                        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                        Accessible.name:modelData.label+" divider color"
                        onLeftClicked:editor.edit({color:modelData.hex})
                        Keys.onReturnPressed:editor.edit({color:modelData.hex})
                        Keys.onSpacePressed:editor.edit({color:modelData.hex})
                        onActiveFocusChanged:if(activeFocus)view.reveal(this)
                        onWheel:wheel=>rail.handleWheel(wheel)
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id:rail;flickable:view;orientation:Qt.Vertical
        x:view.x+view.width+3;y:view.y;height:view.height;preserveDragOffset:true
    }
}
