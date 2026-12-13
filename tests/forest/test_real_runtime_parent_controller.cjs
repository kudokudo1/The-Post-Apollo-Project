const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../services/forest/ForestRuntimeParentController.js"),"utf8"),ctx);
const hello={protocol:1,ownerId:"b".repeat(32),sessionId:null,admission:"HOLD",nextTurnAllowed:false};
function fixture(autoHello=true,protocol=1){
    const sent=[],events=[];let retired=0,t=0;
    const names=["identified","observed","submissionFinished","attachmentFinished","snapshotReceived","cancellationFinished","stopFinished","fault"];
    const c=ctx.createController({monotonicNow:()=>t,write:s=>{sent.push(JSON.parse(s));return true;},retire:()=>retired++},Object.fromEntries(names.map(n=>[n,(...a)=>events.push([n,...a])])),protocol);
    c.start(0);
    function reply(result){const raw=JSON.stringify({seq:sent.at(-1).seq,result})+"\n";return c.receive(raw);}
    if(autoHello){assert.equal(sent.at(-1).op,"HELLO");assert.equal(reply({...hello,protocol}),true);}
    function tick(ms=25){return c.tick(t+=ms);}
    function begin(){assert.equal(c.observe(1),"PENDING");assert.equal(reply(true),true);assert.equal(c.submit("model","draft",1),"PENDING");assert.equal(reply("PENDING"),true);}
    return {c,sent,events,reply,tick,begin,elapse:ms=>{t+=ms;},retired:()=>retired};
}
const accepted={accepted:true,correlation:{token:"a".repeat(32)}};
{
    const f=fixture();f.begin();f.tick();assert.equal(f.sent.at(-1).op,"SUBMIT_POLL");
    assert.equal(f.reply("HELD"),true);assert.equal(f.events.at(-1)[2],"HELD");
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");f.reply("UNKNOWN_HOLD");
    assert.equal(f.c.retirement(),null);
    assert.equal(f.c.exit(0,true),true);assert.equal(f.c.state().phase,"REAPED");
    const receipt=f.c.retirement();
    assert.equal(receipt.ownerId,hello.ownerId);assert.equal(receipt.epoch,1);assert.equal(receipt.correlation,null);
    assert.equal(receipt.submission,"HELD");assert.equal(receipt.terminalStatus,null);
    assert.equal(receipt.closeOutcome,"UNKNOWN_HOLD");assert.equal(receipt.nextTurnAllowed,false);
    assert.ok(Object.isFrozen(receipt));assert.equal(f.c.observe(2),"REFUSED");
}
{
    const f=fixture();f.begin();assert.equal(f.c.cancelPending(1),"PENDING");f.tick();
    assert.equal(f.sent.at(-1).op,"SUBMIT_CANCEL");f.reply("CANCEL_REQUESTED");
    f.tick();f.reply("PENDING");f.tick(500);f.reply("UNKNOWN_HOLD");
    assert.equal(f.c.exit(0,true),true);
    assert.equal(f.events.some(e=>e[2]?.accepted),false);
    assert.equal(f.c.retirement().submission,"UNKNOWN_HOLD");
    assert.equal(f.c.retirement().closeOutcome,null);
}
{
    const f=fixture();f.begin();f.tick();f.c.cancelPending(1);f.reply(accepted);
    assert.equal(f.events.at(-1)[2],"UNKNOWN_HOLD");f.tick();
    assert.equal(f.sent.at(-1).op,"WITHDRAW");f.reply(true);f.tick();
    assert.equal(f.sent.at(-1).op,"CLOSE");
}
{
    const f=fixture();f.begin();f.tick();f.reply(accepted);
    const corr=f.events.at(-1)[2].correlation;
    assert.equal(f.c.attach({token:corr.token}),false);
    assert.equal(f.c.attach(corr),"PENDING");f.reply(true);
    assert.equal(f.events.at(-1)[2],corr);
    f.tick();assert.equal(f.sent.at(-1).op,"STEP_BEGIN");f.reply("PENDING");
    f.c.stop(corr);f.tick();assert.equal(f.sent.at(-1).op,"STOP");f.reply(true);
    f.tick();assert.equal(f.sent.at(-1).op,"STEP_POLL");f.reply("DONE");
    f.tick();assert.equal(f.sent.at(-1).op,"TAKE");
    f.reply({epoch:1,correlation:{token:corr.token},snapshot:{sequence:1,status:"UNKNOWN_HOLD",text:"",local_outcome:"ABORTED_LOCAL",provisional:false,native_admitted:false}});
    assert.equal(f.events.at(-1)[2],corr);
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");
    assert.equal(f.reply("ABORTED_LOCAL"),true);
    assert.equal(f.c.retirement(),null);
    assert.equal(f.c.exit(0,true),true);
    const receipt=f.c.retirement();
    assert.equal(receipt.correlation,corr);
    assert.equal(receipt.terminalStatus,"UNKNOWN_HOLD");
    assert.equal(receipt.closeOutcome,"ABORTED_LOCAL");
    assert.equal(receipt.nextTurnAllowed,false);
}
{
    const f=fixture();f.c.observe(1);assert.equal(f.c.receive('{"seq":2,"seq":2,"result":true}\n'),false);assert.equal(f.retired(),1);
}
{
    const f=fixture();f.c.observe(1);assert.equal(f.c.tick(5000),false);assert.equal(f.retired(),1);
}
{
    const f=fixture();f.c.observe(1);assert.equal(f.c.receive('{"seq":2,'),true);assert.equal(f.c.receive('"result":true}\n'),true);
    assert.equal(f.c.state().phase,"READY");
}
{
    const f=fixture();f.begin();f.tick();f.reply(accepted);
    const corr=f.events.at(-1)[2].correlation;
    f.c.attach(corr);f.reply(true);
    f.tick();f.reply("PENDING");f.tick();f.reply("DONE");f.tick();
    f.reply({epoch:1,correlation:{token:corr.token},snapshot:{sequence:1,status:"UNKNOWN_HOLD",text:"",local_outcome:"ABORTED_LOCAL",provisional:false,native_admitted:false}});
    f.tick();assert.equal(f.reply("COMMITTED_LOCAL"),false);
    assert.equal(f.c.retirement(),null);assert.equal(f.retired(),1);
}
{
    const f=fixture();f.begin();f.tick();f.reply("HELD");f.tick();f.reply("UNKNOWN_HOLD");
    assert.equal(f.c.exit(1,true),false);assert.equal(f.c.retirement(),null);
}
{
    const f=fixture(false);
    assert.equal(f.c.ownerIdentity(),null);
    assert.equal(f.c.observe(1),"REFUSED");
    assert.equal(f.c.submit("model","draft",1),"REFUSED");
    assert.equal(f.reply(hello),true);
    assert.equal(f.c.ownerIdentity().ownerId,hello.ownerId);
    assert.ok(Object.isFrozen(f.c.ownerIdentity()));
    assert.equal(f.events.at(-1)[0],"identified");
    assert.equal(f.c.observe(1),"PENDING");
}
{
    for(const bad of [{...hello,protocol:2},{...hello,sessionId:"invented"},
        {...hello,admission:"READY"},{...hello,nextTurnAllowed:true}]){
        const f=fixture(false);assert.equal(f.reply(bad),false);
        assert.equal(f.c.ownerIdentity(),null);assert.equal(f.retired(),1);
    }
}
{
    const f=fixture(false);assert.equal(f.c.tick(5000),false);
    assert.equal(f.c.ownerIdentity(),null);assert.equal(f.retired(),1);
}
{
    const f=fixture();
    assert.equal(f.c.end(),true);assert.equal(f.c.end(),true);
    assert.equal(f.c.observe(1),"REFUSED");assert.equal(f.c.submit("model","draft",1),"REFUSED");
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");
    f.reply("UNKNOWN_HOLD");assert.equal(f.c.retirement(),null);
    assert.equal(f.c.exit(0,true),true);
    assert.equal(f.c.retirement().submission,null);
    assert.equal(f.c.retirement().nextTurnAllowed,false);
    assert.equal(f.retired(),0);
}
{
    const f=fixture(false);
    assert.equal(f.c.end(),true);assert.equal(f.reply(hello),true);
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");
    f.reply("UNKNOWN_HOLD");assert.equal(f.c.exit(0,true),true);
    assert.equal(f.c.retirement().ownerId,hello.ownerId);
}
{
    const f=fixture();f.c.observe(1);
    assert.equal(f.c.end(),true);assert.equal(f.reply(true),true);
    assert.equal(f.events.some(e=>e[0]==="observed"),false);
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");
    f.reply("UNKNOWN_HOLD");assert.equal(f.c.exit(0,true),true);
}
{
    const f=fixture();f.begin();assert.equal(f.c.end(),true);f.tick();
    assert.equal(f.sent.at(-1).op,"SUBMIT_CANCEL");f.reply("CANCEL_REQUESTED");
    f.tick();f.reply("UNKNOWN_HOLD");assert.equal(f.c.exit(0,true),true);
    assert.equal(f.c.retirement().submission,"UNKNOWN_HOLD");
    assert.equal(f.events.some(e=>e[2]?.accepted),false);
}
{
    const f=fixture();f.begin();f.tick();f.reply(accepted);
    const corr=f.events.at(-1)[2].correlation;
    f.c.attach(corr);f.reply(true);f.tick();f.reply("PENDING");
    assert.equal(f.c.end(),true);f.tick();
    assert.equal(f.sent.at(-1).op,"STOP");f.reply(true);
    f.tick();assert.equal(f.sent.at(-1).op,"STEP_POLL");f.reply("DONE");
    f.tick();assert.equal(f.sent.at(-1).op,"WITHDRAW");f.reply(true);
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");f.reply("ABORTED_LOCAL");
    assert.equal(f.c.exit(0,true),true);
    assert.equal(f.c.retirement().correlation,corr);
    assert.equal(f.c.retirement().nextTurnAllowed,false);
}
{
    const f=fixture();f.begin();f.tick();f.reply("PENDING");
    const first=f.sent.length;
    for(let i=0;i<19;i++)f.tick();
    assert.equal(f.sent.length,first);
    f.tick();assert.equal(f.sent.at(-1).op,"SUBMIT_POLL");
    f.reply("PENDING");
    const second=f.sent.length;
    assert.equal(f.c.cancelPending(1),"PENDING");
    f.tick();assert.equal(f.sent.length,second+1);
    assert.equal(f.sent.at(-1).op,"SUBMIT_CANCEL");
    f.reply("CANCEL_REQUESTED");f.tick();
    assert.equal(f.sent.at(-1).op,"SUBMIT_POLL");
    f.reply("UNKNOWN_HOLD");assert.equal(f.c.exit(0,true),true);
}
{
    const f=fixture();f.begin();f.tick();f.reply(accepted);
    const corr=f.events.at(-1)[2].correlation;
    f.c.attach(corr);f.reply(true);f.tick();f.reply("PENDING");
    f.tick();f.reply("PENDING");
    const first=f.sent.length;
    // 150 seconds of responsive PENDING acknowledgements; no lifetime renewal.
    for(let j=0;j<300;j++){
        for(let i=0;i<19;i++)f.tick();
        assert.equal(f.sent.length,first+j);
        f.tick();assert.equal(f.sent.at(-1).op,"STEP_POLL");
        assert.equal(f.reply("PENDING"),true);
    }
    assert.equal(f.retired(),0);assert.ok(f.sent.length>256);
    assert.equal(f.c.stop(corr),"PENDING");f.tick();
    assert.equal(f.sent.at(-1).op,"STOP");f.reply(true);
    f.tick();assert.equal(f.sent.at(-1).op,"STEP_POLL");f.reply("DONE");
    f.tick();assert.equal(f.sent.at(-1).op,"TAKE");
    f.reply({epoch:1,correlation:{token:corr.token},snapshot:{sequence:1,status:"UNKNOWN_HOLD",text:"",local_outcome:"ABORTED_LOCAL",provisional:false,native_admitted:false}});
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");f.reply("ABORTED_LOCAL");
    assert.equal(f.c.exit(0,true),true);
}
{
    const f=fixture();f.begin();f.tick();f.reply("PENDING");
    for(let i=0;i<100;i++){f.tick(500);f.reply("PENDING");}
    assert.equal(f.c.tick(180000),false);assert.equal(f.retired(),1);
}
{
    for(const action of ["withdraw","observe"]){
        const f=fixture();f.begin();f.tick();f.reply(accepted);
        const corr=f.events.at(-1)[2].correlation;
        f.c.attach(corr);f.reply(true);f.tick();f.reply("PENDING");
        f.tick();f.reply("PENDING");
        assert.equal(f.c.withdraw({token:corr.token}),false);
        assert.equal(action==="withdraw"?f.c.withdraw(corr):f.c.observe(null),"PENDING");
        // Bypass pending-poll pacing for explicit original withdrawal.
        f.tick();assert.equal(f.sent.at(-1).op,"STOP");f.reply(true);
        f.tick();assert.equal(f.sent.at(-1).op,"STEP_POLL");f.reply("DONE");
        f.tick();assert.equal(f.sent.at(-1).op,"WITHDRAW");f.reply(true);
        f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");f.reply("ABORTED_LOCAL");
        assert.equal(f.c.exit(0,true),true);
        assert.equal(f.c.retirement().correlation,corr);
        assert.equal(f.c.retirement().nextTurnAllowed,false);
        assert.equal(f.events.some(e=>e[0]==="snapshotReceived"),false);
        assert.equal(f.sent.filter(x=>x.op==="STOP").length,1);
    }
}
{
    for(const ready of [false,true]){
        const f=fixture();assert.equal(f.c.observe(1),"PENDING");
        if(ready)assert.equal(f.reply(true),true);
        assert.equal(f.c.observe(null),"PENDING");
        assert.equal(f.c.state().ending,true);
        assert.equal(f.c.observe(2),"REFUSED");
        assert.equal(f.c.submit("model","draft",1),"REFUSED");
        if(!ready){
            assert.equal(f.reply(true),true);
            assert.equal(f.events.some(e=>e[0]==="observed"),false);
        }
        f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");
        assert.equal(f.reply("UNKNOWN_HOLD"),true);
        assert.equal(f.c.exit(0,true),true);
        assert.equal(f.c.retirement().epoch,1);
        assert.equal(f.c.retirement().submission,null);
        assert.equal(f.c.retirement().nextTurnAllowed,false);
        assert.equal(f.retired(),0);
    }
}
{
    // A valid HELLO arriving after its deadline cannot win against a
    // delayed scheduler tick.
    const f=fixture(false);f.elapse(5000);
    assert.equal(f.reply(hello),false);assert.equal(f.retired(),1);
    assert.equal(f.c.ownerIdentity(),null);
}
{
    // A fragment received in time cannot renew the original frame deadline.
    const f=fixture();f.c.observe(1);f.elapse(4999);
    assert.equal(f.c.receive('{"seq":2,'),true);f.elapse(1);
    assert.equal(f.c.receive('"result":true}\n'),false);
    assert.equal(f.events.some(e=>e[0]==="observed"),false);
}
{
    // Send timestamp must be sampled at actual command issue, not last tick.
    const f=fixture();f.elapse(4000);f.c.observe(1);f.elapse(4999);
    assert.equal(f.reply(true),true);assert.equal(f.c.state().phase,"READY");
}
{
    // No command may be issued after the absolute lifetime without a tick.
    const f=fixture();f.elapse(180000);const count=f.sent.length;
    assert.equal(f.c.observe(1),"UNKNOWN_HOLD");
    assert.equal(f.sent.length,count);assert.equal(f.retired(),1);
}
{
    // Clean exit cannot create a receipt after the absolute lifetime.
    const f=fixture();f.c.end();f.tick();f.reply("UNKNOWN_HOLD");
    f.elapse(180000);assert.equal(f.c.exit(0,true),false);
    assert.equal(f.c.retirement(),null);
}
{
    const f=fixture();
    const before=f.c.remainingBudget();
    assert.equal(before.bytes,512000-f.c.state().bytes);
    assert.equal(before.actions,1023);
    const cleanup={bytes:1024,actions:4,milliseconds:10000};
    const turn={bytes:before.bytes-cleanup.bytes,actions:before.actions-cleanup.actions,
        milliseconds:before.milliseconds-cleanup.milliseconds};
    assert.equal(f.c.fitsContinuationBudget(turn,cleanup),true);
    for(const key of ["bytes","actions","milliseconds"]){
        assert.equal(f.c.fitsContinuationBudget({...turn,[key]:turn[key]+1},cleanup),false);
    }
    assert.equal(f.c.fitsContinuationBudget({...turn,bytes:true},cleanup),false);
    assert.equal(f.c.fitsContinuationBudget(turn,{...cleanup,bytes:0}),false);
    f.elapse(1);
    assert.equal(f.c.fitsContinuationBudget(turn,cleanup),false);
    assert.equal(f.c.observe(1),"PENDING");
    assert.equal(f.c.remainingBudget(),null);
    f.reply(true);
    const after=f.c.remainingBudget();
    assert.ok(after.bytes<before.bytes);
    assert.equal(after.actions,before.actions-1);
    assert.ok(after.milliseconds<before.milliseconds);
    assert.equal(f.c.end(),true);
    assert.equal(f.c.remainingBudget(),null);
}
{
    const f=fixture();
    const turn={bytes:2000,actions:10,milliseconds:5000};
    const cleanup={bytes:1000,actions:4,milliseconds:10000};
    const reservation=f.c.reserveContinuationBudget(turn,cleanup);
    assert.ok(reservation&&Object.isFrozen(reservation.turn)&&Object.isFrozen(reservation.cleanup));
    assert.equal(f.c.reserveContinuationBudget(turn,cleanup),null);
    assert.equal(f.c.remainingBudget(),null);
    turn.bytes=500000;
    assert.notEqual(reservation.turn.bytes,turn.bytes);
    assert.equal(f.c.beginReservedCleanup({...reservation}),false);
    assert.equal(f.c.beginReservedCleanup(reservation),true);
    assert.equal(f.c.beginReservedCleanup(reservation),false);
    assert.equal(f.c.observe(1),"REFUSED");
    f.tick();assert.equal(f.sent.at(-1).op,"CLOSE");
    assert.equal(f.reply("UNKNOWN_HOLD"),true);
    assert.equal(f.c.exit(0,true),true);
    assert.equal(f.c.retirement().nextTurnAllowed,false);
}
{
    const f=fixture();
    const reservation=f.c.reserveContinuationBudget(
        {bytes:2000,actions:10,milliseconds:100},
        {bytes:1000,actions:4,milliseconds:10000});
    assert.ok(reservation);
    f.elapse(100);
    assert.equal(f.c.beginReservedCleanup(reservation),false);
    assert.equal(f.retired(),1);
}
{
    const f=fixture();
    const reservation=f.c.reserveContinuationBudget(
        {bytes:1,actions:1,milliseconds:1000},
        {bytes:1000,actions:4,milliseconds:10000});
    assert.ok(reservation);
    const count=f.sent.length;
    assert.equal(f.c.observe(1),"UNKNOWN_HOLD");
    assert.equal(f.sent.length,count);
    assert.equal(f.retired(),1);
}
{
    const f=fixture(true,2);
    assert.equal(f.sent[0].data.version,2);
    assert.equal(f.c.ownerIdentity().protocol,2);
    assert.equal(f.c.observe(1),"PENDING");f.reply(true);
    assert.equal(f.c.submit("model","draft",1),"REFUSED");
    assert.equal(f.c.submit("granite3.3:2b","Reply with READY.",1),"PENDING");
    assert.deepEqual(f.sent.at(-1).data,{epoch:1,model:"granite3.3:2b",
        prompt:"Reply with READY.",expectedRevision:0,previousSettlementRef:null});
    f.reply("PENDING");f.tick();f.reply("HELD");
    assert.equal(f.events.at(-1)[2],"HELD");
    f.tick();f.reply("UNKNOWN_HOLD");assert.equal(f.c.exit(0,true),true);
    assert.equal(f.c.retirement().nextTurnAllowed,false);
}
{
    const f=fixture(false,2);
    assert.equal(f.reply(hello),false);assert.equal(f.retired(),1);
    assert.equal(f.c.ownerIdentity(),null);
}
{
    const f=fixture(true,2);
    f.c.observe(1);f.reply(true);f.c.submit("granite3.3:2b","Reply with READY.",1);
    f.reply("PENDING");f.tick();
    assert.equal(f.reply(accepted),false);
    assert.equal(f.events.some(e=>e[0]==="submissionFinished"),false);
}
console.log("36 Runtime parent controller cases PASS");
