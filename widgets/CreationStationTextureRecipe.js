.pragma library

// Versioned, bounded presentation data only. No asset IO, GPU shader source,
// material physics, persistence or application authority.
var patterns=Object.freeze(["grain","fibers","waves","cells","speckles","scratches"]);
var maxLayers=4;
function hasKeys(data,keys) {
    if(!data||typeof data!=="object"||Array.isArray(data))return false;
    return Object.keys(data).sort().join(",")===keys.slice().sort().join(",");
}
function integer(value,min,max) { return Number.isInteger(value)&&value>=min&&value<=max; }
function directional(pattern) { return ["fibers","waves","scratches"].indexOf(pattern)>=0; }
function layer(id,pattern,density,strength,mottle,angle,opacity) {
    return {id:id,pattern:pattern,density:density,strength:strength,mottle:mottle,angle:angle,opacity:opacity};
}
function normalize(recipe) {
    // Accept the already-published legacy Canvas grain snapshot exactly.
    if(hasKeys(recipe,["density","strength","mottle"]))
        recipe={version:1,layers:[layer("layer-1","grain",recipe.density,recipe.strength,recipe.mottle,0,1000)]};
    if(!hasKeys(recipe,["version","layers"])||recipe.version!==1||!Array.isArray(recipe.layers)
            ||recipe.layers.length<1||recipe.layers.length>maxLayers) return null;
    var ids=[],layers=[];
    for(var i=0;i<recipe.layers.length;i++) {
        var item=recipe.layers[i];
        if(!hasKeys(item,["id","pattern","density","strength","mottle","angle","opacity"])
                ||typeof item.id!=="string"||!/^layer-[1-9][0-9]{0,8}$/.test(item.id)||ids.indexOf(item.id)>=0
                ||patterns.indexOf(item.pattern)<0||!integer(item.density,0,1000)
                ||!integer(item.strength,0,1000)||!integer(item.mottle,0,1000)
                ||!integer(item.angle,0,359)||!integer(item.opacity,0,1000))return null;
        ids.push(item.id);
        layers.push(layer(item.id,item.pattern,item.density,item.strength,item.mottle,item.angle,item.opacity));
    }
    return {version:1,layers:layers};
}
