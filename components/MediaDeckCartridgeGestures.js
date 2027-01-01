// Exact press/release semantics for the one physical cartridge connector.
// Each host alone decides which actual receipt is staged/recorded/retained.
function operation(button,buttons,allow) {
    if ((button===buttons.feed || button===buttons.feedAlternate) && allow.feed) return "feed";
    if (button===buttons.eject && allow.eject) return "eject";
    if (button===buttons.cycle && allow.cycle) return "cycle";
    return "";
}
function press(receipt,button,x,y,buttons,allow) {
    const action=operation(button,buttons,allow);
    return receipt && action ? {receipt,action,button,x,y} : null;
}
function exceedsDrag(press,x,y) {
    return !!press && Math.hypot(x-press.x,y-press.y)>6;
}
function release(pressed,receipt,button,buttons,allow,moved) {
    if (!pressed || moved || pressed.receipt!==receipt || pressed.button!==button)
        return "";
    const now=operation(button,buttons,allow);
    return now===pressed.action ? now : "";
}
function profile(height,depth,inset,up) {
    const pivot=5, railHeight=9;
    return {
        bedY: up ? railHeight-pivot-height : pivot,
        openingTop: up ? railHeight-inset-depth : inset,
        insideChassis: up ? railHeight-pivot : pivot
    };
}

// The outward-up home keeps only a small physical grip above its mouth.
// Width, height and custody remain the original media receipt.
function exposedDepth(height,limit) {
    if (!Number.isFinite(height) || !Number.isFinite(limit) || height<=0 || limit<=0) return 0;
    return Math.floor(Math.min(height*.2,64,limit));
}
function exposedBand(width,height,depth,round,index,count) {
    if (!(width>0 && height>0 && depth>0 && count>0 && index>=0 && index<count))
        return {x:0,y:0,width:0,height:0};
    const top=Math.floor(depth*index/count);
    const bottom=Math.floor(depth*(index+1)/count);
    // Use the inner edge of the exposed circular silhouette: the backing
    // surface never receives a full-diameter rectangular hit area.
    const yy=Math.min(height/2,top+.5);
    const half=round ? width/2*Math.sqrt(Math.max(0,1-(2*yy/height-1)**2)) : width/2;
    const left=Math.ceil(width/2-half), right=Math.floor(width/2+half);
    return {x:left,y:top,width:Math.max(0,right-left),height:Math.max(0,bottom-top)};
}
