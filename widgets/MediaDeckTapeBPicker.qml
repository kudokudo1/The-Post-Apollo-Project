import QtQuick
import Quickshell
import Quickshell.Io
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
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/media/hifi_choose_directory.py"),
                     initialFolder]);
    }
    function cancel() {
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
