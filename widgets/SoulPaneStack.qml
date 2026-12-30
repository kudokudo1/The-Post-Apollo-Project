import QtQuick
import "../components"

// Real split geometry within the assigned rail. Pane IDs and relative weights
// belong to SoulLayoutDraft; no content, execution or deletion is implied.
Item{
    id:stack
    objectName:"soulPaneStack_"+railId
    required property string railId
    required property var draft
    required property bool horizontal
    readonly property var ids:draft.visiblePanes(railId)
    readonly property int splitterExtent:5
    readonly property real usableLength:Math.max(0,(horizontal?width:height)-Math.max(0,ids.length-1)*splitterExtent)
    readonly property int total:draft.totalWeight(railId)
    function lengthAt(index){
        if(!total||index<0||index>=ids.length)return 0;
        return usableLength*draft.weight(ids[index])/total;
    }
    function startAt(index){
        let start=0;for(let i=0;i<index;i++)start+=lengthAt(i)+splitterExtent;return start;
    }
    clip:true
    Repeater{
        model:stack.ids
        Item{
            required property int modelData
            required property int index
            objectName:"soulNumberedPane_"+modelData
            x:stack.horizontal?stack.startAt(index):0
            y:stack.horizontal?0:stack.startAt(index)
            width:stack.horizontal?stack.lengthAt(index):stack.width
            height:stack.horizontal?stack.height:stack.lengthAt(index)
            clip:true
            Rectangle{anchors.fill:parent;color:Colors.black;opacity:.72}
            PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.55}
            Loader{
                anchors.fill:parent;active:modelData===1
                sourceComponent:SoulPaneOneContents{draft:stack.draft}
            }
            GohuText{
                anchors.left:parent.left;anchors.top:parent.top;anchors.margins:3
                text:String(modelData);font.pixelSize:10;color:Colors.white;visible:parent.width>=10&&parent.height>=12
            }
        }
    }
    Repeater{
        model:Math.max(0,stack.ids.length-1)
        Item{
            id:divider
            required property int index
            readonly property int first:stack.ids[index]
            readonly property int second:stack.ids[index+1]
            objectName:"soulPaneSplitter_"+first+"_"+second
            x:stack.horizontal?stack.startAt(index)+stack.lengthAt(index):0
            y:stack.horizontal?0:stack.startAt(index)+stack.lengthAt(index)
            width:stack.horizontal?stack.splitterExtent:stack.width
            height:stack.horizontal?stack.height:stack.splitterExtent
            z:3
            readonly property bool active:grip.pressed||grip.containsMouse||activeFocus
            Rectangle{
                anchors.centerIn:parent
                width:stack.horizontal?1:Math.max(1,parent.width-4)
                height:stack.horizontal?Math.max(1,parent.height-4):1
                color:divider.active?Colors.yellow:Colors.rose
            }
            activeFocusOnTab:true
            Accessible.name:"Resize panes "+first+" and "+second
            function step(delta){return stack.draft.resizePanePair(stack.railId,first,second,stack.draft.weight(first),stack.draft.weight(second),stack.total,delta,stack.usableLength);}
            Keys.onPressed:event=>{
                const forward=stack.horizontal?Qt.Key_Right:Qt.Key_Down,back=stack.horizontal?Qt.Key_Left:Qt.Key_Up;
                if(event.key===forward||event.key===back){divider.step(event.key===forward?4:-4);event.accepted=true;}
            }
            MouseArea{
                id:grip
                anchors.fill:parent;hoverEnabled:true;preventStealing:true
                cursorShape:stack.horizontal?Qt.SizeHorCursor:Qt.SizeVerCursor
                property real start:0
                property int firstStart:0
                property int secondStart:0
                property int totalStart:0
                property real lengthStart:0
                function axis(mouse){const p=mapToItem(stack,mouse.x,mouse.y);return stack.horizontal?p.x:p.y;}
                onPressed:mouse=>{divider.forceActiveFocus();start=axis(mouse);firstStart=stack.draft.weight(divider.first);secondStart=stack.draft.weight(divider.second);totalStart=stack.total;lengthStart=stack.usableLength;}
                onPositionChanged:mouse=>{if(pressed)stack.draft.resizePanePair(stack.railId,divider.first,divider.second,firstStart,secondStart,totalStart,axis(mouse)-start,lengthStart);}
            }
        }
    }
}
