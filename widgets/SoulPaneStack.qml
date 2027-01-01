import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulRailGeometry.js" as Geometry

// Real split geometry within the assigned rail. Pane IDs and relative weights
// belong to SoulLayoutDraft; no content, execution or deletion is implied.
Item{
    id:stack
    objectName:"soulPaneStack_"+railId
    required property string railId
    required property var draft
    required property bool horizontal
    property var placementHost:null
    property var navigatorViewport:null
    readonly property var ids:draft.visiblePanes(railId)
    readonly property int splitterExtent:5
    property int paneVisualRevision:0
    readonly property var solved:Geometry.paneGeometry(ids,horizontal?width:height,id=>draft.fixedPaneExtent(id),id=>draft.weight(id))
    readonly property real usableLength:solved.usableLength
    readonly property int total:draft.totalWeight(railId)
    readonly property var fixedIds:ids.filter(id=>draft.fixedPaneExtent(id)!==null)
    function lengthAt(index){return solved.sizes[index]??0;}
    function measured(){const result={};for(let i=0;i<ids.length;i++)result[ids[i]]=lengthAt(i);return result;}
    function freeze(){return draft.freezeRailExtents(railId,measured());}
    function resizeIndependent(id,initial,delta){
        if(draft.boundaryLocked(draft.paneEndBoundaryKey(id)))return false;
        const other=ids.filter(v=>v!==id).reduce((sum,v)=>sum+(draft.fixedPaneExtent(v)??0),0);
        const allowed=Math.max(12,Math.min(4096,Math.floor(usableLength-other)));
        return draft.setPaneExtent(id,Math.round(Math.max(12,Math.min(allowed,initial+delta))));
    }
    function startAt(index){return solved.starts[index]??0;}
    readonly property var backdropCutouts:{
        // Repeater.itemAt() is not itself a notifying property.
        const revision=paneVisualRevision;
        const result=[];
        for(let i=0;i<ids.length;i++){
            const pane=panesRepeater.itemAt(i);
            for(const hole of pane?.backdropHoles??[])
                result.push({x:hole.x+pane.x,y:hole.y+pane.y,width:hole.width,height:hole.height,ellipse:hole.ellipse});
        }
        return result;
    }
    clip:true
    Repeater{
        id:panesRepeater
        model:stack.ids
        onItemAdded:stack.paneVisualRevision++
        onItemRemoved:stack.paneVisualRevision++
        Item{
            required property int modelData
            required property int index
            id:pane
            readonly property int activePaneId:stack.draft.activePaneForSlot(modelData)
            objectName:"soulNumberedPane_"+activePaneId
            x:stack.horizontal?stack.startAt(index):0
            y:stack.horizontal?0:stack.startAt(index)
            width:stack.horizontal?stack.lengthAt(index):stack.width
            height:stack.horizontal?stack.height:stack.lengthAt(index)
            clip:true
            readonly property var backdropHoles:{
                const loader=wheelLoader.active?wheelLoader:layerLoader.active?layerLoader:brushPreviewLoader.active?brushPreviewLoader:null;
                const single=loader?.item?.backdropHole;
                const holes=loader?.item?.backdropHoles??(single?[single]:[]);
                return holes.map(hole=>({x:hole.x+loader.x+activeBody.x+paneContent.x,y:hole.y+loader.y+activeBody.y+paneContent.y,width:hole.width,height:hole.height,ellipse:hole.ellipse}));
            }
            CutoutBackdrop{objectName:"soulPaneBacking_"+pane.modelData;anchors.fill:parent;color:Colors.black;opacity:.72;cutouts:pane.backdropHoles}
            readonly property alias endHandle:endGrip
            // Pane fills and cutouts remain independent; only the rail owns boundary ink.
            Item{
                id:paneContent
                // Preserve the rail/pane optical edge while retaining the existing 48px compact content band. Its fit-first
                // controls already supply their own internal padding; a new inset
                // must not turn two complete 16px buttons into a single column.
                readonly property real edgeInset:pane.activePaneId===1?0:Math.max(0,Math.min(4,Math.floor((Math.min(pane.width,pane.height)-48)/2)))
                anchors.fill:parent;anchors.margins:edgeInset
                anchors.bottomMargin:stack.horizontal?edgeInset:Math.max(5,edgeInset)
                anchors.rightMargin:stack.horizontal?Math.max(5,edgeInset):edgeInset
                readonly property bool hasModes:stack.draft.paneModeCount(pane.activePaneId)>0
                SoulPaneGroupSelector{
                    id:groupSelector;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                    height:visible?Math.min(20,Math.max(14,parent.height)):0;draft:stack.draft;anchorPane:pane.modelData
                }
                Item{
                    id:activeBody;anchors.top:groupSelector.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    Item{
                    id:modeHeader
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:2
                    visible:paneContent.hasModes;height:modeStrip.height
                    SoulPanePlacementGlyph{
                        id:paneTitle;objectName:"soulPaneHeading_"+pane.activePaneId;paneId:pane.activePaneId
                        visible:paneContent.hasModes
                        width:Math.max(1,Math.min(requestedWidth,Math.floor(parent.width*.27)))
                        height:Math.max(1,Math.min(20,activeBody.height-4))
                    }
                    SoulPaneModeStrip{id:modeStrip;width:parent.width;firstRowInset:paneTitle.width+2;paneId:pane.activePaneId;draft:stack.draft;availableHeight:activeBody.height-4}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:paneContent.hasModes?modeHeader.bottom:parent.top
                    active:pane.activePaneId===1&&stack.draft.paneMode(1)===1
                    sourceComponent:SoulPaneOneContents{draft:stack.draft;guideViewport:stack.navigatorViewport}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===2&&[1,2].includes(stack.draft.paneMode(2))&&!!stack.navigatorViewport?.doc&&!stack.navigatorViewport.doc.perspectiveEditing&&!stack.navigatorViewport.cameraToolActive&&(!!stack.navigatorViewport?.doc?.activeRegion||!!stack.navigatorViewport?.doc?.transformActive||["pixel","1:0","1:1","1:2","1:3","1:4","1:5","1:6","1:7","2:0","2:1","2:2","2:3","2:4","3:0","3:1","3:2","3:3","3:4","3:5","3:6","3:7"].includes(stack.draft.paneOneActiveButton))
                    sourceComponent:SoulToolGroupPane{slidersOnly:stack.draft.paneMode(2)===2;draft:stack.draft;doc:stack.navigatorViewport.doc;artworkViewport:stack.navigatorViewport}
                }
                Loader {
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===2&&[1,2].includes(stack.draft.paneMode(2))&&!!stack.navigatorViewport?.doc?.perspectiveEditing&&!stack.navigatorViewport.cameraToolActive
                    sourceComponent:SoulPerspectiveLayerControls{viewport:stack.navigatorViewport}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===2&&[1,2].includes(stack.draft.paneMode(2))&&!!stack.navigatorViewport?.cameraToolActive
                    sourceComponent:SoulPerspectiveCameraControls{viewport:stack.navigatorViewport}
                }
                Loader{
                    id:wheelLoader
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===3&&[1,2].includes(stack.draft.paneMode(3))
                    sourceComponent:SoulPaneThreeEditor{draft:stack.draft.colorDraft;guideViewport:stack.navigatorViewport;mode:stack.draft.paneMode(3)}
                }
                Loader{
                    id:brushSizesLoader
                    anchors.fill:parent;anchors.margins:2
                    active:pane.activePaneId===7
                    sourceComponent:SoulPaneSevenBrushSizes{draft:stack.draft}
                }
                Loader{
                    id:brushPreviewLoader
                    anchors.fill:parent;anchors.margins:2
                    active:pane.activePaneId===8
                    sourceComponent:SoulPaneEightBrushPreview{draft:stack.draft;viewport:stack.navigatorViewport}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===4&&[1,2].includes(stack.draft.paneMode(4))
                    sourceComponent:SoulPaneFourModeOne{draft:stack.draft;historyMode:stack.draft.paneMode(4)===2;paletteProof:stack.navigatorViewport?.paletteProof??null}
                }
                Loader{
                    id:layerLoader
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===6&&stack.draft.paneMode(6)===1
                    sourceComponent:SoulPaneSixModeOne{draft:stack.draft;viewport:stack.navigatorViewport}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===6&&stack.draft.paneMode(6)===2&&!!stack.navigatorViewport?.doc
                    sourceComponent:SoulPaneSixHistory{viewport:stack.navigatorViewport}
                }
                Loader{
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    anchors.top:modeHeader.bottom;anchors.margins:2
                    active:pane.activePaneId===5&&stack.draft.paneMode(5)===1&&!!stack.navigatorViewport
                    sourceComponent:SoulPaneFiveNavigator{viewport:stack.navigatorViewport}
                }
                GohuText{
                    objectName:"soulPane"+pane.activePaneId+"ModeStatus"
                    anchors.top:modeHeader.bottom;anchors.left:parent.left;anchors.right:parent.right
                    anchors.margins:3;height:15;visible:paneContent.hasModes&&!(pane.activePaneId===2&&[1,2].includes(stack.draft.paneMode(2))&&(!!stack.navigatorViewport?.cameraToolActive||!!stack.navigatorViewport?.doc?.perspectiveEditing))&&!(pane.activePaneId===2&&[1,2].includes(stack.draft.paneMode(2))&&(!!stack.navigatorViewport?.doc?.activeRegion||!!stack.navigatorViewport?.doc?.transformActive||["pixel","1:0","1:1","1:2","1:3","1:4","1:5","1:6","1:7","2:0","2:1","2:2","2:3","2:4","3:0","3:1","3:2","3:3","3:4","3:5","3:6","3:7"].includes(stack.draft.paneOneActiveButton)))&&(pane.activePaneId!==1||stack.draft.paneMode(1)!==1)&&(pane.activePaneId!==3||![1,2].includes(stack.draft.paneMode(3)))&&(pane.activePaneId!==4||stack.draft.paneMode(4)!==1)&&(pane.activePaneId!==5||stack.draft.paneMode(5)!==1)&&(pane.activePaneId!==6||![1,2].includes(stack.draft.paneMode(6)))
                    text:pane.activePaneId===2&&stack.draft.paneMode(2)===1?"Tool Group":pane.activePaneId===2&&stack.draft.paneMode(2)===2?"Sliders":pane.activePaneId===6&&stack.draft.paneMode(6)===3?"Magick":"MODE "+stack.draft.paneMode(pane.activePaneId);color:Colors.yellow;font.pixelSize:9;elide:Text.ElideRight
                }
                GohuText{
                    anchors.left:parent.left;anchors.top:parent.top;anchors.margins:3
                    text:pane.activePaneId===2?"Tool Group":String(pane.activePaneId);font.pixelSize:pane.activePaneId===2?9:10;color:Colors.white;elide:Text.ElideRight;width:parent.width;horizontalAlignment:Text.AlignHCenter;visible:![7,8].includes(pane.activePaneId)&&!paneContent.hasModes&&parent.width>=10&&parent.height>=12
                }
                }
            }
            MouseArea{
                id:placementGrip
                objectName:"soulPanePlacementGrip_"+pane.modelData
                // Drag the visible inline star, not a selectable heading.
                // Group tab selectors and the pane's mode/tool buttons retain
                // their own independent hit areas.
                readonly property Item title:brushSizesLoader.active?brushSizesLoader.item?.placementTitle??null:paneContent.hasModes&&paneTitle.visible?paneTitle:null
                readonly property point titleOrigin:{
                    if(!title)return Qt.point(0,0);
                    if(brushSizesLoader.active)return Qt.point(paneContent.x+activeBody.x+brushSizesLoader.x+title.parent.x+title.x,paneContent.y+activeBody.y+brushSizesLoader.y+title.parent.y+title.y);
                    return Qt.point(paneContent.x+activeBody.x+modeHeader.x+title.x,paneContent.y+activeBody.y+modeHeader.y+title.y);
                }
                x:title?titleOrigin.x:0
                y:title?titleOrigin.y:0
                width:title?Math.max(0,Math.min(parent.width-x,title.width)):Math.min(parent.width,24)
                height:title?Math.max(0,Math.min(parent.height-y,title.height)):Math.min(parent.height,10)
                z:5
                Accessible.name:"Move Pane "+pane.activePaneId
                enabled:!!stack.placementHost;acceptedButtons:Qt.LeftButton;preventStealing:true
                cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                property point start:Qt.point(0,0)
                property bool moving:false
                onPressed:mouse=>{start=mapToItem(stack.placementHost,mouse.x,mouse.y);moving=false;}
                onPositionChanged:mouse=>{
                    if(!pressed)return;
                    const p=mapToItem(stack.placementHost,mouse.x,mouse.y);
                    if(!moving&&Math.hypot(p.x-start.x,p.y-start.y)>=5){moving=stack.placementHost.beginPlacement("pane",pane.modelData);}
                    if(moving)stack.placementHost.updatePlacement(p);
                }
                onReleased:mouse=>{if(moving)stack.placementHost.finishPlacement(mapToItem(stack.placementHost,mouse.x,mouse.y));moving=false;}
                onCanceled:{if(moving)stack.placementHost.cancelPlacement();moving=false;}
            }
            Item{
                id:endGrip
                objectName:"soulPaneEnd_"+pane.modelData
                x:stack.horizontal?Math.max(0,pane.width-width):0
                y:stack.horizontal?0:Math.max(0,pane.height-height)
                width:stack.horizontal?Math.min(5,pane.width):pane.width
                height:stack.horizontal?pane.height:Math.min(5,pane.height)
                z:5;activeFocusOnTab:true
                readonly property string lockKey:stack.draft.paneEndBoundaryKey(pane.modelData)
                readonly property bool locked:stack.draft.boundaryLocked(lockKey)
                Accessible.name:"Resize only pane "+pane.modelData+"; "+(locked?"locked, middle-click to unlock":"middle-click to lock")
                Controls.ToolTip.visible:handle.containsMouse&&!handle.pressed
                Controls.ToolTip.delay:600
                Controls.ToolTip.text:locked?"LOCKED · MIDDLE-CLICK TO UNLOCK":"MIDDLE-CLICK TO LOCK"
                readonly property bool active:handle.pressed||handle.containsMouse||activeFocus
                // The adjacent divider (or terminal rail line) presents this grip state.
                function step(delta){if(locked)return false;const initial=stack.lengthAt(pane.index);if(stack.freeze())return stack.resizeIndependent(pane.modelData,initial,delta);return false;}
                Keys.onPressed:event=>{const plus=stack.horizontal?Qt.Key_Right:Qt.Key_Down,minus=stack.horizontal?Qt.Key_Left:Qt.Key_Up;if(event.key===plus||event.key===minus){endGrip.step(event.key===plus?4:-4);event.accepted=true;}}
                MouseArea{
                    id:handle;anchors.fill:parent;hoverEnabled:true;preventStealing:true;acceptedButtons:Qt.LeftButton|Qt.MiddleButton
                    cursorShape:endGrip.locked?Qt.ForbiddenCursor:stack.horizontal?Qt.SizeHorCursor:Qt.SizeVerCursor
                    property bool resizing:false
                    property real origin:0
                    property real originalLength:0
                    property bool frozen:false
                    function axis(mouse){const p=mapToItem(stack,mouse.x,mouse.y);return stack.horizontal?p.x:p.y;}
                    onPressed:mouse=>{endGrip.forceActiveFocus();resizing=mouse.button===Qt.LeftButton&&!endGrip.locked;frozen=false;if(resizing){origin=axis(mouse);originalLength=stack.lengthAt(pane.index);}mouse.accepted=true;}
                    onPositionChanged:mouse=>{if(!resizing||!(pressedButtons&Qt.LeftButton)||endGrip.locked)return;const delta=axis(mouse)-origin;if(!frozen&&Math.abs(delta)>=1)frozen=stack.freeze();if(frozen)stack.resizeIndependent(pane.modelData,originalLength,delta);}
                    onReleased:mouse=>{resizing=false;frozen=false;mouse.accepted=true;}
                    onCanceled:{resizing=false;frozen=false;}
                    onClicked:mouse=>{if(mouse.button===Qt.MiddleButton){stack.draft.toggleBoundaryLock(endGrip.lockKey);mouse.accepted=true;}}
                }
            }
        }
    }
    // Last pane has no adjacent partner; still expose its independent
    // resize/lock affordance as a single terminal boundary owned by this rail.
    SoulPaneBoundaryVisual{
        id:terminal
        readonly property var lastPane:{const revision=stack.paneVisualRevision;return stack.ids.length?panesRepeater.itemAt(stack.ids.length-1):null;}
        readonly property var lastGrip:lastPane?.endHandle
        objectName:"soulPaneBoundaryEnd_"+(lastPane?.modelData??0)
        visible:!!lastGrip
        x:lastPane?lastPane.x+(lastGrip?.x??0):0
        y:lastPane?lastPane.y+(lastGrip?.y??0):0
        width:lastGrip?.width??0;height:lastGrip?.height??0
        axisOrigin:stack.horizontal?x:y
        horizontalRail:stack.horizontal
        ink:lastGrip?.locked?Colors.magenta:lastGrip?.active?Colors.yellow:Colors.orange
        z:4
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
            readonly property string lockKey:stack.draft.splitterBoundaryKey(first,second)
            readonly property bool locked:stack.draft.boundaryLocked(lockKey)
            Controls.ToolTip.visible:grip.containsMouse&&!grip.pressed
            Controls.ToolTip.delay:600
            Controls.ToolTip.text:locked?"LOCKED · MIDDLE-CLICK TO UNLOCK":"MIDDLE-CLICK TO LOCK"
            SoulPaneBoundaryVisual{
                objectName:"soulPaneBoundary_"+divider.first+"_"+divider.second
                anchors.fill:parent
                horizontalRail:stack.horizontal
                axisOrigin:stack.horizontal?divider.x:divider.y
                readonly property var independentGrip:{const revision=stack.paneVisualRevision;return panesRepeater.itemAt(divider.index)?.endHandle;}
                ink:divider.locked||independentGrip?.locked?Colors.magenta:divider.active||independentGrip?.active?Colors.yellow:Colors.rose
            }
            activeFocusOnTab:true
            Accessible.name:"Resize panes "+first+" and "+second+"; "+(locked?"locked, middle-click to unlock":"middle-click to lock")
            function step(delta){if(locked)return false;if(stack.fixedIds.length){const a=Math.round(stack.lengthAt(index)),b=Math.round(stack.lengthAt(index+1));if(!stack.freeze())return false;return stack.draft.resizeFixedPair(stack.railId,first,second,Math.max(12,a),Math.max(12,b),delta);}return stack.draft.resizePanePair(stack.railId,first,second,stack.draft.weight(first),stack.draft.weight(second),stack.total,delta,stack.usableLength);}
            Keys.onPressed:event=>{
                const forward=stack.horizontal?Qt.Key_Right:Qt.Key_Down,back=stack.horizontal?Qt.Key_Left:Qt.Key_Up;
                if(event.key===forward||event.key===back){divider.step(event.key===forward?4:-4);event.accepted=true;}
            }
            MouseArea{
                id:grip
                anchors.fill:parent;hoverEnabled:true;preventStealing:true;acceptedButtons:Qt.LeftButton|Qt.MiddleButton
                cursorShape:divider.locked?Qt.ForbiddenCursor:stack.horizontal?Qt.SizeHorCursor:Qt.SizeVerCursor
                property bool resizing:false
                property real start:0
                property int firstStart:0
                property int secondStart:0
                property int totalStart:0
                property real lengthStart:0
                property bool fixedPair:false
                function axis(mouse){const p=mapToItem(stack,mouse.x,mouse.y);return stack.horizontal?p.x:p.y;}
                onPressed:mouse=>{divider.forceActiveFocus();resizing=mouse.button===Qt.LeftButton&&!divider.locked;mouse.accepted=true;if(!resizing)return;start=axis(mouse);fixedPair=stack.fixedIds.length>0;totalStart=stack.total;lengthStart=stack.usableLength;if(fixedPair){firstStart=Math.max(12,Math.round(stack.lengthAt(divider.index)));secondStart=Math.max(12,Math.round(stack.lengthAt(divider.index+1)));stack.freeze();}else{firstStart=stack.draft.weight(divider.first);secondStart=stack.draft.weight(divider.second);}}
                onPositionChanged:mouse=>{if(resizing&&(pressedButtons&Qt.LeftButton)&&!divider.locked){const delta=axis(mouse)-start;if(fixedPair)stack.draft.resizeFixedPair(stack.railId,divider.first,divider.second,firstStart,secondStart,delta);else stack.draft.resizePanePair(stack.railId,divider.first,divider.second,firstStart,secondStart,totalStart,delta,lengthStart);}}
                onReleased:mouse=>{resizing=false;mouse.accepted=true;}
                onCanceled:resizing=false
                onClicked:mouse=>{if(mouse.button===Qt.MiddleButton){stack.draft.toggleBoundaryLock(divider.lockKey);mouse.accepted=true;}}
            }
        }
    }
}
