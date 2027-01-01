import QtQuick
import QtQuick.Window
import "../../widgets/hub"
Window {
    id: root
    width: 310; height: 330; visible: true
    color: "#16051F"
    property int calls: 0
    property bool original: false
    property var entries: [{id:"t1",title:"Synthetic task",done:false},
                           {id:"t2",title:"Another task",done:true}]
    property var snapshot: ({state:"ready",writable:true,items:entries,remaining:1,total:2})
    property bool requestedDone: false
    property string requestedId: ""
    function settle(ok) {
        if(ok) entries=entries.map(r=>r.id===requestedId ? Object.assign({},r,{done:requestedDone}):r);
        snapshot={state:ok?"ready":"error",writable:ok,items:entries,remaining:entries.filter(r=>!r.done).length,total:2};
    }
    QtObject {
        id: provider
        function setTaskDone(id, done) {
            root.calls++;
            root.requestedId=id;root.requestedDone=done;
            // Actual editor sees a delayed owner observation; no new write
            // is confirmed merely because its pointer action was accepted.
            root.snapshot={state:"saving",writable:false,items:root.entries,remaining:1,total:2};
            return true;
        }
    }
    ApolloHubTodoMini {
        id: mini
        objectName:"testedTaskEditor"
        anchors.fill: parent
        todoStore:provider;todoSnapshot:root.snapshot
        taskScrollbarEnabled:true;fullSelectedTaskFace:true
    }
}
