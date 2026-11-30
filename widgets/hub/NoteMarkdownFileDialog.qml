import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io

// Only instantiated by an explicit file action in TASKS Notes.
Item {
    id: transfer
    property string action: ""
    property string body: ""
    property int maxUnits: 65536
    property bool exited: false
    property bool streamed: false
    property int exitCode: -1
    property string frame: ""
    property string output: ""
    property bool hiddenContext: false
    property bool submitted: false
    property bool finished: false
    property bool timedOut: false
    signal completed(var result)
    signal notice(string message)

    function finish(result) {
        if (finished) return;
        finished = true;
        deadline.stop();
        frame = ""; body = ""; output = "";
        completed(result);
    }
    function begin(kind, source, maximum) {
        if (action !== "" || (kind !== "import" && kind !== "export")) return;
        if (maximum !== 65536 && maximum !== 1048576) {finish({ok:false,code:"INVALID LIMIT"});return;}
        action = kind;
        maxUnits = maximum;
        body = source;
        notice(kind === "import" ? "SELECT MARKDOWN FILE" : "SELECT NEW MARKDOWN PATH");
        picker.open();
    }
    function contextHidden() {
        hiddenContext = true;
        if (!submitted && !finished) {
            picker.close();
            finish({ok:false,code:"FILE SELECTION CANCELLED"});
        }
        // Once submitted, observe the outcome. A write may already be committed.
    }
    FileDialog {
        id: picker
        title: transfer.action === "import" ? "IMPORT MARKDOWN AS DRAFT" : "EXPORT MARKDOWN COPY // NO OVERWRITE"
        fileMode: transfer.action === "import" ? FileDialog.OpenFile : FileDialog.SaveFile
        nameFilters: ["Markdown (*.md *.markdown)"]
        defaultSuffix: "md"
        onAccepted: {
            if (transfer.finished || transfer.hiddenContext || transfer.submitted) return;
            transfer.submitted = true;
            transfer.frame = JSON.stringify({action:transfer.action,
                url:selectedFile.toString(),body:transfer.body,maxUnits:transfer.maxUnits}) + "\n";
            transfer.body = "";
            if (transfer.frame.length > 8*1024*1024) {transfer.finish({ok:false,code:"TRANSFER FRAME TOO LARGE"});return;}
            transfer.notice(transfer.action === "import" ? "READING MARKDOWN" : "EXPORTING // NOT CONFIRMED");
            deadline.restart();
            worker.exec({command:["/usr/bin/python3","-I","-B",
                Quickshell.shellPath("scripts/notes/markdown_file.py")]});
        }
        onRejected: transfer.finish({ok:false,code:"FILE SELECTION CANCELLED"})
    }
    Timer {
        id: deadline
        interval: 15000
        repeat: false
        onTriggered: {
            transfer.timedOut = true;
            transfer.frame = "";
            if (worker.running) worker.running = false;
            transfer.notice("FILE RESULT NOT CONFIRMED // DRAINING");
            transfer.settle();
        }
    }
    function settle() {
        if (finished || !exited || !streamed) return;
        if (timedOut || output.length>8*1024*1024) {
            finish({ok:false,code:"FILE RESULT NOT CONFIRMED // INSPECT BEFORE RETRY"});return;
        }
        let result;
        try {result=JSON.parse(output);} catch(e) {}
        if (!result || typeof result.ok!=="boolean" ||
                (result.ok && (exitCode!==0 || result.action!==action))) {
            finish({ok:false,code:"FILE RESULT NOT CONFIRMED // INSPECT BEFORE RETRY"});return;
        }
        if (action==="import" && hiddenContext)
            finish({ok:false,code:"IMPORT CANCELLED // CONTEXT CHANGED"});
        else finish(result);
    }
    Process {
        id: worker
        stdinEnabled: true
        onStarted: {
            if (transfer.timedOut) {worker.running=false;return;}
            worker.write(transfer.frame);
            transfer.frame="";
        }
        stdout: StdioCollector {
            onStreamFinished: {
                transfer.output=String(text||"");
                transfer.streamed=true;
                transfer.settle();
            }
        }
        stderr: StdioCollector {}
        onExited: function(code,status) {
            transfer.exitCode=Number(code);
            transfer.exited=true;
            transfer.settle();
        }
    }
}
