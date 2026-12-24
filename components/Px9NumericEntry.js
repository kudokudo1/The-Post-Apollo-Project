// Intentionally contains no DVD chapter, time or transport semantics.
const keys=Object.freeze(["7","8","9","4","5","6","1","2","3","","0","C"]);
function press(text,key) {
    if (key==="C") return "";
    return /^[0-9]$/.test(key) && /^[0-9]{0,3}$/.test(text) && text.length<3 ? text+key : text;
}
function value(text) {
    return /^[0-9]{1,3}$/.test(text) && Number(text)>0 ? Number(text) : null;
}
// Geometry is driven by actual spindle center and projected media size.
function envelope(x, top, spindleX, discWidth, bottom) {
    const width=Math.min(86,Math.floor(spindleX-discWidth/2-x-6));
    const height=Math.min(154,Math.floor(bottom-top));
    return {width:Math.max(0,width),height:Math.max(0,height),fits:width>=54&&height>=126};
}

// Mount below the raised pickup. Compute the left tangent of the actual
// circles at the key rows, rather than reserving a whole disc-sized box.
function mountedLane(caseWidth, bottom, top, spindleX, spindleY, diameter, largerDiameter) {
    if (![caseWidth,bottom,top,spindleX,spindleY,diameter,largerDiameter].every(Number.isFinite)
            || diameter<=0) return {fits:false};
    const x=8, y=Math.ceil(top+3);
    const height=Math.min(126,Math.floor(bottom-y)), capHeight=(height-24)/4;
    if (height<62) return {fits:false};
    const keyTop=y+4, secondTop=keyTop+capHeight+2;
    function tangent(d, at) {
        const r=d/2, dy=Math.max(0,at-spindleY);
        return d>0 && dy<r ? spindleX-Math.sqrt(r*r-dy*dy) : caseWidth;
    }
    // The top-right cap (9) may meet a larger disc only in its top
    // corner. Its bottom 75%, the other two columns, and all of row 2+
    // stay free. A regular disc never reaches the keypad body.
    const regular=tangent(diameter,y)-1;
    const partial=tangent(largerDiameter,keyTop+capHeight*.25)-.25;
    const first=tangent(largerDiameter,keyTop);
    const lower=tangent(largerDiameter,secondTop)-1;
    // Width/height formulas match the compact cap grid.
    const fullRight=Math.min(regular,partial+4,lower+4,
        (first-x-2)*12/11+x+5,caseWidth-6);
    const originalWidth=Math.min(88,Math.floor(fullRight-x));
    const width=originalWidth+1.5;
    const gridWidth=(width-12)/3;
    const enterRatio=1.2+.4*Math.max(0,Math.min(1,(height-62)/64));
    const keySize=Math.min(gridWidth,(height-16)/(4+enterRatio));
    const rowBottom=4+(4+enterRatio)*keySize+8;
    // Preserve the keypad's original geometry; spend only spare lower space
    // on moving Enter by the width of two digit caps.
    const available=Math.floor(bottom-y);
    const enterDrop=Math.max(0,Math.min(2*keySize,available-rowBottom-4));
    return {x,y,width,height:Math.min(available,Math.max(height,Math.ceil(rowBottom+enterDrop+4))),
        gridHeight:height,enterDrop,fits:originalWidth>=41};
}

// Keep the physical disc ruler and all connectors untouched. At short sizes
// the existing row wins over the requested extra air.
function transportLift(caseHeight,keySize,mediaBottom,receiptHeight) {
    return Math.max(0,Math.min(keySize,caseHeight-4-keySize-mediaBottom-2-receiptHeight));
}

// Cue controls are independent passive hardware; they fit between the
// reserved media envelope and the transport/USB receipt, alongside Enter.
function cueLane(caseWidth, keypadRight, transportTop, mediaBottom, receiptHeight, digitSize) {
    const x=Math.max(8,keypadRight+4), gap=4;
    const y=Math.ceil(mediaBottom+4);
    const width=Math.max(0,caseWidth-8-x);
    const room=Math.floor(transportTop-receiptHeight-y-4);
    const size=Math.floor(Math.min(34,(width-4*gap)/5,room));
    return {x,y,width,size,gap,fits:size>=Math.max(22,digitSize+2)};
}
