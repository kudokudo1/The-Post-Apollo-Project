.pragma library
.import "SoulRegionPolicy.js" as Region
.import "SoulSparseRegionPolicy.js" as Sparse
.import "SoulSelectionTransform.js" as Selection
function diff(before,after,w,h,x,y,bw,bh,selection){
    if(!Region.dimensions(w,h)||!Region.validBytes(before,w*h*4)||!Region.validBytes(after,w*h*4))return {ok:false,reason:"RASTER TILE INVALID"};
    var runs=[],cuts=[];
    function changed(i){if(before[i+3]===0&&after[i+3]===0)return false;for(var c=0;c<4;c++)if(before[i+c]!==after[i+c])return true;return false;}
    for(var row=0;row<h;row++){
        var start=-1,cutStart=-1;
        for(var col=0;col<=w;col++){var i=(row*w+col)*4,yes=col<w&&changed(i)&&(!selection.length||Sparse.contains(selection,col+x,row+y)),cut=yes&&before[i+3]>0;
            if(yes&&start<0)start=col;else if(!yes&&start>=0){if(runs.length>=Region.MAX_RUNS)return {ok:false,reason:"RASTER MASK LIMIT"};runs.push({x:start,y:row,w:col-start});start=-1;}
            if(cut&&cutStart<0)cutStart=col;else if(!cut&&cutStart>=0){if(cuts.length>=Region.MAX_RUNS)return {ok:false,reason:"RASTER CUT LIMIT"};cuts.push({x:cutStart+x,y:row+y,w:col-cutStart});cutStart=-1;}
        }
    }
    if(!runs.length)return {ok:true,marks:[]};
    var cropped=Selection.crop(after,w,h,runs);if(!cropped.ok)return cropped;
    var payload=cropped.payload;payload.x+=x;payload.y+=y;var enc=Selection.encodeRasterRuns(payload);if(!enc.ok)return enc;
    var marks=[];if(cuts.length)marks.push({kind:"raster-cut",width:bw,height:bh,runs:cuts});
    if(enc.runs.length)marks.push({kind:"raster-patch",x:enc.x,y:enc.y,width:enc.width,height:enc.height,runs:enc.runs.map(function(r){return [r.x,r.y,r.w,r.r,r.g,r.b,r.a]})});
    return {ok:true,marks:marks};
}
