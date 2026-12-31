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
    property string mode:Quickshell.env("SOUL_LAYOUT_PHASE")
    property string expectedText:""
    TestEvent{id:pointer}
    SoulLayoutDraft{id:defaultOwner}
    SoulLayoutDraft{id:expectedOwner}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
    }
    SoulW{id:window;screen:Quickshell.screens[0]}
    function check(ok,label){if(!ok){console.error("SOUL_LAYOUT_PREF_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const r=find(c,name);if(r)return r;}return null;}
    function get(name){return find(window.contentItem,name);}
    function click(i){return i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function configure(d){
        return d.setRailVisible("upper-2",true)&&d.setExtent("upper-2",100)&&d.setExtent("left-inner",180)&&d.setRailVisible("right-outer",false)&&
            d.movePane(3,"upper-2",0)&&d.reorderPane(4,-1)&&d.setPaneVisible(5,false)&&d.setPaneExtent(3,225)&&
            d.setPaneExtent(4,198)&&d.movePane(7,"right-inner",1)&&d.setPaneExtent(7,120)&&d.setPaneMode(3,2)&&d.setPaneMode(6,3)&&d.moveTool("help","right-inner",0)&&
            d.setScrollbarMode("horizontal","fade")&&d.setTabVisibility("single",true)&&d.setTabVisibility("auto",true)&&d.setPane6ListScrollbarMode("always");
    }
    function actualGeometry(){
        const pane=h.get("soulNumberedPane_3"),rail=h.get("soulRail_upper-2");
        if(!pane||!rail)return false;
        const p=pane.mapToItem(rail,0,0);
        return pane.width>pane.height&&Math.abs(pane.width-225)<1&&p.x>=0&&p.y>=0&&p.x+pane.width<=rail.width+.1&&
            p.y+pane.height<=rail.height+.1&&!h.get("soulNumberedPane_5")&&!!h.get("soulPane3ColorSliders")&&!!h.get("soulNumberedPane_7")&&window.layoutDraft.paneLocation(7)==="right-inner"&&window.layoutDraft.fixedPaneExtent(7)===120;
    }
    function done(label){console.info("SOUL_LAYOUT_PREF_PASS",label);Qt.quit();}
    Timer{
        interval:180;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>160){h.check(false,"timeout "+h.phase+" "+window.layoutPreferences.statusText);return;}
            const p=window.layoutPreferences,d=window.layoutDraft;
            if(h.phase===0){
                if(!p.loaded||!dock.buttonItem.alternateArtworkReady)return;
                if(!h.check(p.ready&&h.configure(expectedOwner),"actual local preference owner ready and expected authored layout"))return;
                h.expectedText=expectedOwner.layoutSnapshotText;
                if(h.mode==="write"||h.mode==="defaults"||h.mode==="corrupt"||h.mode==="recover"){
                    if(!h.check(d.layoutSnapshotText===defaultOwner.layoutSnapshotText,"actual default record before first mapping"))return;
                    if((h.mode==="corrupt"||h.mode==="recover")&&!h.check(p.statusText.includes("INVALID LAYOUT"),"corrupt preference safely defaults without writing"))return;
                }else if(!h.check(d.layoutSnapshotText===h.expectedText,"cold process exact prior layout before opening Soul"))return;
                if(h.click(dock.buttonItem))h.phase++;return;
            }
            if(h.phase===1){
                if(!window.menuOpen||!h.get("soulWorkspace"))return;
                if(!h.check(!d.location("back")&&!d.tool("back")&&!h.get("soulRailTool_back")&&!d.location("workspace")&&!d.tool("workspace")&&!h.get("soulRailTool_workspace")&&h.get("soulRail_left-inner").toolLength===0&&h.get("soulRail_left-inner").paneStart===0,"retired legacy Back and WK never mount or reserve a gap"))return;
                if(h.mode==="write"){
                    if(!h.check(h.configure(d)&&d.layoutSnapshotText===h.expectedText&&p.dirty,"actual owner edits mark exact workspace layout dirty"))return;
                    h.phase++;return;
                }
                if(h.mode==="read"){
                    if(!h.check(h.actualGeometry()&&d.paneLocation(3)==="upper-2"&&d.location("help")==="right-inner"&&!d.visibleRail("right-outer")&&d.paneMode(6)===3&&!d.paneVisible(5),"cold reopened native pane orientation, width, mode, hidden pane and rail, moved Help"))return;
                    h.done("read");return;
                }
                if(h.mode==="corrupt"||h.mode==="defaults"){h.done(h.mode);return;}
                if(h.mode==="reset"||h.mode==="recover"){
                    if(h.click(h.get("soulRailTool_settings")))h.phase=4;
                    return;
                }
            }
            if(h.phase===2){
                if(!h.check(h.actualGeometry(),"actual selected horizontal Pane3 geometry before close"))return;
                if(h.click(dock.buttonItem))h.phase++;return;
            }
            if(h.phase===3){
                if(p.saving)return;
                if(!h.check(!window.menuOpen&&!p.dirty&&p.confirmedText===h.expectedText&&p.statusText.includes("SAVED"),"actual atomic preference saved and confirmed on Soul close"))return;
                console.info("SOUL_LAYOUT_PREF_PATH",p.preferencePath);h.done("write");return;
            }
            if(h.phase===4){
                const editor=h.get("soulLayoutEditor"),button=h.get("soulLayoutReset"),scroll=h.get("soulLayoutEditorViewport");
                if(!editor||!button||!scroll)return;
                scroll.reveal(button);h.phase++;return;
            }
            if(h.phase===5){
                if(!h.check(h.get("soulLayoutPreferencesStatus")&&h.click(h.get("soulLayoutReset")),"real Settings Reset Layout action"))return;
                h.phase++;return;
            }
            if(h.phase===6){
                if(p.saving)return;
                if(!h.check(d.layoutSnapshotText===defaultOwner.layoutSnapshotText&&p.confirmedText===d.layoutSnapshotText&&!p.dirty&&p.statusText.includes("SAVED"),"explicit Reset writes exact original layout and mode defaults"))return;
                h.done(h.mode);return;
            }
        }
    }
}
