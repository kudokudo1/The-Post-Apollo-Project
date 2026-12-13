import QtQuick
import QtQuick.Layouts
import "../../" as Forest
import "../../../components" as Shared

// Reuses Forest's session list. Host must supply authorized Cherry metadata
// and independently approve exact selection. No database or new conversation.
Item {
    id:root
    property var records:[]
    property string treeKey:""
    property var observation:null
    property var verifyObservation:null
    property bool observationCurrent:false
    property alias searchText:search.text
    readonly property var matchingSessions:list.matchingSessions
    signal conversationRequested(var observation,string sessionId,double revision)
    function current() {
        if(!visible||!observationCurrent||!observation||typeof verifyObservation!=="function")return false;
        try{return verifyObservation(observation,treeKey)===true;}catch(_){return false;}
    }
    function requestOpen(id,revision) {
        if(!current()||!list.matchingSessions.some(row=>row.session_id===id&&row.revision===revision))return false;
        conversationRequested(observation,id,revision);return true;
    }
    onObservationChanged: search.text=""
    onTreeKeyChanged: search.text=""
    onVisibleChanged: if(!visible)search.text=""
    ColumnLayout {
        anchors.fill:parent
        spacing:5
        Rectangle {
            Layout.fillWidth:true
            Layout.preferredHeight:32
            color:Shared.Colors.black
            border.color:Shared.Colors.cyan
            TextInput {
                id:search
                anchors.fill:parent
                anchors.margins:6
                color:Shared.Colors.white
                maximumLength:160
                clip:true
                enabled:root.observationCurrent
                Accessible.name:"Search Cherry conversations"
            }
            Shared.GohuText {
                anchors.fill:search
                visible:!search.text&&!search.activeFocus
                text:"SEARCH CONVERSATIONS"
                color:Shared.Colors.cyan
                elide:Text.ElideRight
            }
        }
        Forest.ForestChatList {
            id:list
            Layout.fillWidth:true
            Layout.fillHeight:true
            treeName:"CHERRY // HISTORY"
            treeKey:root.treeKey
            sessions:root.records
            hostConnected:root.current()
            searchText:search.text
            selectionEnabled:hostConnected
            onSessionRequested:(id,revision)=>root.requestOpen(id,revision)
        }
    }
}
