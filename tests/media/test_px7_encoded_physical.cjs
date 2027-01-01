const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),p=require('node:path');
const read=f=>fs.readFileSync(p.join(__dirname,'../..',f),'utf8');
const encoded=vm.runInNewContext(read('components/Px7EncodedDisc.js').replace(/^\.pragma library/m,'')+'\n({profiles,blank,isFilled,fill,profileForKind,diameterFor})');
const stack=vm.runInNewContext(read('components/Px7DiscStack.js').replace(/^\.pragma library/m,'')+'\n({append,replaceTopExact,top,lowerMouthDiscKind})');
const deck=read('widgets/MediaDeckW.qml');
const methods=deck.slice(deck.indexOf('    function finishPx7EncodedRecording('),deck.indexOf('    readonly property bool px7TopEmpty:'));
const ctx=vm.createContext({Px7EncodedDisc:encoded,Px7DiscStack:stack,Qt:{resolvedUrl:p=>p},px7EncodedRecordedDiscs:Object.freeze({}),px7EncodedPendingFill:null,px7SeatedDiscs:Object.freeze([])});
vm.runInContext(methods,ctx);
const receipts=[];
for(const p of encoded.profiles){
    const disc=Object.freeze({kind:p.blank,identity:p.stockId,ref:'',number:0,diameter:encoded.diameterFor(p,120),artwork:'blank'});
    const claim=encoded.blank(disc), proof={kind:p.filled,codec:p.codec,format:p.format,path:'/private/test'+p.extension,uri:'file:///private/test'+p.extension,identity:'1:2:3:4:5',seconds:1};
    ctx.px7EncodedRecordClaim=claim;ctx.px7EncodedProfile=p;ctx.px7TopSeat=disc;ctx.px7SeatedDiscs=Object.freeze([disc]);
    assert.ok(ctx.px7EncodedReceiptAllowed(disc));assert.equal(ctx.finishPx7EncodedRecording({...claim},proof),false);
    assert.equal(ctx.finishPx7EncodedRecording(claim,{...proof,codec:'opus'}),false);
    assert.equal(ctx.finishPx7EncodedRecording(claim,{...proof,uri:'file:///private/wrong'+p.extension}),false);
    assert.equal(ctx.finishPx7EncodedRecording(claim,proof),true);assert.equal(ctx.px7SeatedDiscs[0],disc);
    ctx.px7EncodedRecordClaim=null;assert.equal(ctx.commitPx7EncodedRecording(),false);
    ctx.px7EncodedRecordClaim=claim;assert.equal(ctx.finishPx7EncodedRecording(claim,proof),true);assert.equal(ctx.commitPx7EncodedRecording(),true);
    const filled=ctx.px7SeatedDiscs[0];receipts.push(filled);
    assert.equal(filled.identity,disc.identity);assert.equal(filled.fileIdentity,proof.identity);assert.equal(filled.diameter,disc.diameter);
    assert.ok(encoded.isFilled(filled));assert.equal(encoded.blank(filled),null);assert.ok(stack.lowerMouthDiscKind(filled.kind));
    assert.ok(ctx.px7EncodedReceiptAllowed(filled));assert.equal(ctx.px7EncodedReceiptAllowed(disc),false);assert.equal(ctx.px7EncodedReceiptAllowed({...filled}),false);
    assert.equal(ctx.finishPx7EncodedRecording(claim,proof),false);
    const owner=read('widgets/MediaDeckTakeCapture.qml');
    const commands=[],writes=[],scope=vm.createContext({captureSourceReady:true,specialMediaConflict:false,seatedEncodedBlank:claim,canEncodedRecord:true,domeRecordTop:disc,recordSource:'hi-fi',sourceSerial:'9',patchTicket:'',panelOpen:true,busy:true,phase:'idle',takesDirectory:'/private',worker:{exec:c=>commands.push(c),write:s=>writes.push(s),signal(){}},Quickshell:{shellPath:p=>p}});
    vm.runInContext(owner.slice(owner.indexOf('    function startCapture()'),owner.indexOf('    onPanelOpenChanged:')),scope);
    assert.equal(scope.startEncodedCapture({...claim}),false);assert.equal(scope.startEncodedCapture(claim),true);
    assert.deepEqual(Array.from(commands[0].slice(-2)),['--format',p.mode]);
    assert.equal(scope.stopEncodedCapture(claim),true);assert.deepEqual(writes,['stop\n']);
}
assert.notEqual(receipts[0].identity,receipts[1].identity);assert.equal(Object.keys(ctx.px7EncodedRecordedDiscs).length,7);
const transport=read('widgets/MediaDeckRecorderTransport.qml');assert.match(transport,/encodedDiscMode \? recordPort.startEncodedCapture\(encodedRecordClaim\)/);assert.match(transport,/proof.format!==exact.format/);
const shelf=read('widgets/CredenzaW.qml');const shelfMethods=shelf.slice(shelf.indexOf('    function exactDiscTarget('),shelf.indexOf('    function completeCredenzaDiscAdmission('))+shelf.slice(shelf.indexOf('    function offerTopVoice('),shelf.indexOf('    Process {\n        id:shelfTopVerify'));
const output={};for(const filled of receipts){
    const s=vm.createContext({screen:output,soulPickerActive:false,topPort:{},topMediaPacket:null,pendingCd:null,pendingTape:null,pendingDisc:null,pendingCassetteReturn:null,SourceReturn:{fileSpec:()=>null},pendingCassetteIssue:null,pendingFileOutlet:null,topMediaPreview:null,TopSlot:{canReceive:()=>true,ejectPosition:()=>({x:10,y:10})},shelfMediaDeck:{returnCredenzaMedia:(packet)=>packet.media===filled},topMediaFeedback:''});
    vm.runInContext(shelfMethods,s);const pose={width:filled.diameter,height:filled.diameter};const source={disc:filled,parkedOutput:output,parkedRect:pose,retireExact:()=>false};
    assert.equal(s.offerTopVoice(source,filled,pose,false),true);assert.equal(s.offerTopVoice(source,filled,pose,true),false);
    source.retireExact=x=>{if(source.disc!==x)return false;source.disc=null;return true};
    assert.equal(s.offerTopVoice(source,filled,pose,false),true);assert.equal(s.offerTopVoice(source,filled,pose,true),true);
    assert.equal(s.topMediaPacket.media,filled);assert.equal(source.disc,null);assert.match(s.topMediaFeedback,/FLAC DISC|MP3 DISC|DATA CD-R|MINI CD-R|AIFF DISC|ALAC DISC|WMA2 DISC/);
    assert.equal(s.ejectCredenzaMedia({...s.topMediaPacket}),false);assert.equal(s.ejectCredenzaMedia(s.topMediaPacket),true);
}
console.log('PX7_ENCODED_PHYSICAL_PASS exact independent blank fill, stop, refusal, lower eject and Shelf custody');
