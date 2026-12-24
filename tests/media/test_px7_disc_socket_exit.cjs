const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const read=f=>fs.readFileSync(p.join(__dirname,"../..",f),"utf8");
const q=read("widgets/MediaDeckEjectedTakeDisc.qml"), deck=read("widgets/MediaDeckW.qml");
const slice=(s,from,to)=>s.slice(s.indexOf(from),s.indexOf(to,s.indexOf(from)));
const s={empty:true,output:{},discFall:{stop(){},start(){this.started=true;}},
    discSlide:{stop(){},start(){this.started=true;}},edgeMouthReveal:{stop(){},start(){this.started=true;}},token:{},
    planFall:()=>({rect:{x:12,y:215},baseY:202}),
    planRecorderFall:()=>({rect:{x:35,y:215},baseY:202}),recorderDiscExit:()=>fallback,
    Qt:{point:(x,y)=>({x,y})},px7MiniDisc:{ready:true,portOnOutput:{x:20,y:200,width:120}}};
const fallback={x:24,y:210};
vm.runInNewContext(slice(q,"    function launchRecorderReceipt(","    // Return a verified")
    +slice(deck,"    function isPx7LowerDiscMouth(","    // The initiating deck"),s);
for (const kind of ["take","data-cdr","mini-cdr","px7-flac-example","voice-o-graph","voice-o-graph-opus"]) {
    const exact={kind,diameter:90}, mouth=s.recorderDiscMouth({},exact);
    const direct=s.isPx7LowerDiscMouth(exact,mouth);
    assert.equal(direct,!kind.startsWith("voice-o-graph"));
    assert.equal(s.launchRecorderReceipt(exact,mouth,null,direct),true);
    assert.equal(s.disc,exact);
    if(kind.startsWith("voice-o-graph")) {
        assert.equal(mouth,fallback);
        assert.equal(s.downwardMouthY,0);
        assert.equal(s.discFall.from,192);
    } else {
        assert.equal(mouth.x,80);assert.equal(mouth.y,200);
        assert.equal(s.downwardMouthY,200);
        assert.equal(s.discFall.from,110);
        assert.equal(s.token.x,35);
    }
    assert.equal(s.discFall.to,215);
}
s.px7MiniDisc.ready=false;
assert.equal(s.recorderDiscMouth({}, {kind:"take"}),fallback);
assert.equal(s.isPx7LowerDiscMouth({kind:"take"},fallback),false);
assert.equal(s.launchRecorderReceipt({kind:"voice-o-graph",diameter:90},fallback,null,true),false);
const geo={output:{width:500,height:400},Qt:{rect:(x,y,width,height)=>({x,y,width,height})}};
vm.runInNewContext(slice(q,"    function planFall(","    property bool directRecorderEject:"),geo);
const center={x:250,y:100};
assert.deepEqual({...geo.planRecorderFall(center,100).rect},{x:200,y:124,width:100,height:100});
const edge=geo.planRecorderFall({x:498,y:398},100);
assert.equal(edge.edge,true);
assert.deepEqual({...edge.rect},{x:396,y:296,width:100,height:100});
assert.equal(geo.planRecorderFall({x:501,y:398},100),null);
assert.equal(geo.planRecorderFall(center,500),null);
assert.match(q,/duration: layer.directRecorderEject \? 330 : 195/);
assert.match(deck,/if \(directRecorder\) \{[\s\S]*?planRecorderFall[\s\S]*?return plan \?/);

assert.match(q,/clip: layer\.downwardMouthY>0/);
console.log("PX-7 regular discs emerge through the bottom aperture; Voice-O-Graph retains the original exit");
