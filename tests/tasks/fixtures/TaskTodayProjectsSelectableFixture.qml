import QtQuick
import QtQuick.Window
import "../../../widgets/tasks"
Window {
    id: fixture
    width: 550; height: 760; visible: true
    property alias today: today
    property alias projects: projects
    property bool projectsMode: false
    property bool routesEnabled: true
    property int calls: 0
    property string destination: ""
    property string selected: ""
    property string openedId: ""
    property int ownerCalls: 0
    property string ownerTarget: ""
    readonly property var sampleSnapshot: ({
        state:"ready", writable:true, projects:[{id:"p1",name:"Sample project",remaining:1,total:1}],
        items:[
            {id:"plain",title:"Plain α 🌌",done:false,dueDate:"2026-10-23",priority:"high",projectId:null},
            {id:"styled",title:"<b>Styled title</b>",done:false,dueDate:"2026-10-23",priority:"low",projectId:"p1"}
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
        function assignTaskProject(id,target) {
            fixture.ownerCalls++; fixture.ownerTarget=id; return false
        }
    }
    TaskTodayPane {
        id: today
        objectName: "actualToday"
        x: 15; y: 15; width: 440; height: 620
        visible: !fixture.projectsMode
        todoSnapshot: fixture.sampleSnapshot
        selectedTextDraftHandoff: fixture.routesEnabled ? fixture.recordHandoff : null
        onOpenTaskRequested: function(id) { fixture.openedId=id }
    }
    TaskProjectsPane {
        id: projects
        objectName: "actualProjects"
        x: 15; y: 15; width: 440; height: 620
        visible: fixture.projectsMode
        todoSnapshot: fixture.sampleSnapshot
        todoStore: owner
        selectedTextDraftHandoff: fixture.routesEnabled ? fixture.recordHandoff : null
        onOpenTaskRequested: function(id) { fixture.openedId=id }
    }
    // Compare renderer output directly for plain Unicode and styled markup,
    // avoiding user data; geometry/appearance are inherited from the old slot.
    TaskGlowText {
        objectName: "legacyPlain"
        x: 15; y: 650; width: 210; height: 20
        text: "Plain α 🌌 & more"; color: "white"; font.pixelSize: 12
    }
    TaskSelectableGlowText {
        objectName: "newPlain"
        x: 15; y: 680; width: 210; height: 20
        text: "Plain α 🌌 & more"; color: "white"; font.pixelSize: 12
    }
    TaskGlowText {
        objectName: "legacyStyled"
        x: 240; y: 650; width: 210; height: 20
        text: "<b>Styled title</b>"; color: "white"; font.pixelSize: 12
    }
    TaskSelectableGlowText {
        objectName: "newStyled"
        x: 240; y: 680; width: 210; height: 20
        text: "<b>Styled title</b>"; color: "white"; font.pixelSize: 12
    }
}
