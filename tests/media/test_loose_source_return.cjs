const assert=require("node:assert/strict"),fs=require("node:fs"),os=require("node:os"),path=require("node:path"),cp=require("node:child_process"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const policy=vm.runInNewContext(fs.readFileSync(path.join(root,"widgets/MediaDeckSourceReturnPolicy.js"),"utf8")+"\n({folderSpec,fileSpec,matches})");
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),"physical-source-return-"));
function check(tool,args){const p=cp.spawnSync("python3",["-B",path.join(root,"scripts/media",tool),...args],{encoding:"utf8"});return p.status===0?JSON.parse(p.stdout):null;}
try {
 const folder=path.join(tmp,"source");fs.mkdirSync(folder);
 const file=path.join(folder,"art.png");fs.writeFileSync(file,"exact retained bytes");
 const s=fs.statSync(folder,{bigint:true}), id=s.dev+":"+s.ino;
 const first=check("credenza_media_source.py",["tape-exact",folder,id]);
 const tape=policy.folderSpec({folder,folderIdentity:id});
 assert.ok(policy.matches(tape,first));
 assert.equal(policy.folderSpec({folder}),null);
 const ownerCode=fs.readFileSync(path.join(root,"widgets/MediaDeckW.qml"),"utf8");
 const start=ownerCode.indexOf("function completeLooseSourceReturn(request,proof)");
 const end=ownerCode.indexOf("    Process {",start);
 assert.ok(start>=0&&end>start);
 const notice={notice:""},context={SourceReturn:policy,ejectedTakeDisc:notice};
 vm.createContext(context);vm.runInContext(ownerCode.slice(start,end),context);
 const exact={folder,folderIdentity:id},out={};
 const sourceOwner={token:exact,sourceReturnPending:true,parkedOutput:out,retire(t){if(t!==this.token)return false;this.token=null;return true;}};
 const ret={source:sourceOwner,exact,cassette:true,spec:tape,output:out};
 assert.equal(context.completeLooseSourceReturn(ret,null),false);
 assert.equal(sourceOwner.token,exact);
 sourceOwner.sourceReturnPending=true;
 sourceOwner.token={...exact};
 assert.equal(context.completeLooseSourceReturn(ret,first),false);
 assert.ok(sourceOwner.token);
 sourceOwner.token=exact;sourceOwner.sourceReturnPending=true;
 assert.equal(context.completeLooseSourceReturn(ret,first),true);
 assert.equal(sourceOwner.token,null);
 const f=fs.statSync(file,{bigint:true});
 const fileId=[f.dev,f.ino,f.size,f.mtimeNs,f.ctimeNs].join(":");
 const source={path:file,folder,identity:fileId};
 for (const disc of [{kind:"shelf-file",shelfFile:source},{kind:"library",shelfSource:source},{kind:"dvd",video:{path:file,identity:fileId}}]) {
   const spec=policy.fileSpec(disc);
   assert.ok(policy.matches(spec,check("credenza_disc_source.py",["disc-recheck",spec.path,spec.folder,spec.identity])));
   assert.equal(policy.matches(spec,first),false);
   const proof=check("credenza_disc_source.py",["disc-recheck",spec.path,spec.folder,spec.identity]);
   const source={disc,sourceReturnPending:true,parkedOutput:out,retireExact(e){if(e!==this.disc)return false;this.disc=null;return true;}};
   assert.equal(context.completeLooseSourceReturn({source,exact:disc,cassette:false,spec,output:out},proof),true);
   assert.equal(source.disc,null);
 }
 assert.equal(policy.fileSpec({kind:"data-cdr"}),null);
 assert.equal(policy.fileSpec({kind:"shelf-file",shelfFile:{...source,folder:tmp}}),null);
 fs.renameSync(file,file+".old");fs.writeFileSync(file,"replacement");
 const spec=policy.fileSpec({shelfFile:source});
 assert.equal(policy.matches(spec,check("credenza_disc_source.py",["disc-recheck",spec.path,spec.folder,spec.identity])),false);
 assert.equal(fs.readFileSync(file+".old","utf8"),"exact retained bytes");
 fs.renameSync(folder,folder+"-old");fs.mkdirSync(folder);
 assert.equal(policy.matches(tape,check("credenza_media_source.py",["tape-exact",folder,id])),false);
 console.log("PASS exact loose folder/plain file/audio/DVD source proofs; replacement refused, original bytes kept");
} finally {fs.rmSync(tmp,{recursive:true,force:true});}
