.pragma library

// Versioned, bounded presentation data only. No asset IO, GPU shader source,
// material physics, persistence or application authority.
var legacyPatterns=Object.freeze(["grain","fibers","waves","cells","speckles","scratches"]);
var patterns=Object.freeze(legacyPatterns.concat(["drips","wood","rubber","aluminum","leather","paper","plastic-purple","plastic-black","caustics","paint","leopard","zebra","tiger","cow","copper"]));
var paintSheens=Object.freeze([{label:"Flat",value:0},{label:"Matte",value:95},{label:"Eggshell",value:250},
    {label:"Satin",value:450},{label:"Semi-Gloss",value:720},{label:"Gloss",value:1000}]);
var maxLayers=4;
var version=2;
var paletteRoles=["red","orange","yellow","green","omnitrix","cyan","blue","magenta","rose","purple","white","black","dark"];
function supportsPaletteTint(pattern){return ["aluminum","plastic-purple","plastic-black","paint"].includes(pattern);}
function isRole(id){return paletteRoles.includes(id);}
function validPaletteTint(t){
    return hasKeys(t,["mode","swatchId","color","brightness","variation"])&&["fixed","linked"].includes(t.mode)
        &&typeof t.swatchId==="string"&&/^[a-z][a-z0-9-]{0,63}$/.test(t.swatchId)
        &&(t.mode!=="linked"||isRole(t.swatchId))&&typeof t.color==="string"&&/^#[0-9A-F]{6}$/.test(t.color)
        &&integer(t.brightness,-70,70)&&integer(t.variation,0,40);
}
function fromLayers(layers){return normalize({version:layers.some(l=>l.paletteTint)?3:2,layers:layers});}
function paletteColor(palette,id) {
    if(!palette)return null;
    const value=typeof palette.colorFor==="function"?(palette.swatchNames.includes(id)?palette.colorFor(id):null):palette[id];
    const color=value===undefined||value===null?"":String(value).toUpperCase();
    return /^#[0-9A-F]{6}$/.test(color)?color:null;
}
function resolve(recipe,palette){
    const result=normalize(recipe);if(!result||!palette)return result;
    return fromLayers(result.layers.map(l=>{
        const t=l.paletteTint;if(!t||t.mode!=="linked")return l;
        const color=paletteColor(palette,t.swatchId);
        return color?Object.assign({},l,{paletteTint:Object.assign({},t,{color:color})}):l;
    }));
}
var presets=Object.freeze([
    {id:"plastic",label:"Original Plastic",source:"POST APOLLO / CRT PlasticGrain",kind:"source"},
    {id:"fur",label:"Fur",source:"Procedural curved fibers",kind:"generator"},
    {id:"sand",label:"Sand",source:"Procedural mineral speckles",kind:"generator"},
    {id:"metal",label:"Brushed Metal",source:"Procedural scratch and fiber blend",kind:"generator"},
    {id:"water",label:"Water Ripples",source:"Continuous directional liquid waves",kind:"generator"},
    {id:"shallow-water",label:"Shallow Water",source:"Procedural curved caustic light network",kind:"generator"},
    {id:"paint",label:"Paint",source:"Flat pigment and adjustable local sheen",kind:"generator"},
    {id:"leopard",label:"Leopard Print",source:"Organic broken rosettes and spots",kind:"generator"},
    {id:"zebra",label:"Zebra Print",source:"Irregular dark and light directional stripes",kind:"generator"},
    {id:"tiger",label:"Tiger Print",source:"Warm pigment and tapered stripes",kind:"generator"},
    {id:"cow",label:"Cow Print",source:"Large irregular contrasting patches",kind:"generator"},
    {id:"honeycomb",label:"Honeycomb",source:"Procedural structural cells",kind:"generator"},
    {id:"viscous-drip",label:"Viscous Drip",source:"Continuous droplet and flow field",kind:"generator"},
    {id:"wood",label:"Wood Grain",source:"Procedural annual rings and knot",kind:"generator"},
    {id:"rubber",label:"Rubber",source:"Fine stipple and matte local light",kind:"generator"},
    {id:"aluminum",label:"PX-6 Aluminum",source:"POST APOLLO / PX-6 brushed cap material",kind:"source"},
    {id:"leather",label:"Leather",source:"Irregular pebble grain and creases",kind:"generator"},
    {id:"paper",label:"Paper",source:"Continuous warped folds and crinkle",kind:"generator"},
    {id:"apollo-purple-plastic",label:"Apollo Purple",source:"POST APOLLO / forestPlastic + PlasticGrain",kind:"source"},
    {id:"post-apollo-black-plastic",label:"Post Apollo Black",source:"POST APOLLO / forestPlastic + PlasticGrain",kind:"source"},
    {id:"copper",label:"Copper",source:"Original procedural / Minecraft-inspired copper patina",kind:"generator"}
]);
var limits=Object.freeze({density:[0,1000],strength:[0,1000],mottle:[0,1000],
    angle:[0,359],opacity:[0,1000],scale:[25,300],bend:[0,1000],
    seed:[0,9999],tintHue:[0,359],tintStrength:[0,1000]});
function hasKeys(data,keys) {
    if(!data||typeof data!=="object"||Array.isArray(data))return false;
    return Object.keys(data).sort().join(",")===keys.slice().sort().join(",");
}
function integer(value,min,max) { return Number.isInteger(value)&&value>=min&&value<=max; }
function directional(pattern) { return ["fibers","waves","scratches","drips","wood","aluminum","leather","paper","caustics","leopard","zebra","tiger","cow"].includes(pattern); }
function bendable(pattern) {return directional(pattern)&&pattern!=="aluminum";}
function isPlasticVariant(pattern) {return ["plastic-purple","plastic-black"].includes(pattern);}
function isGrainLike(pattern) {return pattern==="grain"||isPlasticVariant(pattern);}
function layer(id,pattern,density,strength,mottle,angle,opacity) {
    return {id:id,pattern:pattern,density:density,strength:strength,mottle:mottle,angle:angle,opacity:opacity,
        scale:100,bend:0,seed:0,tintHue:0,tintStrength:0};
}
function parameter(key,value) {
    if(key==="oxidation")return integer(value,0,1000);
    if(key==="pixelArt")return typeof value==="boolean";
    return Object.prototype.hasOwnProperty.call(limits,key)&&integer(value,limits[key][0],limits[key][1]);
}
function normalize(recipe) {
    if(hasKeys(recipe,["density","strength","mottle"]))
        recipe={version:2,layers:[layer("layer-1","grain",recipe.density,recipe.strength,recipe.mottle,0,1000)]};
    if(!hasKeys(recipe,["version","layers"])||[1,2,3].indexOf(recipe.version)<0||!Array.isArray(recipe.layers)
            ||recipe.layers.length<1||recipe.layers.length>maxLayers) return null;
    var ids=[],layers=[],tints=0;
    var legacyKeys=["id","pattern","density","strength","mottle","angle","opacity"];
    for(var i=0;i<recipe.layers.length;i++) {
        var item=recipe.layers[i];
        const hasTint=Object.prototype.hasOwnProperty.call(item||{},"paletteTint");
        if(hasTint&&(!supportsPaletteTint(item.pattern)||!validPaletteTint(item.paletteTint)||recipe.version!==3))return null;
        if(hasTint)tints++;
        if(!hasKeys(item,recipe.version===1?legacyKeys:["id","pattern"].concat(Object.keys(limits),item?.pattern==="copper"?["oxidation","pixelArt"]:[],hasTint?["paletteTint"]:[]))
                ||typeof item.id!=="string"||!/^layer-[1-9][0-9]{0,8}$/.test(item.id)||ids.indexOf(item.id)>=0
                ||patterns.indexOf(item.pattern)<0||(recipe.version===1&&!legacyPatterns.includes(item.pattern))) return null;
        var next=Object.assign({},layer(item.id,item.pattern,item.density,item.strength,item.mottle,item.angle,item.opacity),item);
        if(!Object.keys(limits).every(key=>parameter(key,next[key]))||(item.pattern==="copper"&&(!parameter("oxidation",item.oxidation)||!parameter("pixelArt",item.pixelArt))))return null;
        ids.push(item.id); layers.push(next);
    }
    if(recipe.version===3&&tints===0)return null;
    return {version:tints?3:version,layers:layers};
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
    else if(id==="copper")layers=[Object.assign(shaped("layer-1","copper",640,760,700,0,1000,100,0,37,27,0),{oxidation:0,pixelArt:false})];
    else if(id==="water")layers=[
        shaped("layer-1","waves",760,850,580,15,1000,110,660,9,194,730),
        shaped("layer-2","waves",660,660,450,165,660,80,320,31,211,560)];
    else if(id==="shallow-water")layers=[shaped("layer-1","caustics",670,950,720,20,1000,100,700,53,204,850)];
    else if(id==="paint")layers=[shaped("layer-1","paint",1000,700,450,0,1000,100,0,0,215,650)];
    else if(id==="leopard")layers=[shaped("layer-1","leopard",710,960,680,15,1000,105,500,73,34,180)];
    else if(id==="zebra")layers=[shaped("layer-1","zebra",700,980,700,25,1000,130,650,21,0,0)];
    else if(id==="tiger")layers=[shaped("layer-1","tiger",720,980,740,5,1000,115,620,59,33,220)];
    else if(id==="cow")layers=[shaped("layer-1","cow",640,980,650,12,1000,140,500,41,0,0)];
    else if(id==="honeycomb")layers=[
        shaped("layer-1","cells",690,1000,420,0,1000,120,0,5,37,850),
        shaped("layer-2","speckles",450,580,560,0,440,85,0,19,43,700)];
    else if(id==="viscous-drip")layers=[
        shaped("layer-1","drips",620,900,540,85,1000,130,500,21,36,850)];
    else if(id==="wood")layers=[
        shaped("layer-1","wood",710,790,620,0,1000,125,485,31,31,720)];
    else if(id==="rubber")layers=[
        shaped("layer-1","rubber",920,420,650,0,1000,110,0,43,0,0)];
    else if(id==="aluminum")layers=[
        shaped("layer-1","aluminum",1000,1000,0,0,1000,100,0,0,0,0)];
    else if(id==="leather")layers=[
        shaped("layer-1","leather",670,850,650,20,1000,120,520,73,26,670)];
    else if(id==="paper")layers=[
        shaped("layer-1","paper",600,740,590,35,1000,145,650,58,39,120)];
    else if(id==="apollo-purple-plastic")layers=[Object.assign({},original,{pattern:"plastic-purple"})];
    else if(id==="post-apollo-black-plastic")layers=[Object.assign({},original,{pattern:"plastic-black"})];
    else return null;
    return normalize({version:version,layers:layers});
}
