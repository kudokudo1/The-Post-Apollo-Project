import QtQuick
import QtQuick.Window
import "../../../widgets/tasks"
import "../../../widgets/hub"
Window {
    id: fixture
    width: 620; height: 740; visible: true
    property alias taskList: taskList
    property alias details: details
    property bool routesEnabled: true
    property int calls: 0
    property string destination: ""
    property string selected: ""
    property int ownerCalls: 0
    property string lastTarget: ""
    property string lastDescription: ""
    property int selectedCalls: 0
    property var sampleSnapshot: ({
        state:"ready", writable:true, remaining:2,total:2,
        items:[
            {id:"plain",title:"Plain α 🌌",done:false,dueDate:"2026-10-23",priority:"high",description:"Existing detail",projectId:null},
            {id:"styled",title:"<b>Styled title</b>",done:false,dueDate:null,priority:"low",description:"Styled task detail",projectId:null}
        ]
    })
    function pointFor(item) { return item.mapToItem(contentItem,item.width/2,item.height/2) }
    function hitRange(item, from, to) {
        const a=item.positionToRectangle(from), b=item.positionToRectangle(to)
        return [item.mapToItem(contentItem,a.x,a.y+a.height/2),
                item.mapToItem(contentItem,b.x,b.y+b.height/2)]
    }
    function menuPoint(menu,i) { return pointFor(menu.itemAt(i)) }
    function recordHandoff(dest,text) {
        calls++; destination=dest; selected=text; return true
    }
    QtObject {
        id: owner
        function updateTaskDetails(id,priority,description,date) {
            fixture.ownerCalls++; fixture.lastTarget=id; fixture.lastDescription=description; return false
        }
    }
    ApolloHubTodoMini {
        id: taskList
        objectName: "actualList"
        x: 15; y: 15; width: 430; height: 240
        taskScrollbarEnabled: true
        todoStore: owner
        todoSnapshot: fixture.sampleSnapshot
        selectedTextDraftHandoff: fixture.routesEnabled ? fixture.recordHandoff : null
        onTaskSelected: function(id) {
            fixture.selectedCalls++;
            details.chooseTask(id);
        }
    }
    TaskDetailsPane {
        id: details
        objectName: "actualDetails"
        x: 15; y: 265; width: 430; height: 350
        todoStore: owner
        todoSnapshot: fixture.sampleSnapshot
        selectedTextDraftHandoff: fixture.routesEnabled ? fixture.recordHandoff : null
    }
}
