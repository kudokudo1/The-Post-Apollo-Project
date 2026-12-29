import QtQuick
import QtQuick.Window
import "../../widgets/hub"

Window {
    id: fixture
    width: 540; height: 360; visible: true
    property int addCalls: 0
    property int renameCalls: 0
    property int escapeCalls: 0
    property int panelEscapeCalls: 0
    property int focusChanges: 0
    property bool entryFocused: false
    property string lastValue: ""
    property string lastTarget: ""
    property bool admit: true
    property int outsideClicks: 0
    property alias taskMini: todo
    function observe(state, writable) {
        todo.todoSnapshot = {state:state,writable:writable,remaining:1,total:1,
            items:[{id:"t1",title:"Existing title",done:false}],error:"synthetic"}
    }
    function rename() { todo.startRename({id:"t1",title:"Existing title",done:false}) }
    function pointFor(item) { return item.mapToItem(contentItem,item.width/2,item.height/2) }
    function menuPoint(menu, index) { return pointFor(menu.itemAt(index)) }
    QtObject {
        id: fakeStore
        function addTask(value) { fixture.addCalls++; fixture.lastValue=value; return fixture.admit }
        function renameTask(target,value) { fixture.renameCalls++; fixture.lastTarget=target; fixture.lastValue=value; return fixture.admit }
        function requestReload() { return true }
        function setTaskDone() { return false }
        function removeTask() { return false }
    }
    // A synthetic panel focus receiver mirrors the actual TasksW handoff
    // checked separately in its source contract. The real task mini's first
    // Escape must be consumed; only a subsequent Escape reaches the owner.
    Item {
        id: panel
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: function(event) {
            fixture.panelEscapeCalls++;
            event.accepted = true;
        }
        ApolloHubTodoMini {
            id: todo
            objectName: "actualTaskMini"
            x: 12; y: 12; width: 450; height: 310
            taskScrollbarEnabled: true
            todoStore: fakeStore
            todoSnapshot: ({state:"ready",writable:true,remaining:1,total:1,
                items:[{id:"t1",title:"Existing title",done:false}]})
            onTextFocusChanged: function(focused) {
                fixture.focusChanges++
                fixture.entryFocused=focused
            }
            onEntryEscapeReleased: {
                fixture.escapeCalls++;
                panel.forceActiveFocus();
            }
        }
    }
    Rectangle {
        x: 480; y: 12; width: 48; height: 30
        MouseArea { anchors.fill: parent; onClicked: fixture.outsideClicks++ }
    }
}
