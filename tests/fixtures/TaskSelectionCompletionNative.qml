import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.components as Components
import "widgets/hub"
import "widgets/tasks"
import "services/projects"
ShellRoot {
    id: root
    property int phase:0
    property int ticks:0
    property bool inTick:false
    property bool capturing:false
    property double clickAt:0
    property bool originalDone:false
    property string secondId:""
    TaskSharedNativeBridgeR3p4{id:bridge;fixturePath:Quickshell.env("POST_APOLLO_R3M1_FIXTURE")}
    PanelWindow {
        id:window
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
        screen:Quickshell.screens[0];anchors{left:true;top:true}
        implicitWidth:450;implicitHeight:650
        Item {
        id:frame
        TestEvent{id:pointer}
        anchors.fill:parent
        focus:true
        Keys.priority:Keys.BeforeItem
        Keys.onShortcutOverride:event=>{if(frame.activeFocus&&shortcut.matches(event))event.accepted=true}
        Keys.onPressed:event=>{if(frame.activeFocus&&shortcut.trigger(event))event.accepted=true}
        TaskUndoShortcut {
            id:shortcut;provider:bridge;activeScope:true
            cleanEditors:!mini.unsavedLocalEntryDraft&&!details.dirty&&mini.pendingWriteKind===""&&!details.pendingWrite
            onFeedback:message=>mini.feedback=message
        }
        ApolloHubTodoMini {
            id:mini
            width:parent.width;height:320
            todoStore:bridge;todoSnapshot:bridge.snapshot;taskScrollbarEnabled:true;fullSelectedTaskFace:true
            selectedTaskId:details.selectedTaskId
            onTaskSelected: taskId=>{details.chooseTask(taskId);if(details.selectedTaskId===taskId)frame.forceActiveFocus()}
        }
        TaskDetailsPane {
            id:details
            anchors.top:mini.bottom;anchors.bottom:parent.bottom
            width:parent.width
            todoStore:bridge;todoSnapshot:bridge.snapshot
        }
        }
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name&&item.visible)return item;
        for(const c of item.children||[]){const result=find(c,name);if(result)return result;}
        return null;
    }
    function click(name) {
        const item=find(mini,name);if(!item)return false;
        pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);return true;
    }
    function row(id){return bridge.snapshot.items.find(x=>x.id===id)}
    function fail(s){console.error("TASK_SELECTION_FAIL "+s);Qt.exit(1)}
    Component.onCompleted:if(!bridge.start())fail("fixture start")
    Timer {
        repeat:true;running:true;interval:25
        onTriggered:{
            // TestEvent may pump the event loop; never reenter a pointer/key
            // phase while a larger delegate refresh is being dispatched.
            if(root.inTick||root.capturing)return;
            root.inTick=true;
            try {
            if(++root.ticks>900||bridge.failed){root.fail("timeout/writer "+root.phase+" "+bridge.snapshot.error);return;}
            if(root.phase===0&&bridge.ready){
                frame.forceActiveFocus();
                if(!frame.activeFocus)return;
                const delivered=pointer.keyClick(Qt.Key_Z,Qt.ControlModifier,0);
                if(!delivered||!bridge.ready||bridge.revision!==1||mini.feedback!=="NO UNDO AVAILABLE"){root.fail("empty-history key "+JSON.stringify({delivered,ready:bridge.ready,revision:bridge.revision,feedback:mini.feedback,clean:shortcut.cleanEditors,focus:frame.activeFocus,active:frame.activeFocus,receipts:bridge.folderReceipts}));return;}
                root.originalDone=root.row("t1").done;
                if(!root.click("taskSelect_t1"))return;
                if(details.selectedTaskId!=="t1"||bridge.revision!==1||root.row("t1").done!==root.originalDone){root.fail("selection mutated completion or did not select");return;}
                root.secondId=String(mini.entries.find(x=>x.id!=="t1").id);
                const face=root.find(mini,"taskSelectedFace_t1"),outline=root.find(mini,"taskSelectedOutline_t1"),title=root.find(mini,"taskSelectionTitle_t1"),target=root.find(mini,"taskSelect_t1");
                if(!face||!outline||!title||!target||face.color!==Components.Colors.yellow||face.radius!==0||outline.radius!==0||outline.border.color!==Components.Colors.magenta||outline.border.width!==1||outline.width!==face.width||face.width<=target.width||title.color!==Components.Colors.magenta){root.fail("actual whole selected face color and geometry");return;}
                root.capturing=true;
                if(!face.parent.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_TASK_CAPTURE_DIR")+"/selected-task-row.png")){root.fail("selected row capture");return;}root.capturing=false;root.phase=1;})){root.fail("selected row capture unavailable");return;}

            }else if(root.phase===1){
                if(!root.click("taskSelect_"+root.secondId))return;
                if(details.selectedTaskId!==root.secondId||bridge.revision!==1||root.find(mini,"taskSelectedFace_t1")||!root.find(mini,"taskSelectedFace_"+root.secondId)){root.fail("second selection and actual moving highlight");return;}
                details.priorityDraft=details.priorityDraft==="urgent"?"high":"urgent";
                if(!root.click("taskSelect_t1")||details.selectedTaskId!==root.secondId){root.fail("dirty detail discarded");return;}
                details.resetDraft();
                root.phase=2;
            }else if(root.phase===2){
                root.clickAt=Date.now();
                if(!root.click("taskCompletion_t1"))return;
                const button=root.find(mini,"taskCompletion_t1");
                const star=root.find(button,"taskCompletionStar_t1");
                if(!button||!star||mini.pendingDoneId!=="t1"||star.checked===root.originalDone
                    ||star.checkedColor!==Components.Colors.yellow||star.uncheckedColor!==Components.Colors.yellow
                    ||root.row("t1").done!==root.originalDone||bridge.snapshot.state!=="saving"
                    ||details.selectedTaskId!==root.secondId){root.fail("no immediate explicit pending feedback or selection changed");return;}
                console.info("TASK_PENDING_UI_MS "+(Date.now()-root.clickAt));
                root.phase=3;
            }else if(root.phase===3&&bridge.ready&&bridge.revision===2){
                const star=root.find(mini,"taskCompletionStar_t1");
                if(!star||star.checked===root.originalDone||star.checkedColor!==Components.Colors.magenta
                    ||star.uncheckedColor!==Components.Colors.white||mini.pendingDoneId!==""||root.row("t1").done===root.originalDone||details.selectedTaskId!==root.secondId
                    ||mini.pendingWriteKind!==""){root.fail("authority or selection readback");return;}
                console.info("TASK_AUTHORITY_READBACK_MS "+(Date.now()-root.clickAt));
                mini.entryInput.forceActiveFocus();
                root.phase=4;
            }else if(root.phase===4&&mini.entryInput.activeFocus){
                if(!pointer.keyClick(Qt.Key_A,Qt.NoModifier,0)||mini.entryInput.text!=="a"){root.fail("actual native input");return;}
                if(!pointer.keyClick(Qt.Key_Z,Qt.ControlModifier,0)||mini.entryInput.text!==""||bridge.revision!==2){root.fail("native text undo escaped to storage");return;}
                frame.forceActiveFocus();
                root.phase=5;
            }else if(root.phase===5&&frame.activeFocus){
                if(!pointer.keyClick(Qt.Key_Z,Qt.ControlModifier,0)||!shortcut.pending){root.fail("actual Undo review route");return;}
                root.phase=6;
            }else if(root.phase===6&&bridge.ready&&bridge.revision===3){
                if(root.row("t1").done!==root.originalDone){root.fail("Undo did not restore completion");return;}
                const received=pointer.keyClick(Qt.Key_Z,Qt.ControlModifier,0);
                if(!received||!bridge.ready||bridge.revision!==3){root.fail("empty second Undo "+JSON.stringify({received,ready:bridge.ready,revision:bridge.revision,focus:frame.activeFocus,feedback:mini.feedback,awaiting:bridge.awaiting,state:bridge.snapshot.state,error:bridge.snapshot.error,failed:bridge.failed,pending:shortcut.pending!==null,undo:Object.values(bridge.folderReceipts).map(r=>r.undo)}));return;}
                if(!pointer.keyClick(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier,0)||!shortcut.pending){root.fail("Redo review route");return;}
                root.phase=7;
            }else if(root.phase===7&&bridge.ready&&bridge.revision===4){
                if(root.row("t1").done===root.originalDone){root.fail("Redo did not restore completion");return;}
                console.info("TASK_SELECTION_NATIVE_PASS");Qt.quit();
            }
            } finally {root.inTick=false;}
        }
    }
}
