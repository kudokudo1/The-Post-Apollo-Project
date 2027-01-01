import QtQuick
import QtQuick.Controls as Controls
import "../../components"
Item{
    id:root
    required property var owner
    property string area:"devices"
    signal backRequested()
    objectName:"cpuTabletPad_"+area
    Timer{id:relayout;interval:0;onTriggered:body.forceLayout()}
    Connections{target:root.owner;function onControlsChanged(){relayout.restart();}function onSelectedChanged(){relayout.restart();}}
    onVisibleChanged:if(visible)relayout.restart()
    Flickable{
        id:scroll;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+3;clip:true
        contentWidth:width;contentHeight:body.implicitHeight;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:scroll.width;spacing:5
            GohuText{width:parent.width;text:root.area==="devices"?"TABLET PAD DEVICES":root.area==="controls"?"CONTROL / MODE":"MACRO PROFILE";color:Colors.yellow;font.pixelSize:12}
            ModeButton{objectName:"cpuPadDiscover";visible:root.area==="devices";width:parent.width;height:28;textOnly:true;labelText:"DISCOVER PADS";enabled:!!root.owner&&!root.owner.busy&&!root.owner.armed&&["idle","unavailable","revoked"].includes(root.owner.status);onTriggered:root.owner.discover()}
            GohuText{visible:root.area==="devices";width:parent.width;text:root.owner?.status==="ready"&&!root.owner.devices.length?"NO NATIVE PAD OBSERVED":(root.owner?.status??"unavailable").toUpperCase();color:Colors.cyan;font.pixelSize:10}
            Repeater{model:root.area==="devices"?(root.owner?.devices??[]):[];delegate:ModeButton{
                required property int index;required property var modelData;objectName:"cpuPadDevice_"+index;width:body.width;height:32;textOnly:true;labelText:modelData.name
                selected:root.owner.selectedId===modelData.identifier;enabled:!root.owner.armed&&!root.owner.busy;onTriggered:root.owner.selectDevice(modelData.identifier)
            }}
            GohuText{visible:root.area==="controls";width:parent.width;text:"PAD GROUP";color:Colors.cyan;font.pixelSize:11}
            Item{
                id:groups;visible:root.area==="controls";width:parent.width
                readonly property int columns:Math.max(1,Math.floor(width/41))
                height:visible?Math.ceil((root.owner?.selected?.groups?.length??0)/columns)*27:0
                Repeater{model:root.area==="controls"?(root.owner?.selected?.groups??[]):[];delegate:ModeButton{
                    required property var modelData;required property int index
                    objectName:"cpuPadGroup_"+modelData.id;x:(index%groups.columns)*41;y:Math.floor(index/groups.columns)*27
                    width:38;height:24;labelText:String(modelData.id+1);textOnly:true;selected:root.owner.selectedGroup===modelData.id
                    enabled:!root.owner.armed&&!root.owner.busy;onTriggered:root.owner.selectGroup(modelData.id)
                }}
            }
            GohuText{visible:root.area==="controls";width:parent.width;text:"MODE";color:Colors.cyan;font.pixelSize:11}
            Item{
                id:modes;visible:root.area==="controls";width:parent.width
                readonly property int columns:Math.max(1,Math.floor(width/41))
                height:visible?Math.ceil((root.owner?.group?.modes??0)/columns)*27:0
                Repeater{model:root.area==="controls"?(root.owner?.group?.modes??0):0;delegate:ModeButton{
                    required property int index;objectName:"cpuPadMode_"+index
                    x:(index%modes.columns)*41;y:Math.floor(index/modes.columns)*27
                    width:38;height:24;labelText:String(index+1);textOnly:true;selected:root.owner.selectedMode===index
                    enabled:!root.owner.armed&&!root.owner.busy;onTriggered:root.owner.selectMode(index)
                }}
            }
            Item{
                visible:root.area==="controls";width:body.width
                height:visible?(root.owner?.controls?.length??0)*32:0
                Repeater{model:root.area==="controls"?(root.owner?.controls?.length??0):0;delegate:Row{
                    required property int index
                    readonly property var control:root.owner.controls[index]
                    y:index*32;width:body.width;height:28;spacing:4
                    GohuText{width:parent.width*.44;height:parent.height;text:parent.control.label;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
                    ModeButton{objectName:"cpuPadControl_"+parent.control.kind+"_"+parent.control.index+"_"+parent.control.direction;width:parent.width*.56-4;height:parent.height;textOnly:true;labelText:root.owner.actionFor(parent.control).toUpperCase();enabled:root.owner.status==="ready";onTriggered:{const a=root.owner.actions,current=root.owner.actionFor(parent.control);root.owner.setAction(parent.control,a[(a.indexOf(current)+1)%a.length]);}}
                }}
            }
            BackDaggerButton{objectName:"cpuPadBack";visible:root.area==="profile";width:parent.width;height:28;Accessible.name:"BACK TO PEN / DISPLAY";Controls.ToolTip.visible:hovered;Controls.ToolTip.text:Accessible.name;onBackRequested:root.backRequested()}
            GohuText{visible:root.area==="profile";width:parent.width;text:(root.owner?.draft?.length??0)+" EXPLICIT BINDINGS";color:Colors.cyan;font.pixelSize:12}
            ModeButton{objectName:"cpuPadArm";visible:root.area==="profile";width:parent.width;height:32;textOnly:true;labelText:"ARM PROFILE";enabled:root.owner?.status==="ready"&&root.owner.draft.length>0;selected:root.owner?.armed??false;onTriggered:root.owner.arm()}
            ModeButton{objectName:"cpuPadDisarm";visible:root.area==="profile";width:parent.width;height:32;textOnly:true;labelText:"DISARM / CLOSE SESSION";enabled:!!root.owner&&["ready","armed","arming","starting"].includes(root.owner.status);onTriggered:root.owner.disarm()}
            GohuText{visible:root.area==="profile";width:parent.width;text:"No default bindings. Arms only the named menu actions for exact observed pad controls and modes. Session closes on disarm, disconnect or pad removal. Unmapped controls retain normal application behavior.";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
        }
    }
    NeonScrollBar{id:bar;flickable:scroll;geometryHost:root;barAreaWidth:10;gutterContent:body}
}
