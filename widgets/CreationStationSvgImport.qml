import QtQuick

// Explicit import request, scoped to the current Canvas draft. A changed
// draft cannot receive a delayed file picker or dropped-file receipt.
Item {
    id:owner
    required property var draft
    property bool picking:false
    property string dropPath:""
    property string initialDocument:""
    property int pendingCode:69
    property string pendingPayload:""
    function choose(path) {
        if(picking||!draft?.rawFormDocument)return false;
        initialDocument=JSON.stringify(draft.rawFormDocument.assembly);
        dropPath=path||"";
        draft.formNotice=dropPath.length?"READING DROPPED SVG":"SELECT ONE LOCAL SVG";
        picking=true;return true;
    }
    function localPath(urls) {
        if(!urls||urls.length!==1)return "";
        const url=String(urls[0]);
        if(!/^file:\/\/\/[^?#]+\.svg$/i.test(url))return "";
        try {
            const value=decodeURIComponent(url.slice(7));
            return value.startsWith("/")&&!value.startsWith("//")&&!value.includes("\0")?value:"";
        } catch(_) {return "";}
    }
    function settle(code,payload){
        if(!picking)return;
        picking=false;dropPath="";
        if(!draft)return;
        if(code===1){draft.formNotice="SVG SELECTION CANCELLED // KEPT";return;}
        if(JSON.stringify(draft.rawFormDocument?.assembly)!==initialDocument){
            draft.formNotice="FORM CHANGED // SVG NOT IMPORTED";return;
        }
        let value=null;
        try{value=JSON.parse(payload);}catch(_){}
        if(code!==0){
            // Only a typed refusal from the fixed worker; never print source.
            const reason=typeof value?.reason==="string"&&/^[A-Z0-9_]{1,64}$/.test(value.reason)?value.reason:"PICKER_UNAVAILABLE";
            draft.formNotice="SVG REFUSED // "+reason;return;
        }
        if(!draft.acceptVectorImport(value))draft.formNotice="SVG FORM LIMIT OR INVALID RECEIPT // KEPT";
    }
    function queueResult(code,payload){pendingCode=code;pendingPayload=payload;settleTimer.restart();}
    Timer {id:settleTimer;interval:0;onTriggered:owner.settle(owner.pendingCode,owner.pendingPayload)}
    Loader {
        id:reader;active:owner.picking;source:"CreationStationSvgReader.qml"
        onLoaded:if(!item.start(owner.dropPath))owner.queueResult(69,"")
        onStatusChanged:if(status===Loader.Error&&owner.picking)owner.queueResult(69,"")
    }
    Connections {
        target:reader.item;ignoreUnknownSignals:true
        function onCompleted(code,payload){owner.queueResult(code,payload)}
    }
    Component.onDestruction:if(picking&&draft)draft.formNotice="SVG SELECTION CANCELLED // KEPT"
}
