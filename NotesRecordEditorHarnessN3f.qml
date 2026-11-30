import QtQuick
import Quickshell
import "./services/hub"
import "./widgets/hub"

// Actual editor, same QML used by TASKS and Hub. Synthetic SQLite only.
Scope {
    NotesRecordEditorAdapter { id: records }
    PanelWindow {
        implicitWidth: 820
        implicitHeight: 650
        anchors { top: true; left: true }
        color: "#15091c"
        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            Text { text: "NOTES // ACTUAL EDITOR / DISPOSABLE SQLITE"; color:"#d946ef"; font.bold:true }
            Text { text: "SYNTHETIC ONLY // 100-NOTE COMPATIBILITY LIMIT // NO LIVE ACCESS"; color:"#eab308" }
            Rectangle {
                width:parent.width;height:32;color:"#080808";border.color:"#06b6d4"
                TextInput {id:fixture;anchors.fill:parent;anchors.margins:4;color:"white";clip:true;enabled:records.fixturePath==="";selectByMouse:true}
            }
            Rectangle {
                width:parent.width;height:30;color:"#201020";border.color:"#06b6d4"
                Text {anchors.centerIn:parent;text:records.fixturePath===""?"ATTACH SYNTHETIC FIXTURE":records.busy?"WORKING // NOT CONFIRMED":records.snapshot.state.toUpperCase();color:"white"}
                MouseArea {anchors.fill:parent;enabled:records.fixturePath==="";onClicked:records.attach(fixture.text.trim())}
            }
            ApolloHubNotesMini {
                width:parent.width
                height:parent.height-120
                fullNotebookMode:true
                notesStore:records
                notesSnapshot:records.snapshot
            }
        }
    }
}
