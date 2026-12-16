.import "LocalConversationPresentation.js" as Presentation

// Held extraction candidate: one operation projection, independent of visual
// feed lifetime. Reuse original snapshot validation and STOP fence.
// Owner must separately authenticate recipients before reading this projection.
// No session history, transport, admission or successor authority.
function createProjection(priorRows, development=false) {
    let tail = "";
    const storage = {
        visible:true, conversation:{}, effectiveScope:"owner-projection",
        streamingTailEnabled:true, showComposer:false, sendEnabled:false,
        richMessageActions:false, loading:false, error:"",
        messages:Array.isArray(priorRows) ? priorRows.map(r=>({direction:r.direction,body:r.body})) : [],
        clearStreamingTail:function(){tail="";},
        updateStreamingTail:function(scope,body){
            if(scope!==this.effectiveScope || !this.messages.length ||
                    this.messages[this.messages.length-1].direction!=="incoming") return false;
            tail=body;return true;
        }
    };
    const core=Presentation.createPresentation(storage,priorRows,development);
    function snapshot() {
        const rows=storage.messages.map(r=>({direction:r.direction,body:r.body}));
        if(tail && rows.length && rows[rows.length-1].direction==="incoming")
            rows[rows.length-1].body=tail;
        return {rows:rows,state:core.state()};
    }
    return {observe:core.observe,attach:core.attach,receive:core.receive,
        requestStop:core.requestStop,withdraw:core.withdraw,state:core.state,
        completedRows:core.completedRows,snapshot:snapshot};
}
