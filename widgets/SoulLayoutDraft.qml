import QtQuick

// Soul's one local session layout owner. No system bindings, executable
// definitions, external actions or global appearance writes are admitted.
QtObject {
    id:draft
    readonly property var rails:[
        {id:"upper-1",label:"TOP 1",horizontal:true,min:18,max:180,initial:26},
        {id:"upper-2",label:"TOP 2",horizontal:true,min:18,max:180,initial:22},
        {id:"left-outer",label:"LEFT OUTER",horizontal:false,min:18,max:240,initial:28},
        {id:"left-inner",label:"LEFT INNER",horizontal:false,min:18,max:240,initial:48},
        {id:"right-inner",label:"RIGHT INNER",horizontal:false,min:18,max:240,initial:48},
        {id:"right-outer",label:"RIGHT OUTER",horizontal:false,min:18,max:240,initial:28}
    ]
    readonly property var tools:[
        {id:"settings",label:"SETTINGS",short:"⚙",glyph:"⚙"},
        {id:"artboard",label:"ARTBOARDS",short:"□",glyph:"□"},
        {id:"back",label:"BACK",short:"BACK"},
        {id:"workspace",label:"WORKSPACE",short:"WK"},
        {id:"show-all",label:"SHOW RAILS",short:"ALL"}
    ]
    readonly property var panes:[1,2,3,4,5,6]
    readonly property var paneOneCounts:[1,8,4,8,2]
    property string paneOneActiveButton:""
    function validPaneButton(section,index){return Number.isInteger(section)&&Number.isInteger(index)&&section>=0&&section<paneOneCounts.length&&index>=0&&index<paneOneCounts[section];}
    function paneButtonOpen(section,index){return validPaneButton(section,index)&&paneOneActiveButton===section+":"+index;}
    function togglePaneButton(section,index){if(!validPaneButton(section,index))return false;const key=section+":"+index;paneOneActiveButton=paneOneActiveButton===key?"":key;return true;}
    property var panePlacements:defaultPanePlacements()
    property var paneVisibility:defaultPaneVisibility()
    property var paneWeights:defaultPaneWeights()
    function defaultPanePlacements(){return {"upper-1":[],"upper-2":[],"left-outer":[1],"left-inner":[2,3,4],"right-inner":[5,6],"right-outer":[]};}
    function defaultPaneVisibility(){const result={};for(const id of panes)result[id]=true;return result;}
    function defaultPaneWeights(){return {1:1000,2:500,3:250,4:250,5:250,6:750};}
    function validPane(id){return Number.isInteger(id)&&panes.includes(id);}
    function paneLocation(id){if(!validPane(id))return "";for(const r of rails)if(panePlacements[r.id].includes(id))return r.id;return "";}
    function paneVisible(id){return validPane(id)&&paneVisibility[id]===true;}
    function visiblePanes(railId){return rail(railId)?panePlacements[railId].filter(id=>paneVisible(id)):[];}
    function setPaneVisible(id,on){if(!validPane(id)||typeof on!=="boolean")return false;const next=copy(paneVisibility);next[id]=on;paneVisibility=next;return true;}
    function weight(id){return validPane(id)?paneWeights[id]:0;}
    function totalWeight(railId){return visiblePanes(railId).reduce((sum,id)=>sum+weight(id),0);}
    function movePane(id,target,index){
        if(!validPane(id)||!rail(target)||!Number.isInteger(index))return false;
        const next=copy(panePlacements);for(const r of rails)next[r.id]=next[r.id].filter(v=>v!==id);
        if(index<0||index>next[target].length)return false;
        next[target].splice(index,0,id);panePlacements=next;return true;
    }
    function placePane(id,target){return rail(target)&&movePane(id,target,panePlacements[target].filter(v=>v!==id).length);}
    function reorderPane(id,delta){const target=paneLocation(id);if(!target||![-1,1].includes(delta))return false;const list=panePlacements[target],next=list.indexOf(id)+delta;return next>=0&&next<list.length&&movePane(id,target,next);}
    function resizePanePair(railId,first,second,initialFirst,initialSecond,total,delta,length){
        const list=visiblePanes(railId),i=list.indexOf(first),pair=initialFirst+initialSecond;
        if(i<0||list[i+1]!==second||!Number.isFinite(delta)||!Number.isFinite(length)||length<=0
            ||!Number.isInteger(initialFirst)||!Number.isInteger(initialSecond)||initialFirst<1||initialSecond<1
            ||weight(first)+weight(second)!==pair||totalWeight(railId)!==total)return false;
        const minimum=Math.max(1,Math.min(Math.floor(pair/2),Math.round(12/length*total)));
        const value=Math.max(minimum,Math.min(pair-minimum,initialFirst+Math.round(delta/length*total)));
        const next=copy(paneWeights);next[first]=value;next[second]=pair-value;paneWeights=next;return true;
    }
    property var placements:defaultPlacements()
    property var visibility:defaultVisibility()
    property var extents:defaultExtents()
    property var scrollbarModes:({vertical:"always",horizontal:"always"})
    function scrollbarMode(axis){return scrollbarModes[axis]??"always";}
    function setScrollbarMode(axis,mode){if(!["vertical","horizontal"].includes(axis)||!["always","fade"].includes(mode))return false;const next=copy(scrollbarModes);next[axis]=mode;scrollbarModes=next;return true;}
    readonly property bool settingsToolReachable:!!location("settings")&&visibleRail(location("settings"))
    function copy(value){return JSON.parse(JSON.stringify(value));}
    function rail(id){return rails.find(r=>r.id===id)??null;}
    function tool(id){return tools.find(t=>t.id===id)??null;}
    function defaultPlacements(){return {"upper-1":["settings","artboard"],"upper-2":["back"],"left-outer":[],"left-inner":["workspace"],"right-inner":["show-all"],"right-outer":[]};}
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
    function showAll(){visibility=defaultVisibility();}
    function reset(){placements=defaultPlacements();visibility=defaultVisibility();extents=defaultExtents();scrollbarModes={vertical:"always",horizontal:"always"};panePlacements=defaultPanePlacements();paneVisibility=defaultPaneVisibility();paneWeights=defaultPaneWeights();}
}
