// One child; only explicit development mode allows bounded successive originals.
// Transport owner supplies write/retire and monotonic tick. No admission grant.
function createController(io, events, protocol=1, development=false) {
    // Only the original mounting host selects a version before start.
    // v2 remains a held negotiation/control path, not native admission.
    if((protocol!==1&&protocol!==2)||(development!==false&&development!==true)||(development&&protocol!==1))throw Error("PROTOCOL");
    const INPUT=32768, OUTPUT=100000, TOTAL=512000, ACTIONS=1024;
    // Slow native work must not spend the entire wire budget at the UI tick rate.
    // Initial poll remains immediate; repeated PENDING polls are paced.
    const PENDING_POLL_MS=500;
    let pollAfter=0;
    let seq=0, bytes=0, partial="", pending=null, now=0, started=0;
    let phase="NEW", epoch=null, lastEpoch=0, corr=null, cancelled=false;
    let attached=false, stepping=false, stopWanted=false, withdrawing=false;
    let cancelSent=false, stopSent=false, used=false, receiving=false, failed=false;
    let expectedExit=false, lastSnapshot=0;
    let submission=null, terminalStatus=null, terminalOutcome=null, closeOutcome=null;
    let receipt=null, identity=null, ending=false;
    let devHistoryBytes=0, devPromptBytes=0;
    const devBytes=s=>encodeURIComponent(s).replace(/%[0-9a-fA-F]{2}|[^%]/g,"x").length;
    let reservation=null, cleanupOnly=false;
    const exact=(o,k)=>o!==null && typeof o==="object" && !Array.isArray(o)
        && Object.keys(o).length===k.length && k.every(x=>Object.prototype.hasOwnProperty.call(o,x));
    const positive=v=>Number.isSafeInteger(v)&&v>0;
    const token=v=>typeof v==="string"&&/^[0-9a-f]{32}$/.test(v);
    function bounded(s,max,empty) {
        if(typeof s!=="string"||s.length>max||(!empty&&!s)||s.indexOf("\x00")>=0)return false;
        try{return encodeURIComponent(s).replace(/%[0-9a-fA-F]{2}|[^%]/g,"x").length<=max;}
        catch(_){return false;}
    }
    function emit(name,...args){if(typeof events[name]==="function")events[name](...args);}
    function fail(){
        if(failed)return false;
        if(development)console.warn("CHERRY_DEV_RUNTIME_FAULT phase="+phase+" operation="+(pending?pending.op:"NONE"));
        failed=true;phase="HOLD";pending=null;partial="";attached=false;receipt=null;
        try{io.retire();}finally{emit("fault",epoch,corr);}
        return false;
    }
    // Sample the same monotonic clock at effect/receipt boundaries, not
    // only on the periodic scheduler tick (which can be delayed by Qt).
    function checkTime(t){
        if(!Number.isFinite(t)||t<now)return fail();
        now=t;
        if(reservation&&now>=(cleanupOnly?reservation.cleanup.deadline:reservation.turn.deadline))return fail();
        if(now-started>=180000||(pending&&now-pending.at>=5000))return fail();
        return true;
    }
    function sampleTime(){
        try{return checkTime(io.monotonicNow());}catch(_){return fail();}
    }
    function send(op,data){
        if(failed||expectedExit||pending||seq>=ACTIONS)return fail();
        if(!sampleTime())return false;
        let raw=JSON.stringify({seq:seq+1,op,data}).replace(/[\u007f-\uffff]/g,c=>"\\u"+c.charCodeAt(0).toString(16).padStart(4,"0"))+"\n";
        if(raw.length>INPUT||bytes+raw.length>TOTAL||!reservedFits(raw.length,1))return fail();
        seq++;bytes+=raw.length;pending={op,seq,at:now};
        try{if(io.write(raw)!==true)return fail();}catch(_){return fail();}
        return true;
    }
    // Bounded lexical pass, then exact schema validation. Python replies
    // use compact ASCII JSON; reject duplicate keys including escaped aliases.
    function decode(s){
        let depth=0, quoted=false, escaped=false, nodes=0;
        for(let i=0;i<s.length;i++){
            const c=s[i];
            if(quoted){if(escaped)escaped=false;else if(c==="\\")escaped=true;else if(c==='"')quoted=false;}
            else if(c==='"'){quoted=true;if(++nodes>64)throw Error("FRAME");}
            else if(c==="{"||c==="["){if(++depth>4)throw Error("FRAME");}
            else if(c==="}"||c==="]"){if(--depth<0)throw Error("FRAME");}
            else if(c===","&&++nodes>64)throw Error("FRAME");
        }
        if(depth||quoted)throw Error("FRAME");
        const o=JSON.parse(s);
        // Python ensure_ascii serializes exactly these compact shapes.
        // Re-encode before consumption to reject duplicate/alternate keys.
        const canonical=JSON.stringify(o).replace(/[\u007f-\uffff]/g,c=>"\\u"+c.charCodeAt(0).toString(16).padStart(4,"0"));
        if(canonical!==s||!exact(o,["seq","result"]))throw Error("FRAME");
        return o;
    }
    function validSnapshot(r){
        if(!exact(r,["epoch","correlation","snapshot"])||r.epoch!==epoch
            ||!exact(r.correlation,["token"])||!corr||r.correlation.token!==corr.token)return false;
        const s=r.snapshot;
        const failure=development && s && s.status==="DEVELOPMENT_FAILED";
        const fields=["sequence","status","text","local_outcome","provisional","native_admitted"];
        if(failure)fields.push("reason");
        return exact(s,fields)
            &&positive(s.sequence)&&s.sequence>lastSnapshot
            &&bounded(s.text,16000,true)&&typeof s.provisional==="boolean"&&typeof s.native_admitted==="boolean"
            &&(development ? (!s.native_admitted && (
                (s.status==="DEVELOPMENT_GENERATING" && s.local_outcome==="UNKNOWN_HOLD" && s.provisional===!!s.text)
                ||(s.status==="DEVELOPMENT_COMPLETE" && s.local_outcome==="DEVELOPMENT_EPHEMERAL" && !s.provisional && !!s.text)
                ||(s.status==="UNKNOWN_HOLD" && s.local_outcome==="UNKNOWN_HOLD" && !s.provisional && !s.text)
                ||(failure && s.local_outcome==="UNKNOWN_HOLD" && !s.provisional && !s.text
                    && ["OLLAMA_TIMEOUT","OLLAMA_UNAVAILABLE","OLLAMA_HTTP_ERROR","OLLAMA_CANCELLED","OLLAMA_STREAM_DEADLINE","OLLAMA_EMPTY_RESPONSE","OLLAMA_STREAM_CONTENT_TYPE","OLLAMA_STREAM_SCHEMA","OLLAMA_STREAM_ERROR","OLLAMA_RESPONSE_MODEL_MISMATCH","OLLAMA_RESPONSE_OUTPUT_LIMIT","OLLAMA_RESPONSE_CONTEXT_LIMIT","OLLAMA_TOOLS_UNAUTHORIZED","OLLAMA_STREAM_TOO_LARGE","OLLAMA_STREAM_LINE_LIMIT","OLLAMA_OUTPUT_TOO_LARGE","OLLAMA_STREAM_AFTER_DONE","OLLAMA_STREAM_TRUNCATED","INVALID_STREAM_JSON","OLLAMA_CONNECTION_LOST","OLLAMA_CONNECTION_CHANGED","REQUEST_BINDING_MISMATCH","DEVELOPMENT_RESPONSE_LIMIT","DEVELOPMENT_INCOMPLETE","DEVELOPMENT_TRANSPORT_FAILURE"].includes(s.reason))))
                : (["PREPARED","LOCAL_RESERVED","GENERATING","STOP_REQUESTED","LOCAL_COMMITTED","UNKNOWN_HOLD"].includes(s.status)
                    &&["UNKNOWN_HOLD","ABORTED_LOCAL","COMMITTED_LOCAL"].includes(s.local_outcome)
                    &&(!s.text||s.native_admitted)));
    }
    function consume(o){
        if(!pending||o.seq!==pending.seq)return fail();
        const op=pending.op,r=o.result;pending=null;
        switch(op){
        case "HELLO":
            if(phase!=="HELLO"||identity!==null||!exact(r,["protocol","ownerId","sessionId","admission","nextTurnAllowed"])
                ||r.protocol!==protocol||!token(r.ownerId)||r.sessionId!==null
                ||r.admission!==(development?"DEVELOPMENT_LOCAL":"HOLD")||r.nextTurnAllowed!==false)return fail();
            identity=Object.freeze({protocol:r.protocol,ownerId:r.ownerId,
                sessionId:null,admission:r.admission,nextTurnAllowed:false});
            phase=ending?"CLOSE":"IDLE";emit("identified",identity);break;
        case "OBSERVE":
            if(typeof r!=="boolean")return fail();
            phase=r?(ending?"CLOSE":"READY"):"HOLD";
            if(!ending)emit("observed",epoch,r);if(!r)return fail();break;
        case "SUBMIT_BEGIN":
            if(r!=="PENDING")return fail();phase="SUBMIT";pollAfter=now;break;
        case "SUBMIT_CANCEL":
            if(r!=="CANCEL_REQUESTED"&&r!=="REFUSED")return fail();
            emit("cancellationFinished",epoch,r);if(r!=="CANCEL_REQUESTED")return fail();
            pollAfter=now;break;
        case "SUBMIT_POLL":
            if(r==="PENDING"){pollAfter=now+PENDING_POLL_MS;break;}
            if(cancelSent){
                if(r!=="UNKNOWN_HOLD")return fail();
                submission="UNKNOWN_HOLD";
                expectedExit=true;phase="EXIT";emit("submissionFinished",epoch,"UNKNOWN_HOLD");break;
            }
            if(["HELD","REFUSED","UNKNOWN_HOLD"].includes(r)){
                submission=r;phase="CLOSE";emit("submissionFinished",epoch,r);break;
            }
            // No independently authenticated v2 acceptance producer exists.
            // Never let an alleged positive receipt fall into the v1 parser.
            if(protocol===2)return fail();
            if(!exact(r,["accepted","correlation"])||r.accepted!==true||!exact(r.correlation,["token"])||!token(r.correlation.token))return fail();
            corr=Object.freeze({token:r.correlation.token});phase="ACCEPTED";
            submission="ACCEPTED";
            if(cancelled||withdrawing){withdrawing=true;submission="UNKNOWN_HOLD";emit("submissionFinished",epoch,"UNKNOWN_HOLD");}
            else emit("submissionFinished",epoch,{accepted:true,correlation:corr});
            break;
        case "ATTACH":
            if(typeof r!=="boolean")return fail();
            attached=r;phase=r?"ACTIVE":"ACCEPTED";
            if(!withdrawing)emit("attachmentFinished",epoch,corr,r);
            if(!r)withdrawing=true;
            break;
        case "STEP_BEGIN":
            if(r!=="PENDING")return fail();stepping=true;pollAfter=now;break;
        case "STEP_POLL":
            if(r==="PENDING"){pollAfter=now+PENDING_POLL_MS;break;}
            if(r!=="DONE")return fail();stepping=false;phase="TAKE";break;
        case "TAKE":
            if(r!==null){
                if(!validSnapshot(r))return fail();
                lastSnapshot=r.snapshot.sequence;
                const terminal=["LOCAL_COMMITTED","DEVELOPMENT_COMPLETE","DEVELOPMENT_FAILED","UNKNOWN_HOLD"].includes(r.snapshot.status);
                if(!withdrawing&&(!stopWanted||terminal||r.snapshot.status==="STOP_REQUESTED"))
                    emit("snapshotReceived",epoch,corr,r.snapshot);
                if(terminal){
                    terminalStatus=r.snapshot.status;terminalOutcome=r.snapshot.local_outcome;
                    attached=false;
                    if(development&&terminalStatus==="DEVELOPMENT_COMPLETE")
                        devHistoryBytes+=devPromptBytes+devBytes(r.snapshot.text);
                    phase=development&&epoch<4&&devHistoryBytes<=12288&&terminalStatus==="DEVELOPMENT_COMPLETE"
                        &&!withdrawing&&!stopWanted&&!ending?"IDLE":"CLOSE";
                    break;
                }
            }
            phase="ACTIVE";break;
        case "STOP":
            if(typeof r!=="boolean")return fail();
            emit("stopFinished",epoch,corr,r);pollAfter=now;break;
        case "WITHDRAW":
            if(r!==true)return fail();attached=false;phase="CLOSE";break;
        case "CLOSE":
            if(!(development?["UNKNOWN_HOLD","DEVELOPMENT_EPHEMERAL"]:["UNKNOWN_HOLD","ABORTED_LOCAL","COMMITTED_LOCAL"]).includes(r))return fail();
            // A contradictory local close report cannot establish a clean original.
            if(terminalOutcome!==null&&r!==terminalOutcome)return fail();
            if((submission===null||submission==="HELD"||submission==="REFUSED")&&r!=="UNKNOWN_HOLD")return fail();
            closeOutcome=r;expectedExit=true;phase="EXIT";break;
        default:return fail();
        }
        return !failed;
    }
    function receive(chunk){
        if(failed||receiving||expectedExit||phase==="NEW"||phase==="REAPED")return fail();
        if(!sampleTime())return false;
        receiving=true;
        try{
            if(typeof chunk!=="string"||chunk.length>TOTAL-bytes||!reservedFits(chunk.length,0))return fail();
            bytes+=chunk.length;
            for(let i=0;i<chunk.length;i++){
                const c=chunk.charCodeAt(i);
                if(c===10){
                    if(!partial)return fail();
                    const o=decode(partial);partial="";
                    if(!sampleTime()||!consume(o))return false;
                    if(expectedExit&&i+1<chunk.length)return fail();
                }else{
                    if(c<32||c>126||partial.length>=OUTPUT-1)return fail();
                    partial+=chunk[i];
                }
            }
            return true;
        }catch(_){return fail();}finally{receiving=false;}
    }
    function start(t){if(phase!=="NEW"||!Number.isFinite(t))return false;started=now=t;phase="HELLO";return send("HELLO",protocol===2?{version:2}:{});}
    function tick(t){
        if(failed||phase==="NEW"||phase==="REAPED")return false;
        if(!checkTime(t))return false;
        if(expectedExit||pending||receiving)return true;
        if(phase==="SUBMIT"){
            if(cancelled&&!cancelSent){cancelSent=true;return send("SUBMIT_CANCEL",{epoch});}
            return now>=pollAfter?send("SUBMIT_POLL",{}):true;
        }
        // Explicit withdrawal and END must send original STOP before
        // waiting for a blocked STEP. View-only detachment belongs to the
        // shared conversation owner and must not call withdrawal.
        if((ending||withdrawing)&&!stopSent&&attached&&phase!=="CLOSE"){
            stopWanted=true;
            stopSent=true;return send("STOP",{correlation:corr});
        }
        if(withdrawing&&corr&&phase!=="CLOSE"){
            if(stepping)return now>=pollAfter?send("STEP_POLL",{}):true;
            return send("WITHDRAW",{correlation:corr});
        }
        if(stopWanted&&!stopSent&&attached){stopSent=true;return send("STOP",{correlation:corr});}
        if(phase==="ACTIVE"){
            if(stepping&&now<pollAfter)return true;
            return send(stepping?"STEP_POLL":"STEP_BEGIN",{});
        }
        if(phase==="TAKE")return send("TAKE",{correlation:corr});
        if(phase==="CLOSE")return send("CLOSE",{});
        return true;
    }
    function observe(v){
        if(v===null){
            if(ending)return "PENDING";
            if(phase==="EXIT"||phase==="REAPED"||phase==="CLOSE"||failed)return "PENDING";
            if(phase==="SUBMIT"||phase==="BEGIN")cancelled=true;
            else if(corr){withdrawing=true;stopWanted=true;}
            // The shared owner can explicitly retire an observed but
            // unsent operation. Close normally after the original pending
            // handshake, rather than treating absence of a token as fault.
            else if(phase!=="NEW"&&!expectedExit)end();
            return "PENDING";
        }
        if(cleanupOnly||ending||phase!=="IDLE"||!positive(v)||v<=lastEpoch)return "REFUSED";
        if(development&&lastEpoch!==0){
            if(lastEpoch>=4||v!==lastEpoch+1||devHistoryBytes>12288||terminalStatus!=="DEVELOPMENT_COMPLETE")return "REFUSED";
            corr=null;used=false;lastSnapshot=0;submission=null;
            terminalStatus=terminalOutcome=null;
        }
        epoch=lastEpoch=v;phase="OBSERVING";return send("OBSERVE",{epoch})?"PENDING":"UNKNOWN_HOLD";
    }
    function submit(model,prompt,v){
        if(cleanupOnly||ending||phase!=="READY"||used||v!==epoch||!bounded(model,256,false)||!bounded(prompt,4096,false))return "REFUSED";
        if(protocol===2&&(model!=="granite3.3:2b"||prompt!=="Reply with READY."))return "REFUSED";
        if(development)devPromptBytes=devBytes(prompt);
        used=true;phase="BEGIN";
        const data=protocol===2?{epoch,model,prompt,expectedRevision:0,previousSettlementRef:null}:{epoch,model,prompt};
        return send("SUBMIT_BEGIN",data)?"PENDING":"UNKNOWN_HOLD";
    }
    function attach(c){
        if(ending||phase!=="ACCEPTED"||c!==corr||cancelled||withdrawing)return false;
        phase="ATTACHING";return send("ATTACH",{correlation:corr})?"PENDING":false;
    }
    function cancelPending(v){
        if(v!==epoch||!["BEGIN","SUBMIT"].includes(phase))return "REFUSED";
        cancelled=true;return "PENDING";
    }
    function stop(c){if(!corr||c!==corr||!attached||stopWanted||failed||expectedExit)return false;stopWanted=true;return "PENDING";}
    function withdraw(c){if(!corr||c!==corr||failed||expectedExit)return false;withdrawing=true;stopWanted=true;return "PENDING";}
    function end(){
        if(failed)return false;
        if(ending||phase==="REAPED"||phase==="EXIT"||phase==="CLOSE")return true;
        ending=true;
        // HELLO/OBSERVE acknowledgements must finish before sending CLOSE.
        // An END before onStarted also spends the new process lifetime.
        if(phase==="NEW"||phase==="HELLO"||phase==="OBSERVING")return true;
        if(phase==="IDLE"||phase==="READY"){phase="CLOSE";return true;}
        if(phase==="BEGIN"||phase==="SUBMIT"){cancelled=true;return true;}
        if(corr){
            withdrawing=true;
            stopWanted=true;
            return true;
        }
        return fail();
    }
    function exit(code,normal){
        if(failed)return false;
        if(!sampleTime()||!expectedExit||pending||partial||code!==0||!normal)return fail();
        phase="REAPED";
        // One-shot child retirement only. No provider release, native grant,
        // session rearm or claim that a hidden acceptance was delivered.
        receipt=Object.freeze({ownerId:identity.ownerId,epoch,correlation:corr,submission,terminalStatus,
            closeOutcome,nextTurnAllowed:false});
        return true;
    }
    function retirement(){return phase==="REAPED"&&!failed?receipt:null;}
    function ownerIdentity(){return failed?null:identity;}
    // R8 internal accounting: remaining cumulative capacity, not a turn
    // reservation, settlement, permission or public wire/UI capability.
    function remainingBudget(){
        if(failed||expectedExit||ending||pending||receiving||reservation
                ||!["IDLE","READY"].includes(phase))return null;
        let t;
        try{t=io.monotonicNow();}catch(_){return null;}
        if(!Number.isFinite(t)||t<now||t-started>=180000)return null;
        return Object.freeze({bytes:TOTAL-bytes,actions:ACTIONS-seq,
            milliseconds:Math.floor(180000-(t-started))});
    }
    function fitsContinuationBudget(turn,cleanup){
        const remaining=remainingBudget();
        const valid=v=>exact(v,["bytes","actions","milliseconds"])
            &&["bytes","actions","milliseconds"].every(k=>positive(v[k]));
        return remaining!==null&&valid(turn)&&valid(cleanup)
            &&["bytes","actions","milliseconds"].every(k=>
                turn[k]<=remaining[k]&&cleanup[k]<=remaining[k]-turn[k]);
    }
    // One original nonrenewable reservation. Internal only: not a v1
    // command, an admission grant, or a provider settlement assertion.
    function reserveContinuationBudget(turn,cleanup){
        if(!fitsContinuationBudget(turn,cleanup)||!sampleTime())return null;
        if(!fitsContinuationBudget(turn,cleanup))return null;
        const limit=Object.freeze({bytes:bytes+turn.bytes,actions:seq+turn.actions,
            deadline:now+turn.milliseconds});
        reservation=Object.freeze({turn:limit,cleanup:Object.freeze({
            bytes:limit.bytes+cleanup.bytes,actions:limit.actions+cleanup.actions,
            deadline:limit.deadline+cleanup.milliseconds})});
        return reservation;
    }
    function reservedFits(extraBytes,extraActions){
        if(!reservation)return true;
        const limit=cleanupOnly?reservation.cleanup:reservation.turn;
        return extraBytes<=limit.bytes-bytes&&extraActions<=limit.actions-seq;
    }
    function beginReservedCleanup(original){
        if(!reservation||original!==reservation||cleanupOnly||failed||expectedExit
                ||pending||receiving)return false;
        // Do not replenish unused turn capacity or permit another SEND.
        // A missed turn deadline is already a fault, not a clean receipt.
        if(!sampleTime())return false;
        cleanupOnly=true;
        return end();
    }
    function state(){return {phase,epoch,failed,expectedExit,ending,bytes,pending:pending?pending.op:null};}
    return {start,tick,observe,submit,attach,cancelPending,stop,withdraw,receive,end,exit,state,retirement,ownerIdentity,remainingBudget,fitsContinuationBudget,reserveContinuationBudget,beginReservedCleanup,fail};
}
