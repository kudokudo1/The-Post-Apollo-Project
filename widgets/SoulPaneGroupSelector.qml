import QtQuick
import QtQuick.Controls as Controls
import "../components"

Item{
    id:root
    objectName:"soulPaneGroupSelector_"+anchorPane
    required property var draft
    required property int anchorPane
    readonly property var members:draft.paneSlotMembers(anchorPane).filter(id=>draft.paneVisible(id))
    readonly property int activePane:draft.activePaneForSlot(anchorPane)
    visible:draft.paneGroup(anchorPane)!==null
    clip:true
    readonly property real gap:1
    Flickable{
        id:list;objectName:"soulPaneGroupTabViewport_"+root.anchorPane
        anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:unstack.left;anchors.rightMargin:1
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.HorizontalFlick
        contentWidth:buttons.width;contentHeight:height;interactive:contentWidth>width
        function reveal(item){const p=item.mapToItem(contentItem,0,0);contentX=Math.max(0,Math.min(contentWidth-width,p.x<contentX?p.x:p.x+item.width>contentX+width?p.x+item.width-width:contentX));}
        Row{
            id:buttons;height:list.height;spacing:root.gap
            Repeater{
                model:root.members
                ModeButton{
                    id:tab
                    required property int modelData
                    objectName:"soulPaneGroupTab_"+modelData
                    width:Math.max(14,Math.min(32,(list.width-root.gap*(root.members.length-1))/Math.max(1,root.members.length)))
                    height:buttons.height;textOnly:true;bordered:true;labelFontSize:width<20?8:10;labelText:"P"+modelData
                    selected:root.activePane===modelData;activeFocusOnTab:visible;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.name:"Switch stacked pane "+modelData
                    onTriggered:root.draft.selectGroupPane(modelData)
                    onSelectedChanged:if(selected)list.reveal(tab)
                    onActiveFocusChanged:if(activeFocus)list.reveal(tab)
                    onWheel:wheel=>{if(list.contentWidth<=list.width){wheel.accepted=false;return;}list.contentX=Math.max(0,Math.min(list.contentWidth-list.width,list.contentX-(wheel.pixelDelta.x||wheel.pixelDelta.y||wheel.angleDelta.y/120*24)));wheel.accepted=true;}
                    Keys.onReturnPressed:root.draft.selectGroupPane(modelData)
                    Keys.onSpacePressed:root.draft.selectGroupPane(modelData)
                }
            }
        }
    }
    ModeButton{
        id:unstack;objectName:"soulPaneGroupUnstack_"+root.anchorPane;anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom
        width:Math.min(17,Math.max(12,root.width*.28));textOnly:true;bordered:true;labelFontSize:10;labelText:"−"
        Accessible.name:"Unstack active pane "+root.activePane;activeFocusOnTab:visible;keyboardActive:activeFocus;keyboardSelected:activeFocus
        Controls.ToolTip.visible:hovered&&!pressed;Controls.ToolTip.text:"UNSTACK P"+root.activePane
        onTriggered:root.draft.unstackPane(root.activePane)
        Keys.onReturnPressed:root.draft.unstackPane(root.activePane)
        Keys.onSpacePressed:root.draft.unstackPane(root.activePane)
    }
}
