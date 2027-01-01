import QtQuick
import "../../components"
import "TaskProjectFolderDraft.js" as Folder

Item {
    id: root
    // Explicit injected test transport only. Production leaves this null.
    property var persistentHost: null
    property var receipt: null
    property var pendingCommand: null
    property bool componentReady: false
    readonly property bool persistent: persistentHost !== null && persistentHost !== undefined
    readonly property bool busy: pendingCommand !== null
    readonly property bool canEdit: componentReady && (!persistent || (!!receipt && !busy
        && persistentHost.admissionReady !== false))
    readonly property int undoCount: persistent ? (receipt ? receipt.undo : 0) : undoStack.length
    readonly property int redoCount: persistent ? (receipt ? receipt.redo : 0) : redoStack.length
    property var state: Folder.seed()
    Component.onCompleted: {
        componentReady=true
        resetHost()
    }
    Component.onDestruction: componentReady=false
    onPersistentHostChanged: if(componentReady)resetHost()
    function resetHost() {
        const host=persistentHost
        const attached=host!==null && host!==undefined
        receipt=null;pendingCommand=null;selected="";editing="";closed=[]
        state=attached?({nextId:1,nodes:[]}):Folder.seed()
        undoStack=[];redoStack=[]
        message=attached?"LOADING // TEST DATABASE":"DRAFT // CHANGES NOT SAVED"
        if(attached)Qt.callLater(function(){
            if(root.componentReady && root.persistentHost===host && host)host.requestSnapshot()
        })
    }
    Connections {
        target: root.persistentHost
        ignoreUnknownSignals: true
        // Shared-host broadcasts do not acknowledge a deferred edit.
        // The legacy fixture host still uses its existing completed signal.
        function onSnapshotUpdated(snapshot) {
            if(!root.componentReady || !root.persistentHost || root.pendingCommand)return
            if(!root.acceptSnapshot(snapshot)){
                root.receipt=null
                root.state={nextId:1,nodes:[]}
                root.selected="";root.closed=[]
                root.message="PROJECT UNAVAILABLE // TEST DATABASE"
                return
            }
            root.message="SAVED // TEST DATABASE"
        }
        function onCompleted(wire) {
            if(!root.componentReady || !root.persistentHost)return
            const p=root.pendingCommand
            root.pendingCommand=null
            let payload
            try { payload=JSON.parse(wire) }
            catch(e) {root.receipt=null;root.message="NOT CONFIRMED // INVALID RESPONSE";return}
            if(!payload || (payload.ok && !payload.snapshot)) {
                root.receipt=null;root.message="NOT CONFIRMED // MISSING SNAPSHOT";return
            }
            if(!payload.ok) {
                root.message="NOT CONFIRMED // "+payload.error
                if(!root.acceptSnapshot(payload.snapshot))root.receipt=null
                return
            }
            const before=root.state
            if(!root.acceptSnapshot(payload.snapshot)) {
                root.receipt=null;root.message="NOT CONFIRMED // INVALID SNAPSHOT";return
            }
            if(p) {
                if(p.action==="create"){
                    const added=root.state.nodes.find(n=>!Folder.find(before,n.id))
                    root.selected=added?added.id:""
                    root.closed=root.closed.filter(x=>x!==p.parent)
                    entry.text=""
                } else if(p.action==="rename"){
                    root.editing="";entry.text=""
                } else if(p.action==="move"){
                    root.selected=p.id
                    if(p.zone==="inside")root.closed=root.closed.filter(x=>x!==p.target)
                } else if(["undo","redo","remove"].includes(p.action)){
                    root.selected="";root.editing="";entry.text=""
                }
            }
            root.message="SAVED // TEST DATABASE"
        }
    }
    function acceptSnapshot(s) {
        if(!s || !s.state || !Array.isArray(s.state.nodes) || !Number.isInteger(s.revision)
                || typeof s.digest!=="string" || !Number.isInteger(s.undo) || !Number.isInteger(s.redo))return false
        const projected=Folder.rows(s.state,[])
        if(projected.length!==s.state.nodes.length)return false
        state=s.state
        receipt=s
        closed=closed.filter(id=>!!Folder.find(state,id))
        if(!Folder.find(state,selected))selected=""
        if(editing&&!Folder.find(state,editing)){editing="";entry.text=""}
        return true
    }
    function submit(command) {
        if(!persistent||!canEdit)return false
        const host=persistentHost
        const revision=receipt.revision
        const digest=receipt.digest
        const wire=JSON.stringify(command)
        pendingCommand=command
        message="SAVING // TEST DATABASE"
        // Dispatch after the pointer callback and busy-state bindings settle.
        Qt.callLater(function(){
            if(!root.componentReady || root.persistentHost!==host || !root.pendingCommand)return
            try {
                if(!host.requestEdit(revision,digest,wire)) {
                    root.pendingCommand=null;root.receipt=null
                    root.message="NOT CONFIRMED // HOST BUSY"
                }
            } catch(e) {
                root.pendingCommand=null;root.receipt=null
                root.message="NOT CONFIRMED // DISPATCH FAILED"
            }
        })
        return true
    }
    function renameCurrent() {
        if(!editing||!canEdit)return
        if(persistent){submit({action:"rename",id:editing,title:entry.text.trim()});return}
        if(commit(Folder.edit(state,editing,"rename",entry.text))){editing="";entry.text=""}
    }
    function editRow(id,action) {
        if(!canEdit)return
        if(persistent)submit({action:action,id:id})
        else commit(Folder.edit(state,id,action))
    }
    property var undoStack: []
    property var redoStack: []
    property point dragPoint: Qt.point(-1,-1)
    property var closed: []
    property string selected: ""
    property string editing: ""
    property string dragging: ""
    property string hoverId: ""
    property string hoverZone: ""
    property string message: "DRAFT // CHANGES NOT SAVED"
    readonly property var rows: Folder.rows(state,closed)
    function commit(next) {
        if(persistent||!next)return false
        if(JSON.stringify(next)===JSON.stringify(state))return false
        undoStack=Folder.historyPush(undoStack,state)
        redoStack=[]
        state=next
        message="DRAFT // CHANGES NOT SAVED"
        return true
    }
    function restoreHistory(back) {
        if(persistent){submit({action:back?"undo":"redo"});return}
        const result=Folder.historyRestore(state,back?undoStack:redoStack)
        if(!result)return
        if(back) {
            redoStack=Folder.historyPush(redoStack,state)
            undoStack=result.remaining
        } else {
            undoStack=Folder.historyPush(undoStack,state)
            redoStack=result.remaining
        }
        state=result.state
        closed=closed.filter(id=>!!Folder.find(state,id))
        selected="";editing="";entry.text=""
        message=back?"UNDONE // DRAFT":"REDONE // DRAFT"
    }
    function removeSelected() {
        const n=Folder.find(state,selected)
        if(persistent){if(n)submit({action:"remove",id:n.id});return}
        if(n && commit(Folder.remove(state,n.id))){
            selected=n.parent||"";editing="";entry.text=""
            message="REMOVED // UNDO TO RESTORE"
        }
    }
    function cancelDrag() {
        dragging="";hoverId="";hoverZone="";dragPoint=Qt.point(-1,-1)
    }
    onVisibleChanged: if(!visible)cancelDrag()
    function create(kind) {
        const n=Folder.find(state,selected)
        const parent=n && (kind==="task" || n.kind==="folder") ? n.id : n ? n.parent : null
        if(!canEdit)return
        if(persistent){submit({action:"create",kind:kind,parent:parent,title:entry.text.trim()});return}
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
            if(persistent)submit({action:"move",id:dragging,target:hoverId||null,zone:hoverZone})
            else if(commit(Folder.move(state,dragging,hoverId||null,hoverZone))) {
                selected=dragging
                if(hoverZone==="inside")closed=closed.filter(x=>x!==hoverId)
            }
        }
        cancelDrag()
    }
    function updateDrop(point) {
        dragPoint=point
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
    Timer {
        objectName: "folderDragScroll"
        interval: 40
        repeat: true
        running: root.visible && root.dragging!=="" &&
                 Folder.edgeVelocity(list.mapFromItem(root,root.dragPoint.x,root.dragPoint.y).y,list.height)!==0
                 && root.dragPoint.x>=list.x && root.dragPoint.x<list.x+list.width
        onTriggered: {
            const p=list.mapFromItem(root,root.dragPoint.x,root.dragPoint.y)
            const maxY=list.originY+Math.max(0,list.contentHeight-list.height)
            const next=Math.max(list.originY,Math.min(maxY,list.contentY+Folder.edgeVelocity(p.y,list.height)))
            if(next!==list.contentY){
                list.contentY=next
                root.updateDrop(root.dragPoint)
            }
        }
    }
    Column {
        id: tools
        enabled: root.canEdit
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
                        if(root.editing)root.renameCurrent()
                        else root.create("folder")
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
                    if(root.editing)root.renameCurrent()
                    else root.selected=""
                }
            }
        }
        Row {
            width: parent.width;height: 30;spacing: 4
            ActionButton {
                objectName: "newDraftFolder"
                width: (parent.width-16)/5;height: 30;label: "+ FOLDER"
                accentColor: Colors.green;available: !root.editing && entry.text.trim().length>0
                onLeftClicked: root.create("folder")
            }
            ActionButton {
                objectName: "newDraftTask"
                width: (parent.width-16)/5;height: 30;label: "+ TASK"
                accentColor: Colors.green;available: !root.editing && entry.text.trim().length>0
                onLeftClicked: root.create("task")
            }
            ActionButton {
                objectName: "undoDraft"
                width: (parent.width-16)/5;height: 30;label: "UNDO"
                accentColor: Colors.red;available: root.undoCount>0 && !root.dragging
                onLeftClicked: root.restoreHistory(true)
            }
            ActionButton {
                objectName: "redoDraft"
                width: (parent.width-16)/5;height: 30;label: "REDO"
                accentColor: Colors.green;available: root.redoCount>0 && !root.dragging
                onLeftClicked: root.restoreHistory(false)
            }
            ActionButton {
                objectName: "removeDraft"
                width: (parent.width-16)/5;height: 30;label: "REMOVE"
                contentPadding: 2;labelPixelSize: 10
                accentColor: Colors.red;available: !!Folder.find(root.state,root.selected) && !root.dragging
                onLeftClicked: root.removeSelected()
            }
        }
    }
    ListView {
        id: list
        objectName: "folderDraftList"
        anchors.top: tools.bottom;anchors.topMargin: 6
        anchors.left: parent.left;anchors.right: folderRailHost.left;anchors.bottom: parent.bottom
        clip: true;spacing: 2;model: root.rows
        boundsBehavior: Flickable.StopAtBounds
        enabled: root.canEdit
        interactive: !root.dragging
        // Keep the grabbed delegate instantiated while scrolling the draft.
        cacheBuffer: root.dragging ? Math.max(0,root.rows.length*50) : 0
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
                    objectName: "draftCheck-"+row.modelData.id
                    width: 24;height: 28;contentPadding: 2
                    label: row.modelData.hasChildren?(root.closed.includes(row.modelData.id)?"+":"−"):
                        row.modelData.kind==="folder"?"□":""
                    StarCheckIndicator {
                        visible: !row.modelData.hasChildren&&row.modelData.kind==="task"
                        anchors.centerIn: parent
                        width:18;height:width
                        checked:row.modelData.done
                    }
                    accentColor: row.modelData.kind==="folder"||row.modelData.hasChildren?Colors.yellow:Colors.green
                    onWheel: event=>folderRail.handleWheel(event)
                    onLeftClicked: {
                        if(row.modelData.hasChildren){
                            let id=row.modelData.id
                            root.closed=root.closed.includes(id)?root.closed.filter(x=>x!==id):root.closed.concat([id])
                        }else if(row.modelData.kind==="task")root.editRow(row.modelData.id,"done")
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
                        onReleased: function(mouse) {
                            root.updateDrop(mapToItem(root,mouse.x,mouse.y))
                            root.finishDrag()
                        }
                        onCanceled: root.cancelDrag()
                    }
                }
                ActionButton {
                    objectName: "draftSelect-"+row.modelData.id
                    width: Math.max(0,parent.width-24-22-26-26-12);height: 28
                    contentPadding: 2;labelPixelSize: 12
                    label: row.modelData.title;labelHorizontalAlignment: Text.AlignLeft
                    accentColor: row.modelData.kind==="folder"?Colors.magenta:Colors.cyan
                    selected: root.selected===row.modelData.id
                    onWheel: event=>folderRail.handleWheel(event)
                    onLeftClicked: {root.selected=row.modelData.id;root.editing="";entry.text=""}
                }
                ActionButton {
                    objectName: "draftRename-"+row.modelData.id
                    width: 26;height: 28;label: "✎";contentPadding: 2;accentColor: Colors.yellow
                    onWheel: event=>folderRail.handleWheel(event)
                    onLeftClicked: root.rename(row.modelData.id)
                }
                ActionButton {
                    objectName: "draftProgress-"+row.modelData.id
                    width: 26;height: 28;label: "%";contentPadding: 2;accentColor: Colors.magenta
                    available: row.modelData.kind==="folder"
                    selected: row.modelData.showProgress
                    onWheel: event=>folderRail.handleWheel(event)
                    onLeftClicked: root.editRow(row.modelData.id,"progress")
                }
            }
            TaskHierarchyProgressR3e {
                x: row.indent+52;y: 30;width: Math.max(0,parent.width-x-4);height: 16
                visible: row.modelData.kind==="folder"&&row.modelData.showProgress
                progress: ({done:row.modelData.doneCount,total:row.modelData.total})
            }
        }
    }
    Item {
        id:folderRailHost
        anchors.top:list.top;anchors.bottom:list.bottom;anchors.right:parent.right
        width:folderRail.reservedExtent
        NeonScrollBar {
            id:folderRail
            objectName:"taskFolderDraftRail"
            flickable:list;geometryHost:folderRailHost;mountingParent:folderRailHost
            accountForContentOrigin:true;edgeInset:2
            visible:list.visible&&scrollable
            interactive:root.canEdit&&!root.dragging
            protectHandleDragFromAncestor:true
        }
    }
    Rectangle {
        visible: root.dragging!=="" && root.hoverZone==="inside" && root.hoverId===""
        anchors.bottom: parent.bottom;width: parent.width;height: 2;color: Colors.green
    }
}
