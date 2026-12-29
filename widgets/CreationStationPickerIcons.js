.pragma library

// Square/circle/triangle retain the original integer-grid artwork. The star
// is the actual Weather UV solar core, without rays, from
// BUILD/assets/weather/w1-candidates/sun-uv-moderate.svg (also Hi-Fi Weather).
// One command list drives both the SVG glyph and Format Canvas decoration.
var solarCoreRadius=28;
var solarCoreCommands=Object.freeze([
    ["M",0,-28],["Q",3,-4,28,0],["Q",3,4,0,28],
    ["Q",-3,4,-28,0],["Q",-3,-4,0,-28],["Z"]
]);
var solarCorePath=solarCoreCommands.slice(0,-1).map(command=>command[0]+command.slice(1).join(" ")).join(" ")+"Z";
var solarGlyphTransform="translate(8 8) scale(0.21428571428571427)";
// Build the exact same solar path in any unit-radius field. The caller
// chooses fill, clip or stroke; no alternate star geometry.
function traceSolarStar(ctx,x,y,radius) {
    const scale=radius/solarCoreRadius;
    ctx.beginPath();
    for(const command of solarCoreCommands) {
        if(command[0]==="M")ctx.moveTo(x+scale*command[1],y+scale*command[2]);
        else if(command[0]==="Q")ctx.quadraticCurveTo(x+scale*command[1],y+scale*command[2],
            x+scale*command[3],y+scale*command[4]);
        else ctx.closePath();
    }
}
function fillSolarStar(ctx,x,y,radius,ink) {
    if(!(radius>0)) return;
    ctx.save();
    // Preserve the established Format Canvas transform contract; the HSV
    // field separately traces in final coordinates for its clip.
    ctx.translate(x,y);
    ctx.scale(radius/solarCoreRadius,radius/solarCoreRadius);
    traceSolarStar(ctx,0,0,solarCoreRadius);
    ctx.fillStyle=ink;
    ctx.fill();
    ctx.restore();
}
var paths = Object.freeze({
    square: "M2 2h12v1h-12zM2 3h1v1h-1zM13 3h1v1h-1zM2 4h1v1h-1zM13 4h1v1h-1zM2 5h1v1h-1zM13 5h1v1h-1zM2 6h1v1h-1zM13 6h1v1h-1zM2 7h1v1h-1zM13 7h1v1h-1zM2 8h1v1h-1zM13 8h1v1h-1zM2 9h1v1h-1zM13 9h1v1h-1zM2 10h1v1h-1zM13 10h1v1h-1zM2 11h1v1h-1zM13 11h1v1h-1zM2 12h1v1h-1zM13 12h1v1h-1zM2 13h12v1h-12z",
    circle: "M6 2h4v1h-4zM4 3h2v1h-2zM10 3h2v1h-2zM3 4h1v1h-1zM12 4h1v1h-1zM3 5h1v1h-1zM12 5h1v1h-1zM2 6h1v1h-1zM13 6h1v1h-1zM2 7h1v1h-1zM13 7h1v1h-1zM2 8h1v1h-1zM13 8h1v1h-1zM2 9h1v1h-1zM13 9h1v1h-1zM3 10h1v1h-1zM12 10h1v1h-1zM3 11h1v1h-1zM12 11h1v1h-1zM4 12h2v1h-2zM10 12h2v1h-2zM6 13h4v1h-4z",
    triangle: "M7 2h2v1h-2zM6 3h1v1h-1zM9 3h1v1h-1zM6 4h1v1h-1zM9 4h1v1h-1zM5 5h1v1h-1zM10 5h1v1h-1zM5 6h1v1h-1zM10 6h1v1h-1zM4 7h1v1h-1zM11 7h1v1h-1zM4 8h1v1h-1zM11 8h1v1h-1zM3 9h1v1h-1zM12 9h1v1h-1zM3 10h1v1h-1zM12 10h1v1h-1zM2 11h12v1h-12z",
    star: solarCorePath
});
function svg(shape, ink) {
    if (!Object.prototype.hasOwnProperty.call(paths,shape)) return "";
    const curved=shape==="star";
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" width="16" height="16" shape-rendering="'+(curved?"geometricPrecision":"crispEdges")+'"><path fill="'+ink+'"'+(curved?' transform="'+solarGlyphTransform+'"':"")+' d="'+paths[shape]+'"/></svg>';
}
