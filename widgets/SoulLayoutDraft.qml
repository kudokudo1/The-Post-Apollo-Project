import QtQuick

// Soul's one local session layout owner. No system bindings, executable
// definitions, external actions or global appearance writes are admitted.
QtObject {
    id:draft
    readonly property var rails:[
        {id:"upper-1",label:"TOP 1",horizontal:true,min:18,max:36,initial:26},
        {id:"upper-2",label:"TOP 2",horizontal:true,min:18,max:36,initial:22},
        {id:"left-outer",label:"LEFT OUTER",horizontal:false,min:22,max:38,initial:28},
        {id:"left-inner",label:"LEFT INNER",horizontal:false,min:44,max:76,initial:48},
        {id:"right-inner",label:"RIGHT INNER",horizontal:false,min:44,max:76,initial:48},
        {id:"right-outer",label:"RIGHT OUTER",horizontal:false,min:22,max:38,initial:28}
    ]
    readonly property var tools:[
        {id:"settings",label:"SETTINGS",short:"⚙",glyph:"⚙"},
        {id:"back",label:"BACK",short:"BACK"},
        {id:"workspace",label:"WORKSPACE",short:"WK"},
        {id:"show-all",label:"SHOW RAILS",short:"ALL"}
    ]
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
    function defaultPlacements(){return {"upper-1":["settings"],"upper-2":["back"],"left-outer":[],"left-inner":["workspace"],"right-inner":["show-all"],"right-outer":[]};}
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
    function reset(){placements=defaultPlacements();visibility=defaultVisibility();extents=defaultExtents();scrollbarModes={vertical:"always",horizontal:"always"};}
}
