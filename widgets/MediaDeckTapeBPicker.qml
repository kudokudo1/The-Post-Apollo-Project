import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "../services/media/HifiSetupPolicy.js" as Policy

Item {
    id: picker
    visible: false
    property bool pending: false
    property bool outputDone: false
    property bool exited: false
    property int exitCode: -1
    property string output: ""
    signal selected(string path)
    signal failed(string message)

    function choose(initialFolder) {
        if (pending || worker.running)
            return;
        pending = true;
        outputDone = false;
        exited = false;
        output = "";
        const admitted=CredenzaFilePicker.request(picker,{mode:"directory",title:"SELECT LOCAL CASSETTE FOLDER",extensions:[],startDirectory:Policy.cleanFolder(initialFolder)||""},
            urls=>{if(pending&&!worker.running)worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_directory.py"),"--inspect-uri",urls[0]]);},
            ()=>{pending=false;});
        if(!admitted){pending=false;failed("FOLDER PICKER UNAVAILABLE");}
        return admitted;
    }
    Component.onDestruction:if(CredenzaFilePicker.owns(picker))CredenzaFilePicker.cancel(picker,false)
    function cancel() {
        if(CredenzaFilePicker.owns(picker))CredenzaFilePicker.cancel(picker,false);
        pending = false;
        worker.running = false;
    }
    function finish() {
        if (!pending || !outputDone || !exited)
            return;
        pending = false;
        if (exitCode === 1)
            return;
        if (exitCode === 0) {
            try {
                const reply = JSON.parse(output);
                const path = Policy.cleanFolder(reply.folder);
                if (reply.version === 1 && Object.keys(reply).length === 2 && path) {
                    selected(path);
                    return;
                }
            } catch (_) {}
        }
        failed(exitCode === 65 ? "CHOOSE A READABLE FOLDER" : "FOLDER PICKER UNAVAILABLE");
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                picker.output = text.length <= 16000 ? text : "";
                picker.outputDone = true;
                picker.finish();
            }
        }
        onExited: (code, processStatus) => {
            picker.exitCode = processStatus === 0 ? code : -1;
            picker.exited = true;
            picker.finish();
        }
    }
}
