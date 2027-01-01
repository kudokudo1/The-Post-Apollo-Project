import QtQuick
import Quickshell
import Quickshell.Io
import "../../components"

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
        if(kind==="import")credenzaImport.open();
        else if(!CredenzaFilePicker.requestNew(transfer,{kind:"new",format:"markdown",name:"Note",title:"EXPORT MARKDOWN COPY // NO OVERWRITE"},destination=>transfer.submitDestination(destination),()=>transfer.finish({ok:false,code:"FILE SELECTION CANCELLED"})))finish({ok:false,code:"FILE PICKER UNAVAILABLE"});
    }
    function contextHidden() {
        hiddenContext = true;
        if (!submitted && !finished) {
            if(action==="import")credenzaImport.close();else CredenzaFilePicker.cancel(transfer,false);
            finish({ok:false,code:"FILE SELECTION CANCELLED"});
        }
        // Once submitted, observe the outcome. A write may already be committed.
    }
    Component.onDestruction:if(CredenzaFilePicker.owns(transfer))CredenzaFilePicker.cancel(transfer,false)
    function submitDestination(destination){submitUrl("",destination);}
    function submitUrl(url,destination=null) {
        if (finished || hiddenContext || submitted) return;
        submitted = true;
        frame = JSON.stringify(destination?{action:action,destination:destination,body:body,maxUnits:maxUnits}:{action:action,url:url,body:body,maxUnits:maxUnits}) + "\n";
        body = "";
        if (frame.length > 8*1024*1024) {finish({ok:false,code:"TRANSFER FRAME TOO LARGE"});return;}
        notice(action === "import" ? "READING MARKDOWN" : "EXPORTING // NOT CONFIRMED");
        deadline.restart();
        worker.exec({command:["/usr/bin/python3","-I","-B",
            Quickshell.shellPath("scripts/notes/markdown_file.py")]});
    }
    CredenzaSelectionPicker {
        id: credenzaImport
        title: "IMPORT MARKDOWN AS DRAFT"
        mode: "file"
        extensions: ["md","markdown"]
        onSelected:urls=>transfer.submitUrl(urls[0])
        onCanceled:transfer.finish({ok:false,code:"FILE SELECTION CANCELLED"})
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
        objectName:"noteMarkdownTransferWorker"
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
