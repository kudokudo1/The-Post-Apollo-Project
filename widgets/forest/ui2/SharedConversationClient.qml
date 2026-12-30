import QtQuick
import "../../../components" as Shared

// Presentation only. No transport or owner construction; the host supplies
// an already authenticated subscription and current opaque lease.
Item {
    id: root
    property var ownerClient: null
    property var subscription: null
    property var inputLease: null
    property var rendered: null
    property alias feed: panel.feed
    property bool flatPresentation:false
    property string emptyConversationLabel:"SELECT A CONTACT"
    onOwnerClientChanged: if(feed)refresh()
    onSubscriptionChanged: if(feed)refresh()
    onInputLeaseChanged: if(feed)refresh()
    function refresh() {
        const client=ownerClient,sub=subscription,lease=inputLease;
        let next=null;
        try{if(client&&sub)next=client.read(sub,lease);}catch(_){}
        if(ownerClient!==client||subscription!==sub||inputLease!==lease)return false;
        rendered=next;
        const rows=rendered ? rendered.rows : [];
        // Preserve the existing incoming row on cumulative text updates.
        const old=feed.messages;
        const same=rows.length===old.length && rows.length>0 &&
            rows.every((r,i)=>r.direction===old[i].direction &&
                (r.body===old[i].body || (i===rows.length-1 && r.direction==="incoming"
                    && r.body.indexOf(old[i].body)===0)));
        if(same && rows[rows.length-1].direction==="incoming")
            feed.updateStreamingTail(feed.effectiveScope,rows[rows.length-1].body);
        else {feed.clearStreamingTail();feed.messages=rows;}
    }
    function send(draft,revision) {
        return !!ownerClient && !!inputLease && ownerClient.submit(inputLease,draft,revision);
    }
    function stop() {return !!ownerClient && !!inputLease && ownerClient.stop(inputLease);}
    function detach() {
        const result=!!ownerClient && !!subscription && ownerClient.detach(subscription);
        subscription=null;inputLease=null;refresh();return result;
    }
    Shared.ForestConversationPanel {
        id: panel
        anchors.fill: parent
        flatPresentation:root.flatPresentation
        emptyConversationLabel:root.emptyConversationLabel
        conversation: root.subscription ? ({id:"held-shared-view"}) : null
        scopeId: root.subscription ? "held-shared-"+root.subscription.epoch : ""
        statusObjectName: "cherryConversationStatus"
        statusVisible: !!root.rendered
        statusText: root.rendered&&root.rendered.state
            ?String(root.rendered.state.displayLabel||root.rendered.state.status||""):""
        statusColor: Shared.Colors.cyan
        wrapStatus: true
        transcriptExportEnabled:!!root.rendered?.state
            && root.rendered.state.status==="LOCAL_COMMITTED"
            && root.rendered.state.localOutcome==="COMMITTED_LOCAL"&&!root.rendered.state.provisional
        transcriptSettledTail:transcriptExportEnabled
    }
}
