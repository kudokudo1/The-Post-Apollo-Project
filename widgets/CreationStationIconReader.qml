import QtQuick
import Quickshell
import Quickshell.Io

// A short-lived, separately rendered picker; never reads a fallback path.
Item {
    id: reader
    signal completed(int code, string payload)
    property bool outputDone: false
    property bool exited: false
    property int resultCode: 69
    property string payload: ""
    property bool delivered: false
    function finish() {
        if (!outputDone || !exited || delivered) return;
        delivered=true;
        completed(resultCode, payload);
    }
    Process {
        id: worker
        command: ["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/hologram/creation_icon_picker.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                reader.payload=text.length<=410000?text:"";
                reader.outputDone=true;
                reader.finish();
            }
        }
        onExited: function(code, status) {
            reader.resultCode=Number(status)===0&&[0,1,65,69,78].includes(code)?code:69;
            reader.exited=true;
            reader.finish();
        }
    }
}
