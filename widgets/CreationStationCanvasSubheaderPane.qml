import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format

Item {
    id:editor
    objectName:"creationStationCanvasSubheaderPane"
    required property var formatPane
    readonly property var rows:formatPane.selectedFormat.subheaders||[]
    property string selectedId:""
    readonly property var selectedRow:rows.find(row=>row.id===selectedId)??null
    readonly property string selectedTitle:selectedRow?.title??""
    onSelectedIdChanged:titleField.text=selectedTitle
    onSelectedTitleChanged:titleField.text=selectedTitle
    onRowsChanged:if(!selectedRow)selectedId=rows[0]?.id??""
    Connections {
        target:formatPane.draft
        function onSelectedShapeIdChanged(){
            editor.selectedId=editor.rows[0]?.id??"";
            titleField.text=editor.selectedTitle;
        }
    }
    function add(){
        if(rows.length>=6)return false;
        const nextId=[1,2,3,4,5,6].map(n=>"subheader-"+n).find(id=>!rows.some(row=>row.id===id));
        const row={id:nextId,title:"SUBHEADER "+nextId.split("-")[1],placement:"top",size:12,gap:4,divider:false};
        if(!formatPane.updateFormat({subheaders:rows.concat([row])}))return false;
        selectedId=nextId;return true;
    }
    function remove(){
        if(!selectedRow)return false;
        const index=rows.findIndex(row=>row.id===selectedId), next=rows.filter(row=>row.id!==selectedId);
        if(!formatPane.updateFormat({subheaders:next}))return false;
        selectedId=next[Math.min(index,next.length-1)]?.id??"";return true;
    }
    function edit(change){
        if(!selectedRow)return false;
        const id=selectedId;
        return formatPane.updateFormat({subheaders:rows.map(row=>row.id===id?Object.assign({},row,change):row)});
    }
    function commitTitle(){
        if(!selectedRow||!Format.validTitle(titleField.text))return false;
        return edit({title:titleField.text});
    }
    Flickable {
        id:view
        objectName:"creationStationFormatSubheaderScroll"
        anchors.fill:parent;anchors.rightMargin:rail.reservedExtent+2
        contentWidth:width;contentHeight:fields.implicitHeight
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        interactive:contentHeight>height
        function reveal(item){
            const y=item.mapToItem(fields,0,0).y;
            if(y<contentY)contentY=y;
            else if(y+item.height>contentY+height)contentY=y+item.height-height;
        }
        Column {
            id:fields
            width:view.width;spacing:3
            Row {
                width:parent.width;height:24;spacing:3
                ModeButton {
                    objectName:"creationStationFormatSubheaderAdd"
                    width:(parent.width-parent.spacing)/2;height:parent.height
                    textOnly:true;bordered:false;labelFontSize:10;labelText:"+ Subheader"
                    enabled:editor.rows.length<6
                    Accessible.name:"Add independent subheader"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onTriggered:editor.add();Keys.onReturnPressed:editor.add();Keys.onSpacePressed:editor.add()
                    onWheel:wheel=>rail.handleWheel(wheel)
                }
                ModeButton {
                    objectName:"creationStationFormatSubheaderRemove"
                    width:(parent.width-parent.spacing)/2;height:parent.height
                    textOnly:true;bordered:false;labelFontSize:10;labelText:"− Selected"
                    enabled:!!editor.selectedRow
                    Accessible.name:"Remove selected subheader"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onTriggered:editor.remove();Keys.onReturnPressed:editor.remove();Keys.onSpacePressed:editor.remove()
                    onWheel:wheel=>rail.handleWheel(wheel)
                }
            }
            Flow {
                width:parent.width;spacing:3
                Repeater {
                    model:editor.rows
                    ModeButton {
                        required property var modelData
                        objectName:"creationStationFormatSubheaderSelect_"+modelData.id
                        width:(fields.width-6)/3;height:24
                        textOnly:true;bordered:false;labelFontSize:9
                        labelText:modelData.title.length>13?modelData.title.slice(0,12)+"…":modelData.title
                        Accessible.name:"Select "+modelData.title
                        selected:editor.selectedId===modelData.id
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onTriggered:editor.selectedId=modelData.id
                        Keys.onReturnPressed:editor.selectedId=modelData.id
                        Keys.onSpacePressed:editor.selectedId=modelData.id
                        onWheel:wheel=>rail.handleWheel(wheel)
                    }
                }
            }
            GohuText {
                width:parent.width;height:12;visible:!editor.selectedRow
                text:"NO SUBHEADERS // ADD ONE";color:Colors.cyan;font.pixelSize:10;elide:Text.ElideRight
            }
            Row {
                width:parent.width;height:29;spacing:4;visible:!!editor.selectedRow
                SurfaceFrame {
                    width:Math.max(1,parent.width-66);height:parent.height
                    fillColor:Colors.black;borderColor:Colors.cyan;borderWidth:1
                    PromptCompactInput {
                        id:titleField
                        objectName:"creationStationFormatSubheaderTitle"
                        anchors.fill:parent;anchors.margins:4
                        text:editor.selectedTitle
                        color:Colors.white;font.pixelSize:12
                        useNativeCaret:false;maximumLength:64
                        verticalAlignment:TextInput.AlignVCenter
                        accessibleName:"Subheader title, enter to set"
                        onAccepted:editor.commitTitle()
                        onActiveFocusChanged:if(activeFocus)view.reveal(this)
                    }
                }
                ModeButton {
                    objectName:"creationStationFormatSubheaderSetTitle"
                    width:62;height:parent.height
                    textOnly:true;bordered:false;labelFontSize:10;labelText:"Set Title"
                    enabled:Format.validTitle(titleField.text)&&titleField.text!==editor.selectedTitle
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onTriggered:editor.commitTitle();Keys.onReturnPressed:editor.commitTitle()
                }
            }
            Row {
                width:parent.width;height:24;spacing:3;visible:!!editor.selectedRow
                GohuText {
                    width:58;height:parent.height;text:"Position";color:Colors.white;font.pixelSize:10
                    verticalAlignment:Text.AlignVCenter
                }
                Repeater {
                    model:["top","bottom"]
                    ModeButton {
                        required property string modelData
                        objectName:"creationStationFormatSubheaderPlacement_"+modelData
                        width:(fields.width-64)/2;height:24
                        textOnly:true;bordered:false;labelFontSize:10;labelText:modelData
                        selected:editor.selectedRow?.placement===modelData
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onTriggered:editor.edit({placement:modelData})
                        Keys.onReturnPressed:editor.edit({placement:modelData})
                        onWheel:wheel=>rail.handleWheel(wheel)
                    }
                }
            }
            Repeater {
                model:[{key:"size",label:"Text size",min:8,max:28},{key:"gap",label:"Spacing",min:0,max:24}]
                Item {
                    id:param
                    required property var modelData
                    width:fields.width;height:25;visible:!!editor.selectedRow
                    GohuText {width:66;height:parent.height;text:param.modelData.label;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                    SelectorSlider {
                        objectName:"creationStationFormatSubheader_"+param.modelData.key
                        x:66;width:Math.max(1,parent.width-102);height:parent.height
                        selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                        minimumValue:param.modelData.min;maximumValue:param.modelData.max;valueStep:1
                        currentValue:editor.selectedRow?.[param.modelData.key]??param.modelData.min
                        showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9
                        accentColor:Colors.cyan;Accessible.name:param.modelData.label+" subheader"
                        onActiveFocusChanged:if(activeFocus)view.reveal(this)
                        onValueRequested:value=>{const change={};change[param.modelData.key]=value;editor.edit(change)}
                    }
                    GohuText {
                        anchors.right:parent.right;width:34;height:parent.height
                        text:(editor.selectedRow?.[param.modelData.key]??0)+"px";color:Colors.cyan;font.pixelSize:10
                        verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight
                    }
                }
            }
            ModeButton {
                objectName:"creationStationFormatSubheaderDivider"
                width:parent.width;height:24;visible:!!editor.selectedRow
                textOnly:true;bordered:false;labelFontSize:10;labelText:"Subheader Divider"
                selected:editor.selectedRow?.divider===true
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                onTriggered:editor.edit({divider:!selected});Keys.onReturnPressed:editor.edit({divider:!selected})
                onWheel:wheel=>rail.handleWheel(wheel)
            }
            GohuText {
                width:parent.width;text:"INWARD FROM HEADER // 6 MAX"
                color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
            }
            GohuText {
                width:parent.width;text:"SMALL SHAPES MAY HIDE ROWS"
                color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
            }
        }
    }
    NeonScrollBar {
        id:rail;objectName:"creationStationFormatSubheaderScrollbar"
        flickable:view;geometryMode:"box";geometryHost:editor
        handleStyle:"bar";visible:scrollable
    }
}
