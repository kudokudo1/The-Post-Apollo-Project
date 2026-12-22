const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const read=f=>fs.readFileSync(p.join(__dirname,"../..",f),"utf8");
const q=read("widgets/MediaDeckEjectedTakeDisc.qml"), deck=read("widgets/MediaDeckW.qml");
const slice=(s,from,to)=>s.slice(s.indexOf(from),s.indexOf(to,s.indexOf(from)));
const s={empty:true,output:{},discFall:{stop(){},start(){this.started=true;}},token:{},
    planFall:()=>({rect:{x:12,y:215},baseY:202}),recorderDiscExit:()=>fallback,
    Qt:{point:(x,y)=>({x,y})},px7MiniDisc:{ready:true,portOnOutput:{x:20,y:200,width:120}}};
const fallback={x:24,y:210};
vm.runInNewContext(slice(q,"    function launchRecorderReceipt(","    // Return a verified")
    +slice(deck,"    function recorderDiscMouth(","    // The initiating deck"),s);
for (const kind of ["take","data-cdr","mini-cdr","px7-flac-example","voice-o-graph","voice-o-graph-opus"]) {
    const exact={kind,diameter:90}, mouth=s.recorderDiscMouth({},exact);
    assert.equal(s.launchRecorderReceipt(exact,mouth),true);
    assert.equal(s.disc,exact);
    if(kind.startsWith("voice-o-graph")) {
        assert.equal(mouth,fallback);
        assert.equal(s.downwardMouthY,0);
        assert.equal(s.discFall.from,192);
    } else {
        assert.equal(mouth.x,80);assert.equal(mouth.y,200);
        assert.equal(s.downwardMouthY,200);
        assert.equal(s.discFall.from,110);
    }
    assert.equal(s.discFall.to,215);
}
s.px7MiniDisc.ready=false;
assert.equal(s.recorderDiscMouth({}, {kind:"take"}),fallback);
assert.match(q,/clip: layer\.downwardMouthY>0/);
console.log("PX-7 regular discs emerge through the bottom aperture; Voice-O-Graph retains the original exit");
