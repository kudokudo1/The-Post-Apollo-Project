const assert=require("node:assert/strict"),vm=require("node:vm"),fs=require("node:fs");
const {join}=require("node:path");
const {tmpdir}=require("node:os");
const {spawnSync}=require("node:child_process");
const root=join(__dirname,"../..");
const q=fs.readFileSync(join(root,"widgets/MediaDeckW.qml"),"utf8");
const names=["px7MagazineFitIssue","px7MagazinePhysicalFit","px7MagazineEligible","px7MagazineLooseApproach",
 "px7MagazineEntrance","stagePx7MagazineCassette","exactPx7MagazineStage","verifyPx7MagazineStage",
 "projectPx7LooseTape","finishPx7LooseTape","clearPx7LooseProjection","completePx7MagazineAdmission","finishPx7MouthAction","returnPx7MagazineStage"];
const funcs=names.map(n=>q.match(new RegExp("    function "+n+"\\([^]*?\\n    \\}"))?.[0]);
assert.ok(funcs.every(Boolean));
const tmp=fs.mkdtempSync(join(tmpdir(),"px7-read-only-proof."));
const create=n=>{const p=join(tmp,n);fs.mkdirSync(p);return p;};
const dir=create("shelf"), legacyDir=create("legacy");
function prove(...args){
 const r=spawnSync("/usr/bin/python3",["-B",join(root,"scripts/media/credenza_media_source.py"),...args],{encoding:"utf8"});
 if(r.status===0)return JSON.parse(r.stdout);
 assert.equal(r.status,65,r.stderr);
 return null;
}
const issue=prove("tape",dir);
const screen={width:1000,height:800};
const Qt={LeftButton:1,MiddleButton:4,RightButton:2,point:(x,y)=>({x,y}),rect:(x,y,width,height)=>({x,y,width,height})};
const obj=(id,folder,extra={},width=124.025)=>Object.freeze({id,folder,width,height:width*132.5/225.5,...extra});
const shelf=obj("exact",dir,{folderIdentity:issue.identity});
const legacy=obj("legacy",legacyDir);
const oversize=obj("large",dir,{folderIdentity:issue.identity},132);
const slot={sourceBounds:{width:225.5},bayFitScale:.55,y:20,looseGap:10,catchDepth:55,
 seatDepth:70,place(unused,stage){this.stage=stage;}};
const loose={token:shelf,pose:{x:220,y:202},parkedOutput:screen,acceptsSeat:false,
 retire(receipt){if(this.token!==receipt)return false;this.token=null;return true;},
 returnParkedExact(receipt){return this.token===receipt;}};
const messages=[], commands=[];
const c={slot,Qt,screen,px7Cassette:slot,px7LooseTape:loose,px7MiniDisc:{},recorderFullTapeRoom:true,
 menuOpen:true,recorderControlsReady:true,px7Detached:false,recorderTapeLeft:18,recorderTapeRightLimit:148,shadowOutputHeight:800,dragScreenTop:0,
 px7Magazine:null,px7MagazineStage:null,px7MagazineAdmission:null,px7FolderFingerprints:new WeakMap(),
 px7CassetteAtMouth:null,px7MouthCanFeed:true,px7MouthNotice:"",
 px7MagazineOwnable:()=>true,PhysicalCassette:{valid:x=>!!x},
 px7TapeScreenPoint:p=>({x:220+p.x,y:200+p.y}),notePx7Mouth:x=>messages.push(x),
 Quickshell:{shellPath:x=>x},px7MagazineProof:{exec:x=>commands.push(x),running:false},
 beginHiFiCassetteSeat:()=>false,reportCassetteBayRefusal:()=>{},shelfMediaPortOwner:null};
vm.createContext(c);vm.runInContext(funcs.join("\n"),c);
function backendReply(){return prove(...commands.pop().slice(3));}
try{
 // No cached hover flag; a physically valid drop still stages. Moving the
 // loose pose after catch does not invalidate the exact mechanical custody.
 assert.ok(c.px7MagazinePhysicalFit(shelf));
 assert.ok(!c.px7MagazinePhysicalFit(oversize));
 assert.match(c.px7MagazineFitIssue(oversize),/TOO WIDE/);
 c.shadowOutputHeight=100;
 assert.match(c.px7MagazineFitIssue(shelf),/MOVE DECK UP/);
 c.shadowOutputHeight=800;
 // Representative Standard geometry from the prior witness's ~188px
 // folder cassette, without claiming full-deck compositor measurement.
 slot.bayFitScale=188/225.5;
 c.recorderTapeRightLimit=230;
 assert.ok(c.px7MagazinePhysicalFit(obj("standard",dir,{},188)));
 assert.ok(!c.px7MagazinePhysicalFit(obj("wider",dir,{},190)));
 slot.bayFitScale=.55; c.recorderTapeRightLimit=148;
 c.finishPx7LooseTape(true);
 assert.equal(c.px7MagazineStage.object,shelf);
 assert.equal(commands.at(-1)[3],"tape-exact");
 loose.pose={x:999,y:999};
 const stagedBefore=c.px7MagazineStage;
 c.projectPx7LooseTape();
 c.finishPx7LooseTape(false);
 assert.equal(c.px7MagazineStage,stagedBefore);
 assert.equal(loose.mountedProjection,true);
 c.completePx7MagazineAdmission(backendReply());
 assert.equal(c.px7MagazineStage.directory,issue.identity);
 assert.equal(loose.token,shelf);
 assert.equal(slot.stage,undefined);
 fs.renameSync(dir,join(tmp,"old"));fs.mkdirSync(dir);
 c.px7MouthActionReceipt=shelf;
 assert.equal(c.finishPx7MouthAction(shelf,Qt.MiddleButton),false);
 assert.ok(c.finishPx7MouthAction(shelf,Qt.LeftButton));
 c.completePx7MagazineAdmission(backendReply());
 assert.equal(loose.token,shelf);
 assert.equal(c.px7MagazineStage.object,shelf);
 assert.match(messages.at(-1),/CHANGED/);
 assert.ok(c.finishPx7MouthAction(shelf,Qt.RightButton));
 assert.equal(loose.token,shelf);
 assert.equal(c.px7MagazineStage,null);
 fs.rmdirSync(dir);fs.renameSync(join(tmp,"old"),dir);
 loose.pose={x:220,y:202};
 c.finishPx7LooseTape(true);
 c.completePx7MagazineAdmission(backendReply());
 assert.ok(c.finishPx7MouthAction(shelf,Qt.LeftButton));
 c.completePx7MagazineAdmission(backendReply());
 assert.equal(slot.physicalTape,shelf);assert.equal(loose.token,null);assert.equal(slot.stage,2);
 // Legacy issuance learns a new fingerprint exactly once, independent
 // of whichever unrelated folder Library happens to show.
 loose.token=legacy; c.px7CassetteAtMouth=shelf; c.px7Magazine=[];
 c.finishPx7LooseTape(true);
 assert.equal(commands.at(-1)[3],"tape");
 c.completePx7MagazineAdmission(backendReply());
 c.px7MouthActionReceipt=legacy;
 assert.ok(c.finishPx7MouthAction(legacy,Qt.LeftButton));
 assert.equal(commands.at(-1)[3],"tape-exact");
 c.completePx7MagazineAdmission(backendReply());
 assert.equal(slot.physicalTape,legacy);assert.equal(c.px7Magazine[0],shelf);
 assert.doesNotMatch(funcs.join("\n"), /\b(?:play|startPlayback)\s*\(/);
 assert.match(q,/mountedLeftClick: !!deck\.px7MagazineStage/);
 assert.match(q,/const r=px7Cassette\.stagedLoosePose/);
 const slotSource=fs.readFileSync(join(root,"widgets/MediaDeckPx7Cassette.qml"),"utf8");
 assert.match(slotSource,/visibleProjection: stagedLooseTape \? stagedLoosePose : projection/);
 assert.match(slotSource,/physicalCassette: slot\.stagedLooseTape/);
 console.log("PASS exact Shelf + legacy release without cached hover, replacement refusal, Right return, deliberate two-cassette feed and common fit");
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
