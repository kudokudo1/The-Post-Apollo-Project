// Data-only interaction state targets and directed transition timings.
// The source is a real presentation owner's state, not a timeline trigger.
function exact(value, keys) {
    return !!value && typeof value === "object" && !Array.isArray(value)
        && Object.keys(value).sort().join(",") === keys.slice().sort().join(",");
}
const states=["idle","hover","press"];
const edges=["hover-enter","hover-leave","press","release"];
const easings=["linear","in-quad","out-cubic","in-out-quad"];
function normalize(value) {
    if(!exact(value,["version","target","states","edges"])||value.version!==1
        ||!exact(value.target,["scope","id"])||value.target.scope!=="action-button"
        ||typeof value.target.id!=="string"||!/^[a-z][a-z0-9-]{0,47}$/.test(value.target.id)
        ||!exact(value.states,states)||!exact(value.edges,edges))return null;
    const outStates={},outEdges={};
    for(const id of states){
        const v=value.states[id];
        if(!exact(v,["color","opacity"])||typeof v.color!=="string"||!/^#[0-9a-fA-F]{6}$/.test(v.color)
            ||!Number.isFinite(v.opacity)||v.opacity<0||v.opacity>1)return null;
        outStates[id]=Object.freeze({color:v.color.toUpperCase(),opacity:v.opacity});
    }
    for(const id of edges){
        const v=value.edges[id];
        if(!exact(v,["durationMs","easing"])||!Number.isInteger(v.durationMs)||v.durationMs<0||v.durationMs>5000
            ||!easings.includes(v.easing))return null;
        outEdges[id]=Object.freeze({durationMs:v.durationMs,easing:v.easing});
    }
    return Object.freeze({version:1,target:Object.freeze({scope:value.target.scope,id:value.target.id}),
        states:Object.freeze(outStates),edges:Object.freeze(outEdges)});
}
function edge(from,to) {
    if(!states.includes(from)||!states.includes(to)||from===to)return "";
    if(to==="press")return "press";
    if(from==="press")return "release";
    return to==="hover"?"hover-enter":"hover-leave";
}
if(typeof module!=="undefined")module.exports={normalize,edge};
