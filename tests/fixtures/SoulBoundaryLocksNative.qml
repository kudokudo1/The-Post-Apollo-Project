import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"

ShellRoot{
    id:h
    property int phase:0
    property int ticks:0
    property int index:0
    property string before:""
    property string cameraBefore:""
    property string saved:""
    property string mode:Quickshell.env("SOUL_LOCK_PHASE")
    property var cases:[
        {name:"soulRailBoundary_left-inner",dx:26,dy:0,key:"rail:left-inner"},
        {name:"soulPaneSplitter_2_3",dx:0,dy:24,key:"split:2:3"},
        {name:"soulPaneEnd_1",dx:0,dy:-30,key:"end:1"}
    ]
    TestEvent{id:pointer}
    PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const r=find(c,name);if(r)return r;}return null;}
    function get(name){return find(window.contentItem,name);}
    function click(i,button=Qt.LeftButton){return i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
    function drag(i,dx,dy){const x=i.width/2,y=i.height/2;pointer.mousePress(i,x,y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(i,x+dx,y+dy,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(i,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,label){if(!ok){console.error("SOUL_BOUNDARY_LOCK_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function shape(){const value=window.layoutDraft.snapshotLayout();delete value.boundaryLocks;return JSON.stringify(value);}
    function camera(){const a=window.artboardDraft;return JSON.stringify([a.cameraX,a.cameraY,a.zoom]);}
    function done(label){console.info("SOUL_BOUNDARY_LOCK_PASS",label);Qt.quit();}
    Timer{
        interval:200;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>160){h.check(false,"timeout "+h.phase);return;}
            const d=window.layoutDraft,p=window.layoutPreferences;
            if(h.phase===0){if(!p.ready||!dock.buttonItem.alternateArtworkReady)return;
                if(h.mode==="reset-read"){if(h.check(Object.keys(d.boundaryLocks).length===0,"cold Reset clears every boundary lock"))h.done("reset-read");return;}
                if(h.mode==="read"&&!h.check(d.boundaryLocked("rail:left-inner")&&d.boundaryLocked("split:2:3")&&d.boundaryLocked("end:1")&&d.boundaryLocked("end:3")&&d.paneLocation(3)==="upper-2","cold exact stable rail, dormant splitter and moved pane end locks"))return;
                if(h.click(dock.buttonItem))h.phase=h.mode==="read"?20:1;return;}
            if(!h.get("soulWorkspace"))return;
            if(h.phase===1){
                const c=h.cases[h.index],i=h.get(c.name);if(!i)return;
                h.before=h.shape();h.cameraBefore=h.camera();
                if(!h.check(!i.locked&&i.lockKey===c.key&&h.click(i,Qt.MiddleButton)&&i.locked&&d.boundaryLocked(c.key),"actual middle-click locks "+c.key))return;
                h.phase++;return;
            }
            if(h.phase===2){const c=h.cases[h.index];h.drag(h.get(c.name),c.dx,c.dy);h.phase++;return;}
            if(h.phase===3){
                const c=h.cases[h.index],i=h.get(c.name);
                if(!h.check(i.locked&&h.shape()===h.before&&h.camera()===h.cameraBefore,"locked left drag changes no layout or camera "+c.key))return;
                if(!h.check(h.click(i,Qt.MiddleButton)&&!i.locked,"actual middle-click unlock "+c.key))return;
                h.phase++;return;
            }
            if(h.phase===4){const c=h.cases[h.index];h.drag(h.get(c.name),c.dx,c.dy);h.phase++;return;}
            if(h.phase===5){const c=h.cases[h.index],i=h.get(c.name);if(!h.check(h.shape()!==h.before&&h.click(i,Qt.MiddleButton)&&i.locked,"unlocked drag changes actual layout, relock "+c.key))return;
                h.index++;h.phase=h.index<h.cases.length?1:6;return;}
            if(h.phase===6){
                const i=h.get("soulPaneEnd_3");if(!h.check(h.click(i,Qt.MiddleButton)&&i.locked&&d.setRailVisible("upper-2",true)&&d.setExtent("upper-2",100)&&d.movePane(3,"upper-2",0)&&d.setPaneExtent(3,225),"actual lock follows pane identity to horizontal rail"))return;
                h.phase++;return;
            }
            if(h.phase===7){
                const i=h.get("soulPaneEnd_3");
                if(!h.check(i.locked&&i.lockKey==="end:3"&&i.width<=5&&i.height>i.width,"same actual horizontal end boundary retained lock"))return;
                h.before=h.shape();h.drag(i,30,0);h.phase++;return;
            }
            if(h.phase===8){
                const i=h.get("soulPaneEnd_3");if(!h.check(h.shape()===h.before&&h.click(i,Qt.MiddleButton)&&!i.locked,"horizontal locked drag refused and unlock works"))return;
                h.drag(i,30,0);h.phase++;return;
            }
            if(h.phase===9){
                const i=h.get("soulPaneEnd_3");if(!h.check(h.shape()!==h.before&&h.click(i,Qt.MiddleButton)&&i.locked&&Object.keys(d.boundaryLocks).length===4,"horizontal unlocked drag and exact four stable locks"))return;
                h.saved=d.layoutSnapshotText;
                if(h.click(dock.buttonItem))h.phase++;return;
            }
            if(h.phase===10){
                if(p.saving)return;
                if(!h.check(!window.menuOpen&&!p.dirty&&p.confirmedText===h.saved,"actual atomic preference saved exact locks on close"))return;
                h.done("write");return;
            }
            if(h.phase===20){
                const rail=h.get("soulRailBoundary_left-inner"),end=h.get("soulPaneEnd_3");
                if(!h.check(rail?.locked&&end?.locked&&h.get("soulPaneEnd_1")?.locked&&!h.get("soulPaneSplitter_2_3")&&d.movePane(3,"left-inner",1),"cold visible locks, dormant pair while separated, restore same adjacency"))return;
                h.phase++;return;
            }
            if(h.phase===21){
                if(!h.check(h.get("soulPaneSplitter_2_3")?.locked,"splitter lock returns with same Pane IDs"))return;
                if(h.click(h.get("soulRailTool_settings")))h.phase++;return;
            }
            if(h.phase===22){const s=h.get("soulLayoutEditorViewport"),b=h.get("soulLayoutReset");if(!s||!b)return;s.reveal(b);h.phase++;return;}
            if(h.phase===23){if(!h.check(h.click(h.get("soulLayoutReset"))&&Object.keys(d.boundaryLocks).length===0,"actual Reset Layout clears locks"))return;h.phase++;return;}
            if(h.phase===24){if(p.saving)return;if(!h.check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"Reset writes cleared record"))return;h.done("read");}
        }
    }
}
