const test=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const read=p=>fs.readFileSync(path.join(__dirname,"..",p),"utf8");
const policy=vm.createContext({});
vm.runInContext(read("widgets/ApolloMixerSizePolicy.js").replace(/^\.pragma library\s*/,""),policy);
const knots=[{width:1000,height:700,right:20},{width:1200,height:850,right:20},{width:1500,height:1030,right:20},{width:1920,height:1063,right:0}];
const frame=(tick,list=knots)=>({...policy.frameAt(tick,list)});
test("all four named stops honor Weather's exact geometry and endpoint",()=>{
    [0,33,67,100].forEach((tick,i)=>assert.deepEqual(frame(tick),knots[i]));
    const next=frame(34);
    assert.ok(next.width>1200 && next.height>850);
    assert.ok(frame(99).height<=1063);
});
test("absolute edge distances drive both axes, detent then release",()=>{
    const start={tick:33,rightDistance:1180,topDistance:840};
    for(const [raw,expected] of [[34,33],[36,33],[37,37],[45,45],[20,20]]) {
        const next=frame(raw);
        assert.equal(policy.dragTick(start.rightDistance+next.width+next.right-1220,
            start.topDistance+next.height-850,start,knots,33),expected);
    }
});
test("small output duplicate stops still permit progress and reversal",()=>{
    const k=[{width:640,height:463,right:20},{width:640,height:463,right:20},
             {width:640,height:463,right:20},{width:660,height:463,right:0}];
    assert.equal(policy.nearestTick(640,463,k,34),34);
    assert.equal(policy.nearestTick(659,463,k,69),98);
    assert.equal(policy.nearestTick(640,463,k,98),67);
});
test("legacy dimensions migrate by proximity and tick stores are strict",()=>{
    assert.equal(policy.restoredTick('{"width":1200,"height":850}',knots),33);
    assert.equal(policy.restoredTick('{"version":2,"tick":45}',knots),45);
    for(const raw of ['{"version":2,"tick":101}','{"version":2,"tick":22.5}','{"width":0,"height":500}','{"width":1000,"height":700,"x":1}'])
        assert.equal(policy.restoredTick(raw,knots),null,raw);
});
test("only one size owner, shared slider and Super-right chassis path",()=>{
    const owner=read("widgets/ApolloMixerW.qml");
    assert.match(owner,/tesseractResizeProgress: mixer.sizeTick/);
    assert.match(owner,/onManagedResizeProgressRequested: tick => mixer.requestSizeTick\(tick\)/);
    assert.match(owner,/acceptedButtons: Qt.RightButton/);
    assert.match(owner,/Qt.MetaModifier/);
    assert.match(owner,/function persistTick\(\)/);
    assert.doesNotMatch(owner,/Qt.Key_QuoteLeft|customSize|ResizeGrip|text: "↙"/);
});
