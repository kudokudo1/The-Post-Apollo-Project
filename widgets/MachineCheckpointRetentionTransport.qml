import QtQuick
import Quickshell.Io
// One explicit storage-only child; no background work or automatic retry.
Item {
    id: root
    width: 0; height: 0; visible: false
    readonly property bool running: worker.running
    signal outputReceived(string text)
    signal exited(int code)
    function exec(argv) { if (worker.running) return false; worker.exec(argv); return true; }
    Process {
        id: worker
        stdout: StdioCollector { onStreamFinished: root.outputReceived(text) }
        onExited: code=>root.exited(code)
    }
}
