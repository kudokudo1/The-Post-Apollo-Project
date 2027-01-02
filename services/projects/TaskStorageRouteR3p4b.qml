import QtQuick
import "../hub/ApolloHubTodoPolicy.js" as TodoPolicy

// Startup selection only. No process, data path, authority or activation.
// A selected provider is supplied by the owning host, never inferred from
// a writable snapshot or a session string. Missing provider fails closed.
QtObject {
    id: route
    property bool sqliteSelected: false
    property var legacyStore: null
    property var sqliteStore: null
    readonly property var activeStore: sqliteSelected
        ? (sqliteStore || blockedStore) : (legacyStore || blockedStore)
    readonly property QtObject blockedFolder: QtObject {
        readonly property bool admissionReady: false
        signal completed(string wire)
        signal snapshotUpdated(var data)
        function requestSnapshot() {
            completed(JSON.stringify({ok:false,error:"TASKS_PROVIDER_UNAVAILABLE"}))
        }
        function requestEdit(revision,digest,wire){return false}
    }
    readonly property QtObject blockedStore: QtObject {
        readonly property string storageState: "error"
        readonly property string errorCode: "TASKS_PROVIDER_UNAVAILABLE"
        readonly property var snapshot: TodoPolicy.view(storageState,TodoPolicy.emptyDocument(),errorCode)
        function addTask(title){return false}
        function setTaskDone(id,done){return false}
        function renameTask(id,title){return false}
        function updateTaskDetails(id,priority,description,dueDate){return false}
        function createProject(name){return false}
        function assignTaskProject(taskId,projectId){return false}
        function renameProject(id,name){return false}
        function deleteProject(id,confirmed){return false}
        function removeTask(id,confirmed){return false}
        function importNoteTasks(batch){return {ok:false,reason:"TASKS_PROVIDER_UNAVAILABLE"}}
        readonly property bool reloadAvailable:false
        function reloadFromDisk(){return false}
        function folderStoreFor(projectId){return route.blockedFolder}
    }
}
