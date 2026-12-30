import QtQuick
import QtQuick.Controls as Controls
import "../components"
Item{
    id:root
    objectName:"soulToolGroupPane"
    required property var draft
    required property var doc
    readonly property string key:draft.paneOneActiveButton
    readonly property bool region:["2:0","2:1","2:2","2:3"].includes(key)
    readonly property bool wand:key==="2:1"||key==="2:2"
    readonly property bool ink:["1:0","1:1","1:2","1:3","1:4","3:1"].includes(key)
    readonly property string title:({"1:0":"Pen","1:1":"Pencil","1:2":"Brush","1:3":"Eraser","1:4":"Spray Paint","2:0":"Lasso","2:1":"Wand","2:2":"Bucket","2:3":"Gradient","3:1":"Figure","1:5":"Effects","1:6":"Blend","1:7":"Mesh Transform","3:0":"Select","3:2":"Text","3:3":"Text Bubble","3:4":"Protractor","3:5":"Angle Selector","3:6":"Hand","3:7":"Eyedropper"})[key]??"Tool Group"
    readonly property bool scroll:body.implicitHeight>height
    clip:true
    component Readback:GohuText{width:parent.width;height:16;font.pixelSize:9;color:Colors.white;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
    component Choice:Controls.ComboBox{
        id:choice
        width:parent.width;height:22;font.pixelSize:9;leftPadding:2;rightPadding:10
        background:Rectangle{color:Colors.black;border.width:1;border.color:Colors.rose}
        contentItem:GohuText{text:choice.displayText;color:Colors.white;font.pixelSize:9;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
        popup.width:Math.max(110,width)
    }
    Flickable{
        id:viewport;anchors.fill:parent;anchors.rightMargin:root.scroll&&root.width>=34?17:0
        contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:viewport.width;spacing:2
            Readback{text:root.title;color:Colors.yellow}
            Readback{visible:["1:5","1:6","1:7","3:2","3:3","3:4","3:5"].includes(root.key);text:"Not yet available"}
            Readback{visible:root.key==="3:0";text:"Select vector layer hit"}
            Readback{visible:root.key==="3:6";text:"Drag to pan"}
            Readback{visible:root.key==="3:7";text:"Sample artwork RGB"}
            Loader{
                width:parent.width;active:root.ink||root.key==="2:3"||root.key==="2:2"
                sourceComponent:Column{
                    width:body.width;spacing:1
                    Readback{visible:root.key==="3:1";text:"Straight line"}
                    Readback{visible:root.ink;text:"Width "+root.draft.activeStroke.thickness+"px"}
                    Controls.Slider{objectName:"soulToolGroupThickness";visible:root.ink;width:parent.width;height:18;from:0;to:200;stepSize:1;value:root.draft.activeStroke.thickness;onMoved:root.draft.setStroke(root.key,"thickness",Math.round(value))}
                    Readback{text:"Opacity "+root.draft.activeStroke.opacity+"%"}
                    Controls.Slider{objectName:"soulToolGroupOpacity";width:parent.width;height:18;from:0;to:100;stepSize:1;value:root.draft.activeStroke.opacity;onMoved:root.draft.setStroke(root.key,"opacity",Math.round(value))}
                }
            }
            Loader{
                width:parent.width;active:root.region&&!!root.doc
                sourceComponent:Column{
                    width:body.width;spacing:2
                    Readback{visible:root.wand;text:"Tolerance "+root.doc.wandTolerance}
                    Controls.Slider{objectName:"soulWandTolerance";visible:root.wand;width:parent.width;height:18;from:0;to:255;stepSize:1;value:root.doc.wandTolerance;onMoved:root.doc.wandTolerance=Math.round(value)}
                    Choice{objectName:"soulRegionContiguous";visible:root.key==="2:1";model:["Contiguous","Global"];currentIndex:root.doc.regionContiguous?0:1;onActivated:index=>root.doc.regionContiguous=index===0}
                    Choice{objectName:"soulRegionSampleMode";visible:root.wand;model:["Active layer","Visible artwork"];currentIndex:root.doc.regionSampleVisible?1:0;onActivated:index=>root.doc.regionSampleVisible=index===1}
                    Choice{objectName:"soulRegionOperation";visible:root.key==="2:1"||root.key==="2:0";model:["Replace","Add","Subtract","Intersect"];currentIndex:["replace","add","subtract","intersect"].indexOf(root.doc.regionOperation);onActivated:index=>root.doc.regionOperation=["replace","add","subtract","intersect"][index]}
                    Readback{text:(root.doc.activeRegion?.pixels??0)+" px selected"}
                    ModeButton{objectName:"soulClearRegion";width:parent.width;height:22;labelText:"Clear";textOnly:true;labelFontSize:9;onTriggered:root.doc.clearRegion()}
                }
            }
        }
    }
    NeonScrollBar{flickable:root.scroll?viewport:null;geometryHost:root;handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false}
}