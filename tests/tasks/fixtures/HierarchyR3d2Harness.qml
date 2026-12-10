import QtQuick
import QtQuick.Window
import "../../../widgets/tasks" as Tasks
Window {
    id: window
    width: 320
    height: 260
    visible: true
    property var fixture: {
        let rows = [{id:"b1", title:"Development", kind:"bucket", projectId:"p1", parentId:null, depth:0},
                    {id:"t1", title:"Parent", kind:"task", projectId:"p1", parentId:"b1", depth:1},
                    {id:"t2", title:"Child", kind:"task", projectId:"p1", parentId:"t1", depth:2}]
        for (let i=3; i<=30; ++i)
            rows.push({id:"t"+i, title:"Task "+i, kind:"task", projectId:"p1",parentId:"b1",depth:1})
        rows.push({id:"b2",title:"Empty",kind:"bucket",projectId:"p1",parentId:null,depth:0})
        return rows
    }
    Tasks.TaskHierarchyPreviewPaneR3d1 {
        id: pane
        objectName: "hierarchyPane"
        anchors.fill: parent
        rows: window.fixture
    }
    function focusPane() { pane.forceActiveFocus() }
}
