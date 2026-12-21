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
