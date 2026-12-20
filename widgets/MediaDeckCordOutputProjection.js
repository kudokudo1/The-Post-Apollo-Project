.pragma library
function frame(source,destination) {
    if (!source || !destination || source === destination) return null;
    for (const output of [source,destination]) {
        if (![output.x,output.y,output.width,output.height].every(Number.isFinite)
            || !(output.width > 0 && output.height > 0)) return null;
    }
    const x = destination.x-source.x, y=destination.y-source.y;
    if (x < source.width && x+destination.width > 0
        && y < source.height && y+destination.height > 0) return null;
    return {x,y,width:destination.width,height:destination.height};
}
function pointAt(point,frame) {
    return {x:point.x-frame.x,y:point.y-frame.y};
}
function clipped(bounds,frame) {
    const x=Math.max(bounds.x,frame.x), y=Math.max(bounds.y,frame.y);
    const right=Math.min(bounds.x+bounds.width,frame.x+frame.width);
    const bottom=Math.min(bounds.y+bounds.height,frame.y+frame.height);
    return {x,y,width:Math.max(0,right-x),height:Math.max(0,bottom-y)};
}
