import QtQuick
import "../components"
Item{
    id:panel;objectName:"soulPerspectiveCameraControls"
    required property var viewport
    readonly property var target:viewport.cameraTarget
    readonly property bool editable:!!target?.editable&&!viewport.cameraOrbit
    readonly property var record:viewport.cameraReadback
    readonly property string stageId:target?.kind==="scene"?target.stageId:""
    property int selectedViewId:0
    onStageIdChanged:selectedViewId=0
    readonly property var savedViews:stageId?target.record.cameraViews?.views??[]:[]
    readonly property int activeSavedView:savedViews.some(v=>v.id===selectedViewId)?selectedViewId:savedViews[0]?.id??0
    Flickable{
        id:scroll;objectName:"soulCameraControlsScroll";anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true
        contentWidth:width;contentHeight:column.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        Column{
            id:column;width:scroll.width;spacing:3
            GohuText{width:parent.width;height:16;text:"CAMERA";font.pixelSize:11;color:Colors.yellow;elide:Text.ElideRight}
            GohuText{width:parent.width;wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.cyan;text:panel.target?.name??"Select a 3D layer or Advanced 3D grid"}
            GohuText{width:parent.width;wrapMode:Text.Wrap;font.pixelSize:9;color:Colors.white;visible:!!panel.target;text:"Left drag: orbit. Right drag: camera pan. Wheel: camera dolly. Canvas zoom and object positions stay unchanged."}
            ModeButton{resetArtwork:true;objectName:"soulCameraResetPose";width:parent.width;height:24;textOnly:true;labelText:"RESET POSE";bordered:true;enabled:panel.editable;opacity:enabled?1:.35;onTriggered:panel.viewport.resetCameraTool()}
            Column{
                width:parent.width;spacing:3;visible:panel.stageId!==""
                StarCheckModeButton{objectName:"soulCameraShowArtwork";width:parent.width;height:24;labelText:"SHOW ARTWORK";selected:panel.viewport.sceneArtworkVisible;onTriggered:panel.viewport.toggleSceneArtwork()}
                GohuText{width:parent.width;height:15;text:"SAVED CAMERA VIEWS";font.pixelSize:10;color:Colors.yellow}
                SoulCanvasCombo{id:views;objectName:"soulCameraSavedViews";width:parent.width;height:24;implicitWidth:100
                    model:panel.savedViews.map(v=>"VIEW "+v.id)
                    currentIndex:panel.savedViews.findIndex(v=>v.id===panel.activeSavedView)
                    enabled:panel.savedViews.length>0;Accessible.name:"Saved scene camera poses"
                    onActivated:i=>panel.selectedViewId=panel.savedViews[i]?.id??0}
                Row{width:parent.width;spacing:3
                    ModeButton{objectName:"soulCameraSaveView";width:(parent.width-3)/2;height:24;textOnly:true;bordered:true;labelText:"ADD VIEW";enabled:panel.editable&&panel.savedViews.length<8;opacity:enabled?1:.4;onTriggered:{const id=panel.viewport.editCameraView("add");if(id)panel.selectedViewId=id}}
                    ModeButton{objectName:"soulCameraUpdateView";width:(parent.width-3)/2;height:24;textOnly:true;bordered:true;labelText:"UPDATE";enabled:panel.editable&&panel.activeSavedView>0;opacity:enabled?1:.4;onTriggered:panel.viewport.editCameraView("update",panel.activeSavedView)}
                }
                Row{width:parent.width;spacing:3
                    ModeButton{objectName:"soulCameraRecallView";width:(parent.width-3)/2;height:24;textOnly:true;bordered:true;labelText:"RECALL";enabled:panel.editable&&panel.activeSavedView>0;opacity:enabled?1:.4;onTriggered:panel.viewport.editCameraView("recall",panel.activeSavedView)}
                    ModeButton{objectName:"soulCameraRemoveView";width:(parent.width-3)/2;height:24;textOnly:true;bordered:true;labelText:"REMOVE";enabled:panel.editable&&panel.activeSavedView>0;opacity:enabled?1:.4;onTriggered:{if(panel.viewport.editCameraView("remove",panel.activeSavedView))panel.selectedViewId=0}}
                }
            }
            Repeater{
                model:[{key:"yaw",label:"YAW",lo:-180,hi:180},{key:"pitch",label:"PITCH",lo:-89,hi:89},{key:"roll",label:"ROLL",lo:-180,hi:180},{key:"fov",label:"FIELD OF VIEW",lo:20,hi:120},{key:"distance",label:"DISTANCE",lo:2,hi:24},{key:"panRight",label:"PAN RIGHT",lo:-16,hi:16,step:.25},{key:"panUp",label:"PAN UP",lo:-16,hi:16,step:.25}]
                Column{
                    required property var modelData;width:column.width;spacing:1;visible:!!panel.target
                    Row{
                        width:parent.width;height:23;spacing:2
                        GohuText{width:Math.max(1,parent.width-45);height:parent.height;text:parent.parent.modelData.label;color:Colors.white;font.pixelSize:10;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
                        Rectangle{
                            width:43;height:parent.height;color:Colors.dark;border.width:1;border.color:numberInput.activeFocus?Colors.yellow:Colors.rose
                            ApolloTextInput{
                                id:numberInput;objectName:"soulCameraField_"+parent.parent.parent.modelData.key;anchors.fill:parent;anchors.margins:2;color:Colors.cyan;font.pixelSize:10;verticalAlignment:TextInput.AlignVCenter;selectByMouse:true;enabled:panel.editable
                                readonly property real actual:panel.record?.[parent.parent.parent.modelData.key]??0
                                text:String(actual);validator:DoubleValidator{bottom:numberInput.parent.parent.parent.modelData.lo;top:numberInput.parent.parent.parent.modelData.hi;decimals:numberInput.parent.parent.parent.modelData.step?3:0;notation:DoubleValidator.StandardNotation}
                                onActualChanged:if(!activeFocus)text=String(actual)
                                onEditingFinished:{const n=Number(text),k=parent.parent.parent.modelData.key,ok=acceptableInput&&text.trim()!=="";text=String(actual);if(ok)panel.viewport.setCameraToolValue(k,n);text=String(actual);}
                                Accessible.name:parent.parent.parent.modelData.label
                            }
                        }
                    }
                    SelectorSlider{
                        objectName:"soulCameraSlider_"+parent.modelData.key;width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true
                        minimumValue:parent.modelData.lo;maximumValue:parent.modelData.hi;valueStep:parent.modelData.step??1;currentValue:panel.record?.[parent.modelData.key]??0;enabled:panel.editable
                        onValueRequested:value=>panel.viewport.setCameraToolValue(parent.modelData.key,value)
                    }
                }
            }
            GohuText{width:parent.width;wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.yellow;visible:!!panel.target&&!panel.target.editable;text:"LOCKED 3D LAYER / STAGE"}
            GohuText{width:parent.width;wrapMode:Text.Wrap;font.pixelSize:9;color:Colors.cyan;visible:panel.target?.kind==="advanced";text:"Advanced grid pose is a workspace preference. Scene camera edits use document Undo."}
        }
    }
    NeonScrollBar{id:bar;flickable:scroll;mountingParent:panel;geometryHost:panel;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
}
