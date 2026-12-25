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
function originalMountedLane(caseWidth, bottom, top, spindleX, spindleY, diameter, largerDiameter) {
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

// Widen the three-column bank toward the reference's 24% face span.
// Move down only enough for the larger disc to clear each usable cap. On
// short faces preserve the earlier proven lane rather than shrinking keys.
function mountedLane(caseWidth, bottom, top, spindleX, spindleY, diameter, largerDiameter) {
    const prior=originalMountedLane(caseWidth,bottom,top,spindleX,spindleY,diameter,largerDiameter);
    if (!prior.fits) return prior;
    const target=Math.min(88.5,Math.floor(caseWidth*.24+8)+.5);
    const x=prior.x, firstY=prior.y;
    const inside=(left,upper,right,lower,r)=>Math.hypot(
        spindleX-Math.max(left,Math.min(spindleX,right)),
        spindleY-Math.max(upper,Math.min(spindleY,lower)))<r;
    for(let width=target;width>prior.width+.01;width-=1) {
        const capWidth=(width-12)/3;
        for(let y=firstY;y<=firstY+38;y++) {
            const available=Math.floor(bottom-y);
            const gridHeight=Math.min(150,available,Math.ceil(16+5.6*capWidth));
            if(gridHeight<62)continue;
            const enterRatio=1.2+.4*Math.max(0,Math.min(1,(gridHeight-62)/64));
            const key=Math.min(capWidth,(gridHeight-16)/(4+enterRatio));
            if(key<capWidth-.03)continue;
            const rowBottom=4+(4+enterRatio)*key+8;
            const enterDrop=Math.max(0,Math.min(2*key,available-rowBottom-4));
            // Keep the earlier two-key gap where it was already possible.
            if(enterDrop+.5<prior.enterDrop)continue;
            const height=Math.min(available,Math.max(gridHeight,Math.ceil(rowBottom+enterDrop+4)));
            if(inside(x,y,x+width,y+height,diameter/2))continue;
            let clear=true;
            const scale=key/18;
            for(let n=0;n<12;n++){
                const sx=x+4+(n%3)*(capWidth+2)+(capWidth-key)/2;
                const sy=y+4+Math.floor(n/3)*(key+2);
                // Same exposed M-cap face as the existing artwork. Only the
                // 9's outer corner may be occluded by the oversized disc.
                if(n===2 ? (inside(sx+9*scale,sy+9*scale,sx+9*scale,sy+9*scale,largerDiameter/2)
                   || inside(sx+3*scale,sy+4.75*scale,sx+15*scale,sy+13*scale,largerDiameter/2))
                   : inside(sx+3*scale,sy+2*scale,sx+15*scale,sy+13*scale,largerDiameter/2)) {clear=false;break;}
            }
            if(clear) return {x,y,width,height,gridHeight,enterDrop,fits:true};
        }
    }
    return prior;
}

// The real readout sits under the maximum admitted disc envelope; the small
// reference level pocket is separate and never overlaps a transport or cue.
function readoutLane(caseWidth,keypadRight,transportTop,mediaBottom,receiptHeight,digitSize=0) {
    const x=Math.max(8,keypadRight+4), y=Math.ceil(mediaBottom+4);
    const width=Math.max(0,caseWidth-8-x);
    const room=Math.floor(transportTop-receiptHeight-y-4);
    // Do not erase a previously fitting cue bank on a compact face. If
    // both cannot fit, retain the existing compact header and cue hardware.
    const minimumCue=Math.max(22,digitSize+2);
    const oldCue=Math.floor(Math.min(34,(width-16)/5,room));
    const height=Math.min(28,oldCue>=minimumCue ? room-Math.ceil(minimumCue)-4 : room);
    const secondaryWidth=width>=145&&height>=20 ? Math.round(Math.min(58,width*.28)) : 0;
    const gap=secondaryWidth?5:0;
    return {x,y,width,height,secondaryWidth,mainWidth:width-secondaryWidth-gap,gap,
        fits:width>=70&&height>=14};
}

// Keep the physical disc ruler and all connectors untouched. At short sizes
// the existing row wins over the requested extra air.
function transportLift(caseHeight,keySize,mediaBottom,receiptHeight) {
    return Math.max(0,Math.min(keySize,caseHeight-4-keySize-mediaBottom-2-receiptHeight));
}

// Cue controls are independent passive hardware; they fit between the
// reserved media envelope and the transport/USB receipt, alongside Enter.
function cueLane(caseWidth, keypadRight, transportTop, mediaBottom, receiptHeight, digitSize, readoutHeight=0, transportKeySize=0) {
    let x=Math.max(8,keypadRight+4), gap=4;
    const y=Math.ceil(mediaBottom+4)+readoutHeight;
    const width=Math.max(0,caseWidth-8-x);
    const room=Math.floor(transportTop-receiptHeight-y-4);
    let size=Math.floor(Math.min(34,(width-4*gap)/5,room));
    const minimum=Math.max(22,digitSize+2);
    // Last four cue/dial caps share the playback bank's four columns.
    // Retain the prior safe layout if a compact chassis cannot align them.
    const aligned=transportKeySize>=minimum && transportKeySize<=size;
    if (aligned) {
        size=transportKeySize;
        x=caseWidth-8-5*size-4*gap;
    }
    return {x,y,width,size,gap,aligned,fits:size>=minimum};
}


// Small passive L/R window beneath the right disc tangent, never within
// the largest admitted circle or the existing readout bank.
function stereoLane(caseWidth,readoutTop,spindleX,spindleY,diameter) {
    const width=18,x=caseWidth-8-width,r=diameter/2;
    if (![caseWidth,readoutTop,spindleX,spindleY,diameter].every(Number.isFinite)
            || x<spindleX || r<=0) return {x,width,y:0,height:0,fits:false};
    const dx=x-spindleX;
    const bottom=spindleY+Math.sqrt(Math.max(0,r*r-dx*dx));
    const y=Math.ceil(bottom+3);
    const height=Math.min(29,Math.floor(readoutTop-y-3));
    return {x,y,width,height,fits:height>=16};
}
