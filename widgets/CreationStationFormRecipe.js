.pragma library
.import "CreationStationNegativeRecipe.js" as Negative
.import "CreationStationTextureRecipe.js" as Texture
.import "CreationStationCanvasFormatPolicy.js" as Format
.import "CreationStationVectorContourRecipe.js" as Vector

var shapeKeys=["id","logicalWidth","logicalHeight","centerX","centerY","cornerRadius","chamferCut","lastRadius","lastChamfer",
    "ellipse","polygonSides","lastPolygonSides","starPoints","lastStarPoints","starInner","starCurved",
    "appliedTexture","textureEnabled","positiveLayers","selectedPositiveId","negativeHoles","selectedNegativeId","format"];
var positiveKeys=["id","insetX","insetY","opacity","color","contour","radius","cut","sides","starPoints","starInner","starCurved"];
var negativeKeys=["id","kind","centerX","centerY","width","height","radius","cut","polygonSides","starPoints","starInner","starCurved"];
function copy(v){return JSON.parse(JSON.stringify(v));}
function keys(v,k){return v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).sort().join(",")===k.slice().sort().join(",");}
function range(v,lo,hi){return Number.isInteger(v)&&v>=lo&&v<=hi;}
function bool(v){return typeof v==="boolean";}
function hex(v){return typeof v==="string"&&/^#[0-9a-fA-F]{6}$/.test(v);}
function ident(v,prefix){return typeof v==="string"&&new RegExp("^"+prefix+"-[1-9][0-9]{0,8}$").test(v);}
function num(v){return Number(v.split("-").pop());}
function ordered(v){
    if(Array.isArray(v))return v.map(ordered);
    if(v!==null&&typeof v==="object"){
        const result={};for(const k of Object.keys(v).sort())result[k]=ordered(v[k]);return result;
    }
    return v;
}
function same(a,b){return JSON.stringify(ordered(a))===JSON.stringify(ordered(b));}
function ref(v){return keys(v,["domain","id","version","revision","sha256"])&&v.domain==="authoring-form"
    &&typeof v.id==="string"&&/^[a-z][a-z0-9-]{0,63}$/.test(v.id)
    &&v.version===1&&Number.isSafeInteger(v.revision)&&v.revision>0&&typeof v.sha256==="string"&&/^[0-9a-f]{64}$/.test(v.sha256);}
function canonicalShape(raw,first) {
    if(!raw || typeof raw!=="object")return null;
    const s=copy(raw);
    if(!Object.prototype.hasOwnProperty.call(s,"format"))s.format=null;
    const imported=Object.prototype.hasOwnProperty.call(s,"vectorContour");
    if(!keys(s,imported?shapeKeys.concat(["vectorContour"]):shapeKeys)||(first?s.id!=="base":!ident(s.id,"shape"))
        ||!range(s.logicalWidth,80,640)||!range(s.logicalHeight,60,420)||!range(s.centerX,-960,960)
        ||!range(s.centerY,-630,630))return null;
    const cap=Math.floor(Math.min(s.logicalWidth,s.logicalHeight)/2);
    if(!["cornerRadius","chamferCut","lastRadius","lastChamfer"].every(k=>range(s[k],0,cap))
        ||!bool(s.ellipse)||!(s.polygonSides===0||range(s.polygonSides,3,64))||!range(s.lastPolygonSides,3,64)
        ||!(s.starPoints===0||range(s.starPoints,3,32))||!range(s.lastStarPoints,3,32)||!range(s.starInner,100,950)
        ||!bool(s.starCurved)||["ellipse","polygonSides","starPoints","cornerRadius","chamferCut"].filter(k=>s[k]).length>1
        ||!bool(s.textureEnabled)||(s.textureEnabled&&s.appliedTexture===null))return null;
    if(s.appliedTexture!==null&&!same(Texture.normalize(s.appliedTexture),s.appliedTexture))return null;
    if(!Array.isArray(s.positiveLayers)||s.positiveLayers.length>6||!Array.isArray(s.negativeHoles)||s.negativeHoles.length>8)return null;
    if(imported&&(!Vector.valid(s.vectorContour)||[s.ellipse,s.polygonSides,s.starPoints,s.cornerRadius,s.chamferCut].some(Boolean)
        ||s.appliedTexture!==null||s.textureEnabled||s.positiveLayers.length||s.negativeHoles.length||s.format!==null))return null;
    for(const l of s.positiveLayers){
        const positioned=Object.prototype.hasOwnProperty.call(l,"centerX")||Object.prototype.hasOwnProperty.call(l,"centerY");
        const posKeys=positioned?positiveKeys.concat(["centerX","centerY"]):positiveKeys;
        const extended=keys(l,posKeys.concat(["appliedTexture","textureEnabled"]));
        if((!keys(l,posKeys)&&!extended)||(positioned&&(!range(l.centerX,0,1000)||!range(l.centerY,0,1000)))||!ident(l.id,"positive")||!range(l.insetX,0,450)
        ||!range(l.insetY,0,450)||!range(l.opacity,0,1000)||!hex(l.color)
        ||!["inherit","radius","chamfer","ellipse","polygon","star"].includes(l.contour)||!range(l.radius,0,500)
        ||!range(l.cut,0,500)||!range(l.sides,3,64)||!range(l.starPoints,3,32)||!range(l.starInner,100,950)||!bool(l.starCurved))return null;
        if(extended&&(!bool(l.textureEnabled)||l.appliedTexture===null||!same(Texture.normalize(l.appliedTexture),l.appliedTexture)))return null;
    }
    for(const l of s.negativeHoles)if(!(keys(l,negativeKeys)||keys(l,negativeKeys.concat(["rotation"])))||!ident(l.id,"negative"))return null;
    const holes=Negative.normalize(s.negativeHoles);
    if(!holes||!same(holes,s.negativeHoles))return null;
    if(!["base"].concat(s.positiveLayers.map(l=>l.id)).includes(s.selectedPositiveId)
        ||!(holes.length?holes.map(l=>l.id):[""]).includes(s.selectedNegativeId))return null;
    if(s.format!==null&&!same(Format.normalize(s.format),s.format))return null;
    return s;
}
function canonical(a) {
    if(!keys(a,["shapes","selectedShapeId","nextShape","nextPositiveLayer","nextNegativeHole","ingredients"])
        ||!Array.isArray(a.shapes)||a.shapes.length<1||a.shapes.length>6
        ||!["nextShape","nextPositiveLayer","nextNegativeHole"].every(k=>range(a[k],1,1000000000))
        ||!Array.isArray(a.ingredients)||a.ingredients.length>16||!a.ingredients.every(ref)
        ||new Set(a.ingredients.map(r=>r.sha256)).size!==a.ingredients.length)return null;
    const shapes=a.shapes.map((s,i)=>canonicalShape(s,i===0));
    if(shapes.some(s=>!s)||shapes.reduce((n,s)=>n+(s.vectorContour?.commands?.length??0),0)>Vector.maxTotalCommands)return null;
    const ids=shapes.map(s=>s.id),pids=shapes.reduce((out,s)=>out.concat(s.positiveLayers.map(l=>l.id)),[]),nids=shapes.reduce((out,s)=>out.concat(s.negativeHoles.map(l=>l.id)),[]);
    if(!ids.includes(a.selectedShapeId)||new Set(ids).size!==ids.length||new Set(pids).size!==pids.length
        ||new Set(nids).size!==nids.length||a.nextShape<=Math.max(0,...ids.slice(1).map(num))
        ||a.nextPositiveLayer<=Math.max(0,...pids.map(num))||a.nextNegativeHole<=Math.max(0,...nids.map(num)))return null;
    return Object.assign(copy(a),{shapes:shapes});
}
function document(a) {
    const normalized=canonical(a);
    return normalized?{kind:"hologram-canvas-form",version:1,id:"canvas-draft",revision:0,assembly:normalized}:null;
}
function admitted(entry) {
    const d=entry?.document;
    return entry?.kind==="form"&&ref(entry.ref)&&keys(d,["kind","version","id","revision","assembly"])
       &&d.kind==="hologram-canvas-form"&&d.version===entry.ref.version&&d.id===entry.ref.id&&d.revision===entry.ref.revision
       ? canonical(d.assembly):null;
}
function fingerprint(a) {
    if(!a)return "";
    const x=copy(a);delete x.selectedShapeId;
    for(const s of x.shapes){delete s.selectedPositiveId;delete s.selectedNegativeId;}
    return JSON.stringify(ordered(x));
}
function combine(current,entry) {
    const dst=canonical(current),src=admitted(entry);
    if(!dst||!src||dst.shapes.length+src.shapes.length>6)return null;
    const right=Math.max(...dst.shapes.map(s=>s.centerX+s.logicalWidth/2));
    const left=Math.min(...src.shapes.map(s=>s.centerX-s.logicalWidth/2));
    const dx=Math.ceil(right+24-left);
    if(!dst.ingredients.some(r=>r.sha256===entry.ref.sha256)){
        if(dst.ingredients.length>=16)return null;dst.ingredients.push(copy(entry.ref));
    }
    let first="";
    for(const source of src.shapes) {
        const s=copy(source);
        if(dst.nextShape>=1000000000||Math.abs(s.centerX+dx)>960)return null;
        s.id="shape-"+dst.nextShape++;s.centerX+=dx;if(!first)first=s.id;
        for(const l of s.positiveLayers){
            if(dst.nextPositiveLayer>=1000000000)return null;
            const previous=l.id;l.id="positive-"+dst.nextPositiveLayer++;
            if(s.selectedPositiveId===previous)s.selectedPositiveId=l.id;
        }
        for(const l of s.negativeHoles){
            if(dst.nextNegativeHole>=1000000000)return null;
            const previous=l.id;l.id="negative-"+dst.nextNegativeHole++;
            if(s.selectedNegativeId===previous)s.selectedNegativeId=l.id;
        }
        dst.shapes.push(s);
    }
    dst.selectedShapeId=first;
    return canonical(dst);
}
