import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Window-local settings; no board writes, no automatic file admission.
Item {
    id:root
    required property string boardId
    required property bool supported
    property var result:null
    property string profileUri:""
    property string intent:"relative"
    property bool enabledPreview:false
    property bool choosing:false
    property var pending:null
    property string notice:""
    readonly property bool busy:choosing||pending!==null
    readonly property bool active:supported&&enabledPreview&&!!result&&result.boardId===boardId&&texture.status===Image.Ready
    readonly property alias proofTexture:texture
    visible:false
    onBoardIdChanged:reset()
    onSupportedChanged:if(!supported)enabledPreview=false
    function retire(){
        if(choosing&&CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false)
        choosing=false;pending=null;if(worker.running)worker.running=false
    }
    function reset(){retire();enabledPreview=false;result=null;profileUri="";intent="relative";notice="";}
    Component.onDestruction:retire()
    function toggle(){if(!supported||!result||busy)return false;enabledPreview=!enabledPreview;return true;}
    function choose(){
        if(!supported||busy||!boardId)return false;
        const id=boardId;choosing=true;notice="";
        const admitted=CredenzaFilePicker.request(root,{mode:"file",title:"CHOOSE RGB OR CMYK PROOF ICC",extensions:["icc","icm"]},urls=>{
            if(!choosing||id!==boardId)return;
            choosing=false;start(urls[0],intent);
        },()=>{choosing=false;notice="PROFILE SELECTION CANCELLED";});
        if(!admitted){choosing=false;notice="CREDENZA PICKER UNAVAILABLE";}
        return admitted;
    }
    function changeIntent(value){
        if(busy||!["relative","perceptual","saturation","absolute"].includes(value))return false;
        if(!profileUri){intent=value;return true;}
        return start(profileUri,value,result?.digest??"");
    }
    function start(uri,value,digest=""){
        if(!boardId||!supported||busy||worker.running||!uri)return false;
        pending={boardId:boardId,uri:uri,intent:value,digest:digest};notice="BUILDING ICC PROOF";worker.running=true;return true;
    }
    Image{
        id:texture;visible:false;smooth:true;asynchronous:false;cache:false
        source:root.result?.lut??""
        onStatusChanged:if(status===Image.Error){root.enabledPreview=false;root.notice="ICC TEXTURE UNAVAILABLE";}
    }
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/color_profile_proof.py")]
        stdinEnabled:true
        onStarted:if(root.pending){const q={uri:root.pending.uri,intent:root.pending.intent};if(root.pending.digest)q.expectedDigest=root.pending.digest;write(JSON.stringify(q)+"\n");}
        stdout:StdioCollector{id:receipt}
        onExited:code=>{
            const request=root.pending;root.pending=null;
            if(!request||request.boardId!==root.boardId||!root.supported)return;
            let value=null;try{value=JSON.parse(receipt.text);}catch(error){}
            if(code!==0||!value?.ok||!/^data:image\/png;base64,/.test(value.lut)||value.lut.length>2000000||!["RGB","CMYK"].includes(value.space)||value.intent!==request.intent||!/^[0-9a-f]{64}$/.test(value.digest)){
                root.notice=value?.reason??"ICC PROOF FAILED";return;
            }
            root.profileUri=request.uri;root.intent=request.intent;
            root.result=Object.assign({boardId:request.boardId},value);
            root.enabledPreview=true;root.notice="WINDOW ONLY // DOCUMENT UNCHANGED";
        }
    }
}
