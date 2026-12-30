import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"

ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property bool grabbing:false
    TestEvent{id:pointer}
    TestCase{id:keys;when:false}
    SoulLayoutDraft{id:fresh}
    PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
    }
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
    function get(name){return find(window.contentItem,name);}
    function click(i){return i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,why){if(!ok){console.error("SOUL_HOTKEY_EDITOR_FAIL",why);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function row(id){return window.layoutDraft.shortcutDraft.rows.find(v=>v.id===id);}
    function reveal(id){const line=h.get("soulHotkeyRow_"+id),list=h.get("soulHotkeysScroll");if(!line||!list)return false;list.reveal(line);keys.wait(80);return true;}
    function capture(id,key,mods=Qt.NoModifier){
        if(!h.reveal(id)||!h.click(h.get("soulHotkeyCapture_"+id)))return false;
        keys.wait(50);
        if(!h.get("soulHotkeyCaptureFocus")?.activeFocus)return false;
        if(!pointer.keyClick(key,mods,0))return false;keys.wait(80);return true;
    }
    function snapshot(){return JSON.stringify(window.artboardDraft.boards);}
    Timer{
        interval:220;repeat:true;running:true
        onTriggered:{
            if(h.grabbing)return;
            if(++h.ticks>180){h.check(false,"timeout "+h.step);return;}
            if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
            const work=h.get("soulWorkspace"),view=h.get("soulWorkspaceViewport"),d=window.layoutDraft,a=window.artboardDraft,short=d.shortcutDraft;
            if(!work||!view)return;
            if(h.step===1){if(h.click(h.get("soulRailTool_help")))h.step++;return;}
            if(h.step===2){if(!h.check(window.helpOpen&&h.get("soulHelpHeading")&&h.click(h.get("soulHelpHotkeysTab")),"actual inner Help opens Hotkeys tab"))return;h.step++;return;}
            if(h.step===3){
                if(!h.check(h.get("soulHotkeysPage")&&h.get("soulHotkeysLifetime").text.includes("SESSION ONLY")&&short.rows.length===38&&h.row("deselect-region").chord==="Ctrl+D"&&h.row("help").locked&&h.row("ruler").cycle&&h.row("ruler").available&&!h.row("move").available,"complete catalog, pending, fixed recovery and session lifetime"))return;
                h.grabbing=true;h.get("soulHelpPanel").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/soul-hotkeys-help.png");h.grabbing=false;h.step++;});return;
            }
            if(h.step===4){if(!h.check(h.capture("pencil",Qt.Key_Q)&&h.row("pencil").chord==="Q"&&d.paneOneActiveButton==="","native key capture edits local chord without switching tool"))return;h.step++;return;}
            if(h.step===5){if(!h.check(h.capture("brush",Qt.Key_Q)&&h.row("brush").chord==="B"&&h.get("soulHotkeyConfirmShare").enabled,"shared key requires explicit confirmation, no silent override"))return;if(h.click(h.get("soulHotkeyConfirmShare")))h.step++;return;}
            if(h.step===6){if(!h.check(h.row("brush").chord==="Q"&&h.row("brush").cycle&&h.row("pencil").cycle&&h.capture("eraser",Qt.Key_Z,Qt.ControlModifier)&&h.get("soulHotkeyNotice").text.includes("ALREADY USED")&&h.row("eraser").chord==="E","shared cycle retained, command collision refused"))return;pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;}
            if(h.step===7){if(!h.check(window.helpOpen&&h.capture("eraser",Qt.Key_F1)&&h.get("soulHotkeyNotice").text.includes("RESERVED")&&h.row("eraser").chord==="E","reserved F1 refuses binding and does not close Help"))return;pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;}
            if(h.step===8){if(!h.check(h.capture("undo",Qt.Key_H,Qt.ControlModifier)&&h.row("undo").chord==="Ctrl+H","actual native Undo chord capture"))return;if(h.click(h.get("soulHelpBack")))h.step++;return;}
            if(h.step===9){if(!h.check(!window.helpOpen,"back closes Help only"))return;view.forceActiveFocus();h.step++;return;}
            if(h.step===10){if(!view.activeFocus)return;pointer.keyClick(Qt.Key_Q,Qt.NoModifier,0);if(!h.check(d.paneOneActiveButton==="1:1","Q selects actual Pencil"))return;pointer.keyClick(Qt.Key_Q,Qt.NoModifier,0);if(!h.check(d.paneOneActiveButton==="1:2","Q cycles actual Brush"))return;
                pointer.keyClick(Qt.Key_P,Qt.NoModifier,0);if(!h.check(d.paneOneActiveButton==="1:2","old P no longer dispatches"))return;
                if(!h.check(a.beginStroke(5,5,"#ff0000",8,100,"pencil")&&a.appendStroke(15,15)&&a.commitStroke(),"real document mark"))return;h.step++;return;
            }
            if(h.step===11){pointer.keyClick(Qt.Key_Z,Qt.ControlModifier,0);if(!h.check(a.selectedLayer(a.selectedBoard).content.length===1,"old Ctrl+Z removed from native viewport fallback"))return;
                pointer.keyClick(Qt.Key_H,Qt.ControlModifier,0);if(!h.check(a.selectedLayer(a.selectedBoard).content.length===0,"new Ctrl+H executes actual Undo"))return;
                pointer.keyClick(Qt.Key_Z,Qt.AltModifier,0);if(!h.check(a.selectedLayer(a.selectedBoard).content.length===1,"unmodified alternate Redo works"))return;
                if(h.click(dock.buttonItem))h.step++;return;
            }
            if(h.step===12){if(!h.check(!window.menuOpen&&h.row("pencil").chord==="Q","close Soul retains session owner"))return;if(h.click(dock.buttonItem))h.step++;return;}
            if(h.step===13){if(!h.check(window.menuOpen&&h.row("brush").chord==="Q"&&h.row("undo").chord==="Ctrl+H","reopen Soul retains local map"))return;if(h.click(h.get("soulRailTool_help")))h.step++;return;}
            if(h.step===14){if(h.click(h.get("soulHelpHotkeysTab")))h.step++;return;}
            if(h.step===15){if(!h.check(h.reveal("pencil")&&h.click(h.get("soulHotkeyReset_pencil"))&&h.row("pencil").chord==="P"&&h.row("brush").chord==="Q","one-row reset leaves other edits intact"))return;if(h.click(h.get("soulHelpGuideTab")))h.step++;return;}
            if(h.step===16){if(!h.check(h.get("soulHelpHeading")&&!h.get("soulHotkeysPage")&&h.click(h.get("soulHelpHotkeysTab")),"original Guide retained"))return;h.step++;return;}
            if(h.step===17){if(!h.check(h.click(h.get("soulHotkeysResetAll"))&&Object.keys(short.overrides).length===0&&fresh.shortcutDraft.rows.every(r=>!r.customized),"Reset All and fresh session original"))return;if(h.click(h.get("soulHelpBack")))h.step++;return;}
            if(h.step===18){view.forceActiveFocus();h.step++;return;}
            if(h.step===19){if(!view.activeFocus)return;pointer.keyClick(Qt.Key_B,0,0);if(!h.check(d.paneOneActiveButton==="1:2","restored original B Brush"))return;pointer.keyClick(Qt.Key_B,0,0);if(!h.check(d.paneOneActiveButton==="1:5","restored original B Decoration"))return;pointer.keyClick(Qt.Key_U,0,0);if(!h.check(d.paneOneActiveButton==="3:1","restored original U Figure"))return;pointer.keyClick(Qt.Key_U,0,0);if(!h.check(d.paneOneActiveButton==="3:4","restored original U Ruler"))return;
                const tab=h.get("soulArtboardTab_square-1");if(!h.check(tab&&tab.visible,"actual native tab text editor"))return;keys.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
            }
            if(h.step===20){const input=h.get("soulArtboardTabRename_square-1");if(!input||!input.activeFocus)return;input.selectAll();pointer.keyClick(Qt.Key_P,0,0);
                if(!h.check(input.text.toLowerCase()==="p"&&d.paneOneActiveButton==="3:4","native focused text key never switches drawing tool"))return;input.cancel();
                console.info("SOUL_HOTKEY_EDITOR_NATIVE_PASS actual_menu=1 key_capture=4 explicit_share=1 reserved_refusal=1 command_collision=1 real_rebind=2 old_keys_removed=2 whole_soul_reopen=1 per_row_reset=1 reset_all=1 native_text=1");Qt.quit();
            }
        }
    }
}
