import QtQuick
import "../components"
import "SoulToolPacking.js" as Packing

Item{
 id:root
 objectName:"soulRightOuterTools"
 clip:true
 readonly property var ungutteredPlan:Packing.plan([5,4],width,height,[5,1])
 readonly property bool needsScroll:ungutteredPlan.height>height+.01
 readonly property bool showGutter:needsScroll&&width>=39
 readonly property var layoutPlan:showGutter?Packing.plan([5,4],width-17,height,[5,1]):ungutteredPlan
 Flickable{
  id:view
  objectName:"soulRightOuterToolsViewport"
  anchors.fill:parent;anchors.rightMargin:root.showGutter?17:0
  clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
  contentWidth:width;contentHeight:root.layoutPlan.height
  interactive:contentHeight>height
  function reveal(item){const p=item.mapToItem(view,0,0);contentY=Math.max(0,Math.min(contentHeight-height,contentY+(p.y<0?p.y:p.y+item.height>height?p.y+item.height-height:0)));}
  Item{
    id:controls;width:view.width;height:view.contentHeight
    Repeater{
      model:[5,4]
      Item{
        id:group
        required property int index
        required property int modelData
        width:controls.width;height:root.layoutPlan.heights[index];y:index===0?0:root.layoutPlan.heights[0]
        readonly property var packed:root.layoutPlan.groups[index]
        readonly property int columns:packed?packed.columns:1
        readonly property real cell:packed?packed.cell:0
        Repeater{
          model:group.modelData
          ActionButton{
            id:button
            required property int index
            objectName:"soulRightOuter"+(group.index===0?"Group":"Individual")+"Button_"+(index+1)
            width:group.cell;height:width
            x:(group.width-(group.columns*(width+2)-2))/2+(index%group.columns)*(width+2)
            y:(group.height-(Math.ceil(group.modelData/group.columns)*(height+2)-2))/2+Math.floor(index/group.columns)*(height+2)
            visible:width>=16&&Packing.complete(group.y+y,height,view.contentY,view.height)
            label:"";showLabel:false;accentColor:Colors.white
            idleFillColor:group.index===0?Colors.black:Colors.dark
            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
            Accessible.name:"Right outer "+(group.index===0?"group":"individual")+" unassigned button "+(index+1)
            activeFocusOnTab:visible&&enabled
            onActiveFocusChanged:if(activeFocus)view.reveal(button)
          }
        }
      }
    }
    Item{
      objectName:"soulRightOuterDivider"
      x:Math.min(4,parent.width/4);width:Math.max(0,parent.width-2*x);height:5
      y:root.layoutPlan.heights[0]-height/2;clip:true
      PrismBorderGlow{anchors.fill:parent;divider:true;flameMode:true;compact:true;strength:.7}
    }
  }
 }
 NeonScrollBar{
    id:bar;objectName:"soulRightOuterToolScrollbar";flickable:root.showGutter?view:null;geometryHost:root
    handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
    railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
 }
}
