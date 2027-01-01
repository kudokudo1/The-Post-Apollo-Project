import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property bool waiting:false
    property string keptArchive:""
    TestEvent{id:pointer}
    TestCase{id:tester;when:false}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
    }
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
    function get(name){return find(window.contentItem,name);}
    function require(ok,label){if(!ok){console.error("SOUL_CANVAS_NUMBER_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name){const b=get(name);if(!b)return false;if(name.startsWith("soulCanvasArchiveSave")){const switcher=get("soulCanvasSettingsTab");if(!b.visible&&switcher?.visible)pointer.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);const v=get("soulArtboardSettingsViewport");if(v){const y=b.mapToItem(v.contentItem,0,0).y;v.contentY=Math.max(0,Math.min(v.contentHeight-v.height,y-v.height/2));}}else if(name==="soulCanvasCommand_recent"&&!b.visible){const switcher=get("soulCanvasCommandsTab");if(switcher?.visible)pointer.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);}return b&&b.visible&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function reveal(name){
        const b=get(name),v=get("soulArtboardSettingsViewport");
        if(!b||!v)return false;
        const y=b.mapToItem(v.contentItem,0,0).y;
        v.contentY=Math.max(0,Math.min(v.contentHeight-v.height,y-v.height/2));return true;
    }
    function capture(item,name,next){
        h.waiting=true;item.grabToImage(img=>{
            const dir=Quickshell.env("PA_MANIFEST_OUT");
            if(dir&&!h.require(img.saveToFile(dir+"/"+name+".png"),"actual "+name+" capture"))return;
            h.waiting=false;h.step=next;
        });
    }
    Timer{
        interval:320;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>160){h.require(false,"timeout "+h.step);return;}
            if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
            const d=window.artboardDraft,archive=window.canvasArchive;
            if(h.step===0){const b=dock.buttonItem;if(b&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0))h.step++;return;}
            if(h.step===1){
                if(!h.require(d.label("square-1")==="Canvas 1"&&get("soulArtboardTab_square-1").labelText==="Canvas 1","initial default name and stable ID"))return;
                if(h.click("soulRailTool_artboard"))h.step++;return;
            }
            if(h.step===2){if(h.click("soulArtboardNew"))h.step++;return;}
            if(h.step===3){
                if(!h.require(d.selectedId==="square-2"&&d.label("square-2")==="Canvas 2","actual quick new default"))return;
                if(h.click("soulArtboardTabClose_square-2"))h.step++;return;
            }
            if(h.step===4){
                if(!h.require(d.closedIds.includes("square-2")&&d.openBoardIds.length===1&&d.boardIds.length===2,"close retains separate closed doc"))return;
                if(h.click("soulArtboardNew"))h.step++;return;
            }
            if(h.step===5){
                if(!h.require(d.selectedId==="square-3"&&d.label("square-3")==="Canvas 3","next actual default"))return;
                const b=get("soulArtboardDelete");if(!b?.interactive)return;if(!h.require(h.click("soulArtboardDelete")&&b.burnArmedState&&d.board("square-3"),"first left arms exact local canvas"))return;h.step=51;return;
            }
            if(h.step===51){if(h.click("soulArtboardDelete"))h.step=6;return;
            }
            if(h.step===6){
                if(!h.require(!d.board("square-3")&&!d.closedIds.includes("square-3")&&!d.openBoardIds.includes("square-3")&&d.deleted.board.id==="square-3"&&d.nextId===4&&d.nextCanvasLabel==="Canvas 4","delete removes active/reopen queues, separate restore receipt"))return;
                if(!h.require(h.reveal("soulArtboardResetNumber"),"actual reset control below open canvases"))return;h.step++;return;
            }
            if(h.step===7){if(h.click("soulArtboardResetNumber"))h.step++;return;}
            if(h.step===8){
                if(!h.require(d.nextCanvasLabel==="Canvas 3"&&d.nextId===4&&d.boardIds.length===2&&d.closedIds.includes("square-2")&&get("soulArtboardNextDefaultName").text==="NEXT // Canvas 3","reset skips surviving open/closed names, not identities"))return;
                h.capture(get("soulArtboardControls"),"soul-canvas-reset-number",9);return;
            }
            if(h.step===9){if(!h.require(h.reveal("soulArtboardNew"),"reveal actual new"))return;h.step++;return;}
            if(h.step===10){if(h.click("soulArtboardNew"))h.step++;return;}
            if(h.step===11){
                if(!h.require(d.selectedId==="square-4"&&d.label("square-4")==="Canvas 3"&&d.nextId===5&&d.deleted.board.id==="square-3"&&!d.board("square-3"),"default number reused, stable identity never reused"))return;
                const tab=get("soulArtboardTab_square-4");tester.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
            }
            if(h.step===12){
                const name=get("soulArtboardTabRename_square-4");
                if(!h.require(name&&name.visible&&name.activeFocus,"actual rename editor"))return;
                name.selectAll();name.insert(0,"My Canvas");name.remove(9,name.length);
                if(!h.require(name.commit(),"actual custom name commit"))return;h.step++;return;
            }
            if(h.step===13){
                if(!h.require(d.label("square-4")==="My Canvas"&&d.nextId===5,"custom label independent"))return;
                if(archive.busy)return;
                if(h.click("soulCanvasArchiveSaveEditable"))h.step++;return;
            }
            if(h.step===14){
                if(archive.busy)return;
                if(!h.require(d.selectedBoard.archiveRef?.id&&archive.entries.some(e=>e.ref.id===d.selectedBoard.archiveRef.id&&e.name==="My Canvas"),"actual archived custom name and stable ref"))return;
                h.keptArchive=d.selectedBoard.archiveRef.id;
                const b=get("soulArtboardDelete");if(!b?.interactive)return;
                if(!h.require(!b.immediateBurnAllowed&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.RightButton,Qt.NoModifier,0)&&d.board("square-4")&&d.deleted.board.id==="square-3","right does not replace earlier restore slot"))return;
                if(!h.require(h.click("soulArtboardDelete")&&b.burnArmedState&&get("soulCanvasBurnRestoreWarning").visible&&d.board("square-4"),"first left warns about prior restore slot"))return;h.step=141;return;
            }
            if(h.step===141){if(h.click("soulArtboardDelete"))h.step=15;return;
            }
            if(h.step===15){
                if(!h.require(!d.board("square-4")&&!d.closedIds.includes("square-4")&&archive.entries.some(e=>e.ref.id===h.keptArchive),"delete local canvas leaves durable archive"))return;
                if(h.click("soulCanvasCommand_recent"))h.step++;return;
            }
            if(h.step===16){
                if(archive.busy)return;
                if(!h.require(h.reveal("soulCanvasOpenSaved_"+h.keptArchive),"reveal durable archive row"))return;
                h.step++;return;
            }
            if(h.step===17){if(h.click("soulCanvasOpenSaved_"+h.keptArchive))h.step++;return;}
            if(h.step===18){
                if(archive.busy)return;
                if(!h.require(d.selectedId==="square-5"&&d.label("square-5")==="My Canvas"&&d.selectedBoard.archiveRef.id===h.keptArchive&&d.nextId===6,"actual archive reopen retains ref and custom name; fresh session ID"))return;
                if(!h.require(h.reveal("soulArtboardReopen_square-2"),"reveal closed name"))return;
                h.step++;return;
            }
            if(h.step===19){if(h.click("soulArtboardReopen_square-2"))h.step++;return;}
            if(h.step===20){
                if(!h.require(d.selectedId==="square-2"&&d.label("square-2")==="Canvas 2"&&!d.closedIds.includes("square-2")&&d.label("square-5")==="My Canvas","actual closed reopen exact identity and name"))return;
                if(!h.require(h.reveal("soulArtboardResetNumber"),"reveal second reset"))return;h.step++;return;
            }
            if(h.step===21){if(h.click("soulArtboardResetNumber"))h.step++;return;}
            if(h.step===22){
                if(!h.require(d.nextCanvasLabel==="Canvas 3"&&d.nextId===6&&d.label("square-5")==="My Canvas"&&d.boardIds.length===3,"second reset leaves named and archive records untouched"))return;
                if(h.click("soulCanvasCommand_new"))h.step++;return;
            }
            if(h.step===23){
                if(!h.require(get("soulNewFileName")&&get("soulNewFileName").text==="","actual unnamed full Canvas dialog"))return;
                if(h.click("soulNewOkay"))h.step++;return;
            }
            if(h.step===24){
                if(!h.require(d.selectedId==="square-6"&&d.label("square-6")==="Canvas 3"&&d.nextId===7&&d.selectedBoard.metadata,"full Canvas dialog uses same resettable default, independent stable ID"))return;
                console.info("SOUL_CANVAS_NUMBER_NATIVE_PASS create=4 delete=2 reset=2 close=1 reopen=1 rename=1 archive=1 stable_ids=1");Qt.quit();
            }
        }
    }
}
