.pragma library

// Weather's Shared Sky V1 Celestial outline, not its digital plus
// or the separate UV solar core. The original path is documented in
// MODEL/contracts/weather-artwork-w1-design-register.md at radius 5
// and is used in Weather's shipped night stars artwork.
// M0 -5 Q.7 -.7 5 0 Q.7 .7 0 5 Q-.7 .7 -5 0 Q-.7 -.7 0 -5Z
function path(ctx,radius) {
    const inset = radius * (.7 / 5);
    ctx.beginPath();
    ctx.moveTo(0, -radius);
    ctx.quadraticCurveTo(inset, -inset, radius, 0);
    ctx.quadraticCurveTo(inset, inset, 0, radius);
    ctx.quadraticCurveTo(-inset, inset, -radius, 0);
    ctx.quadraticCurveTo(-inset, -inset, 0, -radius);
    ctx.closePath();
}
function fill(ctx, centerX, centerY, radius, ink, angle) {
    if (!(radius > 0)) return;
    ctx.save();
    ctx.translate(centerX, centerY);
    if (angle) ctx.rotate(angle);
    path(ctx,radius);
    ctx.fillStyle = ink;
    ctx.fill();
    ctx.restore();
}

function outline(ctx,centerX,centerY,radius,ink,strokeWidth){
    if(!(radius>0))return;
    ctx.save();ctx.translate(centerX,centerY);path(ctx,radius);
    ctx.strokeStyle=ink;ctx.lineWidth=strokeWidth;ctx.lineJoin="round";ctx.stroke();ctx.restore();
}
