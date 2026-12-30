import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"

ShellRoot {
    id:h
    property int phase:0
    property int ticks:0
    property int index:0
    property string before:""
    property var sequence:[
        [Qt.Key_P,"1:1"],[Qt.Key_P,"1:0"],[Qt.Key_P,"1:1"],[Qt.Key_B,"1:2"],[Qt.Key_B,"1:5"],[Qt.Key_B,"1:2"],
        [Qt.Key_E,"1:3"],[Qt.Key_U,"3:1"],[Qt.Key_U,"3:4"],[Qt.Key_U,"3:1"],
        [Qt.Key_W,"2:1"],[Qt.Key_M,"2:0"],[Qt.Key_V,"2:2"],[Qt.Key_G,"2:3"],
        [Qt.Key_T,"3:2"],[Qt.Key_T,"3:3"],[Qt.Key_D,"3:0"],[Qt.Key_U,"3:1"],[Qt.Key_U,"3:4"]
    ]
    SoulArtboardDraft{id:doc}
    SoulLayoutDraft{id:layout}
    PanelWindow{
        id:panel
        screen:Quickshell.screens[0]
        anchors{top:true;left:true}
        implicitWidth:900;implicitHeight:650;color:"#14101f"
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
        SoulWorkspace{
            id:work
            anchors.fill:parent
            TestEvent{id:input}
            draft:layout;artboardDraft:doc;canvasArchive:null
            editorOpen:false;artboardOpen:false;helpOpen:false
            TextInput{id:inside;objectName:"insideNativeShortcutText";x:10;y:10;width:100;height:22;z:200;color:"white";text:"native"}
        }
        TextInput{id:outside;objectName:"outsideNativeShortcutText";x:200;y:0;width:100;height:20;z:200;color:"white";text:"outside"}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
    function check(ok,label){if(!ok){console.error("SOUL_SHORTCUTS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function count(){return doc.selectedLayer(doc.selectedBoard).content.length;}
    Timer{
        interval:200;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>100){h.check(false,"timeout "+h.phase);return;}
            const v=h.find(work,"soulWorkspaceViewport");
            if(!v)return;
            if(h.phase===0){v.forceActiveFocus();h.phase++;return;}
            if(h.phase===1){
                if(!v.activeFocus)return;
                const entry=h.sequence[h.index];if(!h.check(input.keyClick(entry[0],Qt.NoModifier,0),"native key event delivered to actual panel"))return;
                if(!h.check(layout.paneOneActiveButton===entry[1],"actual keyboard tool "+entry[0]+" expected "+entry[1]+" actual "+layout.paneOneActiveButton))return;
                if(entry[1]==="3:4"&&!h.check(v.protractorActive&&v.pendingTool==="","actual merged Protractor is active, not pending"))return;
                if(entry[1]==="1:5"&&!h.check(v.drawingTool==="stamp"&&v.brushActive,"actual Effects repeat-stamp tool"))return;
                if(entry[1]==="3:2"&&!h.check(v.textActive,"actual editable Text tool"))return;
                if(++h.index===h.sequence.length)h.phase++;return;
            }
            if(h.phase===2){
                layout.togglePaneButton(1,1);layout.togglePaneButton(3,4);
                input.keyClick(Qt.Key_U,Qt.NoModifier,0);
                if(!h.check(layout.paneOneActiveButton==="3:1","explicit choice resets cycle to Figure"))return;
                h.before=JSON.stringify(doc.boards);
                for(const k of [Qt.Key_J,Qt.Key_K,Qt.Key_F])input.keyClick(k,Qt.NoModifier,0);
                if(!h.check(layout.paneOneActiveButton==="1:7"&&JSON.stringify(doc.boards)===h.before&&!doc.transformDraft,"actual Mesh/Move without selection cannot mutate artwork"))return;
                input.keyClick(Qt.Key_R,Qt.NoModifier,0);
                if(!h.check(doc.cameraRotation===30&&JSON.stringify(doc.boards)===h.before,"R changes camera only"))return;
                if(!h.check(layout.shortcutDraft.rebind("rotate-view",Qt.Key_Q,Qt.NoModifier),"actual Rotate command rebind"))return;
                input.keyClick(Qt.Key_R,Qt.NoModifier,0);
                if(!h.check(doc.cameraRotation===30,"old chord no longer rotates"))return;
                input.keyClick(Qt.Key_Q,Qt.NoModifier,0);
                if(!h.check(doc.cameraRotation===60&&layout.shortcutDraft.resetRow("rotate-view"),"new actual Rotate chord and reset"))return;
                input.keyClick(Qt.Key_R,Qt.NoModifier,0);
                if(!h.check(doc.cameraRotation===90&&JSON.stringify(doc.boards)===h.before,"restored R chord camera-only"))return;
                input.keyClick(Qt.Key_U,Qt.NoModifier,0);
                if(!h.check(layout.paneOneActiveButton==="3:1","different shortcut resets cycle"))return;
                input.keyClick(Qt.Key_P,Qt.NoModifier,0);
                if(!h.check(doc.beginStroke(5,5,"#ff0000",10,100,"pencil")&&doc.appendStroke(15,15)&&doc.commitStroke()&&h.count()===1,"actual document stroke"))return;
                h.phase++;return;
            }
            if(h.phase===3){
                input.keyClick(Qt.Key_Z,Qt.ControlModifier,0);if(!h.check(h.count()===0,"real Undo"))return;
                input.keyClick(Qt.Key_Z,Qt.AltModifier,0);if(!h.check(h.count()===1,"real Alt+Z Redo"))return;
                input.keyClick(Qt.Key_Z,Qt.ControlModifier,0);if(!h.check(h.count()===0,"real second Undo"))return;
                input.keyClick(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier,0);if(!h.check(h.count()===1,"real Ctrl+Shift+Z Redo"))return;
                input.keyClick(Qt.Key_G,Qt.ControlModifier,0);
                const folder=doc.selectedLayer(doc.selectedBoard).folderId,records=doc.folders(doc.selectedBoard);
                if(!h.check(folder&&records.length===1&&records[0].id===folder&&h.count()===1,"real atomic folder and selected layer, stroke retained"))return;
                h.before=JSON.stringify(doc.boards);
                input.keyClick(Qt.Key_C,Qt.ControlModifier,0);input.keyClick(Qt.Key_E,Qt.ControlModifier,0);
                if(!h.check(JSON.stringify(doc.boards)===h.before,"clipboard/merge without eligible selection or lower layer do not mutate"))return;
                input.keyClick(Qt.Key_N,Qt.ControlModifier|Qt.ShiftModifier,0);
                if(!h.check(doc.selectedLayer(doc.selectedBoard).storageType==="raster"&&h.count()===0,"actual Raster command"))return;
                input.keyClick(Qt.Key_Z,Qt.ControlModifier,0);if(!h.check(h.count()===1,"undo Raster creation restores editing layer"))return;
                inside.forceActiveFocus();inside.cursorPosition=inside.length;h.phase++;return;
            }
            if(h.phase===4){
                if(!inside.activeFocus)return;
                input.keyClick(Qt.Key_B,Qt.NoModifier,0);
                if(!h.check(inside.text==="nativeb"&&layout.paneOneActiveButton==="1:1","native text input owns letter, no tool switch"))return;
                input.keyClick(Qt.Key_R,Qt.NoModifier,0);
                if(!h.check(inside.text==="nativebr"&&doc.cameraRotation===90,"native text owns R without rotating view"))return;
                input.keyClick(Qt.Key_Z,Qt.ControlModifier,0);
                if(inside.text==="nativeb")input.keyClick(Qt.Key_Z,Qt.ControlModifier,0);

                input.keyClick(Qt.Key_Z,Qt.ControlModifier,0);
                if(!h.check(inside.text==="native"&&h.count()===1,"native text undo does not undo document"))return;
                outside.forceActiveFocus();outside.cursorPosition=outside.length;h.phase++;return;
            }
            if(h.phase===5){
                if(!outside.activeFocus)return;
                input.keyClick(Qt.Key_U,Qt.NoModifier,0);
                if(!h.check(outside.text==="outsideu"&&layout.paneOneActiveButton==="1:1","sibling focus stays independent"))return;
                console.info("SOUL_SHORTCUTS_NATIVE_PASS tools=9 ordered_cycles=2 pending=1 undo_redo=4 atomic_folder=1 text_focus=2");Qt.quit();
            }
        }
    }
}
