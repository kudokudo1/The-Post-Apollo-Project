// Versioned Soul WORKSPACE preferences only. No artwork, text, document,
// tool actions, hotkeys, or operating-system geometry in this schema.
var VERSION=6
var MAX_TEXT=16384
var MAX_PERSPECTIVE_POINTS=256
var MAX_SNAP_ANCHOR=1000000
var rails=["upper-1","upper-2","left-outer","left-inner","right-inner","right-outer"]
var legacyPanes=["1","2","3","4","5","6"]
var priorPanes=legacyPanes.concat(["7"])
var panes=priorPanes.concat(["8"])
var pane7Weight=200
var pane8Weight=160
var tools=["settings","pen","view","help","artboard","selection","perspective","layer"]
var keys=["version","placements","visibility","extents","panePlacements","paneVisibility","paneWeights","paneExtents","paneModes","scrollbarModes","hideSingleTab","autoHideTabs","pane6ListScrollbarMode"]
function exact(o,names){
    return !!o&&typeof o==="object"&&!Array.isArray(o)&&Object.keys(o).length===names.length&&names.every(k=>Object.prototype.hasOwnProperty.call(o,k))
}
function int(v,min,max){return Number.isInteger(v)&&v>=min&&v<=max}
function map(o,names,check){
    if(!exact(o,names))return null
    var out={}
    for(var k of names){if(!check(o[k],k))return null;out[k]=o[k]}
    return out
}
function ordered(o,allowed,required,numeric){
    if(!exact(o,rails))return null
    var seen=[],out={}
    for(var rail of rails){
        var items=o[rail]
        if(!Array.isArray(items)||items.length>allowed.length)return null
        out[rail]=[]
        for(var v of items){
            if((numeric?!Number.isInteger(v):typeof v!=="string")||!allowed.includes(String(v))||seen.includes(v))return null
            seen.push(v);out[rail].push(v)
        }
    }
    if(required&&seen.length!==allowed.length)return null
    return out
}
function railBoundaryKey(id){return rails.includes(id)?"rail:"+id:""}
function paneEndBoundaryKey(id){return Number.isInteger(id)&&panes.includes(String(id))?"end:"+id:""}
function splitterBoundaryKey(a,b){
    return paneEndBoundaryKey(a)&&paneEndBoundaryKey(b)&&a!==b?"split:"+Math.min(a,b)+":"+Math.max(a,b):""
}
function validBoundaryKey(key){
    if(typeof key!=="string")return false
    if(rails.some(r=>railBoundaryKey(r)===key)||panes.some(p=>paneEndBoundaryKey(Number(p))===key))return true
    var match=/^split:([1-8]):([1-8])$/.exec(key)
    return !!match&&splitterBoundaryKey(Number(match[1]),Number(match[2]))===key
}
function locks(value,inventory=panes){
    if(!value||typeof value!=="object"||Array.isArray(value)||Object.keys(value).length>6+inventory.length+inventory.length*(inventory.length-1)/2)return null
    var result={}
    for(var key of Object.keys(value).sort()){
        if(!validBoundaryKey(key)||key.split(":").slice(1).some(v=>/^\d+$/.test(v)&&!inventory.includes(v))||value[key]!==true)return null
        result[key]=true
    }
    return result
}
// Workspace-only background spec. A live CPU++ source is a reference
// (no coordinates copied). Fixed explicitly pins accepted coordinates/time.
function background(value){
    if(exact(value,["mode"])&&["grid","random"].includes(value.mode))return {mode:value.mode}
    if(exact(value,["mode","observer"])&&value.mode==="live"&&value.observer==="cpu")return {mode:"live",observer:"cpu"}
    if(!exact(value,["mode","observer","lat","lon","utc"])||value.mode!=="fixed"||value.observer!=="cpu"||
       !Number.isFinite(value.lat)||!Number.isFinite(value.lon)||Math.abs(value.lat)>90||Math.abs(value.lon)>180||
       typeof value.utc!=="string"||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/.test(value.utc))return null
    var d=new Date(value.utc+"Z")
    if(!Number.isFinite(d.getTime())||d.toISOString().slice(0,19)!==value.utc)return null
    return {mode:"fixed",observer:"cpu",lat:value.lat,lon:value.lon,utc:value.utc}
}
function groups(value,placements,inventory=panes){
    if(!Array.isArray(value)||value.length>Math.floor(inventory.length/2))return null;
    var used=[],out=[];
    for(var group of value){
        if(!exact(group,["members","active"])||!Array.isArray(group.members)||group.members.length<2||group.members.length>inventory.length||!group.members.includes(group.active))return null;
        if(group.members.some(id=>!Number.isInteger(id)||!inventory.includes(String(id))||used.includes(id))||new Set(group.members).size!==group.members.length)return null;
        var rail=rails.find(r=>placements[r].includes(group.members[0])),start=rail?placements[rail].indexOf(group.members[0]):-1;
        if(!rail||start<0||group.members.some((id,i)=>placements[rail][start+i]!==id))return null;
        used=used.concat(group.members);out.push({members:group.members.slice(),active:group.active});
    }
    return out;
}
function defaultSnapRail(){return {history:56,bank:210,dropdown:96,aa:123,stabilizer:126};}
function defaultPerspectiveRig(id=1){return {id,x:.5,y:.5,yaw:35,pitch:-25,roll:0,fov:55,distance:8,xy:true,xz:true,yz:false};}
function defaultPerspective3d(){return {activeId:1,nextId:2,rigs:[defaultPerspectiveRig()]};}
function perspective3d(value){
    if(!exact(value,["activeId","nextId","rigs"])||!int(value.nextId,2,1000000)||!Array.isArray(value.rigs)||value.rigs.length<1||value.rigs.length>8)return null;
    const ids=[];
    for(const r of value.rigs){
        if(!(exact(r,["id","x","y","yaw","pitch","roll","fov","distance","xy","xz","yz"])||exact(r,["id","x","y","yaw","pitch","roll","fov","distance","xy","xz","yz","panRight","panUp"])&&[r.panRight,r.panUp].every(v=>Number.isFinite(v)&&Math.abs(v)<=16))||!int(r.id,1,value.nextId-1)||ids.includes(r.id)||![r.x,r.y].every(v=>Number.isFinite(v)&&Math.abs(v)<=MAX_SNAP_ANCHOR)||!int(r.yaw,-180,180)||!int(r.pitch,-89,89)||!int(r.roll,-180,180)||!int(r.fov,20,120)||!int(r.distance,2,24)||![r.xy,r.xz,r.yz].every(v=>typeof v==="boolean")||!(r.xy||r.xz||r.yz))return null;
        ids.push(r.id);
    }
    if(!ids.includes(value.activeId))return null;
    return {activeId:value.activeId,nextId:value.nextId,rigs:value.rigs.map(r=>Object.assign({},r))};
}
function defaultSnapGrid(){return {mode:1,parallel:{angle:0,spacing:32},hash:{x:.5,y:.5,spacing:32},radial:{x:.5,y:.5,step:30},circle:{points:[[.5,.5],[.6,.5]]},arc:{points:[[.25,.5],[.5,.25],[.75,.5]]},perspective:{points:[[.1,.25],[.9,.25]]},room:{x:.5,y:.35},
    perspective3d:defaultPerspective3d(),vanish:{points:[[.15,.8],[.45,.3],[.85,.8],[.55,.3]]},perspectiveKind:"straight",curve4:{points:[[-.15,.5],[1.15,.5],[.5,-.15],[.5,1.15]]},curve5:{points:[[-.15,.5],[1.15,.5],[.5,-.15],[.5,1.15],[.5,.5]]}};}
function snapRail(value){
    if(exact(value,["history","bank","dropdown"]))value=Object.assign(defaultSnapRail(),value);
    return map(value,["history","bank","dropdown","aa","stabilizer"],(v,k)=>k==="history"?int(v,40,180):k==="bank"?int(v,88,420):k==="aa"?int(v,60,220):k==="stabilizer"?int(v,90,260):int(v,48,220));
}
function snapGrid(value,legacy=false){
    if(legacy&&exact(value,["mode","parallel","hash","radial"])){
        if(![1,2,3,4].includes(value.mode))return null;
        const d=defaultSnapGrid();value=Object.assign(d,value);
    }
    // v5/v6 previously held six independent guides. Add only the new
    // Room default; old perspective remains stable ID 8 with its own dots.
    if(exact(value,["mode","parallel","hash","radial","circle","arc","perspective"])){
        if(value.mode===9||value.mode===6||(value.mode===10||value.mode===11))return null;value=Object.assign(defaultSnapGrid(),value);
    }
    // Current v6 straight-only receipts preserve every authored guide;
    // add separately saved curve families without renumbering any mode.
    if(exact(value,["mode","parallel","hash","radial","circle","arc","perspective","room"])){
        if(value.mode===6||(value.mode===10||value.mode===11))return null;value=Object.assign(defaultSnapGrid(),value);
    }
    if(exact(value,["mode","parallel","hash","radial","circle","arc","perspective","room","perspectiveKind","curve4","curve5"])){
        // Stable ID6 was reserved, so a prior receipt cannot select it.
        if(value.mode===6||(value.mode===10||value.mode===11))return null;value=Object.assign(defaultSnapGrid(),value);
    }
    if(exact(value,["mode","parallel","hash","radial","circle","arc","perspective","room","perspectiveKind","curve4","curve5","vanish"])){
        if((value.mode===10||value.mode===11))return null;value=Object.assign(defaultSnapGrid(),value);
    }
    function points(v,allowed){return exact(v,["points"])&&Array.isArray(v.points)&&(typeof allowed==="number"?v.points.length>=1&&v.points.length<=allowed:allowed.includes(v.points.length))&&v.points.every(p=>Array.isArray(p)&&p.length===2&&p.every(x=>Number.isFinite(x)&&x>=-MAX_SNAP_ANCHOR&&x<=MAX_SNAP_ANCHOR))&&new Set(v.points.map(p=>p.join(","))).size===v.points.length;}
    function noncollinear(v){if(v.points.length!==3)return true;const [a,b,c]=v.points;return Math.abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))>1e-7;}

    function crossing(v,count){
        if(!points(v,[count]))return false;
        const [a,b,c,d]=v.points,u=[b[0]-a[0],b[1]-a[1]],q=[d[0]-c[0],d[1]-c[1]];
        return Math.abs(u[0]*q[1]-u[1]*q[0])>Math.max(1e-12,Math.hypot(...u)*Math.hypot(...q)*1e-9);
    }
    function vanish(v){
        if(!exact(v,["points"])||!Array.isArray(v.points)||v.points.length!==4||!v.points.every(p=>Array.isArray(p)&&p.length===2&&p.every(x=>Number.isFinite(x)&&Math.abs(x)<=MAX_SNAP_ANCHOR)))return false;
        const [a,b,c,d]=v.points,u=[b[0]-a[0],b[1]-a[1]],q=[d[0]-c[0],d[1]-c[1]];
        // Parallel/coincident reference lines are an intentional direction
        // calibration (vanishing point at infinity), not a malformed record.
        return Math.hypot(...u)>0&&Math.hypot(...q)>0;
    }
    const unit=v=>Number.isFinite(v)&&v>=-MAX_SNAP_ANCHOR&&v<=MAX_SNAP_ANCHOR,space=v=>int(v,4,512);
    if(!exact(value,["mode","parallel","hash","radial","circle","arc","perspective","room","perspectiveKind","curve4","curve5","vanish","perspective3d"])||![1,2,3,4,5,6,7,8,9,10,11].includes(value.mode)||
       !exact(value.parallel,["angle","spacing"])||!int(value.parallel.angle,0,179)||!space(value.parallel.spacing)||
       !exact(value.hash,["x","y","spacing"])||!unit(value.hash.x)||!unit(value.hash.y)||!space(value.hash.spacing)||
       !exact(value.radial,["x","y","step"])||!unit(value.radial.x)||!unit(value.radial.y)||![5,10,15,20,30,45,60,90].includes(value.radial.step)||!points(value.circle,[2])||!points(value.arc,[3])||!noncollinear(value.arc)||!points(value.perspective,MAX_PERSPECTIVE_POINTS)||!exact(value.room,["x","y"])||!unit(value.room.x)||!unit(value.room.y)||!["straight","four","five"].includes(value.perspectiveKind)||!perspective3d(value.perspective3d)||!vanish(value.vanish)||!crossing(value.curve4,4)||!crossing(value.curve5,5))return null;
    return {mode:value.mode,parallel:{angle:value.parallel.angle,spacing:value.parallel.spacing},hash:{x:value.hash.x,y:value.hash.y,spacing:value.hash.spacing},radial:{x:value.radial.x,y:value.radial.y,step:value.radial.step},circle:{points:value.circle.points.map(p=>p.slice())},arc:{points:value.arc.points.map(p=>p.slice())},perspective:{points:value.perspective.points.map(p=>p.slice())},room:{x:value.room.x,y:value.room.y},perspective3d:perspective3d(value.perspective3d),vanish:{points:value.vanish.points.map(p=>p.slice())},perspectiveKind:value.perspectiveKind,curve4:{points:value.curve4.points.map(p=>p.slice())},curve5:{points:value.curve5.points.map(p=>p.slice())}};
}
// Stable authored tool IDs; layout may move them but never invent or omit them.
function originalToolRows(){return [
    ["1:0","1:1","1:2","pixel","1:5","1:3","1:4","2:2","2:3","1:6"],
    ["3:0","3:8","2:4","2:0","2:1","1:7"],
    ["3:1","3:2","3:3","3:4","3:5","3:6","3:7"]
]}
// Freeze the first persisted inventory; future tools can extend the default
// and migrate this complete earlier inventory without rearranging user rows.
function defaultToolRows(){return originalToolRows();}
function flattenToolRows(rows){return rows.reduce((all,row)=>all.concat(row),[]);}
function migrateToolRows(value,defaults,prior){
    if(!Array.isArray(value)||value.length!==3||value.some(row=>!Array.isArray(row)))return null;
    const known=flattenToolRows(defaults),seen=flattenToolRows(value);
    if(new Set(seen).size!==seen.length||seen.some(id=>typeof id!=="string"||!known.includes(id)))return null;
    const complete=inventory=>seen.length===inventory.length&&inventory.every(id=>seen.includes(id));
    if(!complete(known)&&!prior.some(rows=>complete(flattenToolRows(rows))))return null;
    const result=value.map(row=>row.slice());
    // Insert newly introduced tools at their natural group near the previous
    // default neighbor, without moving any already-authored tool.
    defaults.forEach((row,group)=>row.forEach((id,index)=>{
        if(seen.includes(id))return;
        let at=0;
        for(let i=index-1;i>=0;i--){
            const previous=result[group].indexOf(row[i]);
            if(previous>=0){at=previous+1;break;}
        }
        result[group].splice(at,0,id);
    }));
    return result;
}
function toolRows(value){return migrateToolRows(value,defaultToolRows(),[originalToolRows()]);}
function moveTool(rows,id,group,index){
    rows=toolRows(rows);
    if(!rows||!Number.isInteger(group)||group<0||group>=3||!Number.isInteger(index)||index<0||index>rows[group].length||!flattenToolRows(rows).includes(id))return null;
    const oldGroup=rows.findIndex(row=>row.includes(id)),oldIndex=rows[oldGroup].indexOf(id);
    rows[oldGroup].splice(oldIndex,1);
    if(oldGroup===group&&oldIndex<index)index--;
    rows[group].splice(index,0,id);
    return rows;
}
function normalize(value){
    // Earlier v1 records predate lock flags. Absence means all unlocked.
    // Earlier v1 records also predate workspace backgrounds. Admit only
    // the two documented optional fields, with their own strict schemas.
    var variants=[keys];for(var optional of ["boundaryLocks","workspaceBackground","workspaceIssEnabled","toolRows"])variants=variants.concat(variants.map(k=>k.concat([optional])))
    if(!value||![1,2,3,4,5,VERSION].includes(value.version))return null;
    const expected=value.version>=4?variants.map(k=>k.concat(["paneGroups","snapRail","snapGrid"])):value.version===3?variants.map(k=>k.concat(["paneGroups"])):variants;
    if(!expected.some(k=>exact(value,k)))return null;
    const authoredTools=toolRows(Object.prototype.hasOwnProperty.call(value,"toolRows")?value.toolRows:defaultToolRows());if(!authoredTools)return null;
    var legacy=value.version===1, beforeEight=value.version<6, inventory=legacy?legacyPanes:beforeEight?priorPanes:panes
    var totalWeight=3000+(legacy?0:pane7Weight)+(beforeEight?0:pane8Weight)
    var workspaceIssEnabled=Object.prototype.hasOwnProperty.call(value,"workspaceIssEnabled")?value.workspaceIssEnabled:false
    if(typeof workspaceIssEnabled!=="boolean")return null
    var workspaceBackground=background(Object.prototype.hasOwnProperty.call(value,"workspaceBackground")?value.workspaceBackground:{mode:"grid"})
    if(!workspaceBackground)return null
    var boundaryLocks=locks(Object.prototype.hasOwnProperty.call(value,"boundaryLocks")?value.boundaryLocks:{},inventory)
    if(!boundaryLocks)return null
    // Exact known obsolete toolbar controls may appear in any saved rail.
    // Validate uniqueness against the full legacy inventory first; remove
    // only retired Back, Show Rails and WK, preserving user placement order.
    var retiredTools=["back","show-all","workspace"]
    var placements=ordered(value.placements,tools.concat(retiredTools),false,false)
    if(placements)for(var rail of rails)placements[rail]=placements[rail].filter(id=>!retiredTools.includes(id))
    var visibility=map(value.visibility,rails,v=>typeof v==="boolean")
    var extents=map(value.extents,rails,(v,k)=>int(v,18,k.startsWith("upper-")?180:240))
    var panePlacements=ordered(value.panePlacements,inventory,true,true)
    // An old default second row carrying only Back has no remaining purpose.
    // Preserve a deliberately populated or separately enabled user rail.
    if(value.version<4&&placements&&visibility&&panePlacements&&value.placements["upper-2"].length===1
        &&value.placements["upper-2"][0]==="back"&&panePlacements["upper-2"].length===0)
        visibility["upper-2"]=false
    var paneVisibility=map(value.paneVisibility,inventory,v=>typeof v==="boolean")
    var paneWeights=map(value.paneWeights,inventory,v=>int(v,1,totalWeight))
    var paneExtents=map(value.paneExtents,inventory,v=>v===null||int(v,12,4096))
    var paneModes=map(value.paneModes,inventory,(v,k)=>int(v,1,["7","8"].includes(k)?1:["1","2","6"].includes(k)?3:2))
    var scrollbarModes=map(value.scrollbarModes,["vertical","horizontal"],v=>["always","fade","off"].includes(v))
    if(!placements||!visibility||!extents||!panePlacements||!paneVisibility||!paneWeights||!paneExtents||!paneModes||!scrollbarModes)return null
    if(inventory.reduce((sum,k)=>sum+paneWeights[k],0)!==(totalWeight))return null
    if(legacy){
        // Preserve the exact legacy layout. Only an otherwise untouched
        // inner-left pane arrangement receives the new default visible pane.
        var left=panePlacements["left-inner"], unchanged=JSON.stringify(left)==="[2,3,4]" &&
            [2,3,4].every(k=>paneVisibility[k]&&paneExtents[k]===null) &&
            paneWeights[2]===500&&paneWeights[3]===250&&paneWeights[4]===250;
        var insertion=left.indexOf(3);
        if(insertion>=0)insertion++;else{insertion=left.indexOf(4);if(insertion<0)insertion=left.length;}
        left.splice(insertion,0,7);
        paneVisibility[7]=unchanged;paneWeights[7]=pane7Weight;paneExtents[7]=null;paneModes[7]=1;
    }
    var paneGroups=groups(value.version>=3?value.paneGroups:[],panePlacements,legacy?priorPanes:inventory);if(!paneGroups)return null;
    if(beforeEight){
        // Preserve every customized rail/group/weight/extent. Insert after P7
        // (or the complete group containing P7), hidden unless its entire
        // left-inner arrangement is untouched. No existing slot is rearranged.
        var previewRail=rails.find(r=>panePlacements[r].includes(7)), previewGroup=paneGroups.find(g=>g.members.includes(7));
        var list=panePlacements[previewRail], after=previewGroup?previewGroup.members[previewGroup.members.length-1]:7;
        var defaultLeft=previewRail==="left-inner"&&JSON.stringify(list)==="[2,3,7,4]"&&!paneGroups.some(g=>g.members.some(id=>list.includes(id)))&&[2,3,7,4].every(id=>paneVisibility[id]&&paneExtents[id]===null)&&paneWeights[2]===500&&paneWeights[3]===250&&paneWeights[7]===200&&paneWeights[4]===250;
        list.splice(list.indexOf(after)+1,0,8);
        paneVisibility[8]=defaultLeft;paneWeights[8]=pane8Weight;paneExtents[8]=null;paneModes[8]=1;
    }
    const railConfig=snapRail(value.version>=4?value.snapRail:defaultSnapRail()),grid=snapGrid(value.version>=4?value.snapGrid:defaultSnapGrid(),value.version===4);if(!railConfig||!grid)return null;
    // Old untouched hidden secondary rail now has a real purpose. Preserve
    // deliberately placed tools/panes, changed extents/locks and v4 visibility.
    if(value.version<4&&!visibility["upper-2"]&&!placements["upper-2"].length&&!panePlacements["upper-2"].length&&extents["upper-2"]===22&&!boundaryLocks["rail:upper-2"])visibility["upper-2"]=true;
    if(typeof value.hideSingleTab!=="boolean"||typeof value.autoHideTabs!=="boolean"||!["always","fade","overflow"].includes(value.pane6ListScrollbarMode))return null
    return {version:VERSION,toolRows:authoredTools,placements:placements,visibility:visibility,extents:extents,panePlacements:panePlacements,paneVisibility:paneVisibility,paneWeights:paneWeights,paneExtents:paneExtents,paneModes:paneModes,paneGroups:paneGroups,snapRail:railConfig,snapGrid:grid,scrollbarModes:scrollbarModes,hideSingleTab:value.hideSingleTab,autoHideTabs:value.autoHideTabs,pane6ListScrollbarMode:value.pane6ListScrollbarMode,boundaryLocks:boundaryLocks,workspaceBackground:workspaceBackground,workspaceIssEnabled:workspaceIssEnabled}
}
function encode(value){
    var normalized=normalize(value)
    if(!normalized)return null
    var text=JSON.stringify(normalized)+"\n"
    return text.length<=MAX_TEXT?text:null
}
function decode(text){
    if(typeof text!=="string"||text.length>MAX_TEXT||!text.trim())return null
    try{return normalize(JSON.parse(text))}catch(error){return null}
}
if(typeof module!=="undefined")module.exports={defaultToolRows,toolRows,moveTool,migrateToolRows,perspective3d,defaultPerspective3d,defaultPerspectiveRig,normalize,encode,decode,MAX_TEXT,MAX_PERSPECTIVE_POINTS,MAX_SNAP_ANCHOR,background,defaultSnapRail,defaultSnapGrid,snapRail,snapGrid,railBoundaryKey,paneEndBoundaryKey,splitterBoundaryKey,validBoundaryKey}
