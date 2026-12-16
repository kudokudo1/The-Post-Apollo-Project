const test=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), path=require("node:path");
const root=path.resolve(__dirname,"../..");
const read=p=>fs.readFileSync(path.join(root,p),"utf8");
const P=Function(read("services/knowledge/KnowledgeRequestPolicy.js").replace(/^\.pragma library\s*/,"")+"\nreturn {command,begin,event,cancel,ready,outcome,validate,byteCount};")();
const key="Meta-Apollo-Logos-Syntagma/AGENTS.md", id={id:key,revision:"a".repeat(40),blob:"b".repeat(40)};
test("fixed local commands and exact scope",()=>{
    assert.deepEqual(P.command("rules-reader","read",id,"/snapshot"),["read-exact","--snapshot","/snapshot","--scope","rules",key,id.revision,id.blob]);
    assert.deepEqual(P.command("rules-reader","search",{query:"--help"},"/snapshot"),["search","--snapshot","/snapshot","--scope","rules","--query=--help"]);
    for(const [client,op,p,root] of [["soul-reader","read",id,"/snapshot"],["remote","read",id,"/snapshot"],
        ["rules-reader","build",{},"/snapshot"],["rules-reader","read",{...id,id:"../secret.md"},"/snapshot"],
        ["rules-reader","read",{...id,blob:"x"},"/snapshot"],["rules-reader","read",{...id,root:"/etc"},"/snapshot"],
        ["rules-reader","read",id,"relative"],["rules-reader","search",{query:"a\n"},"/snapshot"]])
        assert.equal(P.command(client,op,p,root),null);
});
test("all stream orders, stale and duplicate callbacks, cancellation",()=>{
    for(const order of [["stdout","stderr","exit"],["stdout","exit","stderr"],["stderr","stdout","exit"],["stderr","exit","stdout"],["exit","stdout","stderr"],["exit","stderr","stdout"]]){
        let s=P.begin("1","rules-reader","read");
        assert.equal(P.event(s,"old","stdout",null),s);
        for(let i=0;i<order.length;i++){
            const kind=order[i];s=P.event(s,"1",kind,{code:0,normal:true});
            assert.equal(P.ready(s),i===2);
            assert.equal(P.event(s,"1",kind,{code:9,normal:false}),s);
        }
        assert.equal(P.outcome(s),"READY");
        assert.equal(P.cancel(s,"soul-reader","1","CANCELLED"),s);
        assert.equal(P.cancel(s,"rules-reader","old","CANCELLED"),s);
        assert.equal(P.outcome(P.cancel(s,"rules-reader","1","CANCELLED")),"CANCELLED");
    }
    let s=P.begin("2","rules-reader","read");
    s=P.cancel(s,"rules-reader","2","TIMED_OUT");
    assert.equal(P.outcome(s),"PENDING");
    for(const k of ["exit","stderr","stdout"])s=P.event(s,"2",k,{code:0,normal:true});
    assert.equal(P.outcome(s),"TIMED_OUT");
    let bad=P.begin("3","rules-reader","read");
    for(const k of ["exit","stderr","stdout"])bad=P.event(bad,"3",k,{code:0,normal:false});
    assert.equal(P.outcome(bad),"FAILED");
});
test("bounded responses and real manifest identity parity",()=>{
    const m=JSON.parse(read("services/knowledge/manifest.json"));
    const all=m.collections.flatMap(c=>c.files.map(f=>({...f,id:c.repository.split("/")[1]+"/"+f.path,revision:c.revision})));
    for(const [client,scope] of [["rules-reader","rules"],["soul-reader","soul"]]){
        const rows=all.filter(r=>r.kind==="document");
        const allowed=rows.filter(r=>r.id.startsWith("Meta-Apollo-Logos-Syntagma/")===(scope==="rules"));
        assert.deepEqual(P.validate(client,"list",{},JSON.stringify(rows)).rows,allowed);
        for(const row of allowed)assert.ok(P.command(client,"read",{id:row.id,revision:row.revision,blob:row.blob},"/snapshot"));
        const assets=all.filter(r=>r.kind==="asset"&&r.id.startsWith("Meta-Apollo-Logos-Syntagma/")===(scope==="rules"));
        assert.deepEqual(P.validate(client,"assets",{},JSON.stringify(assets)).rows,assets);
        for(const row of assets)assert.ok(P.command(client,"asset",{id:row.id,revision:row.revision,blob:row.blob},"/snapshot"));
    }
    assert.deepEqual(P.validate("rules-reader","read",id,"π"),{body:"π"});
    assert.equal(P.byteCount("π😀"),6);
    assert.equal(P.validate("rules-reader","read",id,"π".repeat(1048577)),null);
    const reply={kind:"knowledge-search-v1",scope:"rules",query:"test",verifiedDocuments:1,truncated:false,results:[{id:key,revision:id.revision,line:1,excerpt:"test"}]};
    assert.ok(P.validate("rules-reader","search",{query:"test"},JSON.stringify(reply)));
    assert.equal(P.validate("soul-reader","search",{query:"test"},JSON.stringify(reply)),null);
    assert.equal(P.validate("rules-reader","search",{query:"changed"},JSON.stringify(reply)),null);
    const a={...id,id:key.replace(".md",".svg")};
    const receipt={...a,kind:"knowledge-svg-v1",width:1,height:1,bytes:1,base64:"YQ=="};
    assert.ok(P.validate("rules-reader","asset",a,JSON.stringify(receipt)));
    assert.equal(P.validate("rules-reader","asset",a,JSON.stringify({...receipt,blob:"c".repeat(40)})),null);
});
test("demand worker source contract, no runtime enrollment yet",()=>{
    const q=read("services/knowledge/KnowledgeExecution.qml");
    assert.match(q,/pragma Singleton/);assert.match(q,/Loader \{\s*id: workerLoader\s*active: false/);
    assert.equal((q.match(/\bProcess \{/g)||[]).length,1);
    assert.match(q,/Policy.ready\(requestState\)/);
    assert.match(q,/if \(!s.cancel\)/);
    assert.match(q,/workerLoader.active = false;\s*launchArgs = \[\]; parameters = null/);
    assert.match(q,/repeat: false/);
    assert.doesNotMatch(q,/Component\.onCompleted|XMLHttpRequest|FileView/);
});

test("knowledge accounting counts actual boundaries without content",()=>{
    const A=Function(read("services/knowledge/KnowledgeAccounting.js").replace(/^\.pragma library\s*/,"")+";return {create,settle,report};")();
    const b=A.create();
    for(const [status,bytes,start,end] of [["READY",17,100,120],["FAILED",30,120,130],["CANCELLED",0,130,131],["TIMED_OUT",0,131,10131],["INVALID_RESPONSE",44,10131,10130]]){
        b.admitted++;
        assert.equal(A.settle(b,status,bytes,start,end),true);
    }
    assert.deepEqual(A.report(b),{admitted:5,settled:5,ready:1,failed:2,cancelled:1,timedOut:1,launchAttempts:0,acceptedStdoutBytes:17,timed:4,totalMs:10031,maxMs:10000,lastMs:null,clockRejects:1});
    assert.equal(A.settle(b,"READY",1,0,1),false);
    const copy=A.report(b);copy.ready=99;assert.equal(b.ready,1);
});
