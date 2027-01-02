const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=p=>fs.readFileSync(path.resolve(__dirname,"../..",p),"utf8");
const ExactObjects=vm.runInNewContext(read("widgets/MediaDeckExactObjectLedger.js").replace(".pragma library","")+"\n({create})");
const owner=read("widgets/MediaDeckDesktopMediaOwner.qml"),deck=read("widgets/MediaDeckW.qml");
const saves=vm.runInNewContext(read("widgets/MediaDeckDesktopSavePolicy.js").replace(/^\.pragma library/,"")+"\n({offer,sameSource,sameReceipt});");
const cut=(s,a,b)=>s.slice(s.indexOf(a),s.indexOf(b,s.indexOf(a)));
const output={name:"DP-1",width:900,height:650};
const rect={x:100,y:90,width:130,height:130};
function disc(ref="file:///fixture-a.wav",identity="1:2:3:4:5") {return Object.freeze({kind:"take",ref,identity,diameter:130});}
function tape(folder="/fixture/album",identity="1:2:3") {return Object.freeze({folder,desktopFolderIdentity:identity,scale:.6,width:225.5*.6,height:132.5*.6});}
function source(kind,media) {
    const s={workingMode:true,parkedOutput:output,desktopSaveIdle:true,desktopSaveHeld:false,portableGrabActive:false};
    if(kind==="take"||kind==="optical-written") {s.disc=media;s.parkedRect=rect;s.retireExact=x=>{assert.equal(s.disc,x);s.disc=null;return true;};}
    else {s.token=media;s.pose={x:120,y:100,width:media.width,height:media.height};s.retire=x=>{assert.equal(s.token,x);s.token=null;return true;};}
    return s;
}
function saved(kind,s,media) {
    const offer=saves.offer(kind,media,kind==="cassette"?s.pose:s.parkedRect,s.parkedOutput,kind==="optical-written"?[-1,400,-1]:null);
    return Object.freeze({id:"saved-"+kind,state:"ready",...offer});
}
let writes=[],ticket=0,queued=0,done=[];
const c=vm.createContext({Saves:saves,startupDone:true,restoreTicket:0,pending:null,drop:null,readyRows:[],
    durableMedia:ExactObjects.create(128),looseSources:[],autoScanQueued:false,lastNotice:"",opticalCueSlotsFor:()=>[900,400,-1],
    store:{busy:false,saveTake(...args){writes.push(["take",...args]);return ++ticket;},
        saveCassette(...args){writes.push(["cassette",...args]);return ++ticket;},
        saveOpticalWritten(...args){writes.push(["optical-written",...args]);return ++ticket;}},
    Qt:{callLater(){queued++;}},rejectWork(){},Array});
c.owner=c;
vm.runInContext(cut(owner,"function discKind","// The previous durable placement")+cut(owner,"function looseMedia","function handleDrop")+
    cut(owner,"function finishDrop","function restore"),c);
function resumed(row,media,expose) {
    c.drop={row,plan:{media,finish:ok=>{done.push(ok);if(ok&&expose)expose();}}};
    c.finishDrop(true);
}
const a=disc(), ds=source("take",a), row=saved("take",ds,a);
c.looseSources=[ds];ds.workingMode=false;c.scanAutoPark();
assert.equal(writes.length,0,"newly ejected media is not promoted to durable by closing");
ds.workingMode=true;resumed(row,a);
assert.equal(c.durableMedia.get(a).row,row);
c.scanAutoPark();assert.equal(writes.length,0,"relevant work remains open");
ds.workingMode=false;ds.portableGrabActive=true;ds.desktopSaveIdle=false;
c.scanAutoPark();assert.equal(writes.length,0,"wait for actual implicit grab");
ds.portableGrabActive=false;ds.desktopSaveIdle=true;c.scanAutoPark();
assert.equal(writes.length,1);assert.deepEqual(writes[0].slice(0,3),["take",a.ref,a.identity]);
assert.equal(c.pending.automatic,true);assert.equal(ds.desktopSaveHeld,true);
c.scanAutoPark();assert.equal(writes.length,1,"single writer while receipt pending");
c.finishPending(true);
assert.equal(ds.disc,null);assert.equal(c.durableMedia.has(a),false,"verified save retires exact receipt and marker");
ds.disc=disc();c.scanAutoPark();assert.equal(writes.length,1,"same path and fingerprint new object does not inherit auto-save");
const t=tape(), cs=source("cassette",t), cr=saved("cassette",cs,t);
resumed(cr,t);c.looseSources=[cs];cs.workingMode=false;
cs.pose={x:100,y:100,width:t.height,height:t.width}; // turned, not a canonical durable shape
c.scanAutoPark();assert.equal(writes.length,1);
assert.match(c.lastNotice,/MEDIA KEPT AT DESKTOP LEVEL/);
cs.pose=cr.pose; // still wrong shape; use actual canonical face after reopening
cs.pose={x:100,y:100,width:t.width,height:t.height};
c.scanAutoPark();assert.equal(writes.length,1,"no silent retry on same closed cycle");
cs.workingMode=true;c.changedWork(cs);cs.workingMode=false;c.scanAutoPark();
assert.equal(writes.length,2);assert.equal(writes[1][0],"cassette");
c.finishPending(false);
assert.equal(cs.token,t);assert.equal(cs.desktopSaveHeld,false);assert.equal(c.durableMedia.has(t),true);
c.scanAutoPark();assert.equal(writes.length,2,"refusal retains exact token without repeated writes");
cs.workingMode=true;c.changedWork(cs);cs.workingMode=false;c.scanAutoPark();
assert.equal(writes.length,3,"deliberate later open/close allows a new attempt");
c.finishPending(true);assert.equal(cs.token,null);assert.equal(c.durableMedia.has(t),false);
const b=disc("file:///fixture-b.wav"), bs=source("take",b), br=saved("take",bs,b);
resumed(br,b);c.looseSources=[];c.scanAutoPark();assert.equal(writes.length,3,"seated or otherwise not loose: no forced ejection");
c.looseSources=[bs];bs.workingMode=false;bs.parkedOutput=null;c.scanAutoPark();
assert.equal(writes.length,3,"do not remap an unavailable output");
bs.parkedOutput=output;c.scanAutoPark();assert.equal(writes.length,4);
c.finishPending(true);
const first=disc("file:///first.wav"),second=disc("file:///second.wav");
const s1=source("take",first),s2=source("take",second);
resumed(saved("take",s1,first),first);resumed(saved("take",s2,second),second);
s1.workingMode=s2.workingMode=false;c.looseSources=[s1,s2];
c.scanAutoPark();assert.equal(writes.length,5);assert.equal(c.pending.exact,first);
c.finishPending(true);c.scanAutoPark();assert.equal(writes.length,6);assert.equal(c.pending.exact,second);
c.finishPending(true);
const wrong=disc("file:///wrong.wav"),ws=source("take",wrong);
resumed({...saved("take",ws,wrong),receipt:{kind:"take",uri:wrong.ref,identity:"changed"}},wrong);
ws.workingMode=false;c.looseSources=[ws];c.scanAutoPark();
assert.equal(writes.length,6,"original source identity mismatch refused before save");
assert.match(deck,/media:receipt,finish:confirmed/);
assert.match(deck,/media:token,finish:confirmed/);
assert.match(deck,/looseSources:ejectedTakeDisc.windows.concat\(\[ejectedOpticalDisc,px7LooseTape\]\)/);
assert.match(owner,/onDesktopSaveIdleChanged\(\) \{ owner.scheduleAutoPark\(\); \}/);
assert.match(owner,/if \(source.workingMode!==false \|\| marker.attempted/);
const w=Object.freeze({kind:"px9-data-cdr-written",ref:"file:///private/disc.wav",identity:"1:2:3:4:5",
    diameter:130,name:"fixture.wav",writtenReceipt:{kind:"px9-data-cdr-written",uri:"file:///private/disc.wav",
        file_identity:"1:2:3:4:5",blank:{instance:"abcd",stock_id:"stock:data-cdr"},sha256:"fixture"}});
const os=source("optical-written",w),ow=saved("optical-written",os,w);
assert.ok(saves.sameReceipt(ow.receipt,{...ow.receipt,cues:{length:3,0:-1,1:400,2:-1}}),
    "exact native variant sequence does not require JS Array prototype");
resumed(ow,w);os.workingMode=false;c.looseSources=[os];c.scanAutoPark();
assert.equal(writes.length,7,"previously saved written disc auto-parks through same owner");
assert.deepEqual(Array.from(writes[6][1].cues),[900,400,-1],"latest markers captured rather than old saved snapshot");
c.finishPending(true);assert.equal(os.disc,null);
console.log("DESKTOP_MEDIA_PRIOR_DURABLE_AUTO_PARK_PASS");
