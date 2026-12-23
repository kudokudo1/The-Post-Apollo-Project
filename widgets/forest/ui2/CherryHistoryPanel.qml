import QtQuick
import QtQuick.Layouts
import QtQuick.Window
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
    property double historyEpoch:0
    function current() {
        const captured=observation, tree=treeKey, source=records, verifier=verifyObservation, epoch=historyEpoch;
        if(!visible||!observationCurrent||!captured||tree!=="CHERRY"||typeof verifier!=="function")return false;
        let allowed=false;
        try{allowed=verifier(captured,tree)===true;}catch(_){}
        return allowed&&visible&&observationCurrent&&observation===captured
            &&treeKey===tree&&records===source&&verifyObservation===verifier&&historyEpoch===epoch;
    }
    function requestOpen(id,revision) {
        const captured=observation, epoch=historyEpoch, filter=search.text;
        if(!current()||observation!==captured||historyEpoch!==epoch||search.text!==filter
            ||!list.matchingSessions.some(row=>row.session_id===id&&row.revision===revision))return false;
        conversationRequested(captured,id,revision);return true;
    }
    onObservationChanged: {historyEpoch++;search.text="";}
    onTreeKeyChanged: {historyEpoch++;search.text="";}
    onVisibleChanged: {historyEpoch++;if(!visible)search.text="";}
    onObservationCurrentChanged: historyEpoch++
    onRecordsChanged: historyEpoch++
    onVerifyObservationChanged: historyEpoch++
    Shared.OutsideTextFocus {
        parent: root.Window.window?.contentItem ?? root
        editor: search
        protectedItems: [searchWell]
    }
    ColumnLayout {
        anchors.fill:parent
        spacing:5
        Rectangle {
            id: searchWell
            Layout.fillWidth:true
            Layout.preferredHeight:32
            color:Shared.Colors.black
            border.color:Shared.Colors.cyan
            Image {
                objectName: "searchMicroscope"
                anchors.left: parent.left
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: 18
                source: "../../../assets/icons/local-search-microscope.svg"
                fillMode: Image.PreserveAspectFit
            }
            TextInput {
                id:search
                objectName: "cherryHistorySearchInput"
                anchors.fill:parent
                anchors.margins:6
                anchors.leftMargin:28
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
