import "SoulFillLayerPolicy.js" as FillPaint
import QtQuick
import "SoulLayoutPreferencePolicy.js" as LayoutPolicy
import "SoulSnapGeometry.js" as Snap

// Soul's one local layout owner. Typed workspace preferences are exported
// separately from session tools, artwork, and shortcuts. No system bindings, executable
// definitions, external actions or global appearance writes are admitted.
QtObject {
    id:draft
    readonly property SoulColorDraft colorDraft: SoulColorDraft {}
    readonly property SoulColorSetDraft colorSetDraft: SoulColorSetDraft {}
    // Only fields admitted by the exact versioned layout schema.
    readonly property string layoutSnapshotText:LayoutPolicy.encode(snapshotLayout())??""
    signal layoutResetRequested()
    property var boundaryLocks:({})
    property var workspaceBackground:({mode:"grid"})
    property bool workspaceIssEnabled:false
    property int workspaceIssRetrySerial:0
    function setWorkspaceIss(enabled){if(typeof enabled!=="boolean"||enabled&&!["fixed","live"].includes(workspaceBackground.mode))return false;workspaceIssEnabled=enabled;return true;}
    function requestWorkspaceIssRetry(){if(!workspaceIssEnabled)return false;workspaceIssRetrySerial++;return true;}
    function setWorkspaceBackground(value){const next=LayoutPolicy.background(value);if(!next)return false;workspaceBackground=next;return true;}
    function railBoundaryKey(id){return LayoutPolicy.railBoundaryKey(id);}
    function paneEndBoundaryKey(id){return LayoutPolicy.paneEndBoundaryKey(id);}
    function splitterBoundaryKey(first,second){return LayoutPolicy.splitterBoundaryKey(first,second);}
    function boundaryLocked(key){return LayoutPolicy.validBoundaryKey(key)&&boundaryLocks[key]===true;}
    function toggleBoundaryLock(key){
        if(!LayoutPolicy.validBoundaryKey(key))return false;
        const next=copy(boundaryLocks);
        if(next[key]===true)delete next[key];else next[key]=true;
        boundaryLocks=next;return true;
    }
    function snapshotLayout(){
        return {version:6,toolRows:copy(toolRows),placements:copy(placements),visibility:copy(visibility),extents:copy(extents),
            panePlacements:copy(panePlacements),paneVisibility:copy(paneVisibility),paneWeights:copy(paneWeights),
            paneExtents:copy(paneExtents),paneModes:copy(paneModes),paneGroups:copy(paneGroups),snapRail:copy(snapRail),snapGrid:copy(snapGrid),scrollbarModes:copy(scrollbarModes),
            hideSingleTab:hideSingleTab,autoHideTabs:autoHideTabs,pane6ListScrollbarMode:pane6ListScrollbarMode,boundaryLocks:copy(boundaryLocks),workspaceBackground:copy(workspaceBackground),workspaceIssEnabled:workspaceIssEnabled};
    }
    function applyLayout(record){
        const v=LayoutPolicy.normalize(record);
        if(!v)return false; // validate whole record before any owner mutation
        toolRows=v.toolRows;placements=v.placements;
        if(!location("pen")&&location("settings")){const next=copy(placements),rail=location("settings");next[rail].splice(next[rail].indexOf("settings")+1,0,"pen");placements=next;}
        if(!location("view")&&location("pen")){const next=copy(placements),rail=location("pen");next[rail].splice(next[rail].indexOf("pen")+1,0,"view");placements=next;}
        if(!location("selection")&&location("artboard")){const next=copy(placements),rail=location("artboard");next[rail].splice(next[rail].indexOf("artboard")+1,0,"selection");placements=next;}
        if(!location("perspective")&&location("selection")){const next=copy(placements),rail=location("selection");next[rail].splice(next[rail].indexOf("selection")+1,0,"perspective");placements=next;}
        if(!location("layer")){const next=copy(placements),anchor=location("perspective")?"perspective":location("selection")?"selection":"artboard",rail=location(anchor)||"upper-1";next[rail].splice(Math.max(0,next[rail].indexOf(anchor)+1),0,"layer");placements=next;}
        visibility=v.visibility;extents=v.extents;
        panePlacements=v.panePlacements;paneVisibility=v.paneVisibility;paneWeights=v.paneWeights;
        paneExtents=v.paneExtents;paneModes=v.paneModes;paneGroupMembers=v.paneGroups.map(g=>g.members);const selections={};for(const g of v.paneGroups)selections[g.members[0]]=g.active;paneGroupSelections=selections;snapRail=v.snapRail;snapGrid=v.snapGrid;snapCalibration=null;scrollbarModes=v.scrollbarModes;
        hideSingleTab=v.hideSingleTab;autoHideTabs=v.autoHideTabs;pane6ListScrollbarMode=v.pane6ListScrollbarMode;boundaryLocks=v.boundaryLocks;workspaceBackground=v.workspaceBackground;workspaceIssEnabled=v.workspaceIssEnabled;
        return true;
    }
    readonly property SoulShortcutDraft shortcutDraft: SoulShortcutDraft {}
    readonly property SoulPenProfile penProfile:SoulPenProfile{}
    readonly property SoulMeasurementDraft measurementDraft:SoulMeasurementDraft{}
    readonly property SoulTextDraft textDraft:SoulTextDraft{}
    readonly property var rails:[
        {id:"upper-1",label:"TOP 1",horizontal:true,min:18,max:180,initial:26},
        {id:"upper-2",label:"TOP 2",horizontal:true,min:18,max:180,initial:22},
        {id:"left-outer",label:"LEFT OUTER",horizontal:false,min:18,max:240,initial:40},
        {id:"left-inner",label:"LEFT INNER",horizontal:false,min:18,max:240,initial:48},
        {id:"right-inner",label:"RIGHT INNER",horizontal:false,min:18,max:240,initial:48},
        {id:"right-outer",label:"RIGHT OUTER",horizontal:false,min:18,max:240,initial:28}
    ]
    readonly property var tools:[
        {id:"settings",label:"SETTINGS",short:"⚙",glyph:"⚙"},
        {id:"pen",label:"PEN / TABLET",short:"PEN",glyph:"□"},
        {id:"view",label:"VIEW",short:"V",glyph:"V"},
        {id:"help",label:"SOUL HELP",short:"SOUL",glyph:"soul"},
        {id:"artboard",label:"CANVAS",short:"□",glyph:"□"},
        {id:"selection",label:"SELECTION",short:"S",glyph:"S"},
        {id:"perspective",label:"PERSPECTIVE",short:"P",glyph:"P"},
        {id:"layer",label:"LAYER",short:"L",glyph:"L"}
    ]
    readonly property var panes:[1,2,3,4,5,6,7,8]
    readonly property var paneOneCounts:[1,8,5,9,2]
    property var toolRows:LayoutPolicy.defaultToolRows()
    function movePaneOneTool(id,group,index){const next=LayoutPolicy.moveTool(toolRows,id,group,index);if(!next)return false;toolRows=next;return true;}
    property string paneOneActiveButton:""
    // A widget opening deliberately chooses Pencil; it is not a tool click,
    // so an already-selected Pencil stays selected and no saved settings reset.
    function selectOpeningPencil(){temporaryEyedropper=false;eyedropperReturnTool="";paneOneActiveButton="1:1";return true;}
    // The I shortcut owns one temporary sample; ordinary button selection
    // is persistent and explicitly retires that return intent.
    property bool temporaryEyedropper:false
    property string eyedropperReturnTool:""
    function beginTemporaryEyedropper(){
        if(paneOneActiveButton==="3:7")return true; // don't steal a persistent picker
        const previous=paneOneActiveButton;
        if(!togglePaneButton(3,7))return false;
        eyedropperReturnTool=previous;temporaryEyedropper=true;return true;
    }
    function finishTemporaryEyedropper(){
        if(!temporaryEyedropper||paneOneActiveButton!=="3:7")return false;
        const previous=eyedropperReturnTool;temporaryEyedropper=false;eyedropperReturnTool="";
        paneOneActiveButton=previous;return true;
    }
    property var strokeByTool:({})
    property var antiAliasByTool:({})
    property var stabilizerByTool:({})
    property var softEdgeByTool:({})
    readonly property var figureModes:[{id:"line",label:"Straight Line"},{id:"curve",label:"Curve"},{id:"polyline",label:"Polyline"},{id:"continuous-curve",label:"Continuous Curve"},{id:"bezier",label:"Bézier"},{id:"rectangle",label:"Rectangle"},{id:"ellipse",label:"Ellipse"},{id:"polygon",label:"Polygon"},{id:"star",label:"Star"}]
    readonly property var brushHardnessLabels:["Soft","Soft-medium","Medium","Firm","Hard"]
    property int brushHardness:2
    property int brushDensity:100
    function setBrushHardness(value){if(!Number.isInteger(value)||value<0||value>4)return false;brushHardness=value;return true;}
    function setBrushDensity(value){if(!Number.isInteger(value)||value<0||value>100)return false;brushDensity=value;return true;}
    function brushSettings(){return {hardness:brushHardness,density:brushDensity};}
    property string stampShape:"star"
    property int stampSpacing:80
    property int stampDensity:1
    property int stampScatter:0
    property int stampRotation:0
    property int stampJitter:0
    property bool stampFollowPath:false
    function stampSettings(){return {shape:stampShape,spacing:stampSpacing,density:stampDensity,scatter:stampScatter,rotation:stampRotation,jitter:stampJitter,followPath:stampFollowPath,inkAlpha:colorDraft.selectedAlpha};}
    readonly property var selectionShapeModes:[{id:"rectangle",label:"Rectangle"},{id:"ellipse",label:"Ellipse"},{id:"triangle",label:"Triangle"},{id:"polygon",label:"Polygon"},{id:"star",label:"Star"}]
    property string selectionShapeMode:"rectangle"
    property int selectionShapeSides:5
    property int selectionShapeStarPoints:5
    property int selectionShapeInner:45
    function setSelectionShapeMode(mode){if(!selectionShapeModes.some(v=>v.id===mode))return false;selectionShapeMode=mode;return true;}
    function selectionShapeSettings(){return {mode:selectionShapeMode,sides:selectionShapeSides,starPoints:selectionShapeStarPoints,inner:selectionShapeInner};}
    property string figureMode:"line"
    property int figureSides:5
    property int figureStarPoints:5
    property int figureInner:45
    property int figureBendA:35
    property int figureBendB:-25
    property bool figureFill:false
    property string figureFillKind:"solid"
    property int figureFillAngle:0
    property int figureFillCell:24
    property string figureFillPattern:"checker"
    function setFigureMode(mode){if(!figureModes.some(v=>v.id===mode))return false;figureMode=mode;return true;}
    function figureSettings(){const colors=colorDraft.gradientColors();if(colorDraft.selectedAlpha===0)colors[1]={hex:colorDraft.slotHex(colorDraft.frontSlot==="primary"?"secondary":"primary"),alpha:255};const q={mode:figureMode,sides:figureSides,starPoints:figureStarPoints,inner:figureInner,bendA:figureBendA,bendB:figureBendB,strokeAlpha:colors[0].alpha,fill:figureFill&&["rectangle","ellipse","polygon","star"].includes(figureMode),fillHex:colors[1].hex,fillAlpha:colors[1].alpha};
        if(q.fill&&figureFillKind!=="solid"){const f=FillPaint.seed(figureFillKind,colors[0],colors[1]);if(f){f.angle=figureFillAngle;f.size=figureFillCell;f.pattern=figureFillPattern;if(FillPaint.valid(f)){q.fillRecipe=f;q.fillAlpha=255;}}}
        return q;}
    readonly property string activeStrokeKey:paneOneActiveButton||"workspace"
    readonly property var activeStroke:strokeFor(activeStrokeKey)
    function stabilizerAvailable(key){return ["1:0","1:1","1:2","1:3","1:4","1:5"].includes(key);}
    function stabilizerFor(key){return stabilizerAvailable(key)?stabilizerByTool[key]??0:0;}
    function setStabilizer(key,value){if(!stabilizerAvailable(key)||!Number.isInteger(value)||value<0||value>100)return false;const next=Object.assign({},stabilizerByTool);next[key]=value;stabilizerByTool=next;return true;}
    function softEdgeAvailable(key,layer=null){return ["1:0","1:1","1:2","1:3","pixel"].includes(key)&&layer?.storageType!=="coverage1"&&layer?.storageType!=="adjustment";}
    function softEdgeFor(key){return softEdgeAvailable(key)?(softEdgeByTool[key]??(key==="1:2")):false;}
    function setSoftEdge(key,on,layer=null){if(typeof on!=="boolean"||!softEdgeAvailable(key,layer))return false;const next=Object.assign({},softEdgeByTool);next[key]=on;softEdgeByTool=next;return true;}
    function antiAliasAvailable(key,layer=null){
        if(layer?.storageType==="coverage1"||key==="pixel")return false;
        if(key==="1:3"&&(layer?.storageType==="raster"||["coverage8","halftone"].includes(layer?.storageType)||(layer?.content?.length>0&&layer.content.every(m=>["raster-patch","raster-cut","raster-keep"].includes(m.kind)))))return false;
        return ["1:0","1:1","1:2","1:3","1:4","1:5"].includes(key)||key==="3:1"&&figureMode==="line";
    }
    function antiAliasFor(key){return key==="pixel"?false:antiAliasByTool[key]!==false;}
    function setAntiAlias(key,on,layer=null){
        if(typeof on!=="boolean"||!antiAliasAvailable(key,layer))return false;
        const next=Object.assign({},antiAliasByTool);next[key]=on;antiAliasByTool=next;return true;
    }
    function strokeFor(key){return strokeByTool[key]??{thickness:key==="pixel"?1:10,opacity:100};}
    function togglePixelBrush(){paneOneActiveButton=paneOneActiveButton==="pixel"?"":"pixel";if(paneOneActiveButton&&paneVisible(2))setPaneMode(2,1);return true;}
    function setStroke(key,kind,value){
        if(key!=="workspace"&&key!=="pixel"&&!/^([0-4]):([0-7])$/.test(key))return false;
        if(key!=="workspace"&&key!=="pixel"){const parts=key.split(":").map(Number);if(!validPaneButton(parts[0],parts[1]))return false;}
        if(!["thickness","opacity"].includes(kind)||!Number.isFinite(value))return false;
        if(kind==="thickness"){if(value<(key==="pixel"?1:0)||value>brushSizeMaximum(key)||!Number.isInteger(value/brushSizeStep(key)))return false;}
        else if(!Number.isInteger(value)||value<0||value>100)return false;
        const next=copy(strokeByTool),record=copy(strokeFor(key));record[kind]=value;next[key]=record;strokeByTool=next;return true;
    }
    readonly property var brushSizePresets:[1,1.5,2,2.5,3,4,5,7,10,12,15,20,25,30,40,50,60,70,80,90,100,150,200,300,400,500,600,700,1000]
    function hasBrushSize(key){return ["pixel","1:0","1:1","1:2","1:3","1:4","1:5","1:6","3:1"].includes(key);}
    function brushSizeMaximum(key){return key==="pixel"?3:["1:0","1:1","1:2","1:3","1:4","1:5"].includes(key)?1000:200;}
    function brushSizeStep(key){return ["1:0","1:1","1:2","1:3","1:4","1:5"].includes(key) ? 0.5 : 1;}
    function canBrushSize(key,value){return hasBrushSize(key)&&Number.isFinite(value)&&value>=1&&value<=brushSizeMaximum(key)&&Number.isInteger(value/brushSizeStep(key));}
    function chooseBrushSize(value){return canBrushSize(activeStrokeKey,value)&&setStroke(activeStrokeKey,"thickness",value);}
    function stepBrushSize(delta){
        if(delta!==-1&&delta!==1||!["pixel","1:0","1:1","1:2","1:3","1:4","1:5","1:6","3:1"].includes(activeStrokeKey))return false;
        const current=activeStroke.thickness,steps=brushSizePresets.filter(v=>canBrushSize(activeStrokeKey,v));
        const next=delta>0?(steps.find(v=>v>current)??steps[steps.length-1]):(steps.slice().reverse().find(v=>v<current)??steps[0]);
        return setStroke(activeStrokeKey,"thickness",next);
    }
    readonly property var stampShapes:["circle","diamond","star","cross","ring"]
    function stepSubtool(delta){
        if(delta!==-1&&delta!==1)return false;
        function next(list,current){const i=list.indexOf(current);return i<0?list[0]:list[(i+delta+list.length)%list.length];}
        const active=paneOneActiveButton;
        if(active==="2:4")return setSelectionShapeMode(next(selectionShapeModes.map(v=>v.id),selectionShapeMode));
        if(active==="3:1")return setFigureMode(next(figureModes.map(v=>v.id),figureMode));
        if(active==="1:5"){stampShape=next(stampShapes,stampShape);return true;}
        const family=[["1:1","1:0"],["3:2","3:3"],["3:4","3:5"]].find(v=>v.includes(active));
        if(!family)return false;
        const parts=next(family,active).split(":").map(Number);
        return togglePaneButton(parts[0],parts[1]);
    }
    function validPaneButton(section,index){return Number.isInteger(section)&&Number.isInteger(index)&&section>=0&&section<paneOneCounts.length&&index>=0&&index<paneOneCounts[section];}
    function paneButtonOpen(section,index){return validPaneButton(section,index)&&paneOneActiveButton===section+":"+index;}
    function togglePaneButton(section,index){if(!validPaneButton(section,index))return false;const key=section+":"+index;if(temporaryEyedropper){temporaryEyedropper=false;eyedropperReturnTool="";if(key==="3:7"&&paneOneActiveButton===key)return true;}paneOneActiveButton=paneOneActiveButton===key?"":key;if(paneOneActiveButton&&paneVisible(2)&&paneMode(2)!==2&&["1:0","1:1","1:2","1:3","1:4","1:5","1:6","1:7","2:0","2:1","2:2","2:3","2:4","3:0","3:1","3:2","3:3","3:4","3:5","3:6","3:7","3:8"].includes(key))setPaneMode(2,1);return true;}
    property var panePlacements:defaultPanePlacements()
    property var paneGroupMembers:[]
    property var paneGroupSelections:({})
    readonly property var paneGroups:paneGroupMembers.map(m=>({members:m.slice(),active:paneGroupSelections[m[0]]??m[0]}))
    property var paneVisibility:defaultPaneVisibility()
    property int pane4Choice:1
    property var pane6Choices:[1,1,1,1,1]
    property int pane6Opacity:100
    property int pane6SelectedItem:0
    property string pane6ListScrollbarMode:"overflow"
    function setPane6ListItem(value){if(!Number.isInteger(value)||value<1||value>10)return false;pane6SelectedItem=value;return true;}
    function setPane6ListScrollbarMode(value){if(!["always","fade","overflow"].includes(value))return false;pane6ListScrollbarMode=value;return true;}
    function setPane6Choice(index,value){if(![0,1,2,3,4].includes(index)||![1,2,3].includes(value))return false;const next=pane6Choices.slice();next[index]=value;pane6Choices=next;return true;}
    function setPane6Opacity(value){if(!Number.isFinite(value))return false;pane6Opacity=Math.round(Math.max(0,Math.min(100,value)));return true;}
    function setPane4Choice(choice){if(![1,2,3].includes(choice))return false;pane4Choice=choice;return true;}
    property var paneModes:({1:1,2:1,3:1,4:1,5:1,6:1,7:1,8:1})
    function paneModeCount(id){return [1,2,6].includes(id)?3:[3,4,5].includes(id)?2:0;}
    function paneMode(id){return paneModes[id]??1;}
    function setPaneMode(id,mode){if(!Number.isInteger(mode)||mode<1||mode>paneModeCount(id))return false;const next=copy(paneModes);next[id]=mode;paneModes=next;return true;}
    property var paneWeights:defaultPaneWeights()
    // Explicit independent axial sizes are logical pixels, not normalized
    // weights. Pane 1 starts shorter, with real free rail space beneath it.
    property var paneExtents:defaultPaneExtents()
    function defaultPaneExtents(){return {1:480,2:null,3:null,4:null,5:null,6:null,7:null,8:null};}
    function fixedPaneExtent(id){const v=paneExtents[id];return validPane(id)&&Number.isInteger(v)?v:null;}
    function setPaneExtent(id,value){if(!validPane(id)||!Number.isInteger(value)||value<12||value>4096)return false;const next=copy(paneExtents);next[id]=value;paneExtents=next;return true;}
    function freezeRailExtents(railId,lengths){const ids=visiblePanes(railId);if(!ids.length||!lengths||!ids.every(id=>Number.isFinite(lengths[id])&&lengths[id]>0))return false;const next=copy(paneExtents);for(const id of ids)next[id]=Math.max(12,Math.min(4096,Math.round(lengths[id])));paneExtents=next;return true;}
    function resizeFixedPair(railId,first,second,a,b,delta){if(boundaryLocked(splitterBoundaryKey(first,second)))return false;const ids=visiblePanes(railId),i=ids.indexOf(first);if(i<0||ids[i+1]!==second||!Number.isFinite(delta)||!Number.isInteger(a)||!Number.isInteger(b)||a<12||b<12||fixedPaneExtent(first)+fixedPaneExtent(second)!==a+b)return false;const next=copy(paneExtents),value=Math.max(12,Math.min(a+b-12,a+Math.round(delta)));next[first]=value;next[second]=a+b-value;paneExtents=next;return true;}
    function defaultPanePlacements(){return {"upper-1":[],"upper-2":[],"left-outer":[1],"left-inner":[2,3,7,8,4],"right-inner":[5,6],"right-outer":[]};}
    function defaultPaneVisibility(){const result={};for(const id of panes)result[id]=true;return result;}
    function defaultPaneWeights(){return {1:1000,2:500,3:250,4:250,5:250,6:750,7:200,8:160};}
    function validPane(id){return Number.isInteger(id)&&panes.includes(id);}
    function paneLocation(id){if(!validPane(id))return "";for(const r of rails)if(panePlacements[r.id].includes(id))return r.id;return "";}
    function paneVisible(id){return validPane(id)&&paneVisibility[id]===true;}
    function paneMembership(id){return paneGroupMembers.find(m=>m.includes(id))??null;}
    function paneGroup(id){const m=paneMembership(id);return m?{members:m.slice(),active:paneGroupSelections[m[0]]??m[0]}:null;}
    function paneSlotId(id){const m=paneMembership(id);return m?m[0]:id;}
    function paneSlotMembers(id){const m=paneMembership(id);return m?m.slice():[id];}
    function activePaneForSlot(id){const m=paneMembership(id);if(!m)return id;const active=paneGroupSelections[m[0]]??m[0];return paneVisible(active)?active:m.find(v=>paneVisible(v))??m[0];}
    function slotVisible(id){return paneSlotMembers(id).some(v=>paneVisible(v));}
    function paneSlots(railId){return rail(railId)?panePlacements[railId].filter(id=>paneSlotId(id)===id):[];}
    function visiblePanes(railId){return paneSlots(railId).filter(id=>slotVisible(id));}
    function selectGroupPane(id){
        const group=paneGroup(id);if(!group||!paneVisible(id))return false;
        if(group.active===id)return true;
        const next=copy(paneGroupSelections);next[group.members[0]]=id;paneGroupSelections=next;return true;
    }
    function setPaneVisible(id,on){
        if(!validPane(id)||typeof on!=="boolean")return false;
        const next=copy(paneVisibility);next[id]=on;paneVisibility=next;
        const group=paneGroup(id);if(group&&!on&&group.active===id){const other=group.members.find(v=>paneVisible(v));if(other!==undefined)selectGroupPane(other);}
        return true;
    }
    function weight(id){return validPane(id)?paneWeights[id]:0;}
    function totalWeight(railId){return visiblePanes(railId).reduce((sum,id)=>sum+weight(id),0);}
    // Moving a stack moves its contiguous member block as a single slot.
    // Its anchor keeps the existing allocated weight/extent/lock identities.
    function movePane(id,target,index){
        if(!validPane(id)||!rail(target)||!Number.isInteger(index))return false;
        const anchor=paneSlotId(id),members=paneSlotMembers(anchor),slots=paneSlots(target).filter(v=>v!==anchor);
        if(index<0||index>slots.length)return false;
        const next=copy(panePlacements);for(const r of rails)next[r.id]=next[r.id].filter(v=>!members.includes(v));
        const at=index===slots.length?next[target].length:next[target].indexOf(slots[index]);
        next[target].splice(at,0,...members);panePlacements=next;return true;
    }
    function placePane(id,target){return rail(target)&&movePane(id,target,paneSlots(target).filter(v=>v!==paneSlotId(id)).length);}
    function reorderPane(id,delta){const target=paneLocation(id);if(!target||![-1,1].includes(delta))return false;const list=paneSlots(target),next=list.indexOf(paneSlotId(id))+delta;return next>=0&&next<list.length&&movePane(id,target,next);}
    function stackPane(source,target){
        if(!validPane(source)||!validPane(target))return false;
        const a=paneSlotId(source),b=paneSlotId(target);if(a===b||!slotVisible(a)||!slotVisible(b))return false;
        const left=paneSlotMembers(a),right=paneSlotMembers(b),members=right.concat(left),active=activePaneForSlot(a),destination=paneLocation(b);
        if(!destination)return false;
        const next=copy(panePlacements);for(const r of rails)next[r.id]=next[r.id].filter(v=>!left.includes(v));
        const offset=next[destination].indexOf(b);if(offset<0)return false;
        next[destination].splice(offset+right.length,0,...left);
        panePlacements=next;
        paneGroupMembers=paneGroupMembers.filter(m=>m[0]!==a&&m[0]!==b).concat([members]);
        const chosen=copy(paneGroupSelections);delete chosen[a];chosen[b]=active;paneGroupSelections=chosen;
        return true;
    }
    function unstackPane(id){
        const group=paneGroup(id);if(!group)return false;
        const railId=paneLocation(id),remaining=group.members.filter(v=>v!==id),next=copy(panePlacements),offset=next[railId].indexOf(group.members[0]);
        next[railId].splice(offset,group.members.length,...remaining,id);panePlacements=next;
        const groups=paneGroupMembers.filter(m=>m[0]!==group.members[0]),chosen=copy(paneGroupSelections);
        delete chosen[group.members[0]];
        if(remaining.length>1){groups.push(remaining);chosen[remaining[0]]=remaining.includes(group.active)?group.active:remaining.find(v=>paneVisible(v))??remaining[0];}
        paneGroupMembers=groups;paneGroupSelections=chosen;return true;
    }
    function resizePanePair(railId,first,second,initialFirst,initialSecond,total,delta,length){
        if(boundaryLocked(splitterBoundaryKey(first,second)))return false;
        const list=visiblePanes(railId),i=list.indexOf(first),pair=initialFirst+initialSecond;
        if(i<0||list[i+1]!==second||!Number.isFinite(delta)||!Number.isFinite(length)||length<=0
            ||!Number.isInteger(initialFirst)||!Number.isInteger(initialSecond)||initialFirst<1||initialSecond<1
            ||weight(first)+weight(second)!==pair||totalWeight(railId)!==total)return false;
        const minimum=Math.max(1,Math.min(Math.floor(pair/2),Math.round(12/length*total)));
        const value=Math.max(minimum,Math.min(pair-minimum,initialFirst+Math.round(delta/length*total)));
        const next=copy(paneWeights);next[first]=value;next[second]=pair-value;paneWeights=next;return true;
    }
    property var snapRail:LayoutPolicy.defaultSnapRail()
    property var snapGrid:LayoutPolicy.defaultSnapGrid()
    property var snapCalibration:null
    function resizeSnapDivision(key,value){const next=copy(snapRail);if(!Object.prototype.hasOwnProperty.call(next,key)||!Number.isFinite(value))return false;next[key]=Math.round(value);const admitted=LayoutPolicy.snapRail(next);if(!admitted)return false;snapRail=admitted;return true;}
    function snapModeKey(mode,kind=snapGrid.perspectiveKind){return mode===8?(kind==="four"?"curve4":kind==="five"?"curve5":"perspective"):({2:"parallel",3:"hash",4:"radial",5:"circle",6:"vanish",7:"arc",9:"room",10:"perspective3d"})[mode]??"";}
    readonly property var perspectiveRig:snapGrid.perspective3d.rigs.find(r=>r.id===snapGrid.perspective3d.activeId)
    function setPerspective3d(value,select=true){
        const next=copy(snapGrid);next.perspective3d=value;if(select)next.mode=10;
        const valid=LayoutPolicy.snapGrid(next);if(!valid)return false;
        const receipt=snapshotLayout();receipt.snapGrid=valid;if(!LayoutPolicy.encode(receipt))return false;
        snapCalibration=null;snapGrid=valid;return true;
    }
    function defaultPerspectiveCameraPose(){return LayoutPolicy.defaultPerspectiveRig();}
    function setPerspectiveCameraRig(expected,value){
        if(snapGrid.mode!==10||!perspectiveRig||perspectiveRig.id!==expected?.id||Object.keys(perspectiveRig).some(k=>perspectiveRig[k]!==expected[k]))return false;
        const allowed=["yaw","pitch","roll","fov","distance","panRight","panUp"];
        if(Object.keys(Object.assign({},expected,value)).some(k=>!allowed.includes(k)&&expected[k]!==value[k]))return false;
        const next=copy(snapGrid.perspective3d),i=next.rigs.findIndex(r=>r.id===expected.id);if(i<0)return false;next.rigs[i]=value;return setPerspective3d(next,false);
    }
    function addPerspectiveRig(){
        const next=copy(snapGrid.perspective3d);if(next.rigs.length>=8||next.nextId>=1000000)return false;
        const id=next.nextId++;next.rigs.push(LayoutPolicy.defaultPerspectiveRig(id));next.activeId=id;return setPerspective3d(next);
    }
    function selectPerspectiveRig(id){
        const next=copy(snapGrid.perspective3d);if(!next.rigs.some(r=>r.id===id))return false;next.activeId=id;return setPerspective3d(next);
    }
    function setPerspectiveParameter(key,value){
        const next=copy(snapGrid.perspective3d),rig=next.rigs.find(r=>r.id===next.activeId);
        if(!rig||!["x","y","yaw","pitch","roll","fov","distance","xy","xz","yz"].includes(key))return false;
        rig[key]=value;return setPerspective3d(next);
    }
    function resetPerspectiveRig(){
        const next=copy(snapGrid.perspective3d),i=next.rigs.findIndex(r=>r.id===next.activeId);
        if(i<0)return false;next.rigs[i]=LayoutPolicy.defaultPerspectiveRig(next.activeId);return setPerspective3d(next);
    }
    function selectSnapPerspectiveKind(kind){
        if(snapGrid.mode!==8||!["straight","four","five"].includes(kind))return false;
        if(kind===snapGrid.perspectiveKind)return true;
        const armed=snapCalibration, next=copy(snapGrid);next.perspectiveKind=kind;
        const admitted=LayoutPolicy.snapGrid(next);if(!admitted)return false;
        snapCalibration=null;snapGrid=admitted;
        if(armed&&armed.mode===8)return armSnap(8,armed.boardId);
        return true;
    }
    // Selection never authors calibration. All mode geometries already live
    // independently in the versioned layout receipt; Off only changes mode.
    function selectSnapMode(mode){
        if(mode!==1&&mode!==11&&!snapModeKey(mode))return false;
        const next=copy(snapGrid);next.mode=mode;
        const accepted=LayoutPolicy.snapGrid(next);if(!accepted)return false;
        snapCalibration=null;snapGrid=accepted;return true;
    }
    function armSnap(mode,boardId){
        const key=snapModeKey(mode);if(mode!==snapGrid.mode||mode!==11&&!key||typeof boardId!=="string"||!boardId)return false;
        if(mode===11){snapCalibration={mode:11,kind:"object",boardId,value:null,ready:false,points:[],hover:null,count:1};return true;}
        const template=copy(mode===10?perspectiveRig:snapGrid[key]),kind=mode===8?snapGrid.perspectiveKind:"straight";
        snapCalibration={mode:mode,kind:kind,boardId:boardId,value:null,previewValue:mode===6?{points:[]}:template,template:template,ready:false,points:[],hover:null,count:mode===8?(kind==="four"?4:kind==="five"?5:0):mode===6?4:mode===7?3:mode===5?2:1};return true;
    }
    function updateClassicSnapTarget(boardId,id){
        const q=snapCalibration;if(q?.mode!==11||q.boardId!==boardId||typeof id!=="string")return false;
        snapCalibration=Object.assign({},q,{value:id||null,ready:!!id});return !!id;
    }
    function updateSnapCalibration(boardId,x,y,w,h){
        const prior=snapCalibration;if(!prior||prior.mode===11||prior.boardId!==boardId)return false;
        const p=Snap.calibrationPoint(x,y,w,h);
        if(!p){
            const preview=prior.mode===8&&prior.kind!=="straight"?Snap.tentativeCurvedCalibration(prior.kind,prior.points,null,w,h,prior.template):
                [5,6,7,8].includes(prior.mode)?Snap.tentativeCalibration(prior.mode,prior.points,null,prior.count,w,h,prior.template):prior.template;
            snapCalibration=Object.assign({},prior,{hover:null,value:null,previewValue:preview,ready:false});return false;
        }
        if(prior.mode===10){
            const v=Object.assign({},prior.template,{x:p[0],y:p[1]});
            snapCalibration=Object.assign({},prior,{hover:p,value:v,previewValue:v,ready:true});return true;
        }
        if(prior.mode===8&&prior.kind!=="straight"){
            const points=prior.points.concat([p]),distinct=Snap.distinctPerspectivePoint(prior.points,p,w,h);
            const value=Snap.curvedCalibrationValue(prior.kind,points,w,h);
            const ready=distinct&&(points.length===prior.count?!!value:
                points.length===4?!!Snap.curvedCalibrationValue("four",points,w,h):true);
            const preview=Snap.tentativeCurvedCalibration(prior.kind,prior.points,p,w,h,prior.template);
            snapCalibration=Object.assign({},prior,{hover:p,value:value,previewValue:preview,ready:ready});return ready;
        }
        if(prior.mode===8){
            const ready=Snap.distinctPerspectivePoint(prior.points,p,w,h);
            const preview=Snap.tentativeCalibration(8,prior.points,ready?p:null,0,w,h,prior.template);
            snapCalibration=Object.assign({},prior,{hover:p,value:null,previewValue:preview,ready:ready});return ready;
        }
        if([5,6,7].includes(prior.mode)){
            const points=prior.points.concat([p]),value=Snap.calibrationValue(prior.mode,points,w,h);
            const distinct=prior.mode===6?(points.length%2===1||Math.hypot((p[0]-prior.points[prior.points.length-1][0])*w,(p[1]-prior.points[prior.points.length-1][1])*h)>=4):!prior.points.some(q=>q[0]===p[0]&&q[1]===p[1]);
            const ready=points.length<prior.count?distinct:!!value;
            const preview=Snap.tentativeCalibration(prior.mode,prior.points,p,prior.count,w,h,prior.template);
            snapCalibration=Object.assign({},prior,{hover:p,value:value,previewValue:preview,ready:ready});return ready;
        }
        const v=Snap.calibrate(prior.mode,x,y,w,h,prior.template);
        snapCalibration=Object.assign({},prior,{hover:p,value:v,previewValue:v,ready:!!v});return !!v;
    }
    function acceptSnapValue(q,value){
        if(q.mode===10){
            const n=copy(snapGrid.perspective3d),i=n.rigs.findIndex(r=>r.id===value.id);if(i<0)return false;n.rigs[i]=value;return setPerspective3d(n);
        }
        const next=copy(snapGrid);next.mode=q.mode;next[snapModeKey(q.mode,q.kind)]=value;
        const v=LayoutPolicy.snapGrid(next);if(!v)return false;
        const receipt=snapshotLayout();receipt.snapGrid=v;if(!LayoutPolicy.encode(receipt))return false;
        snapGrid=v;snapCalibration=null;return true;
    }
    function commitSnapCalibration(boardId){
        const q=snapCalibration;if(!q||q.mode===11||!q.ready||q.boardId!==boardId)return false;
        if((q.mode===8&&q.kind==="straight")||([5,6,7,8].includes(q.mode)&&q.points.length+1<q.count)){
            snapCalibration=Object.assign({},q,{points:q.points.concat([q.hover]),hover:null,ready:false,value:null});return true;
        }
        if(!q.value)return false;
        return acceptSnapValue(q,q.value);
    }
    function finishSnapPerspective(boardId,w,h){
        const q=snapCalibration;if(!q||q.mode!==8||q.kind!=="straight"||q.boardId!==boardId||!q.hover)return false;
        // The first release of a double click already staged its point.
        // Never append the second click, even if its sub-pixel location differs.
        const value=Snap.calibrationValue(8,q.points,w,h);
        return !!value&&acceptSnapValue(q,value);
    }
    function cancelSnapCalibration(){if(!snapCalibration)return false;snapCalibration=null;return true;}
    function snapSpec(boardId,preview=false){const q=snapCalibration;if(preview&&q&&q.boardId===boardId)return Object.assign({mode:q.mode,kind:q.kind,calibrationPoints:q.points.concat(q.hover?[q.hover]:[])},q.previewValue??{});if(snapGrid.mode===11)return null;if(snapGrid.mode===10)return Object.assign({mode:10},perspectiveRig);const key=snapModeKey(snapGrid.mode);return key?Object.assign({mode:snapGrid.mode,kind:snapGrid.mode===8?snapGrid.perspectiveKind:"straight"},snapGrid[key]):null;}
    property var placements:defaultPlacements()
    property var visibility:defaultVisibility()
    property var extents:defaultExtents()
    property bool hideSingleTab:false
    property bool autoHideTabs:false
    function setTabVisibility(key,on){if(typeof on!=="boolean")return false;if(key==="single")hideSingleTab=on;else if(key==="auto")autoHideTabs=on;else return false;return true;}
    property var scrollbarModes:({vertical:"always",horizontal:"always"})
    property var priorScrollbars:({vertical:"always",horizontal:"always"})
    function toggleCanvasScrollbars(){
        if(scrollbarMode("vertical")==="off"&&scrollbarMode("horizontal")==="off"){
            scrollbarModes=copy(priorScrollbars);return;
        }
        priorScrollbars=copy(scrollbarModes);scrollbarModes={vertical:"off",horizontal:"off"};
    }
    function scrollbarMode(axis){return scrollbarModes[axis]??"always";}
    function setScrollbarMode(axis,mode){if(!["vertical","horizontal"].includes(axis)||!["always","fade","off"].includes(mode))return false;const next=copy(scrollbarModes);next[axis]=mode;scrollbarModes=next;return true;}
    readonly property bool settingsToolReachable:!!location("settings")&&visibleRail(location("settings"))
    function copy(value){return JSON.parse(JSON.stringify(value));}
    function rail(id){return rails.find(r=>r.id===id)??null;}
    function tool(id){return tools.find(t=>t.id===id)??null;}
    function defaultPlacements(){return {"upper-1":["artboard","selection","perspective","layer","settings","pen","view","help"],"upper-2":[],"left-outer":[],"left-inner":[],"right-inner":[],"right-outer":[]};}
    function defaultVisibility(){const result={};for(const r of rails)result[r.id]=true;return result;}
    function defaultExtents(){const result={};for(const r of rails)result[r.id]=r.initial;return result;}
    function visibleRail(id){return !!rail(id)&&visibility[id]===true;}
    function extent(id){return rail(id)?extents[id]:0;}
    function toolsFor(id){return rail(id)?placements[id]:[];}
    function location(id){for(const r of rails)if(toolsFor(r.id).includes(id))return r.id;return "";}
    function setRailVisible(id,on){if(!rail(id)||typeof on!=="boolean")return false;const next=copy(visibility);next[id]=on;visibility=next;return true;}
    function setExtent(id,value){const r=rail(id);if(!r||!Number.isInteger(value)||value<r.min||value>r.max)return false;const next=copy(extents);next[id]=value;extents=next;return true;}
    function moveTool(id,target,index){
        if(!tool(id)||target!==""&&!rail(target)||!Number.isInteger(index))return false;
        const next=copy(placements);
        for(const r of rails)next[r.id]=next[r.id].filter(value=>value!==id);
        if(target!==""){if(index<0||index>next[target].length)return false;next[target].splice(index,0,id);}
        else if(index!==0)return false;
        placements=next;return true;
    }
    function placeAtEnd(id,target){if(!rail(target))return false;return moveTool(id,target,toolsFor(target).filter(value=>value!==id).length);}
    function reorder(id,delta){const target=location(id);if(!target||![-1,1].includes(delta))return false;
        const list=toolsFor(target),next=list.indexOf(id)+delta;
        return next>=0&&next<list.length&&moveTool(id,target,next);}
    function showAll(){const next={};for(const r of rails)next[r.id]=true;visibility=next;}
    function reset(){toolRows=LayoutPolicy.defaultToolRows();placements=defaultPlacements();visibility=defaultVisibility();extents=defaultExtents();scrollbarModes={vertical:"always",horizontal:"always"};hideSingleTab=false;autoHideTabs=false;panePlacements=defaultPanePlacements();paneGroupMembers=[];paneGroupSelections={};paneVisibility=defaultPaneVisibility();paneWeights=defaultPaneWeights();paneExtents=defaultPaneExtents();paneModes={1:1,2:1,3:1,4:1,5:1,6:1,7:1,8:1};pane6ListScrollbarMode="overflow";boundaryLocks={};workspaceBackground={mode:"grid"};workspaceIssEnabled=false;snapRail=LayoutPolicy.defaultSnapRail();snapGrid=LayoutPolicy.defaultSnapGrid();snapCalibration=null;layoutResetRequested();}
}
