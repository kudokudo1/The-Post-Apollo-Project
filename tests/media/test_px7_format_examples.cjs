const fs=require('node:fs'), vm=require('node:vm'), assert=require('node:assert/strict'), path=require('node:path');
const root=path.join(__dirname,'../..');
const read=p=>fs.readFileSync(path.join(root,p),'utf8');
const examples=vm.runInNewContext(read('components/Px7FormatExamples.js')+'\nsamples');
assert.deepEqual(Array.from(examples.filter(x=>x.tier.endsWith('CAPTURE')),x=>x.id),['wav','opus','atrac']);
assert.equal(examples.length,7);
assert.equal(examples.find(x=>x.id==='aac').tier,'PLAYBACK ONLY');
for(const x of examples) assert.ok(x.note && fs.existsSync(path.join(root,'assets/media',x.art)));
const q=read('widgets/MediaDeckW.qml');
const sheet=q.slice(q.indexOf('objectName: "mediaDeckPx7FormatExamples"'),q.indexOf('id: panelReadout'));
assert.match(sheet,/model: Px7Examples.samples/);
assert.doesNotMatch(sheet,/onClicked|onPressed|play\(|record\(|eject\(/);
assert.match(q,/sideRecorderCapture.phase === "idle" && !recorderControls.item\?\.playing/);
const idle=q.match(/readonly property bool px7ExamplesAllowed: ([\s\S]*?)\n        onPx7ExamplesAllowedChanged:/)[1];
const close=q.match(/onPx7ExamplesAllowedChanged: ([^\n]+)/)[1];
function usable(take={},cart={}) {
    return vm.runInNewContext(idle,{moduleFace:{showsTransport:true},deck:{recorderControlsReady:true},
        liveMic:{visible:false},sideRecorderCapture:{phase:'idle'},recorderControls:{item:take},px7MiniDisc:cart});
}
assert.ok(usable());
for (const [take,cart] of [[{playing:true},{}],[{replayPaused:true},{}],[{},{playing:true}],
    [{},{paused:true}],[{},{pending:{op:'seat'}}]]) {
    const ctx={px7ExamplesAllowed:usable(take,cart),px7ExamplesOpen:true};
    assert.equal(ctx.px7ExamplesAllowed,false);
    vm.runInNewContext(close,ctx);
    assert.equal(ctx.px7ExamplesOpen,false);
}
console.log('PASS seven real artwork examples, exact recordable tiers, no media actions');
