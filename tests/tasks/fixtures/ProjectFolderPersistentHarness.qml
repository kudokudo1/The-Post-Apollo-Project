import QtQuick
import QtQuick.Window
import "../../../widgets/tasks" as Tasks
Window {
    width: 420
    height: 650
    visible: true
    Tasks.TaskProjectsPane {
        anchors.fill: parent
        folderDraftOpen: true
        folderPersistentHost: testPersistentHost
    }
}
