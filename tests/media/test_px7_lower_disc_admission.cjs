const assert=require('node:assert/strict'), fs=require('node:fs'),vm=require('node:vm'),p=require('node:path');
const read=f=>fs.readFileSync(p.join(__dirname,'../..',f),'utf8');
const deck=read('widgets/MediaDeckW.qml');
const stack=vm.runInNewContext(read('components/Px7DiscStack.js').replace(/^\.pragma library/m,'')+'\n({append,exampleFor,fitsExample,wavForTop})');
const encoded=vm.runInNewContext(read("components/Px7EncodedDisc.js").replace(/^\.pragma library/m,"")+"\n({profileForKind,blank,isFilled,diameterFor})");
const geometry=vm.runInNewContext(read('widgets/MediaDeckOpticalDropGeometry.js')+'\n({carriedCenter})');
const methods=deck.slice(deck.indexOf('    function px7LowerDiscFits('),deck.indexOf('    readonly property var px7LowerEjectReceipt:')) + deck.slice(deck.indexOf('    function lowerDiscCandidate('),deck.indexOf('    function sharedPortableDiscDrop('));
const wav=Object.freeze({kind:'take',ref:'file:///private/silent.wav',identity:'1:2:3:4:5',artwork:'wav',diameter:80});
const port={browserSelection:'browse',playing:false}; const screen={width:800,height:600};
const mini={portOnOutput:{x:200,y:300,width:120}};
const ctx=vm.createContext({Px7DiscStack:stack,Px7EncodedDisc:encoded,px7EncodedRecordedDiscs:{},OpticalDropGeometry:geometry,Qt:{resolvedUrl:p=>p},screen,
 rightSidePanel:{item:{recorderDiscWellDiameter:120,transport:port}},px7MiniDisc:mini,
 sideRecorderCapture:{savedTakes:[wav.ref],savedTakeIdentities:{[wav.ref]:wav.identity}},px7SeatedDiscs:Object.freeze([]),px7LowerDiscHover:null,px7LowerDiscIntakeReady:true,px7OggRecordedDisc:null});
vm.runInContext(deck.slice(deck.indexOf("    function px7EncodedReceiptAllowed("),deck.indexOf("    readonly property bool px7TopEmpty:"))+methods,ctx);
function source(disc,retire=true){return {disc,parkedOutput:screen,parkedRect:{width:disc.diameter,height:disc.diameter},discGrabOffset:{x:disc.diameter/2,y:disc.diameter/2},retireExact(exact){if(!retire||this.disc!==exact)return false;this.disc=null;return true}}}
function feed(disc,at={x:260,y:300+disc.diameter/2},retire=true){const s=source(disc,retire);return [ctx.offerPx7LowerDisc(s,disc,at,true),s];}
const blank=(kind,d)=>Object.freeze({kind,identity:'stock:'+kind,artwork:kind,ref:'',number:0,diameter:d});
for(const disc of [wav,blank('mini-cdr',80),blank('data-cdr',120),...['flac','mp3','ogg'].map(k=>Object.freeze({...blank('px7-'+k+'-example',120),artwork:'../assets/media/px7-'+k+'-example-blank.svg',caption:stack.exampleFor('px7-'+k+'-example').caption}))]) {
 const prior=ctx.px7SeatedDiscs, [ok,s]=feed(disc);assert.equal(ok,true,disc.kind);assert.equal(s.disc,null);assert.equal(ctx.px7SeatedDiscs.at(-1),disc);assert.equal(prior.length+1,ctx.px7SeatedDiscs.length);
}
assert.equal(port.browserSelection,'');
for(const bad of [blank('voice-o-graph',80),blank('voice-o-graph-opus',80),blank('empty-foreign',80),blank('data-cdr',121),Object.freeze({...wav,identity:'stale'}),wav]) assert.equal(feed(bad)[0],false,bad.kind);
ctx.px7SeatedDiscs=Object.freeze([]);
assert.equal(feed(wav,{x:310,y:340})[0],false);assert.equal(feed(wav,{x:260,y:500})[0],false);
port.playing=true;assert.equal(feed(wav)[0],false);port.playing=false;
mini.portOnOutput.width=70;assert.equal(feed(wav)[0],false);mini.portOnOutput.width=120;
ctx.px7LowerDiscIntakeReady=false;assert.equal(feed(wav)[0],false);ctx.px7LowerDiscIntakeReady=true;
const [ok,s]=feed(wav,{x:260,y:340},false);assert.equal(ok,false);assert.equal(s.disc,wav);assert.equal(ctx.px7SeatedDiscs.length,0);
const drag=source(wav);assert.equal(ctx.offerPx7LowerDisc(drag,wav,{x:260,y:340},false),true);assert.equal(drag.disc,wav);assert.equal(ctx.px7SeatedDiscs.length,0);
assert.equal(ctx.offerPx7LowerDisc(drag,wav,{x:-1,y:-1},true),false);assert.equal(drag.disc,wav);
console.log('PX7_LOWER_DISC_PASS existing ordinary stock/take, width, current identity, custody and refusal boundaries');
