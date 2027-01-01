import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// One window-local proof owner. A document changes ONLY through an explicit
// Save on Canvas receipt from the exact archive owner; all normal preview,
// output selection and intent changes are transient.
Item {
    id:root
    required property string boardId
    required property bool supported
    property var document:null
    property string workingUri:""
    property string workingDigest:""
    readonly property string workingKey:workingDigest
    onWorkingKeyChanged:{reset();Qt.callLater(restoreSaved)}
    property var result:null
    property string profileUri:""
    property string intent:"relative"
    property bool enabledPreview:false
    property bool choosing:false
    property var pending:null
    property bool windowOverride:false
    property bool windowAvailable:true
    property string notice:""
    readonly property var saved:document?.selectedBoard?.proofProfile??null
    readonly property string savedKey:JSON.stringify(saved)
    readonly property bool savedAvailable:!!saved&&typeof document?.selectedBoard?.assetSources?.[saved.digest]==="string"
    readonly property bool savedMatch:!!saved&&!!result&&saved.digest===result.digest&&saved.intent===result.intent&&saved.space===result.space&&saved.name===result.name&&JSON.stringify(saved.tone??null)===JSON.stringify(result.tone??null)
    readonly property bool busy:choosing||pending!==null
    readonly property bool active:windowAvailable&&supported&&enabledPreview&&!!result&&result.boardId===boardId&&texture.status===Image.Ready
    readonly property alias proofTexture:texture
    visible:false
    onBoardIdChanged:{reset();Qt.callLater(restoreSaved)}
    onSavedKeyChanged:Qt.callLater(restoreSaved)
    onSupportedChanged:if(!supported)enabledPreview=false;else Qt.callLater(restoreSaved)
    Component.onCompleted:Qt.callLater(restoreSaved)
    function retire(){
        if(choosing&&CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false)
        choosing=false;pending=null;if(worker.running)worker.running=false
    }
    function reset(){retire();enabledPreview=false;result=null;profileUri="";intent="relative";windowOverride=false;notice="";}
    function activateWindow(){windowAvailable=true;restoreSaved();}
    function deactivateWindow(){windowAvailable=false;reset();}
    Component.onDestruction:retire()
    function toggle(){if(!windowAvailable||!supported||!result||busy)return false;enabledPreview=!enabledPreview;return true;}
    function choose(){
        if(!windowAvailable||!supported||busy||!boardId)return false;
        const id=boardId;choosing=true;notice="";
        const admitted=CredenzaFilePicker.request(root,{mode:"file",title:"CHOOSE RGB OR CMYK PROOF ICC",extensions:["icc","icm"]},urls=>{
            if(!choosing||id!==boardId)return;
            choosing=false;start(urls[0],intent,"",false);
        },()=>{choosing=false;notice="PROFILE SELECTION CANCELLED";});
        if(!admitted){choosing=false;notice="CREDENZA PICKER UNAVAILABLE";}
        return admitted;
    }
    function changeIntent(value){
        if(busy||!["relative","perceptual","saturation","absolute"].includes(value))return false;
        if(!profileUri){intent=value;return true;}
        return start(profileUri,value,result?.digest??"",false,result?.tone??null);
    }
    function changeTone(tone){if(busy||result?.space!=="CMYK"||tone!==null&&!document?.validProofTone(tone))return false;return start(profileUri,intent,result.digest,false,tone);}
    function start(uri,value,digest="",restore=false,tone=null){
        if(!windowAvailable||!boardId||!supported||busy||worker.running||!uri)return false;
        pending={kind:"proof",boardId:boardId,uri:uri,intent:value,digest:digest,restore:restore,workingUri:workingUri,workingDigest:workingDigest,tone:tone};
        notice="BUILDING ICC PROOF";worker.running=true;return true;
    }
    function restoreSaved(){
        if(!windowAvailable||!supported||busy||!saved||!boardId||windowOverride)return false;
        const uri=document?.selectedBoard?.assetSources?.[saved.digest];
        if(typeof uri!=="string"||!uri.startsWith("file:")){notice="SAVED ICC ASSET UNAVAILABLE";return false;}
        if(savedMatch){profileUri=uri;return true;}
        return start(uri,saved.intent,saved.digest,true,saved.tone??null);
    }
    function useWindowOnly(){if(!result||busy)return false;windowOverride=true;notice=saved?"WINDOW ONLY // PREVIOUS SAVED PROOF RETAINED":"WINDOW ONLY // DOCUMENT UNCHANGED";return true;}
    function saveOnCanvas(){
        if(!windowAvailable||!supported||busy||!result||!profileUri||result.boardId!==boardId||!document)return false;
        if(savedMatch&&savedAvailable){windowOverride=false;notice="ALREADY SAVED ON CANVAS";return true;}
        pending={kind:"save",boardId:boardId,uri:profileUri,intent:result.intent,digest:result.digest,name:result.name,space:result.space,tone:result.tone??null,expected:saved?JSON.parse(JSON.stringify(saved)):null};
        notice="SAVING EXACT ICC PROFILE ON CANVAS";worker.running=true;return true;
    }
    function removeSaved(){
        if(!saved||busy||!document)return false;
        windowOverride=true;
        if(!document.setProofProfile(boardId,saved,null,""))return false;
        notice="SAVED PROOF REMOVED // CURRENT WINDOW PREVIEW RETAINED";return true;
    }
    Image{
        id:texture;visible:false;smooth:true;asynchronous:false;cache:false
        source:root.result?.lut??""
        onStatusChanged:if(status===Image.Error){root.enabledPreview=false;root.notice="ICC TEXTURE UNAVAILABLE";}
    }
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath(root.pending?.kind==="save"?"scripts/soul/canvas_archive.py":"scripts/soul/color_profile_proof.py")]
        stdinEnabled:true
        onStarted:if(root.pending){
            const request=root.pending,q=request.kind==="save"?{operation:"stage-color-proof",uri:request.uri,intent:request.intent,digest:request.digest}:{uri:request.uri,intent:request.intent};
            if(request.tone!==null)q.tone=request.tone;
            if(request.kind==="proof"&&request.digest)q.expectedDigest=request.digest;
            if(request.kind==="proof"&&request.workingDigest){q.sourceUri=request.workingUri;q.sourceDigest=request.workingDigest;}
            write(JSON.stringify(q)+"\n");
        }
        stdout:StdioCollector{id:receipt}
        onExited:code=>{
            const request=root.pending;root.pending=null;
            if(!request||request.boardId!==root.boardId||!root.supported||!root.windowAvailable||request.kind==="proof"&&request.workingDigest!==root.workingDigest)return;
            let value=null;try{value=JSON.parse(receipt.text);}catch(error){}
            if(request.kind==="save"){
                const q=value?.profile;
                if(code!==0||!value?.ok||q?.digest!==request.digest||q?.intent!==request.intent||q?.space!==request.space||q?.name!==request.name||JSON.stringify(q?.tone??null)!==JSON.stringify(request.tone)||!root.document?.setProofProfile(request.boardId,request.expected,q,value.source)){
                    root.notice=value?.reason??"SAVE PROFILE REFUSED // DOCUMENT UNCHANGED";return;
                }
                root.profileUri=value.source;root.windowOverride=false;root.notice="SAVED ON CANVAS // ARTWORK UNCHANGED";return;
            }
            if(code!==0||!value?.ok||!/^data:image\/png;base64,/.test(value.lut)||value.lut.length>2000000||!["RGB","CMYK"].includes(value.space)||value.intent!==request.intent||JSON.stringify(value.tone??null)!==JSON.stringify(request.tone)||!/^[0-9a-f]{64}$/.test(value.digest)){
                root.notice=value?.reason??"ICC PROOF FAILED";return;
            }
            root.profileUri=request.uri;root.intent=request.intent;
            root.result=Object.assign({boardId:request.boardId},value);
            root.enabledPreview=true;root.windowOverride=!request.restore;
            root.notice=request.restore?"SAVED ON CANVAS // ARTWORK UNCHANGED":"WINDOW ONLY // DOCUMENT UNCHANGED";
        }
    }
}
