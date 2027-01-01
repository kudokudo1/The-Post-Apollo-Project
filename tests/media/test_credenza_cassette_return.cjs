const assert=require("node:assert/strict"), fs=require("node:fs"), os=require("node:os"), path=require("node:path"), vm=require("node:vm"), cp=require("node:child_process");
const root=path.resolve(__dirname,"../..");
const s=fs.readFileSync(path.join(root,"widgets/CredenzaW.qml"),"utf8");
function source(name) {
    const start=s.indexOf("function "+name+"(");
    assert.ok(start>=0);
    const open=s.indexOf("{",start);
    let depth=1,end=open+1;
    while(depth && end<s.length) {if(s[end]==="{")depth++;if(s[end]==="}")depth--;end++;}
    assert.equal(depth,0); return s.slice(start,end);
}
const dir=fs.mkdtempSync(path.join(os.tmpdir(),"credenza-return-"));
try {
    const target=path.join(dir,"folder");fs.mkdirSync(target);fs.writeFileSync(path.join(target,"art"),"retained");
    const stat=fs.statSync(target,{bigint:true}), identity=stat.dev+":"+stat.ino;
    const helper=path.join(root,"scripts/media/credenza_media_source.py");
    const verify=()=>{const p=cp.spawnSync("python3",["-B",helper,"tape-exact",target,identity],{encoding:"utf8"});return p.status===0?JSON.parse(p.stdout):null;};
    const first=Object.freeze({kind:"tape",media:Object.freeze({folder:target}),folderIdentity:identity});
    const other=Object.freeze({kind:"tape",media:Object.freeze({folder:target}),folderIdentity:identity});
    const SourceReturn=vm.runInNewContext(fs.readFileSync(path.join(root,"widgets/MediaDeckSourceReturnPolicy.js"),"utf8")+"\n({folderSpec,fileSpec,matches})");
    const TopSlot=vm.runInNewContext(fs.readFileSync(path.join(root,"widgets/CredenzaMediaSlotPolicy.js"),"utf8")+"\n({canReceive})");
    const receivingPort={visible:true,point:{x:100,y:100},aperture:180};
    const rect=(x,y,d=60)=>({x:x-d/2,y:y-d/2,width:d,height:d});
    // Round disc can be aimed by the actual center or its previous leading
    // bottom edge with a continuous insertion path; cassette stays edge-only.
    for(const y of [64,70,80,90,100,105]) assert.equal(TopSlot.canReceive(receivingPort,rect(100,y),60,true),true);
    assert.equal(TopSlot.canReceive(receivingPort,rect(100,70),60),true);
    assert.equal(TopSlot.canReceive(receivingPort,rect(100,100),60),false);
    for(const pose of [rect(130,100),rect(100,122),rect(100,58),rect(100,100,181),{...rect(100,100),height:45}])
        assert.equal(TopSlot.canReceive(receivingPort,pose,pose.width,true),false);
    assert.equal(TopSlot.canReceive({...receivingPort,visible:false},rect(100,100),60,true),false);
    const output={}, c={menuOpen:true,soulPickerActive:false,topPort:{visible:true,point:{x:100,y:100},aperture:180},screen:output,topMediaPacket:first,pendingCd:null,pendingTape:null,pendingCassetteIssue:null,pendingFileOutlet:null,SourceReturn,TopSlot};
    const spec=SourceReturn.folderSpec({folder:target,folderIdentity:identity});
    vm.createContext(c);vm.runInContext(source("completeCredenzaCassetteReturn"),c);
    const request={packet:first,output,spec};
    assert.equal(c.completeCredenzaCassetteReturn(request,null),false);
    assert.equal(c.topMediaPacket,first);
    c.topMediaPacket=other;
    assert.equal(c.completeCredenzaCassetteReturn(request,verify()),false);
    assert.equal(c.topMediaPacket,other);
    c.topMediaPacket=first;
    fs.renameSync(target,target+"-old");fs.mkdirSync(target);
    assert.equal(verify(),null);
    assert.equal(c.completeCredenzaCassetteReturn(request,verify()),false);
    assert.equal(c.topMediaPacket,first);
    fs.rmdirSync(target);fs.renameSync(target+"-old",target);
    assert.equal(c.completeCredenzaCassetteReturn(request,verify()),true);
    assert.equal(c.topMediaPacket,null);
    assert.equal(fs.readFileSync(path.join(target,"art"),"utf8"),"retained");
    c.topMediaPacket=other;
    assert.equal(c.completeCredenzaCassetteReturn({packet:other,output,spec},verify()),true);
    assert.equal(c.topMediaPacket,null);
    assert.equal(fs.readFileSync(path.join(target,"art"),"utf8"),"retained");
    // Verify actual shared file carrier admission and repeated eventual return.
    vm.runInContext(source("exactDiscTarget")+"\n"+source("completeCredenzaDiscAdmission")+"\n"+source("offerTopVoice"),c);
    Object.assign(c,{pendingDisc:null,topMediaPreview:null,Quickshell:{shellPath:p=>p},
        shelfDiscAdmission:{exec(command){c.command=command;}}});
    const fpath=path.join(target,"art"), f=fs.statSync(fpath,{bigint:true});
    const fid=[f.dev,f.ino,f.size,f.mtimeNs,f.ctimeNs].join(":");
    const file={path:fpath,folder:target,identity:fid};
    const readFileProof=()=>{const p=cp.spawnSync("python3",["-B",path.join(root,"scripts/media/credenza_disc_source.py"),"disc-recheck",fpath,target,fid],{encoding:"utf8"});return p.status===0?JSON.parse(p.stdout):null;};
    for (const receipt of [{kind:"shelf-file",shelfFile:file,name:"art"},
                            {kind:"library",shelfSource:file,name:"art"},
                            {kind:"dvd",video:{path:fpath,identity:fid},name:"art"}]) {
        const fileSpec=SourceReturn.fileSpec(receipt);
        const sourceOwner={disc:receipt,parkedOutput:output,sourceReturnPending:true,parkedRect:{x:70,y:40,width:60,height:60},
            retireExact(e){if(e!==this.disc)return false;this.disc=null;return true;}};
        sourceOwner.sourceReturnPending=false;
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,true),false);
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,false),true);
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,true),true);
        assert.equal(sourceOwner.sourceReturnPending,true);
        assert.equal(c.command[3],"disc-recheck");
        const firstLoad=c.pendingDisc;c.pendingDisc=null;
        assert.equal(c.completeCredenzaDiscAdmission(firstLoad,null),false);
        assert.equal(sourceOwner.disc,receipt);
        // New center drop applies equally to ordinary files, audio and DVD.
        sourceOwner.parkedRect=rect(106,104);
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,false),true);
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,true),true);
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,true),false);
        const stale=c.pendingDisc;c.pendingDisc=null;sourceOwner.parkedRect=rect(145,100);
        assert.equal(c.completeCredenzaDiscAdmission(stale,readFileProof()),false);
        assert.equal(sourceOwner.disc,receipt);
        sourceOwner.parkedRect=rect(106,104);
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,false),true);
        assert.equal(c.offerTopVoice(sourceOwner,receipt,sourceOwner.parkedRect,true),true);
        const load=c.pendingDisc;c.pendingDisc=null;
        assert.equal(c.completeCredenzaDiscAdmission(load,readFileProof()),true);
        assert.equal(sourceOwner.disc,null);
        assert.equal(c.topMediaPacket.media,receipt);
        assert.equal(c.topMediaPacket.returnable,true);
        assert.equal(c.completeCredenzaCassetteReturn({packet:c.topMediaPacket,output,spec:fileSpec},readFileProof()),true);
        assert.equal(c.topMediaPacket,null);
    }
    assert.equal(fs.readFileSync(fpath,"utf8"),"retained");
    console.log("PASS exact repeated folder, plain file, audio and DVD admission/return; stale source kept and filesystem untouched");
} finally {fs.rmSync(dir,{recursive:true,force:true});}
