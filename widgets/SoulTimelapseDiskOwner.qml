import QtQuick
import Quickshell
import Quickshell.Io
import "SoulTimelapsePolicy.js" as Timelapse

// Bounded asynchronous, serial journal transport. Only explicit recording
// enqueues artwork. Drawing never waits on disk. A saturated/failed queue
// pauses rather than dropping frames silently or rewriting a prior receipt.
Item{
    id:owner
    required property var doc
    property var queue:[]
    property int queuedBytes:0
    property var flight:null
    property var receipts:({})
    property var notices:({})
    property var byteCounts:({})
    readonly property int maxQueuedBytes:16*1024*1024
    readonly property int maxQueuedFrames:32
    property var frameCallback:null
    function readFrame(record,index,callback){
        if(frameCallback||!callback)return false;
        frameCallback=callback;
        if(frameReader.request(record,index))return true;
        frameCallback=null;return false;
    }
    SoulTimelapseFrameReader{
        id:frameReader
        onReceived:r=>{const f=owner.frameCallback;owner.frameCallback=null;if(f)f(Timelapse.materialize(r.record,0,r.assetSources??{}));}
        onRefused:reason=>{const f=owner.frameCallback;owner.frameCallback=null;if(f)f(null);}
    }
    function pendingFor(id){return flight?.id===id||queue.some(q=>q.id===id);}
    function noticeFor(id){return notices[id]??"";}
    function bytesFor(id){return byteCounts[id]??0;}
    function setNotice(id,text){notices=Object.assign({},notices,{[id]:text});}
    function enqueue(id,base,checkpoint,resume=false){
        const serialized=JSON.stringify(checkpoint),bytes=Timelapse.utf8(serialized);
        if(bytes>2*1024*1024-1024||queue.length>=maxQueuedFrames||queuedBytes+bytes>maxQueuedBytes){
            setNotice(id,"TIMELAPSE PAUSED // WRITER BACKPRESSURE OR CHECKPOINT SIZE; PREVIOUS FRAMES RETAINED");return false;
        }
        const item={id:id,base:base,checkpoint:serialized,bytes:bytes,resume:resume};
        queue=queue.concat([item]);queuedBytes+=bytes;
        idle.stop();Qt.callLater(pump);return true;
    }
    function validReceipt(r){return r?.version===2&&/^[a-f0-9]{32}$/.test(r.sessionId)&&Number.isSafeInteger(r.frameCount)&&r.frameCount>=0&&/^[a-f0-9]{64}$/.test(r.headSha256);}
    function pump(){
        if(flight||!queue.length)return;
        if(!worker.running){worker.running=true;return;}
        if(!ready)return;
        const item=queue[0];queue=queue.slice(1);queuedBytes-=item.bytes;
        const base=receipts[item.id]??item.base;
        flight=Object.assign({},item,{base:base,phase:item.resume&&validReceipt(base)?"status":"append"});
        if(flight.phase==="status")write({operation:"timelapse-status",receipt:base});
        else append();
    }
    function write(request){deadline.restart();worker.write(JSON.stringify(request)+"\n");}
    function append(){
        if(!flight)return;
        const b=flight.base;let request={operation:"timelapse-start",checkpoint:JSON.parse(flight.checkpoint)};
        if(validReceipt(b))request={operation:"timelapse-append",receipt:Object.assign({},b,{enabled:true,paused:false}),checkpoint:request.checkpoint};
        else if(b?.version===1)request.legacy=b;
        flight=Object.assign({},flight,{phase:"append"});write(request);
    }
    function fail(reason,result=null){
        if(!flight)return;
        const item=flight;flight=null;deadline.stop();
        const retained=validReceipt(result?.receipt)?result.receipt:null;
        if(retained)receipts=Object.assign({},receipts,{[item.id]:retained});
        const lost=queue.filter(q=>q.id===item.id);queue=queue.filter(q=>q.id!==item.id);
        queuedBytes-=lost.reduce((total,q)=>total+q.bytes,0);
        setNotice(item.id,(reason||"TIMELAPSE STORAGE OUTCOME UNKNOWN")+" // PAUSED; "+(lost.length+1)+" UNCONFIRMED CHECKPOINT(S)");
        doc.acceptTimelapseReceipt(item.id,retained,true);
    }
    function response(line){
        if(!flight)return;
        deadline.stop();let reply=null;try{reply=JSON.parse(line);}catch(e){}
        const item=flight,r=reply?.receipt;
        if(!reply?.ok||!validReceipt(r)){
            fail(reply?.reason,reply);Qt.callLater(pump);if(!queue.length)idle.restart();return;
        }
        const b=item.base;
        if(validReceipt(b)&&(r.sessionId!==b.sessionId||r.frameCount<b.frameCount||item.phase==="append"&&r.frameCount>b.frameCount+1)){
            fail("INVALID TIMELAPSE ACK");Qt.callLater(pump);return;
        }
        receipts=Object.assign({},receipts,{[item.id]:r});
        if(Number.isSafeInteger(reply.storageBytes))byteCounts=Object.assign({},byteCounts,{[item.id]:reply.storageBytes});
        doc.acceptTimelapseReceipt(item.id,r,false);
        if(item.phase==="status"){
            flight=Object.assign({},item,{base:r,phase:"append"});append();return;
        }
        flight=null;
        if(doc.board(item.id)?.timelapse?.paused!==true)setNotice(item.id,"");
        if(queue.length)Qt.callLater(pump);else idle.restart();
    }
    property bool ready:false
    Timer{id:deadline;interval:20000;repeat:false;onTriggered:{owner.fail("TIMELAPSE WRITE ACK TIMEOUT");worker.running=false;owner.ready=false;}}
    Timer{id:idle;interval:5000;repeat:false;onTriggered:if(!owner.flight&&!owner.queue.length){worker.running=false;owner.ready=false;}}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/canvas_archive.py"),"--timelapse-stream"]
        stdinEnabled:true
        onStarted:{owner.ready=true;owner.pump();}
        stdout:SplitParser{onRead:line=>owner.response(line)}
        onExited:code=>{
            owner.ready=false;
            if(owner.flight)owner.fail("TIMELAPSE WRITER EXITED BEFORE RECEIPT");
            if(owner.queue.length)Qt.callLater(owner.pump);
        }
    }
}
