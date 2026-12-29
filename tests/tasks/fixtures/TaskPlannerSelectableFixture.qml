import QtQuick
import QtQuick.Window
import "../../../widgets/tasks"
Window {
    id: fixture
    width: 550; height: 740; visible: true
    property alias planner: planner
    property bool routesEnabled: true
    property int calls: 0
    property string destination: ""
    property string selected: ""
    property string openedId: ""
    function pointFor(item) { return item.mapToItem(contentItem, item.width/2, item.height/2) }
    function hitRange(item, from, to) {
        const a=item.positionToRectangle(from), b=item.positionToRectangle(to)
        return [item.mapToItem(contentItem,a.x,a.y+a.height/2),
                item.mapToItem(contentItem,b.x,b.y+b.height/2)]
    }
    function menuPoint(menu,i) { return pointFor(menu.itemAt(i)) }
    function recordHandoff(dest,text) {
        calls++; destination=dest; selected=text; return true
    }
    TaskPlannerPane {
        id: planner
        objectName: "actualPlanner"
        x: 15; y: 15; width: 440; height: 700
        todoSnapshot: ({state:"ready",items:[
            {id:"sample",title:"Synthetic task α",done:false,dueDate:"2026-10-23",priority:"high"},
            {id:"neighbor",title:"Neighbor",done:true,dueDate:"2026-10-24",priority:"low"}
        ]})
        monthKey: "2026-10-01"
        selectedDate: "2026-10-23"
        schedulingAllowed: false
        selectedTextDraftHandoff: fixture.routesEnabled ? fixture.recordHandoff : null
        onOpenTaskRequested: function(id) { fixture.openedId=id }
    }
}
