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
    property var navigatorViewport:null
    readonly property var ids:draft.visiblePanes(railId)
    readonly property int splitterExtent:5
    readonly property real usableLength:Math.max(0,(horizontal?width:height)-Math.max(0,ids.length-1)*splitterExtent)
    readonly property int total:draft.totalWeight(railId)
    readonly property var fixedIds:ids.filter(id=>draft.fixedPaneExtent(id)!==null)
    readonly property var autoIds:ids.filter(id=>draft.fixedPaneExtent(id)===null)
    readonly property real fixedTotal:fixedIds.reduce((sum,id)=>sum+draft.fixedPaneExtent(id),0)
    readonly property real autoWeight:autoIds.reduce((sum,id)=>sum+draft.weight(id),0)
    readonly property real fixedFactor:Math.min(1,Math.max(0,usableLength-Math.min(usableLength,autoIds.length*12))/Math.max(1,fixedTotal))
    readonly property real autoLength:Math.max(0,usableLength-fixedTotal*fixedFactor)
    function lengthAt(index){
        if(index<0||index>=ids.length)return 0;
        const id=ids[index],fixed=draft.fixedPaneExtent(id);
        return fixed===null?(autoWeight?autoLength*draft.weight(id)/autoWeight:0):fixed*fixedFactor;
    }
    function measured(){const result={};for(let i=0;i<ids.length;i++)result[ids[i]]=lengthAt(i);return result;}
    function freeze(){return draft.freezeRailExtents(railId,measured());}
    function resizeIndependent(id,initial,delta){
        const other=ids.filter(v=>v!==id).reduce((sum,v)=>sum+(draft.fixedPaneExtent(v)??0),0);
        const allowed=Math.max(12,Math.min(4096,Math.floor(usableLength-other)));
        return draft.setPaneExtent(id,Math.round(Math.max(12,Math.min(allowed,initial+delta))));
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
            id:pane
            objectName:"soulNumberedPane_"+modelData
            x:stack.horizontal?stack.startAt(index):0
            y:stack.horizontal?0:stack.startAt(index)
            width:stack.horizontal?stack.lengthAt(index):stack.width
            height:stack.horizontal?stack.height:stack.lengthAt(index)
            clip:true
            Rectangle{anchors.fill:parent;color:Colors.black;opacity:.72}
            PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.55}
            Item{
                id:paneContent
                anchors.fill:parent;anchors.bottomMargin:stack.horizontal?0:5;anchors.rightMargin:stack.horizontal?5:0
                readonly property bool hasModes:stack.draft.paneModeCount(pane.modelData)>0
                Column{
                    id:modeHeader
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:2
                    visible:paneContent.hasModes;spacing:1
                    GohuText{visible:paneContent.height>=38;width:parent.width;height:visible?11:0;text:"P"+pane.modelData;color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
                    SoulPaneModeStrip{width:parent.width;paneId:pane.modelData;draft:stack.draft;availableHeight:paneContent.height-(paneContent.height>=38?15:4)}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:paneContent.hasModes?modeHeader.bottom:parent.top
                    active:pane.modelData===1&&stack.draft.paneMode(1)===1
                    sourceComponent:SoulPaneOneContents{draft:stack.draft}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.modelData===4&&stack.draft.paneMode(4)===1
                    sourceComponent:SoulPaneFourModeOne{draft:stack.draft}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.modelData===5&&stack.draft.paneMode(5)===1&&!!stack.navigatorViewport
                    sourceComponent:SoulPaneFiveNavigator{viewport:stack.navigatorViewport}
                }
                GohuText{
                    objectName:"soulPane"+pane.modelData+"ModeStatus"
                    anchors.top:modeHeader.bottom;anchors.left:parent.left;anchors.right:parent.right
                    anchors.margins:3;height:15;visible:paneContent.hasModes&&(pane.modelData!==1||stack.draft.paneMode(1)!==1)&&(pane.modelData!==4||stack.draft.paneMode(4)!==1)&&(pane.modelData!==5||stack.draft.paneMode(5)!==1)
                    text:"MODE "+stack.draft.paneMode(pane.modelData);color:Colors.yellow;font.pixelSize:9;elide:Text.ElideRight
                }
                GohuText{
                    anchors.left:parent.left;anchors.top:parent.top;anchors.margins:3
                    text:String(pane.modelData);font.pixelSize:10;color:Colors.white;visible:!paneContent.hasModes&&parent.width>=10&&parent.height>=12
                }
            }
            Item{
                id:endGrip
                objectName:"soulPaneEnd_"+pane.modelData
                x:stack.horizontal?Math.max(0,pane.width-width):0
                y:stack.horizontal?0:Math.max(0,pane.height-height)
                width:stack.horizontal?Math.min(5,pane.width):pane.width
                height:stack.horizontal?pane.height:Math.min(5,pane.height)
                z:5;activeFocusOnTab:true
                Accessible.name:"Resize only pane "+pane.modelData
                Rectangle{anchors.centerIn:parent;width:stack.horizontal?1:Math.max(1,parent.width-6);height:stack.horizontal?Math.max(1,parent.height-6):1;color:handle.pressed||handle.containsMouse?Colors.yellow:Colors.orange}
                function step(delta){const initial=stack.lengthAt(pane.index);if(stack.freeze())stack.resizeIndependent(pane.modelData,initial,delta);}
                Keys.onPressed:event=>{const plus=stack.horizontal?Qt.Key_Right:Qt.Key_Down,minus=stack.horizontal?Qt.Key_Left:Qt.Key_Up;if(event.key===plus||event.key===minus){endGrip.step(event.key===plus?4:-4);event.accepted=true;}}
                MouseArea{
                    id:handle;anchors.fill:parent;hoverEnabled:true;preventStealing:true
                    cursorShape:stack.horizontal?Qt.SizeHorCursor:Qt.SizeVerCursor
                    property real origin:0
                    property real originalLength:0
                    property bool frozen:false
                    function axis(mouse){const p=mapToItem(stack,mouse.x,mouse.y);return stack.horizontal?p.x:p.y;}
                    onPressed:mouse=>{endGrip.forceActiveFocus();origin=axis(mouse);originalLength=stack.lengthAt(pane.index);frozen=false;}
                    onPositionChanged:mouse=>{if(!pressed)return;const delta=axis(mouse)-origin;if(!frozen&&Math.abs(delta)>=1)frozen=stack.freeze();if(frozen)stack.resizeIndependent(pane.modelData,originalLength,delta);}
                }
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
            function step(delta){if(stack.fixedIds.length){const a=Math.round(stack.lengthAt(index)),b=Math.round(stack.lengthAt(index+1));if(!stack.freeze())return false;return stack.draft.resizeFixedPair(stack.railId,first,second,Math.max(12,a),Math.max(12,b),delta);}return stack.draft.resizePanePair(stack.railId,first,second,stack.draft.weight(first),stack.draft.weight(second),stack.total,delta,stack.usableLength);}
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
                property bool fixedPair:false
                function axis(mouse){const p=mapToItem(stack,mouse.x,mouse.y);return stack.horizontal?p.x:p.y;}
                onPressed:mouse=>{divider.forceActiveFocus();start=axis(mouse);fixedPair=stack.fixedIds.length>0;totalStart=stack.total;lengthStart=stack.usableLength;if(fixedPair){firstStart=Math.max(12,Math.round(stack.lengthAt(divider.index)));secondStart=Math.max(12,Math.round(stack.lengthAt(divider.index+1)));stack.freeze();}else{firstStart=stack.draft.weight(divider.first);secondStart=stack.draft.weight(divider.second);}}
                onPositionChanged:mouse=>{if(pressed){const delta=axis(mouse)-start;if(fixedPair)stack.draft.resizeFixedPair(stack.railId,divider.first,divider.second,firstStart,secondStart,delta);else stack.draft.resizePanePair(stack.railId,divider.first,divider.second,firstStart,secondStart,totalStart,delta,lengthStart);}}
            }
        }
    }
}
