import QtQuick
import "../components"
Item{
    id:root
    required property var video
    required property var doc
    required property var canvas
    property string cropMode:"canvas"
    property int maxSide:1280
    property int fps:12
    property string background:"guide"
    signal closeRequested()
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true}
    Flickable{
        id:view;anchors.fill:parent;anchors.margins:8;anchors.rightMargin:18
        contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:view.width;spacing:5
            Row{
                width:parent.width;height:25
                GohuText{width:parent.width-exitButton.width;height:parent.height;verticalAlignment:Text.AlignVCenter;text:"EXPORT TIMELAPSE // MP4";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
                CrossCloseButton{id:exitButton;objectName:"soulTimelapseVideoBack";height:parent.height;width:height*17/16;activeFocusOnTab:true;keyboardSelected:activeFocus;onCloseRequested:root.closeRequested();Keys.onReturnPressed:e=>{root.closeRequested();e.accepted=true};Keys.onSpacePressed:e=>{root.closeRequested();e.accepted=true}}
            }
            GohuText{width:parent.width;text:doc.label(doc.selectedId)+" // "+doc.timelapseFrameCount()+" actual artwork checkpoints";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
            GohuText{width:parent.width;text:"Source · Canvas only";color:Colors.yellow;font.pixelSize:10}
            Column{
                width:parent.width;spacing:2
                ModeButton{objectName:"soulTimelapseCropCanvas";width:parent.width;height:24;textOnly:true;labelText:"Entire artboard";selected:root.cropMode==="canvas";interactive:!root.video.busy;onTriggered:root.cropMode="canvas"}
                ModeButton{objectName:"soulTimelapseCropSelection";width:parent.width;height:24;textOnly:true;labelText:"Selected region bounds";selected:root.cropMode==="selection";interactive:!root.video.busy&&!!doc.activeRegion?.bounds;onTriggered:root.cropMode="selection"}
            }
            GohuText{width:parent.width;text:"Fixed logical crop · no desktop, UI, cursor or audio";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            GohuText{width:parent.width;text:"Maximum video dimension";color:Colors.yellow;font.pixelSize:10}
            Row{width:parent.width;spacing:2;Repeater{model:[320,640,1280];ModeButton{required property int modelData;width:(body.width-4)/3;height:24;textOnly:true;labelText:String(modelData);selected:root.maxSide===modelData;interactive:!root.video.busy;onTriggered:root.maxSide=modelData}}}
            GohuText{width:parent.width;text:"Frames per second · "+(doc.timelapseFrameCount()/root.fps).toFixed(1)+"s";color:Colors.yellow;font.pixelSize:10}
            Row{width:parent.width;spacing:2;Repeater{model:[6,12,24];ModeButton{required property int modelData;width:(body.width-4)/3;height:24;textOnly:true;labelText:String(modelData);selected:root.fps===modelData;interactive:!root.video.busy;onTriggered:root.fps=modelData}}}
            GohuText{width:parent.width;text:"Background of transparent areas";color:Colors.yellow;font.pixelSize:10}
            ModeButton{width:parent.width;height:24;textOnly:true;labelText:"Working canvas guide / paper";selected:root.background==="guide";interactive:!root.video.busy;onTriggered:root.background="guide"}
            ModeButton{width:parent.width;height:24;textOnly:true;labelText:"Neutral backing / paper";selected:root.background==="neutral";interactive:!root.video.busy;onTriggered:root.background="neutral"}
            GohuText{width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;text:"Paper changes are retained. Working guide uses the current selected guide for consistency; historical camera and controls are excluded."}
            ModeButton{objectName:"soulTimelapseRenderVideo";width:parent.width;height:30;textOnly:true;labelText:"RENDER & SAVE MP4";interactive:!root.video.busy&&!doc.timelapsePending()&&doc.timelapseFrameCount()>=2&&(root.cropMode==="canvas"||!!doc.activeRegion?.bounds);onTriggered:root.video.start(root.canvas,root.cropMode,root.maxSide,root.fps,root.background)}
            GohuText{objectName:"soulTimelapseVideoNotice";width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;text:root.video.notice}
            ModeButton{objectName:"soulTimelapseVideoCancel";width:parent.width;height:24;textOnly:true;labelText:"CANCEL RENDER";visible:root.video.canCancel;onTriggered:root.video.cancel()}
            GohuText{width:parent.width;color:Colors.rose;font.pixelSize:9;wrapMode:Text.Wrap;text:"Silent local video. Existing files are never replaced. Canvas document remains unchanged."}
        }
    }
    NeonScrollBar{flickable:view;geometryHost:root;handleStyle:"star";starSceneGraphRenderer:true;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false}
}
