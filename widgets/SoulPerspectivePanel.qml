import QtQuick
import "../components"

Item {
    id:panel;objectName:"soulPerspectivePanel"
    required property var draft
    required property var viewport
    signal closeRequested()
    readonly property var rigs:draft.snapGrid.perspective3d
    readonly property var rig:draft.perspectiveRig
    readonly property bool editable:!!viewport.doc.selectedBoard&&!viewport.doc.pendingStroke&&!viewport.doc.pendingGradient&&!viewport.doc.transformActive
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:"PERSPECTIVE";backObjectName:"soulPerspectiveBack";onBackRequested:panel.closeRequested()}
    Item {
        parent:chrome.bodyHost;anchors.fill:parent
        Loader{anchors.fill:parent;active:panel.viewport.doc.perspectiveEditing;sourceComponent:SoulPerspectiveLayerControls{viewport:panel.viewport;onDoneRequested:panel.closeRequested()}}
        Flickable {
            visible:!panel.viewport.doc.perspectiveEditing;
            id:scroll;objectName:"soulPerspectiveScroll";anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true
            contentWidth:width;contentHeight:column.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column {
                id:column;width:scroll.width;spacing:4
                SoulSettingsModeButton {
                    objectName:"soulPerspectiveLayerAdd";width:parent.width;height:26;textOnly:true;labelText:"ADD 3D PERSPECTIVE LAYER"
                    enabled:panel.editable;onTriggered:{if(panel.viewport.doc.addPerspectiveLayer()){panel.draft.selectSnapMode(11);if(!panel.draft.paneButtonOpen(3,0))panel.draft.togglePaneButton(3,0);panel.closeRequested();}}
                }
                SoulSettingsModeButton {
                    objectName:"soulPerspectiveEditCurrent";width:parent.width;height:26;textOnly:true;labelText:"EDIT SELECTED 3D LAYER"
                    enabled:panel.editable&&panel.viewport.doc.isPerspectiveLayer(panel.viewport.doc.selectedLayer(panel.viewport.doc.selectedBoard))
                    onTriggered:{if(panel.viewport.beginPerspectiveEdit(panel.viewport.doc.selectedLayer(panel.viewport.doc.selectedBoard).id))panel.closeRequested()}
                }
                SoulSettingsModeButton {
                    objectName:"soulPerspectiveLayerSnap";width:parent.width;height:24;textOnly:true;labelText:"LAYER PERSPECTIVE SNAP";selected:panel.draft.snapGrid.mode===11
                    enabled:panel.editable&&!!panel.viewport.doc.classicPerspectiveSpec();onTriggered:panel.draft.selectSnapMode(selected?1:11)
                }
                SoulSettingsModeButton {
                    objectName:"soulPerspectiveAdd";width:parent.width;height:26;textOnly:true;labelText:"ADD ADVANCED 3D GRID"
                    enabled:panel.editable&&panel.rigs.rigs.length<8;opacity:enabled?1:.4
                    onTriggered:panel.draft.addPerspectiveRig()
                }
                SoulCanvasCombo{
                    objectName:"soulPerspectiveRig";width:parent.width;height:24;implicitWidth:140;model:panel.rigs.rigs.map(r=>"3D PERSPECTIVE "+r.id)
                    currentIndex:panel.rigs.rigs.findIndex(r=>r.id===panel.rigs.activeId);onActivated:index=>panel.draft.selectPerspectiveRig(panel.rigs.rigs[index].id)
                    enabled:panel.editable;Accessible.name:"Select 3D perspective grid"
                }
                SoulSettingsModeButton {
                    objectName:"soulPerspectiveSnap";width:parent.width;height:24;textOnly:true;labelText:"3D GRID SNAP";selected:panel.draft.snapGrid.mode===10
                    enabled:panel.editable;onTriggered:panel.draft.selectSnapMode(selected?1:10)
                }
                Row {
                    width:parent.width;spacing:2
                    Repeater {
                        model:[{key:"xy",label:"XY"},{key:"xz",label:"XZ"},{key:"yz",label:"YZ"}]
                        SoulSettingsModeButton {
                            required property var modelData;objectName:"soulPerspectivePlane_"+modelData.key;width:(column.width-4)/3;height:24
                            textOnly:true;labelText:modelData.label;selected:panel.rig[modelData.key]
                            enabled:panel.editable&&(!selected||[panel.rig.xy,panel.rig.xz,panel.rig.yz].filter(Boolean).length>1)
                            opacity:enabled?1:.45;onTriggered:panel.draft.setPerspectiveParameter(modelData.key,!selected)
                        }
                    }
                }
                Repeater {
                    model:[{key:"yaw",label:"YAW",lo:-180,hi:180},{key:"pitch",label:"PITCH",lo:-89,hi:89},{key:"roll",label:"ROLL",lo:-180,hi:180},{key:"fov",label:"FIELD OF VIEW",lo:20,hi:120},{key:"distance",label:"CAMERA DISTANCE",lo:2,hi:24}]
                    Column {
                        required property var modelData;width:column.width;spacing:1
                        GohuText{width:parent.width;font.pixelSize:10;color:Colors.cyan;text:parent.modelData.label+" // "+panel.rig[parent.modelData.key]+(parent.modelData.key==="distance"?"":"°")}
                        SelectorSlider{
                            objectName:"soulPerspective_"+parent.modelData.key;width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true
                            minimumValue:parent.modelData.lo;maximumValue:parent.modelData.hi;valueStep:1;currentValue:panel.rig[parent.modelData.key];enabled:panel.editable
                            onValueRequested:value=>panel.draft.setPerspectiveParameter(parent.modelData.key,Math.round(value))
                        }
                    }
                }
                SoulSettingsModeButton {
                    objectName:"soulPerspectivePlaceOrigin";width:parent.width;height:26;textOnly:true;labelText:"PLACE GRID ORIGIN"
                    enabled:panel.editable;onTriggered:{if(panel.draft.selectSnapMode(10)&&panel.draft.armSnap(10,panel.viewport.doc.selectedId)){panel.viewport.cancelFlick();panel.closeRequested();}}
                }
                SoulSettingsModeButton {
                    objectName:"soulPerspectiveReset";width:parent.width;height:26;textOnly:true;labelText:"RESET SELECTED GRID";enabled:panel.editable
                    onTriggered:panel.draft.resetPerspectiveRig()
                }
                GohuText{width:parent.width;wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.cyan;text:"XYZ WORLD PLANES // ADJUST THE CAMERA; STROKES FOLLOW PROJECTED AXES. GRID ONLY, NOT ARTWORK."}
            }
        }
        NeonScrollBar{id:bar;visible:scroll.visible;flickable:scroll;mountingParent:parent;geometryHost:parent;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
}
