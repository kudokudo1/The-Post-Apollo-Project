const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const deck=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const body=deck.match(/    function desktopGearWorkOn\(output\) \{([\s\S]+?)\n    \}/)[1];
const input={name:"DP-1"}, other={name:"DP-2"};
const ctx={output:input,screen:input,menuOpen:false};
for(const id of ["px1","px2","px6","px7","optical","contextTray","receiver"]) {
    ctx[id+"Detached"]=false;
    ctx[(id==="contextTray"?"context":id)+"NativeHost"]={item:null};
}
const work=()=>vm.runInNewContext("(() => {"+body+"})()",ctx);
assert.equal(work(),false);
ctx.menuOpen=true;
assert.equal(work(),true);
ctx.output=other;
assert.equal(work(),false);
ctx.menuOpen=false;
for(const id of ["px1","px2","px6","px7","optical","contextTray","receiver"]) {
    const host=ctx[(id==="contextTray"?"context":id)+"NativeHost"];
    host.item={visible:true,hasExactOriginOn:o=>o===other};
    assert.equal(work(),false,"staged host cannot grant work");
    ctx[id+"Detached"]=true;
    assert.equal(work(),true,"visible exact detached host grants work");
    ctx.output=input;
    assert.equal(work(),false,"different output cannot grant work");
    ctx.output=other;
    host.item.visible=false;
    assert.equal(work(),false,"hidden native host cannot grant work");
    ctx[id+"Detached"]=false;
}
console.log("PASS each exposed detached module enables deliberate desktop gear pickup on its verified output only");
