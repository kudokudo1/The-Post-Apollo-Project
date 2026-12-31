// One bottom control strip shared by the two views of the same ink.
// Reserve a usable picker/slider body before admitting a compact strip.
function heightFor(available) {
    const height=Math.max(0,Math.min(24,Math.floor(available-14)));
    return height>=18?height:0;
}
function shapeCell(width,height,gap) {
    return height>0?Math.max(10,Math.min(height,(width-3*gap)/4)):0;
}
