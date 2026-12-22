const assert=require("node:assert/strict"), fs=require("node:fs"), p=require("node:path"), vm=require("node:vm");
const qml=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckTypedCordRegistry.qml"),"utf8");
const proof=qml.match(/readonly property bool opticalHdmiLinked: \{([\s\S]+?)\n    \}/)[1];
const p9={socket:"optical:hdmi",head:"A"};
const bottom={socket:"tray:hdmi",head:"B"}, top={socket:"tray:hdmi-top",head:"B"};
const weather={socket:"weather:hdmi",head:"W"};
const ctx={hdmiCables:{}, activeHead:"", seats:{}, seated(key,kind,head) {
    const row=ctx.seats[key];
    return row?.kind===kind && row.head===head && row.visible!==false ? row : null;
}};
function place(first,last,rxRole="in") {
    ctx.hdmiCables={test:{first,last}};
    ctx.seats={[first.socket]:{kind:"hdmi",head:first.head,role:"out"},
        [last.socket]:{kind:"hdmi",head:last.head,role:rxRole}};
}
const linked=()=>vm.runInNewContext("(() => {"+proof+"})()",ctx);
place(p9,bottom); assert.equal(linked(),true,"original PX9 → bottom HDMI");
place(p9,top,""); assert.equal(linked(),true,"typed PX9 OUT makes the neutral top an input");
ctx.hdmiCables.test={first:top,last:p9}; assert.equal(linked(),true,"both lead orientations");
ctx.activeHead="B"; assert.equal(linked(),false,"moving input drops proof");
ctx.activeHead=""; ctx.seats[top.socket].visible=false; assert.equal(linked(),false,"covered input");
ctx.seats[top.socket].visible=true; ctx.seats[top.socket].accepting=false; assert.equal(linked(),false,"moving input");
ctx.seats[top.socket].accepting=true; ctx.seats[top.socket].role="out"; assert.equal(linked(),false,"cannot receive through a definite OUT");
ctx.seats[top.socket].role=""; ctx.seats[p9.socket].role=""; assert.equal(linked(),false,"source still needs a known OUT");
place(weather,top,""); assert.equal(linked(),false,"unwired sources don't gain a route");
place(p9,top,""); delete ctx.seats[p9.socket]; assert.equal(linked(),false,"unplug revokes the exact route");
place(p9,top,""); ctx.seats[top.socket].kind="usb-c"; assert.equal(linked(),false,"typed custody still required");
console.log("PASS bottom and top PX3 HDMI proofs, directional exact claims, pickup, cover and unplug; unrelated sources stay unwired");
