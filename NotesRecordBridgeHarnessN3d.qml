import QtQuick
import Quickshell
import "./services/hub"

// Separate test config, never part of shell.qml.
Scope {
    NotesRecordBridgeFixture { id: bridge }
    PanelWindow {
        implicitWidth: 600
        implicitHeight: 390
        anchors { top: true; left: true }
        color: "#15091c"
        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            Text { text: "NOTES // DISPOSABLE STORAGE REHEARSAL"; color: "#d946ef"; font.bold: true }
            Text { text: "Paste generated fixture path. No live notebook access."; color: "#f4d03f" }
            Rectangle {
                width: parent.width; height: 34; color: "#080808"; border.color: "#06b6d4"
                TextInput { id: path; anchors.fill: parent; anchors.margins: 5; color: "white"; clip: true; selectByMouse: true }
            }
            Rectangle {
                width: parent.width; height: 34; color: "#080808"; border.color: "#06b6d4"
                TextInput { id: query; anchors.fill: parent; anchors.margins: 5; color: "white"; text: "Forest"; selectByMouse: true }
            }
            Row {
                spacing: 5
                Repeater {
                    model: ["CATALOG","SEARCH","READ N1","CREATE","CANCEL"]
                    Rectangle {
                        required property string modelData
                        width: 108; height: 30
                        color: "#20202a"; border.color: "#06b6d4"
                        Text { anchors.centerIn: parent; text: parent.modelData; color: "white" }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (modelData==="CANCEL") bridge.cancel();
                                else if (modelData==="CATALOG") bridge.request(path.text.trim(),"catalog",{after:0,limit:10});
                                else if (modelData==="SEARCH") bridge.request(path.text.trim(),"search",{query:query.text,after:0,limit:10,favorites:false});
                                else if (modelData==="READ N1") bridge.request(path.text.trim(),"detail",{ident:"n1"});
                                else if (modelData==="CREATE") bridge.request(path.text.trim(),"create",{title:"Synthetic new note",body:"Disposable document",now:Date.now(),folder:null});
                            }
                        }
                    }
                }
            }
            Text { text: bridge.status + (bridge.writeLocked?" // WRITES LOCKED":""); color: "#06b6d4" }
            Text { text: bridge.errorCode; color: "#f4d03f" }
            Flickable {
                width: parent.width; height: 140
                clip: true
                contentHeight: output.contentHeight
                TextEdit { id: output; width: parent.width; text: bridge.result===null?"":JSON.stringify(bridge.result,null,2); textFormat: TextEdit.PlainText; readOnly: true; wrapMode: TextEdit.Wrap; color: "white"; selectByMouse: true }
            }
        }
    }
}
