import QtQuick
import Quickshell
import Quickshell.Io

// A deliberate selection followed by the caller's existing fixed helper.
// The picker never decodes the file; the helper retains exact byte admission,
// size limits, typed receipt and refusal statuses.
Item {
    id: reader
    required property string helper
    required property string title
    required property var extensions
    required property int maxPayload
    property bool autoStart:true
    property var allowedStatuses:[0,1,65,69,78]
    property bool begun:false
    property bool outputDone:false
    property bool exited:false
    property bool delivered:false
    property int resultCode:69
    property string payload:""
    signal completed(int code,string payload)
    function finish(){
        if(!outputDone||!exited||delivered)return;
        delivered=true;completed(resultCode,payload);
    }
    function refuse(code){
        if(delivered)return;
        resultCode=code;outputDone=exited=true;payload="";finish();
    }
    function run(args){
        if(delivered||worker.running||!visible)return false;
        worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath(helper)].concat(args));
        return true;
    }
    function start(dropPath=""){
        if(begun||delivered||!visible)return false;
        begun=true;
        if(dropPath)return run(["--drop",dropPath]);
        const admitted=CredenzaFilePicker.request(reader,{mode:"file",title:title,extensions:Array.from(extensions)},
            urls=>{if(!run(["--inspect-uri",urls[0]]))refuse(69);},()=>refuse(1));
        if(!admitted){Qt.callLater(()=>refuse(69));return false;}
        return true;
    }
    Component.onCompleted:if(autoStart)Qt.callLater(()=>start())
    onVisibleChanged:if(!visible){
        if(CredenzaFilePicker.owns(reader))CredenzaFilePicker.cancel(reader);
        else if(worker.running){worker.running=false;refuse(1);}
    }
    Component.onDestruction:if(CredenzaFilePicker.owns(reader))CredenzaFilePicker.cancel(reader,false)
    Process{
        id:worker
        objectName:"credenzaValidatedReaderProcess"
        stdout:StdioCollector{
            onStreamFinished:{reader.payload=text.length<=reader.maxPayload?text:"";reader.outputDone=true;reader.finish();}
        }
        onExited:(code,status)=>{
            reader.resultCode=Number(status)===0&&reader.allowedStatuses.includes(code)?code:69;
            reader.exited=true;reader.finish();
        }
    }
}
