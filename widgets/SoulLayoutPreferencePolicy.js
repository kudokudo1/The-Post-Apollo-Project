// Versioned Soul WORKSPACE preferences only. No artwork, text, document,
// tool actions, hotkeys, or operating-system geometry in this schema.
var VERSION=1
var MAX_TEXT=16384
var rails=["upper-1","upper-2","left-outer","left-inner","right-inner","right-outer"]
var panes=["1","2","3","4","5","6"]
var tools=["settings","pen","view","help","artboard","workspace","show-all"]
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
    var match=/^split:([1-6]):([1-6])$/.exec(key)
    return !!match&&splitterBoundaryKey(Number(match[1]),Number(match[2]))===key
}
function locks(value){
    if(!value||typeof value!=="object"||Array.isArray(value)||Object.keys(value).length>27)return null
    var result={}
    for(var key of Object.keys(value).sort()){
        if(!validBoundaryKey(key)||value[key]!==true)return null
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
function normalize(value){
    // Earlier v1 records predate lock flags. Absence means all unlocked.
    // Earlier v1 records also predate workspace backgrounds. Admit only
    // the two documented optional fields, with their own strict schemas.
    var variants=[keys];for(var optional of ["boundaryLocks","workspaceBackground","workspaceIssEnabled"])variants=variants.concat(variants.map(k=>k.concat([optional])))
    if(!value||value.version!==VERSION||!variants.some(k=>exact(value,k)))return null
    var workspaceIssEnabled=Object.prototype.hasOwnProperty.call(value,"workspaceIssEnabled")?value.workspaceIssEnabled:false
    if(typeof workspaceIssEnabled!=="boolean")return null
    var workspaceBackground=background(Object.prototype.hasOwnProperty.call(value,"workspaceBackground")?value.workspaceBackground:{mode:"grid"})
    if(!workspaceBackground)return null
    var boundaryLocks=locks(Object.prototype.hasOwnProperty.call(value,"boundaryLocks")?value.boundaryLocks:{})
    if(!boundaryLocks)return null
    // Old v1 layouts may contain the now-retired redundant close tool in any
    // rail. Validate the exact old inventory first (including uniqueness), then
    // remove ONLY that known obsolete ID. All other placements/order stay intact.
    var placements=ordered(value.placements,tools.concat(["back"]),false,false)
    if(placements)for(var rail of rails)placements[rail]=placements[rail].filter(id=>id!=="back")
    var visibility=map(value.visibility,rails,v=>typeof v==="boolean")
    var extents=map(value.extents,rails,(v,k)=>int(v,18,k.startsWith("upper-")?180:240))
    var panePlacements=ordered(value.panePlacements,panes,true,true)
    // An old default second row carrying only Back has no remaining purpose.
    // Preserve a deliberately populated or separately enabled user rail.
    if(placements&&visibility&&panePlacements&&value.placements["upper-2"].length===1
        &&value.placements["upper-2"][0]==="back"&&panePlacements["upper-2"].length===0)
        visibility["upper-2"]=false
    var paneVisibility=map(value.paneVisibility,panes,v=>typeof v==="boolean")
    var paneWeights=map(value.paneWeights,panes,v=>int(v,1,3000))
    var paneExtents=map(value.paneExtents,panes,v=>v===null||int(v,12,4096))
    var paneModes=map(value.paneModes,panes,(v,k)=>int(v,1,["1","2","6"].includes(k)?3:2))
    var scrollbarModes=map(value.scrollbarModes,["vertical","horizontal"],v=>["always","fade","off"].includes(v))
    if(!placements||!visibility||!extents||!panePlacements||!paneVisibility||!paneWeights||!paneExtents||!paneModes||!scrollbarModes)return null
    if(panes.reduce((sum,k)=>sum+paneWeights[k],0)!==3000)return null
    if(typeof value.hideSingleTab!=="boolean"||typeof value.autoHideTabs!=="boolean"||!["always","fade","overflow"].includes(value.pane6ListScrollbarMode))return null
    return {version:VERSION,placements:placements,visibility:visibility,extents:extents,panePlacements:panePlacements,paneVisibility:paneVisibility,paneWeights:paneWeights,paneExtents:paneExtents,paneModes:paneModes,scrollbarModes:scrollbarModes,hideSingleTab:value.hideSingleTab,autoHideTabs:value.autoHideTabs,pane6ListScrollbarMode:value.pane6ListScrollbarMode,boundaryLocks:boundaryLocks,workspaceBackground:workspaceBackground,workspaceIssEnabled:workspaceIssEnabled}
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
if(typeof module!=="undefined")module.exports={normalize,encode,decode,MAX_TEXT,background,railBoundaryKey,paneEndBoundaryKey,splitterBoundaryKey,validBoundaryKey}
