// Versioned Soul WORKSPACE preferences only. No artwork, text, document,
// tool actions, hotkeys, or operating-system geometry in this schema.
var VERSION=1
var MAX_TEXT=16384
var rails=["upper-1","upper-2","left-outer","left-inner","right-inner","right-outer"]
var panes=["1","2","3","4","5","6"]
var tools=["settings","help","artboard","back","workspace","show-all"]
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
function normalize(value){
    if(!exact(value,keys)||value.version!==VERSION)return null
    var placements=ordered(value.placements,tools,false,false)
    var visibility=map(value.visibility,rails,v=>typeof v==="boolean")
    var extents=map(value.extents,rails,(v,k)=>int(v,18,k.startsWith("upper-")?180:240))
    var panePlacements=ordered(value.panePlacements,panes,true,true)
    var paneVisibility=map(value.paneVisibility,panes,v=>typeof v==="boolean")
    var paneWeights=map(value.paneWeights,panes,v=>int(v,1,3000))
    var paneExtents=map(value.paneExtents,panes,v=>v===null||int(v,12,4096))
    var paneModes=map(value.paneModes,panes,(v,k)=>int(v,1,["1","2","6"].includes(k)?3:2))
    var scrollbarModes=map(value.scrollbarModes,["vertical","horizontal"],v=>["always","fade"].includes(v))
    if(!placements||!visibility||!extents||!panePlacements||!paneVisibility||!paneWeights||!paneExtents||!paneModes||!scrollbarModes)return null
    if(panes.reduce((sum,k)=>sum+paneWeights[k],0)!==3000)return null
    if(typeof value.hideSingleTab!=="boolean"||typeof value.autoHideTabs!=="boolean"||!["always","fade","overflow"].includes(value.pane6ListScrollbarMode))return null
    return {version:VERSION,placements:placements,visibility:visibility,extents:extents,panePlacements:panePlacements,paneVisibility:paneVisibility,paneWeights:paneWeights,paneExtents:paneExtents,paneModes:paneModes,scrollbarModes:scrollbarModes,hideSingleTab:value.hideSingleTab,autoHideTabs:value.autoHideTabs,pane6ListScrollbarMode:value.pane6ListScrollbarMode}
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
if(typeof module!=="undefined")module.exports={normalize,encode,decode,MAX_TEXT}
