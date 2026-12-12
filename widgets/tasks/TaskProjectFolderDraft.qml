import QtQuick
import "../../components"
import "TaskProjectFolderDraft.js" as Folder

Item {
    id: root
    property var state: Folder.seed()
    property var previous: null
    property var closed: []
    property string selected: ""
    property string editing: ""
    property string dragging: ""
    property string hoverId: ""
    property string hoverZone: ""
    property string message: "DRAFT // CHANGES NOT SAVED"
    readonly property var rows: Folder.rows(state,closed)
    function commit(next) {
        if(!next)return false
        previous=state
        state=next
        message="DRAFT // CHANGES NOT SAVED"
        return true
    }
    function create(kind) {
        const n=Folder.find(state,selected)
        const parent=n && (kind==="task" || n.kind==="folder") ? n.id : n ? n.parent : null
        const id="d"+state.nextId
        if(commit(Folder.create(state,kind,parent,entry.text))) {
            closed=closed.filter(x=>x!==parent)
            selected=id;entry.text=""
        }
    }
    function rename(id) {
        const n=Folder.find(state,id)
        if(n){selected=id;editing=id;entry.text=n.title;entry.forceActiveFocus();entry.selectAll()}
    }
    function finishDrag() {
        if(dragging && hoverZone && Folder.destination(state,dragging,hoverId||null,hoverZone)) {
            if(commit(Folder.move(state,dragging,hoverId||null,hoverZone))) {
                selected=dragging
                if(hoverZone==="inside")closed=closed.filter(x=>x!==hoverId)
            }
        }
        dragging="";hoverId="";hoverZone=""
    }
    function updateDrop(point) {
        hoverId="";hoverZone=""
        const p=list.mapFromItem(root,point.x,point.y)
        if(p.x<0||p.x>=list.width||p.y<0||p.y>=list.height)return
        const item=list.itemAt(p.x+list.contentX,p.y+list.contentY)
        if(!item) {
            if(Folder.destination(state,dragging,null,"inside"))hoverZone="inside"
            return
        }
        const y=list.mapToItem(item,p.x,p.y).y/item.height
        const zone=y<0.25?"before":y>0.75?"after":"inside"
        if(Folder.destination(state,dragging,item.modelData.id,zone)){
            hoverId=item.modelData.id;hoverZone=zone
        }
    }
    Column {
        id: tools
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 4
        TaskGlowText {
            width: parent.width; height: 22
            color: Colors.yellow; font.pixelSize: 12
            text: root.message
        }
        Row {
            width: parent.width; height: 30; spacing: 4
            Rectangle {
                width: Math.max(0,parent.width-76);height: 30
                color: Colors.black;border.color: Colors.cyan
                TextInput {
                    id: entry
                    objectName: "folderDraftName"
                    anchors.fill: parent;anchors.margins: 4
                    color: Colors.magenta;font.pixelSize: 13
                    maximumLength: 160;clip: true;selectByMouse: true
                    onAccepted: {
                        if(root.editing && root.commit(Folder.edit(root.state,root.editing,"rename",text))){
                            root.editing="";text=""
                        } else if(!root.editing)root.create("folder")
                    }
                }
                TaskGlowText {
                    anchors.fill: parent;anchors.margins: 4
                    visible: !entry.text && !entry.activeFocus
                    text: "NAME";color: Colors.cyan
                }
            }
            ActionButton {
                width: 72;height: 30;label: root.editing?"RENAME":"ROOT"
                accentColor: Colors.green;contentPadding: 2
                onLeftClicked: {
                    if(root.editing){
                        if(root.commit(Folder.edit(root.state,root.editing,"rename",entry.text))){
                            root.editing="";entry.text=""
                        }
                    }else root.selected=""
                }
            }
        }
        Row {
            width: parent.width;height: 30;spacing: 4
            ActionButton {
                objectName: "newDraftFolder"
                width: (parent.width-8)/3;height: 30;label: "+ FOLDER"
                accentColor: Colors.green;available: !root.editing && entry.text.trim().length>0
                onLeftClicked: root.create("folder")
            }
            ActionButton {
                objectName: "newDraftTask"
                width: (parent.width-8)/3;height: 30;label: "+ TASK"
                accentColor: Colors.green;available: !root.editing && entry.text.trim().length>0
                onLeftClicked: root.create("task")
            }
            ActionButton {
                objectName: "undoDraft"
                width: (parent.width-8)/3;height: 30;label: "UNDO"
                accentColor: Colors.red;available: root.previous!==null
                onLeftClicked: {root.state=root.previous;root.previous=null;root.selected="";root.editing="";entry.text=""}
            }
        }
    }
    ListView {
        id: list
        objectName: "folderDraftList"
        anchors.top: tools.bottom;anchors.topMargin: 6
        anchors.left: parent.left;anchors.right: parent.right;anchors.bottom: parent.bottom
        clip: true;spacing: 2;model: root.rows
        boundsBehavior: Flickable.StopAtBounds
        interactive: !root.dragging
        delegate: Item {
            id: row
            required property var modelData
            width: list.width;height: modelData.kind==="folder"&&modelData.showProgress?48:32
            readonly property real indent: Math.min(modelData.depth*12,Math.max(0,width-190))
            Rectangle {
                anchors.fill: parent;color: Colors.dark
                border.color: root.hoverId===row.modelData.id&&root.hoverZone==="inside"?Colors.green:
                    root.selected===row.modelData.id?Colors.magenta:Colors.dark
            }
            Rectangle {
                visible: root.hoverId===row.modelData.id&&["before","after"].includes(root.hoverZone)
                width: parent.width;height: 2
                y: root.hoverZone==="before"?0:parent.height-2;color: Colors.green;z: 2
            }
            Row {
                x: row.indent+2;width: Math.max(0,row.width-x-2);height: 30;spacing: 3
                ActionButton {
                    width: 24;height: 28;contentPadding: 2
                    label: row.modelData.hasChildren?(root.closed.includes(row.modelData.id)?"+":"−"):
                        row.modelData.kind==="folder"?"□":row.modelData.done?"✓":"○"
                    accentColor: row.modelData.kind==="folder"||row.modelData.hasChildren?Colors.yellow:Colors.green
                    onLeftClicked: {
                        if(row.modelData.hasChildren){
                            let id=row.modelData.id
                            root.closed=root.closed.includes(id)?root.closed.filter(x=>x!==id):root.closed.concat([id])
                        }else if(row.modelData.kind==="task")root.commit(Folder.edit(root.state,row.modelData.id,"done"))
                    }
                }
                Rectangle {
                    id: grip
                    objectName: "drag-"+row.modelData.id
                    width: 22;height: 28;color: Colors.black;border.color: Colors.cyan
                    TaskGlowText {anchors.fill: parent;text: "⋮⋮";color: Colors.cyan;horizontalAlignment: Text.AlignHCenter}
                    MouseArea {
                        anchors.fill: parent;preventStealing: true
                        onPressed: {root.dragging=row.modelData.id}
                        onPositionChanged: function(mouse) {
                            if(pressed)root.updateDrop(mapToItem(root,mouse.x,mouse.y))
                        }
                        onReleased: root.finishDrag()
                        onCanceled: {root.dragging="";root.hoverId="";root.hoverZone=""}
                    }
                }
                ActionButton {
                    objectName: "draftSelect-"+row.modelData.id
                    width: Math.max(0,parent.width-24-22-26-26-12);height: 28
                    contentPadding: 2;labelPixelSize: 12
                    label: row.modelData.title;labelHorizontalAlignment: Text.AlignLeft
                    accentColor: row.modelData.kind==="folder"?Colors.magenta:Colors.cyan
                    selected: root.selected===row.modelData.id
                    onLeftClicked: {root.selected=row.modelData.id;root.editing="";entry.text=""}
                }
                ActionButton {
                    width: 26;height: 28;label: "✎";contentPadding: 2;accentColor: Colors.yellow
                    onLeftClicked: root.rename(row.modelData.id)
                }
                ActionButton {
                    width: 26;height: 28;label: "%";contentPadding: 2;accentColor: Colors.magenta
                    available: row.modelData.kind==="folder"
                    selected: row.modelData.showProgress
                    onLeftClicked: root.commit(Folder.edit(root.state,row.modelData.id,"progress"))
                }
            }
            TaskHierarchyProgressR3e {
                x: row.indent+52;y: 30;width: Math.max(0,parent.width-x-4);height: 16
                visible: row.modelData.kind==="folder"&&row.modelData.showProgress
                progress: ({done:row.modelData.doneCount,total:row.modelData.total})
            }
        }
    }
    Rectangle {
        visible: root.dragging!=="" && root.hoverZone==="inside" && root.hoverId===""
        anchors.bottom: parent.bottom;width: parent.width;height: 2;color: Colors.green
    }
}
