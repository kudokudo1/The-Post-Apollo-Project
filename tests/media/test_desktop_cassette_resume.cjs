const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=p=>fs.readFileSync(path.resolve(__dirname,"../..",p),"utf8");
const ExactObjects=vm.runInNewContext(read("widgets/MediaDeckExactObjectLedger.js").replace(".pragma library","")+"\n({create})");
const deck=read("widgets/MediaDeckW.qml"), loose=read("widgets/MediaDeckLooseCassette.qml"), owner=read("widgets/MediaDeckDesktopMediaOwner.qml");
const cut=(s,a,b)=>s.slice(s.indexOf(a),s.indexOf(b,s.indexOf(a)));
const physical=vm.runInNewContext(read("components/MediaCassettePhysical.js").replace(/^\.pragma library/,"")+"\n({issue,valid});");
const policy=vm.runInNewContext(read("widgets/MediaDeckPortableMediaPolicy.js").replace(/^\.pragma library/,"")+"\n({sameOutput});");
const saves=vm.runInNewContext(read("widgets/MediaDeckDesktopSavePolicy.js").replace(/^\.pragma library/,"")+"\n({equalSavedRecord});");
const output={name:"DP-1",width:900,height:650}, other={name:"DP-2",width:900,height:650};
const row={id:"fixture-cassette",state:"ready",size:.6,receipt:{kind:"cassette",folder:"/fixture/album",identity:"1:2:3"},
    pose:{output:output.name,screenWidth:output.width,screenHeight:output.height,x:50,y:60}};
const pointer={x:240,y:150}, pose={x:170,y:100};
const Qt={point:(x,y)=>({x,y}),binding:fn=>fn()};
const l=vm.createContext({Qt,Quickshell:{screens:[output,other]},PortableWork:policy,receiptValid:physical.valid,token:null,desktopResumeHold:null,
    resumedOutputProof:null,transferring:false,receiving:false,mountedPointer:{pressed:false},parkedOutput:null,position:null,quarterTurns:0});
l.window=l;
vm.runInContext(cut(loose,"function reserveDesktopResume","function move(pointer)")+
    cut(loose,"function park(payload","function returnParkedExact"),l);
const ctx=vm.createContext({Qt,PhysicalCassette:physical,px7LooseTape:l,physicalTapeA:null,tapeB:{physicalCassette:null},
    px7Cassette:{physicalTape:null,transferGrab:false},shelfTopPacket:null,px7MagazineTapes:[],
    px7MagazineStage:null,px7MagazineAdmission:null,trashMediaPortOwner:null,bayCassetteAdmission:null,cassetteEjectPlan:null,
    mediaWorkOn:o=>o===output});
vm.runInContext(cut(deck,"function admitDesktopMediaPickup","MediaDeckDesktopMediaBridge {"),ctx);
assert.equal(ctx.prepareDesktopCassetteResume(row,other,pointer,pose),null,"no unrelated output resume");
assert.equal(ctx.prepareDesktopCassetteResume({...row,receipt:{...row.receipt,identity:"forged"}},output,pointer,pose).blocked,true);
ctx.physicalTapeA={folder:row.receipt.folder};
assert.equal(ctx.prepareDesktopCassetteResume(row,output,pointer,pose).blocked,true,"already seated exact source");
ctx.physicalTapeA=null;
let plan=ctx.prepareDesktopCassetteResume(row,output,pointer,pose);
assert.equal(l.token,null,"reservation is invisible before the exact store receipt");
const reserved=l.desktopResumeHold;
assert.equal(reserved.payload.folderIdentity,"1:2");
assert.equal(reserved.payload.desktopFolderIdentity,"1:2:3");
assert.equal(ctx.prepareDesktopCassetteResume(row,output,pointer,pose).blocked,true,"occupied reservation refuses duplicate");
assert.equal(l.park(reserved.payload,pose),false,"existing owner cannot be stolen during exact resume");
assert.equal(l.takeOut(reserved.payload,pose,pointer),false);
assert.equal(l.finishDesktopResume({},true),false,"wrong reservation cannot expose a token");
plan.finish(false);assert.equal(l.desktopResumeHold,null);assert.equal(l.token,null,"refusal retains invisible owner");
plan=ctx.prepareDesktopCassetteResume(row,output,pointer,pose);
const exact=l.desktopResumeHold.payload;
plan.finish(true);
assert.equal(l.token,exact,"confirmation exposes exactly the reserved physical receipt");
assert.equal(l.parkedOutput,output);
assert.equal(l.position.x,pose.x);
assert.equal(ctx.prepareDesktopCassetteResume(row,output,pointer,pose).blocked,true,"occupied live owner");
let requested, settled, rejected, saved;
const c=vm.createContext({Saves:saves,startupDone:true,restoreTicket:0,pending:null,drop:null,rows:[row],displayRows:[row],
    lastNotice:"",readbackRetries:0,startRestore:{restart(){}},rejectWork:r=>{rejected=r;},
    store:{forgetCassette(r){requested=r;return 1;},saveCassette(...a){saved=a;return 2;}},
    prepareResume:()=>({finish:x=>{settled=x;}}),durableMedia:ExactObjects.create(128),scheduleAutoPark(){},schedulePhotoPreview(){},Array});
c.owner=c;
vm.runInContext(cut(owner,"function discKind","// The previous durable placement")+cut(owner,"function photoReady","function schedulePhotoPreview")+cut(owner,"function handleDrop","function restore")+cut(owner,"function onFinished","\n    }\n    Instantiator"),c);
assert.equal(c.handleDrop(row,output,pointer,pose,pose,false),true,"inactive explicit desktop move");
assert.equal(requested,undefined);assert.equal(saved[4],row.id);
c.onFinished(2,"save",{state:"refused"});
assert.equal(c.handleDrop(row,output,pointer,pose,pose,true),true);
assert.equal(requested,row);assert.equal(settled,undefined);
c.onFinished(99,"forget",{state:"forgotten",id:row.id});assert.equal(settled,undefined,"wrong ticket");
c.onFinished(1,"forget",{state:"refused"});assert.equal(settled,false);assert.equal(rejected,row);assert.equal(c.rows[0],row);
c.prepareResume=()=>({blocked:true,notice:"OWNER BUSY"});
assert.equal(c.handleDrop(row,output,pointer,pose,pose,true),false);assert.equal(c.lastNotice,"OWNER BUSY");
c.prepareResume=()=>({finish:x=>{settled=x;}});
assert.equal(c.handleDrop(row,output,pointer,pose,pose,true),true);
c.onFinished(1,"forget",{state:"forgotten",id:row.id});
assert.equal(settled,true);assert.equal(c.rows.length,0,"only exact confirmed metadata removed");
const bridge=read("widgets/MediaDeckDesktopMediaBridge.qml");
assert.match(bridge,/forgetCassette\(row\) \{ return forgetPlacement\(row,"cassette"\); \}/);
assert.match(bridge,/action:"forget", id:row.id, receipt:row.receipt,\s*pose:request.poseFor\(row.pose\), size:row.size/);
console.log("DESKTOP_CASSETTE_EXACT_RESUME_PASS");
