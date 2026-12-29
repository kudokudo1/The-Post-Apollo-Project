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
    function finish() {
        if (!outputDone || !exited) return;
        completed(resultCode, payload);
    }
    Process {
        id: worker
        command: ["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/hologram/creation_picture_picker.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                reader.payload=text.length<=65536?text:"";
                reader.outputDone=true;
                reader.finish();
            }
        }
        onExited: function(code, status) {
            reader.resultCode=status===0?code:69;
            reader.exited=true;
            reader.finish();
        }
    }
}
