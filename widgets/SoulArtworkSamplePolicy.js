.pragma library
// A point query needs a small exact logical-pixel neighborhood, not a board-sized raster.
var pointExtent=64;
var fullRegionExtent=512;
function dimensions(w,h){return Number.isInteger(w)&&Number.isInteger(h)&&w>=1&&h>=1&&w<=1000000&&h<=1000000;}
function validTile(w,h,tile){
    return dimensions(w,h)&&!!tile&&[tile.x,tile.y,tile.width,tile.height].every(Number.isInteger)&&tile.x>=0&&tile.y>=0&&tile.width>=1&&tile.height>=1&&tile.width<=fullRegionExtent&&tile.height<=fullRegionExtent&&tile.x+tile.width<=w&&tile.y+tile.height<=h;
}
function pointTile(w,h,x,y){
    if(!dimensions(w,h)||!Number.isInteger(x)||!Number.isInteger(y)||x<0||y<0||x>=w||y>=h)return null;
    const width=Math.min(pointExtent,w),height=Math.min(pointExtent,h);
    const left=Math.max(0,Math.min(w-width,x-Math.floor(width/2))),top=Math.max(0,Math.min(h-height,y-Math.floor(height/2)));
    return {x:left,y:top,width:width,height:height,sampleX:x-left,sampleY:y-top};
}
function fullRegion(w,h){return dimensions(w,h)&&w<=fullRegionExtent&&h<=fullRegionExtent?{x:0,y:0,width:w,height:h}:null;}
function pixelIndex(tile,rgba,w,h){
    if(!tile||w!==tile.width||h!==tile.height||rgba?.length!==w*h*4||!Number.isInteger(tile.sampleX)||!Number.isInteger(tile.sampleY)||tile.sampleX<0||tile.sampleY<0||tile.sampleX>=w||tile.sampleY>=h)return -1;
    return (tile.sampleY*w+tile.sampleX)*4;
}
