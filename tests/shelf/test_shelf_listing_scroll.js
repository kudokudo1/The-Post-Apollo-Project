const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const shelf=fs.readFileSync("widgets/CredenzaExplorerLayout.qml","utf8");
const rail=fs.readFileSync("components/NeonScrollBar.qml","utf8");
const button=fs.readFileSync("components/ActionButton.qml","utf8");
function fn(source,name) {
    const n=source.indexOf("function "+name+"(");
    assert.notEqual(n,-1);
    const open=source.indexOf("{",n);
    let j=open, depth=0;
    do {const ch=source[j++]; if(ch==="{") depth++; if(ch==="}") depth--;} while(depth);
    return source.slice(n,j);
}
assert.match(button,/onWheel:\s*function\(wheelEvent\)\s*\{\s*actionButton\.wheel\(wheelEvent\)/);
assert.match(shelf,/delegate:\s*ActionButton[\s\S]+?onWheel:\s*event\s*=>\s*(?:\{[^\n]*;\s*)?listingRail\.handleWheel\(event\)/);
assert.match(shelf,/flickableDirection:\s*Flickable\.VerticalFlick/);
assert.match(shelf,/anchors\.rightMargin:\s*listingRail\.reservedExtent/);
assert.match(shelf,/NeonScrollBar\s*\{[\s\S]+?flickable: files[\s\S]+?accountForContentOrigin: true[\s\S]+?handleStyle: "star"[\s\S]+?keyboardEnabled: false/);
assert.match(shelf,/visible:\s*files\.visible && scrollable && height >= starHandleSize/);
for(const {origin,viewport,content} of [
    {origin:0,viewport:240,content:1100},  // compact list
    {origin:-54,viewport:470,content:1700}, // expanded/reflowed grid
    {origin:0,viewport:440,content:70} // short list
]){
    const max=Math.max(0,content-viewport);
    const c=vm.createContext({flickable:{contentY:origin}, contentStart:origin,contentEnd:origin+max,
        horizontal:false,scrollChaining:false, scrollable:max>1, interactive:true,wheelEnabled:true,
        useSystemScrollSensitivity:false,wheelStep:42,reverseWheelDirection:false,Qt:{ShiftModifier:1}});
    for(const name of ["clamp","moveBy","wheelDelta","handleWheel"]) vm.runInContext(fn(rail,name),c);
    const send=(pixels,angle)=>{const e={pixelDelta:{x:0,y:pixels},angleDelta:{x:0,y:angle},modifiers:0,accepted:true};c.handleWheel(e);return e.accepted;};
    assert.equal(send(0,-120),max>1);
    assert.equal(c.flickable.contentY,origin+Math.min(42,max));
    send(-17,-120);
    assert.equal(c.flickable.contentY,origin+Math.min(59,max));
    send(0,-12000);
    assert.equal(c.flickable.contentY,origin+max);
    send(0,12000);
    assert.equal(c.flickable.contentY,origin);
}
console.log("SHELF_LISTING_SCROLL_PASS");
