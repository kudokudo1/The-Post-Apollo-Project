.pragma library

// Shared recessed wall from the original PX7 lens painter. The fixed
// lower well reuses this exact directional form while the glass is lifted.
function paintRecessWall(ctx,center,radius,view=1) {
    if(radius<5)return;
    const wall=Math.min(11,Math.max(5,radius*.085));
    ctx.save();
    ctx.beginPath();ctx.arc(center,center,radius,0,Math.PI*2);ctx.clip();
    const recess=ctx.createRadialGradient(center,center,Math.max(0,radius-wall*1.45),center,center,radius);
    recess.addColorStop(0,"transparent");
    recess.addColorStop(.50,Qt.rgba(.034,.018,.053,.13));
    recess.addColorStop(.84,Qt.rgba(.034,.018,.053,.62));
    recess.addColorStop(1,Qt.rgba(.025,.012,.04,.93));
    ctx.fillStyle=recess;ctx.fillRect(0,0,center*2,center*2);
    const innerWall=ctx.createLinearGradient(0,center-radius*view,0,center+radius*view);
    innerWall.addColorStop(0,Qt.rgba(.025,.014,.032,.89));
    innerWall.addColorStop(.36,Qt.rgba(.032,.017,.047,.54));
    innerWall.addColorStop(.68,Qt.rgba(.039,.025,.053,.16));
    innerWall.addColorStop(1,Qt.rgba(.31,.25,.35,.25));
    ctx.lineWidth=wall*.48;ctx.strokeStyle=innerWall;
    ctx.beginPath();ctx.arc(center,center,radius-wall*.41,0,Math.PI*2);ctx.stroke();
    const ledge=ctx.createLinearGradient(0,center-radius*view,0,center+radius*view);
    ledge.addColorStop(0,Qt.rgba(.045,.025,.075,.62));
    ledge.addColorStop(.58,Qt.rgba(.09,.07,.115,.19));
    ledge.addColorStop(1,Qt.rgba(.45,.38,.49,.41));
    ctx.lineWidth=.8;ctx.strokeStyle=ledge;
    ctx.beginPath();ctx.arc(center,center,radius-wall*.69,0,Math.PI*2);ctx.stroke();
    ctx.restore();
}

// A stroked annulus is unambiguous in the Qt Canvas renderer:
// its inner radius stays transparent, unlike compound full-circle arcs.
function paintRing(ctx,outer,inner,ink,x=0,y=0) {
    if(!(outer>inner && inner>=0))return false;
    ctx.save();
    ctx.beginPath();ctx.arc(x,y,(outer+inner)/2,0,Math.PI*2);
    ctx.lineWidth=outer-inner;ctx.strokeStyle=ink;ctx.stroke();
    ctx.restore();
    return true;
}

// A contact shadow is a thin lower rim, not another translucent disc
// covering its neighbor or the transparent spindle opening.
function paintContactLip(ctx,r) {
    if(r<=0)return;
    const shade=ctx.createLinearGradient(0,-r,0,r);
    shade.addColorStop(0,"transparent");
    shade.addColorStop(.55,Qt.rgba(.032,.015,.05,.11));
    shade.addColorStop(1,Qt.rgba(.032,.015,.05,.48));
    paintRing(ctx,r,Math.max(0,r-Math.max(1.8,r*.055)),shade,1,r*.07);
}

// A later disc covers at least this concentric inner radius of the
// earlier face even during the existing off-center browsing animation.
function guaranteedCover(x,y,later) {
    let cover=0;
    for(const above of later) if (Number.isFinite(above.radius) && above.radius>0)
        cover=Math.max(cover,above.radius-Math.hypot(above.x-x,above.y-y));
    return cover;
}

// One wash per exposed annulus; covered layers cannot keep dimming the
// common floor or bore. Rear contact shading stays at the physical rim.
function paintDiscWash(ctx,r,coveredRadius,boreRadius,brightness,rear) {
    const outer=Math.max(0,r-.5);
    const inner=Math.max(boreRadius,coveredRadius,rear ? r*.78 : 0);
    const amount=Math.max(0,Math.min(rear ? .19 : .12,brightness));
    paintRing(ctx,outer,inner,Qt.rgba(.032,.015,.05,amount));
}

function paintSpindle(ctx,center,r) {
    if(r<3)return;
    // Distinct metal bearing above the dark floor, same exact radius and
    // center as the existing spindle. Contact shadow falls outside the pin.
    const contact=ctx.createRadialGradient(center,center+.6,r*.94,center,center+.6,r*1.30);
    contact.addColorStop(0,Qt.rgba(.025,.012,.04,.52));
    contact.addColorStop(1,"transparent");
    ctx.beginPath();ctx.arc(center,center+.6,r*1.30,0,Math.PI*2);ctx.fillStyle=contact;ctx.fill();
    const pin=ctx.createLinearGradient(0,center-r,0,center+r);
    pin.addColorStop(0,"#b9adc6");
    pin.addColorStop(.29,"#938b9c");
    pin.addColorStop(.67,"#766581");
    pin.addColorStop(1,"#57475f");
    ctx.beginPath();ctx.arc(center,center,r,0,Math.PI*2);ctx.fillStyle=pin;ctx.fill();
    ctx.strokeStyle="#21172b";ctx.lineWidth=1.35;ctx.stroke();
    ctx.beginPath();ctx.arc(center,center,r-.85,Math.PI*1.05,Math.PI*1.85);
    ctx.strokeStyle="#c5b9d1";ctx.lineWidth=.8;ctx.stroke();
    ctx.beginPath();ctx.arc(center,center,r*.35,0,Math.PI*2);ctx.fillStyle="#160e20";ctx.fill();
    ctx.strokeStyle="#897c99";ctx.lineWidth=.65;ctx.stroke();
}
