.pragma library

// The owner supplies both its current drawable surface and actual output
// limits. Never use a different output's free space or move the deck itself.
function outwardLimit(outputLeft, surfaceLeft, width, outputWidth, pad, direction, budget) {
    if (![outputLeft,surfaceLeft,width,outputWidth,pad,direction,budget].every(Number.isFinite)
            || width <= 0 || outputWidth <= 0 || budget < 0 || pad < 0
            || (direction !== -1 && direction !== 1)) return 0;
    const available = direction < 0 ? Math.min(outputLeft - pad, surfaceLeft)
        : outputWidth - pad - outputLeft - width;
    return Math.max(0, Math.min(budget, Math.floor(available)));
}

// Local, two-dimensional coordinates: the first station stays fixed,
// positive y extends down and positive x extends right.
function frame(dx, dy) {
    if (![dx,dy].every(Number.isFinite) || dy < 0)
        return {length:0, angle:0, addedLength:0};
    const length = Math.hypot(dx,dy);
    return {length, angle:-Math.atan2(dx,dy)*180/Math.PI, addedLength:length-dy};
}

// Reserve two lever-inclusive seats even when only one instrument is open.
// The preferred width and center are preferences, not an admission gate.
function pairBedWidth(preferred, minimum, center, outputWidth, gap, padding, paintRatio, direct) {
    if (![preferred,minimum,outputWidth,gap,padding,paintRatio].every(Number.isFinite)
            || outputWidth <= 0 || paintRatio <= 0) return 1;
    const fitted = Math.floor((outputWidth - 2 * padding - gap) / (2 * paintRatio));
    return Math.max(1, Math.min(Math.max(1, preferred), fitted));
}
function pairCenter(preferred, outputWidth, gap, padding, paintedWidth) {
    const half = gap / 2 + paintedWidth + padding;
    return Math.max(half, Math.min(preferred, outputWidth - half));
}

// Conservative signed travel bounded by the actual native viewport and a
// neighboring physical lane. Existing requested offsets are never rewritten.
function verticalRoom(home,height,minTop,maxBottom,budget) {
    if (![home,height,minTop,maxBottom,budget].every(Number.isFinite)||height<=0||budget<0)
        return {minimum:0,maximum:0};
    return {minimum:-Math.max(0,Math.min(budget,Math.floor(home-minTop))),
        maximum:Math.max(0,Math.min(budget,Math.floor(maxBottom-home-height)))};
}
// Split the reserved inter-module corridor. Both grips may move toward one
// another without recursively depending on the other's live preview.
function sharedGap(upperTop,upperHeight,lowerTop,clearance) {
    if (![upperTop,upperHeight,lowerTop,clearance].every(Number.isFinite)) return 0;
    return Math.max(0,Math.floor((lowerTop-upperTop-upperHeight-clearance)/2));
}
// Small native input islands follow the actual rotated exposed metal strip.
// Exclude the buried seat at each end; never reserve the bounding square.
function exposedSegments(dock,module,thickness,horizontal,inset,count=8) {
    if (!dock||!module||!Number.isFinite(thickness)||thickness<=0) return [];
    let a=dock,b=module;
    if(horizontal&&a.x>b.x){a=module;b=dock;}
    const dx=b.x-a.x,dy=b.y-a.y,len=Math.hypot(dx,dy);
    if(!Number.isFinite(len)||len<=inset*2)return [];
    const ux=dx/len,uy=dy/len,nx=-uy,ny=ux;
    const off=horizontal?thickness/2:0,half=thickness/2;
    const result=[];
    for(let i=0;i<count;i++) {
        const lo=inset+(len-2*inset)*i/count,hi=inset+(len-2*inset)*(i+1)/count;
        const corners=[];
        for(const d of [lo,hi])for(const h of [off-half,off+half])corners.push({x:a.x+ux*d+nx*h,y:a.y+uy*d+ny*h});
        const left=Math.floor(Math.min(...corners.map(p=>p.x))),top=Math.floor(Math.min(...corners.map(p=>p.y)));
        const right=Math.ceil(Math.max(...corners.map(p=>p.x))),bottom=Math.ceil(Math.max(...corners.map(p=>p.y)));
        result.push({x:left,y:top,width:right-left,height:bottom-top});
    }
    return result;
}
