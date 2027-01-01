import QtQuick
import Quickshell
import "../../components"

Item{
    id:root
    objectName:"cpuTabletSettings_"+area
    required property var owner
    property string area:"devices"
    signal calibrationRequested()
    signal padRequested()
    property bool padAvailable:false
    function changeRegion(index,delta){const v=owner.regionDraft?.slice();if(!v)return false;v[index]+=delta;return owner.stageRegion(v[0],v[1],v[2],v[3]);}
    function reveal(item){if(!item)return false;const p=item.mapToItem(body,0,0);if(p.y<scroll.contentY)scroll.contentY=p.y;else if(p.y+item.height>scroll.contentY+scroll.height)scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,p.y+item.height-scroll.height));return true;}
    Flickable{
        id:scroll;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+3;clip:true
        contentWidth:width;contentHeight:body.implicitHeight;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:scroll.width;spacing:5
            GohuText{width:parent.width;text:root.area==="devices"?"TABLET / PEN DEVICES":root.area==="output"?"TARGET DISPLAY":"MAPPING / CALIBRATION";color:Colors.yellow;font.pixelSize:12}
            ModeButton{objectName:"cpuTabletRefresh";visible:root.area==="devices";width:parent.width;height:26;textOnly:true;labelText:root.owner.busy?"READING":"REFRESH TABLETS";enabled:!root.owner.busy;onTriggered:root.owner.refresh()}
            GohuText{visible:root.area==="devices";width:parent.width;text:root.owner.status==="sampled"?(root.owner.devices.length?"SELECT DEVICE":"NO TABLET TOOL OBSERVED"):root.owner.status.toUpperCase();color:Colors.cyan;wrapMode:Text.Wrap;font.pixelSize:10}
            Repeater{model:root.area==="devices"?root.owner.devices:[];delegate:ModeButton{
                required property var modelData;required property int index;objectName:"cpuTabletDevice_"+index;width:body.width;height:32;textOnly:true
                labelText:modelData.name;selected:root.owner.selectedDeviceId===modelData.identifier;onTriggered:root.owner.selectDevice(modelData.identifier)
            }}
            Repeater{model:root.area==="output"?root.owner.outputs:[];delegate:ModeButton{
                required property var modelData;required property int index;objectName:"cpuTabletOutput_"+index;width:body.width;height:32;textOnly:true
                labelText:modelData.name;selected:root.owner.selectedOutputName===modelData.name;onTriggered:root.owner.selectOutput(modelData.name)
            }}
            GohuText{visible:root.area==="output";width:parent.width;text:root.owner.selectedOutput?"LOGICAL OUTPUT // "+root.owner.selectedOutput.transform:"SELECT THE TABLET DISPLAY OR TARGET MONITOR";color:Colors.cyan;wrapMode:Text.Wrap;font.pixelSize:11}
            Row{
                visible:root.area==="output"&&!!root.owner.selectedOutput;width:parent.width;height:visible?26:0;spacing:3
                ModeButton{objectName:"cpuTabletMapWhole";width:(parent.width-3)/2;height:26;textOnly:true;labelText:"OUTPUT";selected:root.owner.mappingKind==="output";onTriggered:root.owner.setMappingKind("output")}
                ModeButton{objectName:"cpuTabletMapRegion";width:(parent.width-3)/2;height:26;textOnly:true;labelText:"REGION";selected:root.owner.mappingKind==="region";onTriggered:root.owner.setMappingKind("region")}
            }
            Column{
                visible:root.area==="output"&&root.owner.mappingKind==="region"&&!!root.owner.regionDraft;width:parent.width;spacing:3
                GohuText{width:parent.width;text:"LOGICAL REGION DRAFT";color:Colors.cyan;font.pixelSize:10}
                Repeater{model:["X","Y","WIDTH","HEIGHT"];delegate:Row{
                    required property string modelData;required property int index;width:parent.width;height:23;spacing:3
                    GohuText{width:parent.width*.45;height:parent.height;text:modelData;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                    ModeButton{objectName:"cpuTabletRegionMinus_"+index;width:22;height:parent.height;textOnly:true;labelText:"−";enabled:root.owner.regionDraft!==null;onTriggered:root.changeRegion(index,-16)}
                    GohuText{width:Math.max(0,parent.width*.55-50);height:parent.height;text:String(root.owner.regionDraft?.[index]??"");color:Colors.cyan;font.pixelSize:11;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter}
                    ModeButton{objectName:"cpuTabletRegionPlus_"+index;width:22;height:parent.height;textOnly:true;labelText:"+";enabled:root.owner.regionDraft!==null;onTriggered:root.changeRegion(index,16)}
                }}
            }
            ModeButton{objectName:"cpuTabletPadOpen";visible:root.area==="details"&&root.padAvailable;width:parent.width;height:28;textOnly:true;labelText:"TABLET PAD CONTROLS";onTriggered:root.padRequested()}
            GohuText{visible:root.area==="details";width:parent.width;text:root.owner.selectedDevice?.verified?"VERIFIED CURRENT MAPPING // "+(root.owner.selectedDevice.mapping.output||"REGION"): "EXACT CURRENT MAPPING UNAVAILABLE";color:Colors.cyan;wrapMode:Text.Wrap;font.pixelSize:11}
            ModeButton{objectName:"cpuTabletCalibrate";visible:root.area==="details";width:parent.width;height:32;textOnly:true;labelText:"FOUR-CORNER TEST";enabled:root.owner.canCalibrate;onTriggered:root.calibrationRequested()}
            GohuText{visible:root.area==="details";width:parent.width;text:root.owner.stagedMatrix?"MATRIX DRAFT // "+root.owner.stagedMatrix.map(v=>v.toFixed(3)).join("  "):"Calibration requires one identified pen already mapped to a verified normal-orientation display. No automatic pairing.";color:Colors.white;wrapMode:Text.Wrap;font.pixelSize:11}
            ModeButton{objectName:"cpuTabletMapPreview";visible:root.area==="details";width:parent.width;height:32;textOnly:true;labelText:"PREVIEW / APPLY";enabled:root.owner.previewAvailable}
            GohuText{visible:root.area==="details";width:parent.width;text:"Guarded host preview not activated. No display enable, mirror, input remap or matrix write.";color:Colors.yellow;wrapMode:Text.Wrap;font.pixelSize:10}
        }
    }
    NeonScrollBar{id:bar;flickable:scroll;geometryHost:root;barAreaWidth:10;gutterContent:body}
}
