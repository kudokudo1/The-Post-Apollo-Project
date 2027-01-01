import QtQuick
import QtQuick.Window
import "../../../widgets/tasks" as Tasks
import qs.services.connections
import qs.services.hub
Window {
    id: fixture
    width:1500;height:480;visible:true;color:"#16051f"
    property int writes:0
    readonly property int outsideCalls: ConnectionsBroker.calls+ApolloHubNotesStore.calls
    property var samples: Array.from({length:30},(_,i)=>({id:"task-"+i,title:"Fictional task "+i+" with a longer readable name",done:false,description:"",priority:"none",dueDate:null,projectId:null}))
    property var snapshot:({state:"ready",writable:true,projects:[],items:fixture.samples})
    QtObject {
        id: owner
        function updateTaskDetails(){fixture.writes++;return false}
    }
    QtObject {
        id: production
        property bool productionReviewAvailable:true
        property bool productionReviewPending:false
        property bool failed:false
        property bool started:false
        property string productionReviewError:""
        property var productionReview:({status:"INITIAL_REVIEW",review:{confirmed:false,identity:{revision:1,digest:"a".repeat(64),historyDigest:"b".repeat(64)}},preview:{total:30,items:fixture.samples}})
        function inspectProduction(){fixture.writes++;return false}
        function confirmProductionReview(){fixture.writes++;return false}
    }
    Tasks.TaskDetailsPane {
        id: details;objectName:"details";x:8;y:10;width:280;height:350
        todoStore:owner
        todoSnapshot:({state:"ready",writable:true,items:[{id:"editor",title:"Fictional editable details",description:"FIRST LINE\n"+Array.from({length:38},(_,i)=>"Line "+i+" — fictional details").join("\n")+"\nLAST LINE",priority:"none",dueDate:null}]})
        Component.onCompleted:chooseTask("editor")
    }
    Tasks.TaskProductionReviewPane {
        id: review;objectName:"review";x:306;y:10;width:280;height:370
        startupRoute:"SQLITE";widgetOpen:false;provider:production
    }
    Tasks.TaskProjectFolderDraft {
        id: folder;objectName:"folder";x:604;y:10;width:280;height:350
    }
    Tasks.TaskRecoveryStatusPaneM13q {objectName:"recovery";x:902;y:10;width:280;height:350}
    Tasks.TaskSyncPreviewPane {objectName:"sync";x:1200;y:10;width:280;height:420;todoSnapshot:fixture.snapshot}
    function seedFolder(){folder.state={nextId:31,nodes:Array.from({length:30},(_,i)=>({id:"d"+(i+1),kind:"task",title:"Fictional folder task "+i,parent:null,done:false,showProgress:false}))}}
    function folderState(){return JSON.stringify(folder.state)}
}
