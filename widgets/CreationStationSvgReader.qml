import QtQuick
import Quickshell
import Quickshell.Io

// The same short-lived process custody as existing picture/texture pickers.
// No raw SVG or pathname is returned, no generated QML is loaded.
Item {
    id:reader
    signal completed(int code,string payload)
    property bool outputDone:false
    property bool exited:false
    property bool emitted:false
    property int resultCode:69
    property string payload:""
    property string dropPath:""
    function start(path) {
        if(worker.running||exited)return false;
        dropPath=path||"";
        worker.running=true;return true;
    }
    function finish(){
        if(!outputDone||!exited||emitted)return;
        emitted=true;completed(resultCode,payload);
    }
    Process {
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/hologram/creation_svg_picker.py")]
            .concat(reader.dropPath.length?["--drop",reader.dropPath]:[])
        stdout:StdioCollector {
            onStreamFinished:{
                reader.payload=text.length<=65536?text:"";
                reader.outputDone=true;reader.finish();
            }
        }
        onExited:function(code,status){reader.resultCode=status===0?code:69;reader.exited=true;reader.finish();}
    }
}
