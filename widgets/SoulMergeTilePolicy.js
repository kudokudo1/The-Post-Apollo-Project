.pragma library
.import "SoulRegionPolicy.js" as Region
.import "SoulSelectionTransform.js" as Selection
function encode(rgba,w,h,x,y){
    if(!Region.dimensions(w,h)||!Region.validBytes(rgba,w*h*4)||!Number.isInteger(x)||!Number.isInteger(y)||x<0||y<0||x+w>1000000||y+h>1000000)return {ok:false,reason:"MERGE TILE INVALID"};
    var runs=[];
    for(var row=0;row<h;row++){var start=-1;for(var col=0;col<=w;col++){
        var visible=col<w&&rgba[(row*w+col)*4+3]>0;
        if(visible&&start<0)start=col;
        if(!visible&&start>=0){if(runs.length>=Region.MAX_RUNS)return {ok:false,reason:"MERGE MASK LIMIT"};runs.push({x:start,y:row,w:col-start});start=-1;}
    }}
    if(!runs.length)return {ok:true,mark:null};
    var cropped=Selection.crop(rgba,w,h,runs);if(!cropped.ok)return cropped;
    var payload=cropped.payload;payload.x+=x;payload.y+=y;
    var encoded=Selection.encodeRasterRuns(payload);if(!encoded.ok)return encoded;
    var mark={kind:"raster-patch",x:encoded.x,y:encoded.y,width:encoded.width,height:encoded.height,runs:encoded.runs.map(function(r){return [r.x,r.y,r.w,r.r,r.g,r.b,r.a]})};
    if(JSON.stringify(mark).length>450000)return {ok:false,reason:"MERGE PATCH BYTE LIMIT"};
    return {ok:true,mark:mark};
}

// Convert color to coverage using the same inverse-luminance ink rule as the
// actual coverage brushes, multiplied by source alpha. Existing coverage is
// already an alpha channel; preserve it and only quantize for 1-bit.
function coveragePixels(rgba,w,h,sourceCoverage,binary){
    if(!Region.dimensions(w,h)||!Region.validBytes(rgba,w*h*4))return [];
    var out=new Uint8ClampedArray(rgba.length);
    for(var i=0;i<rgba.length;i+=4){
        var darkness=sourceCoverage?255:255-Math.round(.2126*rgba[i]+.7152*rgba[i+1]+.0722*rgba[i+2]);
        var a=Math.round(rgba[i+3]*darkness/255);
        out[i+3]=binary?(a>=128?255:0):a;
    }
    return Array.from(out);
}

// Straight RGBA over an explicit opaque paper, never the editor guide.
function flattenPixels(rgba,w,h,paper){
    if(!Region.dimensions(w,h)||!Region.validBytes(rgba,w*h*4)||!/^#[0-9A-Fa-f]{6}$/.test(paper))return [];
    var color=[parseInt(paper.slice(1,3),16),parseInt(paper.slice(3,5),16),parseInt(paper.slice(5,7),16)];
    var out=new Uint8ClampedArray(rgba.length);
    for(var i=0;i<rgba.length;i+=4){var a=rgba[i+3];for(var c=0;c<3;c++)out[i+c]=Math.round((rgba[i+c]*a+color[c]*(255-a))/255);out[i+3]=255;}
    return Array.from(out);
}
