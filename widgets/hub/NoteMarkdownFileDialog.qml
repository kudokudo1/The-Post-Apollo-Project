import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io

// Only instantiated by an explicit file action in TASKS Notes.
Item {
    id: transfer
    property string action: ""
    property string body: ""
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
    function begin(kind, source) {
        if (action !== "" || (kind !== "import" && kind !== "export")) return;
        action = kind;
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
                url:selectedFile.toString(),body:transfer.body}) + "\n";
            transfer.body = "";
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
            transfer.finish({ok:false,code:"FILE RESULT NOT CONFIRMED // INSPECT BEFORE RETRY"});
        }
    }
    Process {
        id: worker
        stdinEnabled: true
        onStarted: {
            worker.write(transfer.frame);
            transfer.frame = "";
        }
        stdout: StdioCollector {
            onStreamFinished: transfer.output = String(text || "")
        }
        stderr: StdioCollector {}
        onExited: function(code,status) {
            Qt.callLater(function() {
                if (transfer.finished || transfer.timedOut) return;
                var result;
                try { result = JSON.parse(transfer.output); } catch (e) {}
                if (!result || typeof result.ok !== "boolean" ||
                        (result.ok && (code !== 0 || result.action !== transfer.action))) {
                    transfer.finish({ok:false,code:"FILE RESULT NOT CONFIRMED // INSPECT BEFORE RETRY"});
                    return;
                }
                if (transfer.action === "import" && transfer.hiddenContext)
                    transfer.finish({ok:false,code:"IMPORT CANCELLED // CONTEXT CHANGED"});
                else transfer.finish(result);
            });
        }
    }
}
