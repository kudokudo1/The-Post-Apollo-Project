.pragma library

// Versioned, bounded presentation data only. No asset IO, GPU shader source,
// material physics, persistence or application authority.
var patterns=Object.freeze(["grain","fibers","waves","cells","speckles","scratches"]);
var maxLayers=4;
var version=2;
var presets=Object.freeze([
    {id:"plastic",label:"Original Plastic"},
    {id:"fur",label:"Fur"},
    {id:"sand",label:"Sand"},
    {id:"metal",label:"Brushed Metal"},
    {id:"water",label:"Water Ripples"},
    {id:"honeycomb",label:"Honeycomb"}
]);
var limits=Object.freeze({density:[0,1000],strength:[0,1000],mottle:[0,1000],
    angle:[0,359],opacity:[0,1000],scale:[25,300],bend:[0,1000],
    seed:[0,9999],tintHue:[0,359],tintStrength:[0,1000]});
function hasKeys(data,keys) {
    if(!data||typeof data!=="object"||Array.isArray(data))return false;
    return Object.keys(data).sort().join(",")===keys.slice().sort().join(",");
}
function integer(value,min,max) { return Number.isInteger(value)&&value>=min&&value<=max; }
function directional(pattern) { return ["fibers","waves","scratches"].indexOf(pattern)>=0; }
function layer(id,pattern,density,strength,mottle,angle,opacity) {
    return {id:id,pattern:pattern,density:density,strength:strength,mottle:mottle,angle:angle,opacity:opacity,
        scale:100,bend:0,seed:0,tintHue:0,tintStrength:0};
}
function parameter(key,value) {
    return Object.prototype.hasOwnProperty.call(limits,key)&&integer(value,limits[key][0],limits[key][1]);
}
function normalize(recipe) {
    if(hasKeys(recipe,["density","strength","mottle"]))
        recipe={version:2,layers:[layer("layer-1","grain",recipe.density,recipe.strength,recipe.mottle,0,1000)]};
    if(!hasKeys(recipe,["version","layers"])||[1,2].indexOf(recipe.version)<0||!Array.isArray(recipe.layers)
            ||recipe.layers.length<1||recipe.layers.length>maxLayers) return null;
    var ids=[],layers=[];
    var legacyKeys=["id","pattern","density","strength","mottle","angle","opacity"];
    for(var i=0;i<recipe.layers.length;i++) {
        var item=recipe.layers[i];
        if(!hasKeys(item,recipe.version===1?legacyKeys:["id","pattern"].concat(Object.keys(limits)))
                ||typeof item.id!=="string"||!/^layer-[1-9][0-9]{0,8}$/.test(item.id)||ids.indexOf(item.id)>=0
                ||patterns.indexOf(item.pattern)<0) return null;
        var next=Object.assign({},layer(item.id,item.pattern,item.density,item.strength,item.mottle,item.angle,item.opacity),item);
        if(!Object.keys(limits).every(key=>parameter(key,next[key])))return null;
        ids.push(item.id); layers.push(next);
    }
    return {version:version,layers:layers};
}
function preset(id,original) {
    function shaped(id,pattern,density,strength,mottle,angle,opacity,scale,bend,seed,tintHue,tintStrength) {
        return Object.assign(layer(id,pattern,density,strength,mottle,angle,opacity),
            {scale:scale,bend:bend,seed:seed,tintHue:tintHue,tintStrength:tintStrength});
    }
    var layers;
    if(id==="plastic")layers=[original];
    else if(id==="fur")layers=[
        shaped("layer-1","fibers",940,850,580,75,1000,145,520,41,32,440),
        shaped("layer-2","fibers",760,780,730,90,600,75,320,72,26,290)];
    else if(id==="sand")layers=[
        shaped("layer-1","speckles",900,850,950,0,1000,76,0,71,39,550),
        shaped("layer-2","speckles",920,650,750,0,600,43,0,12,28,420)];
    else if(id==="metal")layers=[
        shaped("layer-1","scratches",990,730,240,0,1000,240,0,13,204,90),
        shaped("layer-2","fibers",920,510,200,0,650,175,0,24,207,75)];
    else if(id==="water")layers=[
        shaped("layer-1","waves",760,850,580,15,1000,110,660,9,194,730),
        shaped("layer-2","waves",660,660,450,165,660,80,320,31,211,560)];
    else if(id==="honeycomb")layers=[
        shaped("layer-1","cells",690,1000,420,0,1000,120,0,5,37,850),
        shaped("layer-2","speckles",450,580,560,0,440,85,0,19,43,700)];
    else return null;
    return normalize({version:version,layers:layers});
}
