import QtQuick
import "../components"
Item {
    id:root;objectName:"soulPerspectiveLayerControls"
    required property var viewport
    readonly property var doc:viewport.doc
    readonly property var selectedLayer:doc.selectedLayer(doc.selectedBoard)
    readonly property var stage:doc.perspectiveStage()
    readonly property bool active:doc.perspectiveEditing&&!!stage&&!!selectedLayer
    readonly property bool targetEditable:active&&!doc.layerLocked(doc.selectedBoard,selectedLayer)
    readonly property bool stageEditable:active&&!doc.layerLocked(doc.selectedBoard,stage)
    signal doneRequested()
    component Field:Item {
        id:field
        required property var record
        required property string key
        required property string caption
        required property real minimum
        required property real maximum
        property bool integral:false
        property bool editable:false
        readonly property real value:record?.perspective3d?.[key]??0
        width:parent.width;height:24
        GohuText{objectName:"soulPerspectiveFieldLabel_"+field.key;width:Math.min(95,parent.width*.52);height:parent.height;text:field.caption;verticalAlignment:Text.AlignVCenter;font.pixelSize:10;color:Colors.white;elide:Text.ElideRight}
        Rectangle {
            x:Math.min(95,parent.width*.52);width:parent.width-x;height:parent.height;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.yellow:Colors.rose
            ApolloTextInput {
                id:input;objectName:"soulPerspectiveField_"+field.key
                anchors.fill:parent;anchors.margins:3;selectByMouse:true;clip:true;enabled:field.editable;font.pixelSize:10;color:Colors.white
                text:field.value.toFixed(field.integral?0:1);verticalAlignment:TextInput.AlignVCenter;Accessible.name:field.caption
                validator:DoubleValidator{bottom:field.minimum;top:field.maximum;decimals:field.integral?0:1;notation:DoubleValidator.StandardNotation}
                function restore(){text=field.value.toFixed(field.integral?0:1);}
                onEditingFinished:{const n=Number(text),valid=acceptableInput&&text.trim()&&Number.isFinite(n),owner=root.doc,id=field.record?.id,key=field.key,to=field.integral?Math.round(n):n;restore();if(valid&&id)owner.setPerspectiveParameter(id,key,to);}
                Keys.onEscapePressed:event=>{restore();root.viewport.forceActiveFocus();event.accepted=true;}
                Connections{target:field;function onValueChanged(){input.restore();}}
            }
        }
    }
    Flickable {
        id:scroll;objectName:"soulPerspectiveLayerControlsScroll";anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:body.implicitHeight
        Column {
            id:body;width:scroll.width;spacing:3
            GohuText{width:parent.width;height:17;text:"EDIT 3D PERSPECTIVE";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
            GohuText{width:parent.width;height:16;text:root.selectedLayer?.name??"";font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight}
            Row {
                width:parent.width;spacing:2
                ModeButton{objectName:"soulPerspectiveAddBox";width:(parent.width-2)/2;height:24;labelText:"+ BOX";textOnly:true;bordered:true;enabled:root.stageEditable&&root.targetEditable;opacity:enabled?1:.4;onTriggered:root.doc.addPerspectivePrimitive("box")}
                ModeButton{objectName:"soulPerspectiveAddPlane";width:(parent.width-2)/2;height:24;labelText:"+ PLANE";textOnly:true;bordered:true;enabled:root.stageEditable&&root.targetEditable;opacity:enabled?1:.4;onTriggered:root.doc.addPerspectivePrimitive("plane")}
            }
            StarCheckModeButton{objectName:"soulPerspectiveShowArtwork";width:parent.width;height:24;labelText:"SHOW ARTWORK";selected:root.viewport.sceneArtworkVisible;onTriggered:root.viewport.toggleSceneArtwork()}
            ModeButton{objectName:"soulPerspectiveSceneDone";width:parent.width;height:24;labelText:"DONE";textOnly:true;bordered:true;onTriggered:{root.viewport.endPerspectiveEdit();root.doneRequested()}}
            GohuText{width:parent.width;height:15;text:"DIMENSIONS (CM)";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
            Repeater {
                model:root.selectedLayer?.perspective3d?.role==="box"?[{key:"width",caption:"X WIDTH"},{key:"height",caption:"Y HEIGHT"},{key:"depth",caption:"Z DEPTH"}]:[{key:"width",caption:"X WIDTH"},{key:"depth",caption:"Z DEPTH"}]
                Field{required property var modelData;record:root.selectedLayer;key:modelData.key;caption:modelData.caption;minimum:1;maximum:1000;editable:root.targetEditable}
            }
            Repeater {
                model:root.selectedLayer?.perspective3d?.role==="stage"?[]:[{key:"x",caption:"X POSITION"},{key:"y",caption:"Y POSITION"},{key:"z",caption:"Z POSITION"}]
                Field{required property var modelData;record:root.selectedLayer;key:modelData.key;caption:modelData.caption;minimum:-1000;maximum:1000;editable:root.targetEditable}
            }
            GohuText{width:parent.width;height:15;visible:root.selectedLayer?.perspective3d?.role!=="stage";text:"OBJECT ROTATION (°)";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
            Repeater{
                model:root.selectedLayer?.perspective3d?.role==="stage"?[]:[{key:"rotationX",caption:"ROTATE X"},{key:"rotationY",caption:"ROTATE Y"},{key:"rotationZ",caption:"ROTATE Z"}]
                Field{required property var modelData;record:root.selectedLayer;key:modelData.key;caption:modelData.caption;minimum:-180;maximum:180;editable:root.targetEditable}
            }
            ModeButton{objectName:"soulPerspectiveGroundObject";width:parent.width;height:24;visible:root.selectedLayer?.perspective3d?.role!=="stage";textOnly:true;bordered:true;labelText:"GROUND OBJECT";enabled:root.targetEditable;opacity:enabled?1:.45;onTriggered:root.doc.groundPerspectiveObject()}
            ModeButton{objectName:"soulPerspectiveUseSnapTarget";width:parent.width;height:24;textOnly:true;bordered:true;labelText:selected?"CLASSIC SNAP TARGET":"USE AS SNAP TARGET";selected:root.doc.selectedBoard?.classicPerspectiveTargetId===root.selectedLayer?.id;enabled:root.active;onTriggered:{if(root.doc.setClassicPerspectiveTarget(root.selectedLayer.id))root.viewport.selectSnapMode(11)}}
            GohuText{width:parent.width;height:15;visible:root.selectedLayer?.perspective3d?.role!=="box";text:"PLANE-LOCAL DIVISIONS";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
            Repeater {
                model:root.selectedLayer?.perspective3d?.role==="box"?[]:[{key:"divX",caption:"X SIDE"},{key:"divZ",caption:"Y SIDE"}]
                Field{required property var modelData;record:root.selectedLayer;key:modelData.key;caption:modelData.caption;minimum:1;maximum:64;editable:root.targetEditable;integral:true}
            }
            GohuText{width:parent.width;wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.cyan;text:"Operation: left drag along ground, right drag world height; handles resize. Use Camera Tool for the shared camera; dimensions are independent."}
            GohuText{width:parent.width;wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.yellow;visible:root.active&&!root.targetEditable;text:"SELECTED LAYER IS LOCKED"}
        }
    }
    NeonScrollBar{id:bar;flickable:scroll;mountingParent:root;geometryHost:root;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
}
