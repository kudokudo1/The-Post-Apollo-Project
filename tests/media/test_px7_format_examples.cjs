const fs=require('node:fs'), vm=require('node:vm'), assert=require('node:assert/strict'), path=require('node:path');
const root=path.join(__dirname,'../..');
const read=p=>fs.readFileSync(path.join(root,p),'utf8');
const examples=vm.runInNewContext(read('components/Px7FormatExamples.js')+'\nsamples');
assert.deepEqual(Array.from(examples.filter(x=>x.tier.endsWith('CAPTURE')),x=>x.id),['wav','opus','ogg','flac','mp3','atrac','aiff','alac','wma']);
assert.equal(examples.length,14);
assert.equal(examples.find(x=>x.id==='aac').tier,'CAPTURE / PLAYBACK');
for(const x of examples) assert.ok(x.note && fs.existsSync(path.join(root,'assets/media',x.art)));
const reference={};vm.runInNewContext(read('components/MediaFormatReference.js'),reference);
const ids=vm.runInNewContext('formats.map(row=>row.id)',reference);
assert.deepEqual(Array.from(ids),['aac','m4a','alac','aiff','wma','dsd','midi','playlist','pls','mus','xml','pdf','ape','3ga','vqf','asf','ac3','ra']);
for(const [file,id] of [['a.M4A','m4a'],['a.alac','alac'],['a.aif','aiff'],['a.wma','wma'],['a.dff','dsd'],['a.mid','midi'],['a.m3u8','playlist'],['a.pls','pls'],['a.mus','mus'],['a.musicxml','xml'],['a.pdf','pdf'],['a.ape','ape'],['a.3ga','3ga'],['a.vqf','vqf'],['a.asf','asf'],['a.ac3','ac3'],['a.ra','ra']]) {
    const row=reference.referenceFor(file);assert.equal(row.id,id);assert.ok(reference.summary(row).includes(row.home));
}
assert.equal(reference.referenceFor('unknown.txt'),null);
assert.match(reference.referenceFor('x.m4a').tier,/CODEC CHECK REQUIRED/);
assert.match(reference.referenceFor('x.mid').tier,/NOT RECORDED SOUND/);
assert.match(reference.referenceFor('x.pls').tier,/NO LOCAL PLAYLIST IMPORT/);
assert.doesNotMatch(read('components/MediaFormatReference.js'),/file:\/\/|Qt\.openUrl|Process|readFile/);
const q=read('widgets/MediaDeckW.qml');
const sheet=q.slice(q.indexOf('objectName: "mediaDeckPx7FormatExamples"'),q.indexOf('id: panelReadout'));
assert.match(sheet,/model: Px7Examples.samples.map/);
assert.match(sheet,/FormatReference.formats.filter/);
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
console.log('PASS fourteen illustrated rows plus reference guide, exact recordable tiers, no audio actions');
