.pragma library
.import "CreationStationPickerIcons.js" as PickerIcons

// Pure display-color math for one shared HSV state. Coordinates are in a
// unit-radius field, y positive down; all mappings are geometry-only.
var shapes = Object.freeze(["square","circle","triangle","star"]);
var q = Math.SQRT1_2;
var k = Math.sqrt(3)/2;
// Weather's actual quadrant: top (0,-1), control (3/28,-4/28),
// right (1,0). Other quadrants reflect across axes (not diagonal axes).
// The quadratic is monotone in both coordinate magnitudes. Use its exact
// intersection with a ray for the radial bijection and with a horizontal
// line for raster HSV. Stable quadratic roots avoid cancellation at tips.
var starControlX=PickerIcons.solarCoreCommands[1][1]/PickerIcons.solarCoreRadius;
var starControlY=-PickerIcons.solarCoreCommands[1][2]/PickerIcons.solarCoreRadius;
var starAx=1-2*starControlX, starBx=2*starControlX;
var starAy=1-2*starControlY, starBy=2*(1-starControlY);
function starBoundary(t) {
    return {x:starAx*t*t+starBx*t,y:1-starBy*t+starAy*t*t};
}
function starRadius(x,y) {
    var d=Math.hypot(x,y);
    if(d===0||x===0||y===0)return 1;
    var nx=Math.abs(x)/d,ny=Math.abs(y)/d;
    var a=starAx*ny-starAy*nx,b=starBx*ny+starBy*nx;
    var t=2*nx/(b+Math.sqrt(Math.max(0,b*b+4*a*nx)));
    var p=starBoundary(clamp(t,0,1));
    return Math.hypot(p.x,p.y);
}
function starHalfWidth(y) {
    y=clamp(Math.abs(y),0,1);
    var c=1-y,t=2*c/(starBy+Math.sqrt(Math.max(0,starBy*starBy-4*starAy*c)));
    return starBoundary(clamp(t,0,1)).x;
}
function clamp(v,a,b) { return Math.max(a,Math.min(b,v)); }
function unit(v) { return clamp(v,0,1); }
function hueTurn(h) { return ((h % 1)+1)%1; }
function validHsv(h,s,v) { return Number.isFinite(h)&&Number.isFinite(s)&&Number.isFinite(v); }
function hueAt(x,y) { return hueTurn(Math.atan2(y,x)/(Math.PI*2)); }
function huePoint(h) { var a=hueTurn(h)*Math.PI*2; return {x:Math.cos(a),y:Math.sin(a)}; }
function rgb(h,s,v) {
    h=hueTurn(h)*6; s=unit(s); v=unit(v);
    var c=v*s, x=c*(1-Math.abs(h%2-1)), m=v-c;
    var triple=h<1?[c,x,0]:h<2?[x,c,0]:h<3?[0,c,x]:h<4?[0,x,c]:h<5?[x,0,c]:[c,0,x];
    return {r:triple[0]+m,g:triple[1]+m,b:triple[2]+m};
}
function hex(h,s,v) {
    if (!validHsv(h,s,v)) return null;
    var p=rgb(h,s,v);
    function byte(x) { return Math.round(unit(x)*255+1e-9).toString(16).padStart(2,"0").toUpperCase(); }
    return "#"+byte(p.r)+byte(p.g)+byte(p.b);
}
function fromHex(value, fallbackHue) {
    if (typeof value!=="string" || !/^#[0-9a-fA-F]{6}$/.test(value)) return null;
    var r=parseInt(value.slice(1,3),16)/255, g=parseInt(value.slice(3,5),16)/255, b=parseInt(value.slice(5,7),16)/255;
    var hi=Math.max(r,g,b), lo=Math.min(r,g,b), d=hi-lo, h=Number.isFinite(fallbackHue)?hueTurn(fallbackHue):0;
    if(d>0) h=hueTurn((hi===r?(g-b)/d:hi===g?(b-r)/d+2:(r-g)/d+4)/6);
    return {h:h,s:hi===0?0:d/hi,v:hi};
}
function pointFor(shape,s,v) {
    s=unit(s);v=unit(v);
    var x=2*s-1,y=1-2*v;
    if(shape==="square") return {x:x*q,y:y*q};
    if(shape==="circle"||shape==="star") {
        // Radial square-to-disk mapping; boundary and inverse are continuous.
        // Every SV pair has a position (unlike a hue/saturation disk).
        var d=Math.sqrt(x*x+y*y), m=Math.max(Math.abs(x),Math.abs(y));
        var radius=shape==="star"?starRadius(x,y):1;
        return d===0?{x:0,y:0}:{x:x*m/d*radius,y:y*m/d*radius};
    }
    if(shape==="triangle") {
        // Vertices: white (-k,-.5), hue (+k,-.5), black (0,1).
        // HSV is the barycentric mixture V*(1-S)*W + V*S*H + (1-V)*B.
        return {x:k*v*x,y:1-1.5*v};
    }
    return null;
}
function svAt(shape,x,y,clampDrag,blackS) {
    if(!Number.isFinite(x)||!Number.isFinite(y)) return null;
    var eps=1e-9;
    if(shape==="square") {
        if(!clampDrag&&(Math.abs(x)>q+eps||Math.abs(y)>q+eps)) return null;
        return {s:unit((x/q+1)/2),v:unit((1-y/q)/2)};
    }
    if(shape==="circle"||shape==="star") {
        var d=Math.sqrt(x*x+y*y), boundary=shape==="star"?starRadius(x,y):1;
        if(!clampDrag&&d>boundary+eps) return null;
        var m=Math.max(Math.abs(x),Math.abs(y)), r=Math.min(d/boundary,1);
        if(m===0) return {s:.5,v:.5};
        return {s:unit((x*r/m+1)/2),v:unit((1-y*r/m)/2)};
    }
    if(shape==="triangle") {
        if(!clampDrag&&(y<-.5-eps||y>1+eps)) return null;
        var v=unit((1-y)/1.5), half=k*v;
        if(!clampDrag&&Math.abs(x)>half+eps) return null;
        // At black, saturation is latent; preserve the user's last choice.
        return {s:half<eps?unit(Number.isFinite(blackS)?blackS:0):unit((x/half+1)/2),v:v};
    }
    return null;
}
