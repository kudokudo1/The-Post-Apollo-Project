import QtQuick
import Quickshell
import Quickshell.Io

// Read-only pinned catalog projection. No runtime user storage path is granted.
Item {
    id: reader
    property var snapshot: null
    property string state: "loading"
    Process {
        id: worker
        command: ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/hologram/creation_catalog_read.py")]
        running: true
        stdout: StdioCollector { id: reply }
        onExited: function(code) {
            try {
                const result=JSON.parse(reply.text);
                if(code===0 && result.ok===true) {
                    reader.snapshot=result;
                    reader.state="ready";
                    return;
                }
            } catch (error) {}
            reader.state="unavailable";
        }
    }
}
