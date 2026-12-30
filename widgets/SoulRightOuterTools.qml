import QtQuick
import "../components"

// Dedicated right outer rail surface, independent of numbered Pane 5/6.
// Nine native unassigned specimens; no semantic action or latch yet.
Item{
 id:root
 objectName:"soulRightOuterTools"
 clip:true
 Flickable{
  id:view
  objectName:"soulRightOuterToolsViewport"
  anchors.fill:parent;anchors.margins:2
  anchors.rightMargin:root.height<224?bar.reservedExtent+2:2
  clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
  contentWidth:width;contentHeight:controls.implicitHeight
  interactive:contentHeight>height
  function reveal(item){const p=item.mapToItem(view,0,0);contentY=Math.max(0,Math.min(contentHeight-height,contentY+(p.y<0?p.y:p.y+item.height>height?p.y+item.height-height:0)));}
  Column{
    id:controls;width:view.width;spacing:3
    readonly property int columns:view.width>=46?2:1
    readonly property real cell:Math.max(0,Math.min(22,(view.width-(columns-1)*2)/columns))
    Grid{
        columns:controls.columns;spacing:2
        x:Math.max(0,(controls.width-implicitWidth)/2)
        Repeater{
            model:5
            ActionButton{
                id:groupButton
                required property int index
                objectName:"soulRightOuterGroupButton_"+(index+1)
                width:controls.cell;height:width
                visible:width>=6
                label:"";showLabel:false;accentColor:Colors.white
                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                Accessible.name:"Right outer group unassigned button "+(index+1)
                activeFocusOnTab:visible&&enabled
                onActiveFocusChanged:if(activeFocus)view.reveal(groupButton)
            }
        }
    }
    Item{
        objectName:"soulRightOuterDivider"
        x:Math.min(4,parent.width/4);width:Math.max(0,parent.width-2*x);height:5;clip:true
        PrismBorderGlow{anchors.fill:parent;divider:true;flameMode:true;compact:true;strength:.7}
    }
    Repeater{
        model:4
        Item{
            required property int index
            width:controls.width;height:Math.min(22,width)
            ActionButton{
                id:individual
                objectName:"soulRightOuterIndividualButton_"+(index+1)
                anchors.centerIn:parent;width:Math.min(22,parent.width);height:width
                label:"";showLabel:false;accentColor:Colors.white;idleFillColor:Colors.dark
                visible:width>=6;acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                Accessible.name:"Right outer individual unassigned button "+(index+1)
                activeFocusOnTab:visible&&enabled
                onActiveFocusChanged:if(activeFocus)view.reveal(individual)
            }
        }
    }
  }
 }
 NeonScrollBar{
    id:bar;objectName:"soulRightOuterToolScrollbar";flickable:view;geometryHost:root
    handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
    railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
 }
}
