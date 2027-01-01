import QtQuick
import "../components"
import "SoulToolPacking.js" as Packing
import "SoulRailGeometry.js" as Geometry
import "CreationStationPickerIcons.js" as PickerIcons

Item {
    id:rail
    objectName:"soulRail_"+railId
    required property string railId
    required property var draft
    property var placementHost:null
    property var navigatorViewport:null
    readonly property bool horizontal:draft.rail(railId).horizontal
    readonly property var toolIds:draft.toolsFor(railId)
    property var activeToolIds:[]
    signal toolRequested(string id)
    readonly property bool hasPanes:draft.visiblePanes(railId).length>0
    readonly property bool hasSpecial:railId==="right-outer"&&!horizontal
    readonly property bool hasSnap:railId==="upper-2"&&horizontal
    function snapReservation(populated){return hasSnap?Math.min(draft.snapRail.history+draft.snapRail.bank+draft.snapRail.dropdown+draft.snapRail.aa+Math.max(165,draft.snapRail.stabilizer)+120,populated?width*.55:width):0;}
    readonly property real reservedStart:snapReservation(hasPanes||toolIds.length>0)
    readonly property real availableRailWidth:Math.max(0,width-reservedStart)
    readonly property var geometry:Geometry.railGeometry(horizontal,availableRailWidth,height,toolIds,draft.visiblePanes(railId),hasSpecial,id=>draft.tool(id))
    readonly property real desiredToolLength:geometry.desired
    readonly property real toolLength:geometry.toolLength
    readonly property real separation:geometry.separation
    readonly property real specialStart:geometry.specialStart
    readonly property real specialLength:geometry.specialLength
    readonly property real paneStart:geometry.paneStart
    function proposed(kind,id,point){
        // The first incoming item changes the snap rail's reservation.
        // Plan the post-drop geometry, not its currently all-snap footprint.
        const prospectiveStart=snapReservation(true);
        if(hasSnap&&point.x<prospectiveStart)return null;
        const anchor=kind==="pane"?draft.paneSlotId(id):id;
        const paneIds=draft.paneSlots(railId).filter(v=>kind!=="pane"||v!==anchor);
        const tools=toolIds.filter(v=>kind!=="tool"||v!==id);
        const visible=paneIds.filter(v=>draft.slotVisible(v));
        let index=0,stackTarget=null;
        if(kind==="pane"){
            const axis=horizontal?point.x:point.y;
            index=paneIds.length;
            // Center is an intentional group drop. Edge quarters keep the
            // existing insertion/reorder action; the preview distinguishes them.
            for(const existing of visible){
                const i=stack.ids.indexOf(existing),length=stack.lengthAt(i);
                const start=(horizontal?stack.x:stack.y)+stack.startAt(i);
                if(length>=32&&axis>=start+length*.25&&axis<=start+length*.75){stackTarget=existing;break;}
                if(axis<start+length/2){index=paneIds.indexOf(existing);break;}
            }
            if(stackTarget===null)paneIds.splice(index,0,anchor);
        }else{
            const axis=horizontal?point.x-prospectiveStart+viewport.contentX:point.y+viewport.contentY;
            let pos=toolbar.inset;
            index=tools.length;
            for(let i=0;i<tools.length;i++){
                const size=horizontal?(draft.tool(tools[i]).glyph?28:64):24;
                if(axis<pos+size/2){index=i;break;}
                pos+=size+2;
            }
            tools.splice(index,0,id);
        }
        const panes=paneIds.filter(v=>draft.slotVisible(v));
        const g=Geometry.railGeometry(horizontal,Math.max(0,width-prospectiveStart),height,tools,panes,hasSpecial,v=>draft.tool(v));
        if(kind==="pane"){
            const start=horizontal?prospectiveStart+g.toolLength+g.separation:g.paneStart;
            const q=Geometry.paneGeometry(panes,Math.max(0,(horizontal?width:height)-start),v=>draft.fixedPaneExtent(v),v=>draft.weight(v));
            const i=panes.indexOf(stackTarget??anchor),length=q.sizes[i];
            if(!Number.isFinite(length)||length<12)return null;
            return {kind:kind,id:anchor,railId:railId,index:index,stackTarget:stackTarget,x:horizontal?start+q.starts[i]:0,y:horizontal?0:start+q.starts[i],width:horizontal?length:width,height:horizontal?height:length};
        }
        const cross=horizontal?height:width,inset=g.inset;
        const overflow=g.contentExtent>g.toolLength-2*inset;
        const gutter=overflow&&cross>=16+17+2*inset?17:0;
        const available=cross-2*inset-gutter;
        const offset=tools.slice(0,index).reduce((sum,v)=>sum+(horizontal?(draft.tool(v).glyph?28:64):24)+2,0);
        const axisSize=horizontal?(draft.tool(id).glyph?28:64):24;
        if(available<16||g.toolLength<axisSize+2*inset)return null;
        const extent=g.contentExtent;
        const scroll=Math.max(0,Math.min(extent-(g.toolLength-2*inset),horizontal?viewport.contentX:viewport.contentY));
        return {kind:kind,id:id,railId:railId,index:index,x:horizontal?prospectiveStart+inset+offset-scroll:inset,y:horizontal?inset:inset+offset-scroll,width:horizontal?axisSize:available,height:horizontal?available:axisSize};
    }
    clip:true
    readonly property var backdropCutouts:stack.visible?stack.backdropCutouts.map(hole=>({x:hole.x+stack.x,y:hole.y+stack.y,width:hole.width,height:hole.height,ellipse:hole.ellipse})):[]
    CutoutBackdrop{objectName:"soulRailBacking_"+rail.railId;anchors.fill:parent;color:Colors.dark;opacity:.68;cutouts:rail.backdropCutouts}
    PrismBorderGlow{objectName:"soulRailEdgeGlow_"+rail.railId;anchors.fill:parent;flameMode:true;compact:true;strength:.7;z:10}
    Loader{id:snapInstrument;x:0;y:0;width:rail.reservedStart;height:rail.height;active:rail.hasSnap&&rail.visible&&width>0;sourceComponent:SoulSnapRail{draft:rail.draft;viewport:rail.navigatorViewport}}
    Item{
        id:toolbar
        x:rail.reservedStart
        objectName:"soulRailToolbar_"+rail.railId
        width:rail.horizontal?rail.toolLength:rail.width
        height:rail.horizontal?rail.height:rail.toolLength
        visible:rail.toolLength>0
        readonly property int inset:rail.geometry.inset
        readonly property bool overflow:rail.geometry.contentExtent>(rail.horizontal?width:height)-2*inset
        readonly property bool showGutter:overflow&&(rail.horizontal?height:width)>=16+17+2*inset
    Flickable{
        id:viewport
        anchors.fill:parent;anchors.margins:toolbar.inset
        anchors.bottomMargin:rail.horizontal&&toolbar.showGutter?17+toolbar.inset:toolbar.inset
        anchors.rightMargin:!rail.horizontal&&toolbar.showGutter?17+toolbar.inset:toolbar.inset
        clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:rail.horizontal?Flickable.HorizontalFlick:Flickable.VerticalFlick
        contentWidth:rail.horizontal?Math.max(width,buttons.width):width
        contentHeight:rail.horizontal?height:Math.max(height,buttons.height)
        interactive:toolbar.overflow
        function reveal(item){
            const q=item.mapToItem(viewport,0,0);
            if(rail.horizontal)contentX=Math.max(0,Math.min(contentWidth-width,contentX+(q.x<0?q.x:q.x+item.width>width?q.x+item.width-width:0)));
            else contentY=Math.max(0,Math.min(contentHeight-height,contentY+(q.y<0?q.y:q.y+item.height>height?q.y+item.height-height:0)));
        }
        Item{
            id:buttons
            width:rail.horizontal?rail.geometry.contentExtent:viewport.width
            height:rail.horizontal?viewport.height:rail.geometry.contentExtent
            Repeater{
                model:rail.toolIds
                Loader{
                    id:key
                    required property string modelData
                    required property int index
                    x:rail.horizontal?rail.toolIds.slice(0,index).reduce((sum,id)=>sum+(rail.draft.tool(id).glyph?28:64)+2,0):0
                    y:rail.horizontal?0:index*26
                    width:rail.horizontal?(rail.draft.tool(modelData).glyph?28:64):viewport.width
                    height:rail.horizontal?viewport.height:24
                    active:width>=16&&height>=16
                    visible:rail.horizontal?Packing.complete(x,width,viewport.contentX,viewport.width):Packing.complete(y,height,viewport.contentY,viewport.height)
                    DragHandler{
                        id:toolDrag
                        objectName:"soulRailPlacementDrag_"+key.modelData
                        enabled:!!rail.placementHost;target:null
                        // Same deliberate five-pixel grip travel as numbered panes.
                        // Acquire before a fast drag leaves a compact tool button.
                        acceptedButtons:Qt.LeftButton;dragThreshold:5
                        onActiveChanged:{
                            if(active){
                                if(rail.placementHost.beginPlacement("tool",key.modelData))
                                    rail.placementHost.updatePlacement(key.mapToItem(rail.placementHost,centroid.position.x,centroid.position.y));
                            }else if(rail.placementHost.placingKind==="tool"&&rail.placementHost.placingId===key.modelData)
                                rail.placementHost.finishPlacement(key.mapToItem(rail.placementHost,centroid.position.x,centroid.position.y));
                        }
                        onActiveTranslationChanged:if(active)rail.placementHost.updatePlacement(key.mapToItem(rail.placementHost,centroid.position.x,centroid.position.y))
                        onCanceled:if(rail.placementHost.placingKind==="tool")rail.placementHost.cancelPlacement()
                    }
                    sourceComponent:modelData==="help"?helpButton:modeButton
                    Component{
                        id:modeButton
                        ModeButton{
                            id:button
                            objectName:"soulRailTool_"+key.modelData
                            width:key.width;height:key.height
                            textOnly:true;labelFontSize:rail.draft.tool(key.modelData).glyph?16:9
                            settingsArtwork:key.modelData==="settings"
                            labelText:["artboard","pen","settings"].includes(key.modelData)?"":rail.draft.tool(key.modelData).glyph??(rail.horizontal?rail.draft.tool(key.modelData).label:rail.draft.tool(key.modelData).short)
                            customArtwork:["artboard","pen"].includes(key.modelData)
                            customPrimaryGlowSource:canvasPicture
                            // Source and effect siblings bind to the actual anchored
                            // picture position, not a stale cross-parent mapToItem.
                            primaryGlowHost:button.customArtwork?canvasPictureSlot:null
                            Item{
                                id:canvasPictureSlot;anchors.fill:parent
                                // A tiny framed sky: the canonical Weather solar core, not an emoji.
                                Canvas{
                                    id:canvasPicture;objectName:"soulCanvasManagerPictureIcon"
                                    visible:button.customArtwork;anchors.centerIn:parent
                                    width:Math.min(18,button.width-4);height:Math.min(15,button.height-4)
                                    property color ink:button.primaryColor
                                    onInkChanged:requestPaint()
                                    onVisibleChanged:if(visible)requestPaint()
                                    onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                                    onPaint:{
                                        const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
                                        if(!visible||width<=0||height<=0)return;
                                        c.scale(width/18,height/15);c.strokeStyle=ink;c.fillStyle=ink;
                                        c.lineWidth=1.25;c.lineJoin="round";c.lineCap="round";
                                        c.strokeRect(1,1,16,13);
                                        if(key.modelData==="pen"){c.beginPath();c.moveTo(9,4);c.lineTo(9,10);c.stroke();}else PickerIcons.fillSolarStar(c,9,7.5,4.5,ink);
                                    }
                                }
                            }
                            selected:rail.activeToolIds.includes(key.modelData)
                            Accessible.name:rail.draft.tool(key.modelData).label
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onActiveFocusChanged:if(activeFocus)viewport.reveal(button)
                            onTriggered:rail.toolRequested(key.modelData)
                            Keys.onReturnPressed:rail.toolRequested(key.modelData)
                            Keys.onSpacePressed:rail.toolRequested(key.modelData)
                        }
                    }
                    Component{
                        id:helpButton
                        SoulButton{
                            id:help
                            objectName:"soulRailTool_help"
                            width:key.width;height:key.height
                            informationEnabled:false
                            selected:rail.activeToolIds.includes("help")
                            Accessible.name:"Soul Help"
                            activeFocusOnTab:visible&&enabled
                            onActiveFocusChanged:if(activeFocus)viewport.reveal(help)
                            onLeftClicked:rail.toolRequested("help")
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar{
        id:scroll;objectName:"soulRailToolScrollbar_"+rail.railId;flickable:toolbar.showGutter?viewport:null;geometryHost:toolbar;orientation:rail.horizontal?Qt.Horizontal:Qt.Vertical
        handleStyle:"star";starSceneGraphRenderer:true;railWidth:2;edgeInset:1;railColor:Colors.orange;handleColor:Colors.rose
        railGlowEnabled:false;handleGlowEnabled:false
    }
    }
    Loader{
        x:0;y:rail.specialStart;width:rail.width;height:rail.specialLength
        active:rail.hasSpecial&&height>0
        sourceComponent:SoulRightOuterTools{}
    }
    SoulPaneStack{
        id:stack
        railId:rail.railId;draft:rail.draft;horizontal:rail.horizontal;placementHost:rail.placementHost;navigatorViewport:rail.navigatorViewport
        x:rail.horizontal?rail.reservedStart+rail.toolLength+rail.separation:0
        y:rail.horizontal?0:rail.paneStart
        width:rail.horizontal?Math.max(0,rail.width-x):rail.width
        height:rail.horizontal?rail.height:Math.max(0,rail.height-y)
        visible:rail.hasPanes&&width>0&&height>0
    }

}
