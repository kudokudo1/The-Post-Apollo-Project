import QtQuick
import QtQuick.Window
import "../../components" as C
import "../../widgets" as W
Window {
    id:root;width:720;height:690;visible:true;color:"#181020"
    property int hospitalActions:0
    property int issueActions:0
    property string lastAction:""
    property string lastValue:""
    property var openedRow:null
    QtObject {
        id:work
        property var issues:[{number:42,title:"Synthetic issue",state:"OPEN",url:"mock:issue-42"}]
        property var pulls:[]
        property bool issuesBusy:false
        property bool pullsBusy:false
        property string issuesError:""
        property string pullsError:""
        function rowNumber(r){return r.number}
        function rowTitle(r){return r.title}
        function rowState(r){return r.state}
        function rowAuthor(r){return "fixture"}
        function rowUrl(r){return r.url}
        function issueLabels(r){return []}
        function pullIsDraft(r){return false}
        function pullCheckSummary(r){return ""}
        function pullReviewSummary(r){return ""}
        function pullMergeSummary(r){return ""}
        function refreshIssues(s){}
        function refreshPulls(s){}
    }
    QtObject {
        id:project
        property var projects:[]
        property bool busy:false
        function selectedNumber(){return 0}
        function selectedTitle(){return ""}
        function containsItemUrl(url){return false}
        function itemStatusByUrl(url){return ""}
        function statusOptions(){return []}
        function refreshProjects(){}
        function refreshSelectedProject(){}
    }
    QtObject {id:git;property string repoRemoteSlug:"fixture/project"}
    QtObject {
        id:keyboard
        property var gitKeyboardControl:null
        property string gitSelectorSource:"mouse"
        property int registered:0
        function registerGitKeyboardControl(control){registered++}
        function unregisterGitKeyboardControl(control){registered--}
        function selectGitControlFromMouse(control){gitSelectorSource="mouse";gitKeyboardControl=control}
    }
    C.HospitalActionButton {
        objectName:"hospitalOpen";x:12;y:10;width:130;height:30
        label:"OPEN ROOM";openKey:true;accent:C.Colors.orange
        onTriggered:root.hospitalActions++
    }
    C.HospitalActionButton {
        objectName:"hospitalDisabled";x:155;y:10;width:100;height:30
        label:"OPEN PULLS";openKey:true;accent:C.Colors.orange;enabledAction:false
        onTriggered:root.hospitalActions++
    }
    C.HospitalActionButton {
        objectName:"hospitalOrdinary";x:265;y:10;width:100;height:30
        label:"SAVE";onTriggered:root.hospitalActions++
    }
    W.GitHubWorkItemsView {
        objectName:"actualGitWork";x:12;y:52;width:690;height:320
        workService:work;projectService:project;gitService:git;keyboardHost:keyboard
        onIssueControlRequested:row=>{root.issueActions++;root.openedRow=row}
    }
    C.ConversationFeed {
        objectName:"actualFeed";x:12;y:390;width:690;height:288
        conversation:({id:"fixture",title:"Fixture"})
        messages:[{id:"synthetic",direction:"incoming",body:"Inspect fixture.qml",timestamp:"2020-01-01T00:00:00Z"}]
        richMessageActions:true;showComposer:false;sendEnabled:false
        onMessageActionRequested:(action,message,value)=>{root.lastAction=action;root.lastValue=value}
    }
}
