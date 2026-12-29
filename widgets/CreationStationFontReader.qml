import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id:reader
    signal completed(int code,string payload)
    property bool outputDone:false
    property bool exited:false
    property int resultCode:69
    property string payload:""
    function finish(){if(outputDone&&exited)completed(resultCode,payload)}
    Process {
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/hologram/creation_font_picker.py")]
        running:true
        stdout:StdioCollector {
            onStreamFinished:{
                reader.payload=text.length<=2807000?text:""
                reader.outputDone=true;reader.finish()
            }
        }
        onExited:function(code,status){
            // Only exact known normal helper statuses enter the receipt protocol.
            console.info("CREATION_FONT_PICKER_EXIT",code,Number(status));
            reader.resultCode=Number(status)===0 && [0,1,65,69,70,71].includes(code)?code:69
            reader.exited=true;reader.finish()
        }
    }
}
