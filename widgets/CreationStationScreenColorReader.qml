import QtQuick
import Quickshell
import Quickshell.Io

// One operator-started capture, scoped to this Palette pane's lifetime.
Item {
    id:reader
    signal completed(int code,string payload)
    property bool outputDone:false
    property bool exited:false
    property bool delivered:false
    property int resultCode:69
    property string payload:""
    function finish(){
        if(!outputDone||!exited||delivered)return;
        delivered=true;
        completed(resultCode,payload);
    }
    Process {
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/hologram/creation_screen_color_picker.py")]
        running:true
        stdout:StdioCollector {
            onStreamFinished:{
                reader.payload=text.length<=16?text.trim():"";
                reader.outputDone=true;reader.finish();
            }
        }
        onExited:function(code,status){
            reader.resultCode=Number(status)===0&&[0,1,65,69,70].includes(code)?code:69;
            reader.exited=true;reader.finish();
        }
        id:worker
    }
    Component.onDestruction:if(worker.running)worker.running=false
}
