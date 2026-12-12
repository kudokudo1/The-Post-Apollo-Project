//@ pragma DataDir $BASE/post-apollo-tasks-r3k-native-smoke
//@ pragma StateDir $BASE/post-apollo-tasks-r3k-native-smoke
//@ pragma CacheDir $BASE/post-apollo-tasks-r3k-native-smoke
import QtQuick
import Quickshell
import "./services/projects" as Projects
import "./widgets/tasks" as Tasks

ShellRoot {
    id: smoke
    property int step: 0
    readonly property bool armed: String(Quickshell.env("POST_APOLLO_R3K_DISPOSABLE_CI") || "")==="1"
    Projects.TaskProjectProcessBridgeR3k {
        id: transport
        fixturePath: String(Quickshell.env("POST_APOLLO_R3K_FIXTURE") || "")
    }
    // Same production component, explicit isolated transport injection.
    FloatingWindow {
        visible: smoke.armed
        implicitWidth: 420
        implicitHeight: 650
        Tasks.TaskProjectFolderDraft {
            id: pane
            anchors.fill: parent
            persistentHost: transport
        }
    }
    function stop(reason) {
        console.error("R3K_NATIVE_FAIL "+reason)
        Qt.quit()
    }
    function node(id) {return pane.state.nodes.find(n=>n.id===id)}
    Timer {
        interval: 50
        repeat: true
        running: smoke.armed
        onTriggered: {
            if(transport.failed || pane.message.startsWith("NOT CONFIRMED")) {
                smoke.stop(pane.message);return
            }
            if(!pane.canEdit || pane.message!=="SAVED // TEST DATABASE")return
            if(smoke.step===0) {
                if(!smoke.node("b1") || pane.receipt.revision!==1){smoke.stop("INITIAL");return}
                smoke.step++
                pane.submit({action:"create",kind:"folder",parent:"b1",title:"Native nested"})
            } else if(smoke.step===1) {
                if(!smoke.node("b3") || smoke.node("b3").parent!=="b1" || pane.receipt.revision!==2){smoke.stop("CREATE");return}
                smoke.step++
                pane.submit({action:"move",id:"t1",target:"b3",zone:"inside"})
            } else if(smoke.step===2) {
                if(smoke.node("t1").parent!=="b3" || pane.receipt.revision!==3){smoke.stop("MOVE");return}
                smoke.step++
                pane.submit({action:"remove",id:"b3"})
            } else if(smoke.step===3) {
                if(smoke.node("b3") || smoke.node("t1") || pane.receipt.revision!==4){smoke.stop("REMOVE");return}
                smoke.step++
                pane.restoreHistory(true)
            } else if(smoke.step===4) {
                if(!smoke.node("t1") || smoke.node("t1").parent!=="b3" || pane.receipt.revision!==5 || pane.redoCount!==1){smoke.stop("UNDO");return}
                smoke.step++
                console.log("R3K_NATIVE_PASS")
                Qt.quit()
            }
        }
    }
    Timer {
        interval: 20000
        running: smoke.armed
        onTriggered: smoke.stop("TIMEOUT")
    }
    Component.onCompleted: {
        Quickshell.watchFiles=false
        if(!smoke.armed)smoke.stop("NOT_ARMED")
    }
}
