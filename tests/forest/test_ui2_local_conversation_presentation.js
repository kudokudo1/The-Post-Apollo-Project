const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const p=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/forest/ui2/LocalConversationPresentation.js"),"utf8"),p);
const make=()=>{
    const feed={visible:true,conversation:{id:"original"},effectiveScope:"local-view-1",
        streamingTailEnabled:true,showComposer:false,sendEnabled:false,richMessageActions:false,
        loading:false,error:"",messages:[],tail:"",
        clearStreamingTail(){this.tail="";},
        updateStreamingTail(scope,body){
            if(scope!==this.effectiveScope || this.messages.length!==2)return false;
            this.tail=body;return true;
        }};
    return {feed,c:p.createPresentation(feed)};
};
const snap=(sequence,status,text="",local_outcome="UNKNOWN_HOLD",provisional=false,native_admitted=false)=>
    ({sequence,status,text,local_outcome,provisional,native_admitted});
const start=()=>{const {c,feed}=make();c.observe(1);assert.equal(c.attach(1,"Exact public input"),true);return {c,feed};};
let n=0;
function check(name,fn){fn();n++;console.log("PASS",name);}
check("nothing opens or renders from unsolicited packets",()=>{
    const {c,feed}=make();assert.equal(c.receive(1,snap(1,"GENERATING","text","UNKNOWN_HOLD",true,true)),false);
    assert.equal(c.attach(1,"input"),false);assert.equal(feed.messages.length,0);
});
check("attach exact accepted input and one operation",()=>{
    const {c,feed}=start();assert.equal(feed.messages[0].body,"Exact public input");
    assert.equal(c.attach(1,"replacement"),false);
    assert.equal(c.receive(1,snap(1,"PREPARED")),true);assert.equal(feed.messages.length,1);
});
check("actual admission marker required for output; no fixture promotion",()=>{
    const {c,feed}=start();
    assert.equal(c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,false)),false);
    assert.equal(c.state().status,"UNKNOWN_HOLD");assert.equal(feed.messages.length,1);
});
check("coalesced snapshots grow same incoming row and original committed body",()=>{
    const {c,feed}=start();assert.equal(c.receive(1,snap(4,"GENERATING","RE","UNKNOWN_HOLD",true,true)),true);
    const rows=feed.messages;
    assert.equal(c.receive(1,snap(7,"GENERATING","READY","UNKNOWN_HOLD",true,true)),true);
    assert.equal(feed.messages,rows);assert.equal(feed.tail,"READY");
    assert.equal(c.receive(1,snap(9,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true)),true);
    assert.equal(feed.messages,rows);assert.equal(c.state().terminal,true);
    assert.equal(c.receive(1,snap(10,"UNKNOWN_HOLD")),false);assert.equal(feed.tail,"READY");
});
check("STOP observation is not terminal; abort discards provisional answer",()=>{
    const {c,feed}=start();c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,true));
    assert.equal(c.receive(1,snap(2,"STOP_REQUESTED","RE","UNKNOWN_HOLD",true,true)),true);
    assert.equal(c.state().terminal,false);assert.equal(feed.tail,"RE");
    assert.equal(c.receive(1,snap(4,"UNKNOWN_HOLD","","ABORTED_LOCAL",false,true)),true);
    assert.equal(feed.messages.length,1);assert.equal(feed.tail,"");assert.equal(c.state().terminal,true);
});
check("duplicate and stale scope cannot advance original",()=>{
    const {c,feed}=start();c.receive(1,snap(3,"GENERATING","RE","UNKNOWN_HOLD",true,true));
    assert.equal(c.receive(2,snap(4,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true)),false);
    assert.equal(c.receive(1,snap(3,"GENERATING","RE","UNKNOWN_HOLD",true,true)),false);
    assert.equal(c.state().sequence,3);assert.equal(feed.tail,"RE");
});
check("ABA withdrawal clears original and cannot reopen it",()=>{
    const {c,feed}=start();c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,true));
    c.observe(2);c.observe(1);
    assert.equal(c.attach(1,"other"),false);assert.equal(c.receive(1,snap(2,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true)),false);
    assert.equal(feed.messages.length,0);assert.equal(c.state().status,"WITHDRAWN");
});
check("retirement never clears replacement display scope",()=>{
    const {c,feed}=start();feed.effectiveScope="replacement";const rows=[{body:"replacement"}];feed.messages=rows;
    c.observe(2);assert.equal(feed.messages,rows);
    assert.equal(c.receive(1,snap(2,"UNKNOWN_HOLD")),false);assert.equal(feed.messages,rows);
});
check("bad typed snapshot clears partial and is terminal",()=>{
    for(const bad of [
        snap(2,"GENERATING","other","UNKNOWN_HOLD",true,true),
        snap(2,"LOCAL_COMMITTED","READY","UNKNOWN_HOLD",false,true),
        snap(2,"GENERATING","RE"+"é".repeat(8000),"UNKNOWN_HOLD",true,true),
        {...snap(2,"GENERATING","READY","UNKNOWN_HOLD",true,true),extra:true},
        snap(2,"GENERATING","RE\x00","UNKNOWN_HOLD",true,true),
        snap(2,"PREPARED")
    ]){
        const {c,feed}=start();c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,true));
        assert.equal(c.receive(1,bad),false);assert.equal(c.state().status,"UNKNOWN_HOLD");
        assert.equal(feed.messages.length,1);assert.equal(feed.tail,"");
    }
});
check("renderer refusal cannot promote a response",()=>{
    const {c,feed}=start();feed.updateStreamingTail=()=>false;
    assert.equal(c.receive(1,snap(1,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true)),false);
    assert.equal(feed.messages.length,1);assert.equal(c.state().status,"UNKNOWN_HOLD");
});
check("invalid input and hidden view cannot attach",()=>{
    const {c,feed}=make();c.observe(1);
    for(const bad of ["","é".repeat(2049),"a\x00b","\ud800"])assert.equal(c.attach(1,bad),false);
    feed.visible=false;assert.equal(c.attach(1,"prompt"),false);
});
check("owner STOP fence freezes even synchronous late generation; original commit-won may settle",()=>{
    const {c,feed}=start();c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,true));
    const rows=feed.messages;
    assert.equal(c.requestStop(2),false);assert.equal(c.requestStop(1),true);
    assert.equal(c.requestStop(1),false);
    assert.equal(c.receive(1,snap(2,"GENERATING","REA","UNKNOWN_HOLD",true,true)),false);
    assert.equal(c.receive(1,snap(3,"STOP_REQUESTED","READ","UNKNOWN_HOLD",true,true)),true);
    assert.equal(feed.tail,"RE");assert.equal(feed.messages,rows);
    assert.equal(c.state().terminal,false);
    assert.equal(c.receive(1,snap(4,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true)),true);
    assert.equal(feed.tail,"READY");assert.equal(feed.messages,rows);
    assert.equal(c.state().status,"LOCAL_COMMITTED");
});
check("first STOP packet cannot introduce a new provisional row",()=>{
    const {c,feed}=start();
    assert.equal(c.receive(1,snap(1,"STOP_REQUESTED","late","UNKNOWN_HOLD",true,true)),true);
    assert.equal(feed.messages.length,1);assert.equal(feed.tail,"");
    assert.equal(c.receive(1,snap(2,"UNKNOWN_HOLD","","ABORTED_LOCAL",false,true)),true);
    assert.equal(c.state().terminal,true);
});
check("owner STOP then unknown discards partial; withdrawal remains sticky",()=>{
    const {c,feed}=start();c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,true));
    assert.equal(c.requestStop(1),true);
    assert.equal(c.receive(1,snap(2,"UNKNOWN_HOLD","","UNKNOWN_HOLD",false,true)),true);
    assert.equal(feed.messages.length,1);assert.equal(feed.tail,"");
    c.observe(2);assert.equal(c.receive(1,snap(3,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true)),false);
    assert.equal(feed.messages.length,0);
});
check("cheap length guard rejects giant ASCII input and response",()=>{
    const {c}=make();c.observe(1);assert.equal(c.attach(1,"x".repeat(100000)),false);
    assert.equal(c.attach(1,"prompt"),true);
    assert.equal(c.receive(1,snap(1,"GENERATING","x".repeat(100000),"UNKNOWN_HOLD",true,true)),false);
    assert.equal(c.state().status,"UNKNOWN_HOLD");
});
check("observable presentation status distinguishes preparation, provisional, STOP, commit",()=>{
    const {c,feed}=start();
    assert.equal(c.state().displayLabel,"REQUEST ACCEPTED");
    assert.equal(c.receive(1,snap(1,"PREPARED")),true);
    assert.equal(c.state().displayLabel,"REQUEST PREPARED");
    assert.equal(c.receive(1,snap(2,"LOCAL_RESERVED")),true);
    assert.equal(c.state().displayLabel,"LOCAL TURN RESERVED");
    assert.equal(c.receive(1,snap(3,"GENERATING","RE","UNKNOWN_HOLD",true,true)),true);
    assert.equal(c.state().displayLabel,"GENERATING // PROVISIONAL");
    assert.equal(c.state().provisional,true);
    assert.equal(c.requestStop(1),true);
    assert.equal(c.state().displayLabel,"STOP REQUESTED // OUTCOME PENDING");
    assert.equal(c.state().provisional,true);
    assert.equal(c.receive(1,snap(4,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true)),true);
    assert.equal(c.state().displayLabel,"RESPONSE COMPLETE // LOCAL");
    assert.equal(c.state().localOutcome,"COMMITTED_LOCAL");
    assert.equal(c.state().provisional,false);
    assert.equal(feed.tail,"READY");
});
check("terminal label preserves actual local outcome without claiming provider state",()=>{
    const cases=[["ABORTED_LOCAL","LOCAL TURN ABORTED // PROVIDER STATE UNKNOWN"],
        ["COMMITTED_LOCAL","LOCAL TURN COMMITTED // RESPONSE UNAVAILABLE"],
        ["UNKNOWN_HOLD","OUTCOME UNKNOWN // NO AUTOMATIC RETRY"]];
    for(const [outcome,label] of cases){
        const {c,feed}=start();
        c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,true));
        c.requestStop(1);
        assert.equal(c.receive(1,snap(2,"UNKNOWN_HOLD","",outcome,false,true)),true);
        assert.equal(c.state().displayLabel,label);
        assert.equal(c.state().localOutcome,outcome);
        assert.equal(c.state().provisional,false);
        assert.equal(feed.tail,"");
        c.observe(2);
        assert.equal(c.state().displayLabel,"VIEW WITHDRAWN");
        assert.equal(c.state().localOutcome,"UNKNOWN_HOLD");
        assert.equal(c.state().nativeAdmitted,false);
    }
});
check("malformed committed packet cannot manufacture a local outcome label",()=>{
    const {c,feed}=start();
    assert.equal(c.receive(1,snap(1,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,false)),false);
    assert.equal(c.state().displayLabel,"OUTCOME UNKNOWN // NO AUTOMATIC RETRY");
    assert.equal(c.state().localOutcome,"UNKNOWN_HOLD");
    assert.equal(feed.tail,"");
});
check("completed turn exports exact final body, not streaming baseline",()=>{
    const {c,feed}=start();
    assert.equal(c.completedRows(1),null);
    c.receive(1,snap(1,"GENERATING","RE","UNKNOWN_HOLD",true,true));
    assert.equal(c.completedRows(1),null);
    c.receive(1,snap(2,"LOCAL_COMMITTED","READY","COMMITTED_LOCAL",false,true));
    assert.equal(c.completedRows(2),null);
    const rows=c.completedRows(1);
    assert.equal(rows.length,2);assert.equal(rows[1].body,"READY");
    rows[1].body="changed";assert.equal(c.completedRows(1)[1].body,"READY");
    c.withdraw(1);assert.equal(c.completedRows(1),null);
});
check("explicit current session prefix retains completed turns and fences old response",()=>{
    const {c,feed}=start();
    c.receive(1,snap(1,"LOCAL_COMMITTED","First answer","COMMITTED_LOCAL",false,true));
    const prior=c.completedRows(1);
    // Independent owner changes to the next operation; materialize exact
    // final body into existing feed before opening its next streaming tail.
    feed.messages=prior;
    feed.clearStreamingTail();
    feed.effectiveScope="local-view-2";
    feed.updateStreamingTail=function(scope,body){
        if(scope!==this.effectiveScope||this.messages.length!==4)return false;
        this.tail=body;return true;
    };
    const next=p.createPresentation(feed,prior);next.observe(2);
    assert.equal(next.attach(2,"Second input"),true);
    assert.equal(feed.messages.length,3);
    assert.equal(c.receive(1,snap(2,"LOCAL_COMMITTED","late","COMMITTED_LOCAL",false,true)),false);
    assert.equal(next.receive(2,snap(1,"GENERATING","Second","UNKNOWN_HOLD",true,true)),true);
    const stable=feed.messages;
    assert.equal(next.receive(2,snap(2,"LOCAL_COMMITTED","Second answer","COMMITTED_LOCAL",false,true)),true);
    assert.equal(feed.messages,stable);
    const full=next.completedRows(2);
    assert.equal(full.length,4);assert.equal(full[1].body,"First answer");
    assert.equal(full[3].body,"Second answer");
});
check("unqualified prefix or mismatched feed cannot attach",()=>{
    for(const prior of [[{direction:"incoming",body:"x"}],
        [{direction:"outgoing",body:"x"},{direction:"incoming",body:""}],
        [{direction:"outgoing",body:"x"},{direction:"incoming",body:"a".repeat(16001)}]]){
        const {feed}=make();feed.messages=prior;
        const c=p.createPresentation(feed,prior);c.observe(1);
        assert.equal(c.attach(1,"next"),false);
    }
    const {feed}=make();
    const c=p.createPresentation(feed,[{direction:"outgoing",body:"x"},{direction:"incoming",body:"y"}]);
    c.observe(1);assert.equal(c.attach(1,"next"),false);
});
check("unknown or aborted next turn preserves completed prefix but cannot export a new completed turn",()=>{
    const {feed}=make();
    const prior=[{direction:"outgoing",body:"old"},{direction:"incoming",body:"answer"}];
    feed.messages=prior;
    feed.updateStreamingTail=function(scope,body){this.tail=body;return true;};
    const c=p.createPresentation(feed,prior);c.observe(1);
    assert.equal(c.attach(1,"next"),true);
    c.receive(1,snap(1,"GENERATING","partial","UNKNOWN_HOLD",true,true));
    c.receive(1,snap(2,"UNKNOWN_HOLD","","ABORTED_LOCAL",false,true));
    assert.equal(feed.messages.length,3);assert.equal(feed.messages[1].body,"answer");
    assert.equal(feed.tail,"");assert.equal(c.completedRows(1),null);
});
console.log("UI2_REAL_PRESENTATION_PASS",n);
