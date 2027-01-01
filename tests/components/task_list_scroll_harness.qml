import QtQuick
import QtQuick.Window
import "../../widgets/tasks"
Window {
    id: root
    width: 1140; height: 850; visible: true
    property int opened: 0
    readonly property var fixture: ({
        state:"ready", writable:false,
        items:Array.from({length:30}, (_,i)=>({id:"t"+i,title:"Synthetic "+i,done:false,dueDate:"2020-01-01",priority:"none"})),
        projects: Array.from({length:20}, (_,i)=>({id:"p"+i,name:"Synthetic project "+i,remaining:1,total:1}))
    })
    TaskTodayPane {
        x:30; y:30; width:320; height:780
        todoSnapshot: root.fixture
        onOpenTaskRequested: root.opened++
    }
    TaskPlannerPane {
        x:410; y:30; width:320; height:780
        todoSnapshot: root.fixture
        monthKey: "2020-01-01"; selectedDate:"2020-01-01"
        onOpenTaskRequested: root.opened++
    }
    TaskProjectsPane {
        x:790; y:30; width:320; height:780
        todoSnapshot: root.fixture
        onOpenTaskRequested: root.opened++
    }
    TaskPlannerSchedulePane {
        objectName: "task-schedule-fixture"
        visible: false
        x:410; y:30; width:320; height:780
        todoSnapshot: root.fixture
        selectedDate:"2020-01-01"
    }
}
