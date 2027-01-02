import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Distinct RGB source assignment owner; target output proof remains separate.
// Numeric artwork and ink are never rewritten by assignment.
Item {
    id:root
    required property var document
    required property bool rendererAvailable
    readonly property string boardId:document.selectedId??""
    readonly property var profile:document.selectedBoard?.workingProfile??null
    readonly property string key:JSON.stringify(profile)
    readonly property string uri:profile?document.selectedBoard?.assetSources?.[profile.digest]??"":""
    readonly property bool documentAssignable:!!document.selectedBoard&&!document.printMark(document.selectedBoard)&&(!document.selectedBoard.metadata||document.selectedBoard.metadata.colorExpression==="RGB")
    readonly property bool assignable:rendererAvailable&&documentAssignable
    property var pending:null
    property var choosing:null
    property var result:null
    property bool windowAvailable:true
    property string notice:""
    readonly property bool busy:!!choosing||!!pending
    readonly property bool ready:!!profile&&result?.digest===profile.digest&&texture.status===Image.Ready
    readonly property bool active:windowAvailable&&rendererAvailable&&ready
    readonly property alias displayTexture:texture
    visible:false
    onBoardIdChanged:{if(choosing?.mode!=="new")retire();result=null;Qt.callLater(restore)}
    onKeyChanged:{result=null;Qt.callLater(restore)}
    onRendererAvailableChanged:if(rendererAvailable)Qt.callLater(restore);else if(profile)notice="WORKING ICC DISPLAY UNAVAILABLE // RAW RGB"
    Component.onCompleted:Qt.callLater(restore)
    Component.onDestruction:retire()
    function retire(){
        if(choosing&&CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false)
        choosing=null;pending=null;if(worker.running)worker.running=false;
    }
    function activateWindow(){windowAvailable=true;restore();}
    function deactivateWindow(){windowAvailable=false;retire();result=null;}
    function restore(){
        if(!windowAvailable||busy||!profile||ready)return false;
        if(!rendererAvailable){notice="WORKING ICC DISPLAY UNAVAILABLE // RAW RGB";return false;}
        if(!uri.startsWith("file:")){notice="WORKING ICC UNAVAILABLE // RAW RGB DISPLAY";return false;}
        pending={mode:"display",boardId:boardId,profile:profile,uri:uri};notice="READING WORKING RGB ICC";worker.running=true;return true;
    }
    function chooseAssignment(){return assignable&&choose({mode:"assign",boardId:boardId,expected:profile?JSON.parse(JSON.stringify(profile)):null});}
    function chooseNewCatalog(owner,choice,accepted){
        if(!windowAvailable||busy||!rendererAvailable||!owner||!choice?.available||choice.space!=="RGB"||!/^([0-9a-f]{64})$/.test(choice.digest)||typeof accepted!=="function")return false;
        pending={mode:"new",owner:owner,accepted:accepted,catalogProfile:{id:choice.id,digest:choice.digest}};notice="VERIFYING RGB CATALOG PROFILE";worker.running=true;return true;
    }
    function chooseNew(owner,accepted){return rendererAvailable&&choose({mode:"new",owner:owner,accepted:accepted});}
    function choose(request){
        if(!windowAvailable||busy||!rendererAvailable)return false;
        choosing=request;notice="";
        const admitted=CredenzaFilePicker.request(root,{mode:"file",title:"ASSIGN WORKING RGB ICC // NUMERICAL INK UNCHANGED",extensions:["icc","icm"]},urls=>{
            if(choosing!==request)return;
            choosing=null;pending=Object.assign({},request,{uri:urls[0]});notice="VERIFYING RGB PROFILE";worker.running=true;
        },()=>{if(choosing===request){choosing=null;notice="PROFILE SELECTION CANCELLED";}});
        if(!admitted){choosing=null;notice="CREDENZA PICKER UNAVAILABLE";}
        return admitted;
    }
    function cancelNew(owner){if(choosing?.owner===owner||pending?.owner===owner){retire();return true;}return false;}
    function assignSRGB(){
        if(!documentAssignable||busy||!profile)return false;
        if(!document.setWorkingProfile(boardId,profile,null,""))return false;
        result=null;notice="ASSIGNED sRGB // NUMERICAL INK UNCHANGED";return true;
    }
    Image{id:texture;visible:false;smooth:true;cache:false;source:root.result?.lut??"";onStatusChanged:if(status===Image.Error)root.notice="WORKING ICC TEXTURE UNAVAILABLE"}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath(root.pending?.mode==="display"?"scripts/soul/color_profile_proof.py":"scripts/soul/canvas_archive.py")]
        stdinEnabled:true
        onStarted:if(root.pending){
            const q=root.pending;
            write(JSON.stringify(q.mode==="display"?{mode:"working",uri:q.uri,expectedDigest:q.profile.digest}:(q.catalogProfile?{operation:"stage-working-profile",catalogProfile:q.catalogProfile}:{operation:"stage-working-profile",uri:q.uri}))+"\n");
        }
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            const q=root.pending;root.pending=null;
            if(!q||!root.windowAvailable)return;
            let value=null;try{value=JSON.parse(reply.text);}catch(error){}
            if(code!==0||!value?.ok){root.notice=value?.reason??"WORKING ICC UNAVAILABLE";return;}
            if(q.mode==="display"){
                if(q.boardId!==root.boardId||q.profile.digest!==root.profile?.digest||value.digest!==q.profile.digest||value.space!=="RGB"||!/^data:image\/png;base64,/.test(value.lut)||value.lut.length>2000000){root.notice="WORKING ICC CHANGED";return;}
                root.result=value;root.notice="WORKING RGB // DISPLAY CONVERTED TO sRGB";return;
            }
            if(!root.document.validWorkingProfile(value.profile)||typeof value.source!=="string"||!value.source.startsWith("file:")){root.notice="WORKING ICC RECEIPT REFUSED";return;}
            if(q.catalogProfile&&value.profile.digest!==q.catalogProfile.digest){root.notice="ICC CATALOG RECEIPT MISMATCH";return;}
            if(q.mode==="new"){q.accepted({profile:value.profile,source:value.source});root.notice="WORKING RGB READY FOR NEW CANVAS";return;}
            if(q.boardId!==root.boardId||!root.assignable||!root.document.setWorkingProfile(q.boardId,q.expected,value.profile,value.source)){root.notice="CANVAS CHANGED // ASSIGNMENT REFUSED";return;}
            root.notice="WORKING RGB ASSIGNED // NUMERICAL INK UNCHANGED";Qt.callLater(root.restore);
        }
    }
}
