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
    const output={}, c={menuOpen:true,soulPickerActive:false,topPort:{visible:true},screen:output,topMediaPacket:first};
    vm.createContext(c);vm.runInContext(source("completeCredenzaCassetteReturn"),c);
    const request={packet:first,output};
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
    assert.equal(c.completeCredenzaCassetteReturn({packet:other,output},verify()),true);
    assert.equal(c.topMediaPacket,null);
    assert.equal(fs.readFileSync(path.join(target,"art"),"utf8"),"retained");
    console.log("PASS repeated return releases only exact mounted receipt, stale/replaced folder kept, filesystem untouched");
} finally {fs.rmSync(dir,{recursive:true,force:true});}
