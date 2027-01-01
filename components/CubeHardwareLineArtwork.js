// Exact wire-only path source from assets/resize/cube-v14a.svg. Physical
// relief omits only its four translucent face paths. No other geometry.
const LINES=[{"d":"M8.617314 18.5 L20.774221 23.414387 M32 5 L34.734698 17.815964 M55.382686 18.5 L43.252183 29.481440 M55.382686 45.5 L41.176227 39.695468 M32 59 L27.215751 45.293891 M8.617314 45.5 L18.698265 33.628415 M32 32 L29.291707 35.079863","role":4},{"d":"M32 5 V18.912631","role":7},{"d":"M43.252183 29.481440 L41.176227 39.695468","role":7},{"d":"M41.176227 39.695468 L27.215751 45.293891","role":4},{"d":"M20.774221 23.414387 L18.698265 33.628415 L27.215751 45.293891 L29.291707 35.079863","role":7},{"d":"M20.774221 23.414387 L34.734698 17.815964 L43.252183 29.481440","role":4},{"d":"M20.774221 23.414387 L29.291707 35.079863","role":4},{"d":"M29.291707 35.079863 L43.252183 29.481440","role":4},{"d":"M8.617314 45.5 L8.617314 18.5 L32 5 L55.382686 18.5 M32 59 L8.617314 45.5 M8.617314 18.5 L32 32 L55.382686 18.5","role":7},{"d":"M55.382686 18.5 V45.5 L32 59","role":7},{"d":"M32 32 V59","role":7},{"d":"M5 -4.284444020226 L8 0 L5 4.284444020226","role":2,"transform":[8.617314,18.5,-150.0]},{"d":"M5 -4.284444020226 L8 0 L5 4.284444020226","role":2,"transform":[55.382686,18.5,-30.0]},{"d":"M5 -4.284444020226 L8 0 L5 4.284444020226","role":2,"transform":[32.0,59.0,90.0]}];
function paint(ctx,width,height,palette,strokeMultiplier=1) {
    const scale=Math.min(width,height)/76;
    if(scale<=0)return;
    ctx.save();ctx.translate((width-76*scale)/2,(height-76*scale)/2);
    ctx.scale(scale,scale);ctx.translate(6,3);
    ctx.lineCap="round";ctx.lineJoin="round";ctx.lineWidth=1.65*strokeMultiplier;
    for(const line of LINES) {
        ctx.save();
        if(line.transform) {ctx.translate(line.transform[0],line.transform[1]);ctx.rotate(line.transform[2]*Math.PI/180);}
        const tokens=line.d.match(/[MLV]|-?\d+(?:\.\d+)?/g);
        let x=0,y=0,op="";
        ctx.beginPath();
        for(let i=0;i<tokens.length;) {
            if(/[MLV]/.test(tokens[i]))op=tokens[i++];
            if(op==="V"){y=Number(tokens[i++]);ctx.lineTo(x,y);}
            else {
                x=Number(tokens[i++]);y=Number(tokens[i++]);
                if(op==="M"){ctx.moveTo(x,y);op="L";}else ctx.lineTo(x,y);
            }
        }
        const c=palette[line.role];
        ctx.strokeStyle="rgb("+c.map(v=>Math.round(v*255)).join(",")+")";
        ctx.stroke();ctx.restore();
    }
    ctx.restore();
}
