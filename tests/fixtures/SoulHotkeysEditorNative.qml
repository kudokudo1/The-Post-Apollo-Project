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
    function check(ok,why){if(!ok){timer.stop();console.error("SOUL_HOTKEY_EDITOR_FAIL",why);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
        id:timer;interval:220;repeat:true;running:true
        onTriggered:{
            if(h.grabbing)return;
            if(++h.ticks>180){h.check(false,"timeout "+h.step);return;}
            if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
            const work=h.get("soulWorkspace"),view=h.get("soulWorkspaceViewport"),d=window.layoutDraft,a=window.artboardDraft,short=d.shortcutDraft;
            if(!work||!view)return;
            if(h.step===1){
                // Explicitly deselect the opening Pencil before the empty-body focus click.
                if(!h.check(d.paneOneActiveButton==="1:1"&&d.togglePaneButton(1,1)&&d.paneOneActiveButton==="","cold Pencil default, empty tool for focus test"))return;
                if(!h.click(view))return;h.step=101;return;
            }
            if(h.step===101){
                if(!view.activeFocus)return;
                pointer.keyClick(Qt.Key_P,Qt.NoModifier,0);
                if(!h.check(d.paneOneActiveButton==="1:1","actual dock/opened workspace and ordinary pointer focus deliver Pencil"))return;
                pointer.keyClick(Qt.Key_H,Qt.NoModifier,0);
                if(!h.check(d.paneOneActiveButton==="3:6","actual full window H Hand"))return;
                pointer.keyClick(Qt.Key_W,Qt.NoModifier,0);
                if(!h.check(d.paneOneActiveButton==="2:1","actual full window W Wand"))return;
                d.togglePaneButton(2,1);
                if(h.click(h.get("soulRailTool_help")))h.step=2;return;
            }
            if(h.step===2){if(!h.check(window.helpOpen&&h.get("soulHelpHeading")&&h.click(h.get("soulHelpHotkeysTab")),"actual inner Help opens Hotkeys tab"))return;h.step++;return;}
            if(h.step===3){
                if(!h.check(h.get("soulHotkeysPage")&&h.get("soulHotkeysLifetime").text.includes("SESSION ONLY")&&short.rows.length===75&&h.row("layer-duplicate-alt-drag").chord==="Alt+drag (Layer list)"&&h.row("layer-duplicate-add-drag").chord==="Drag to Add Layer"&&h.row("layer-list-space-pan").chord==="Space+drag (Layer list)"&&h.row("duplicate-layer").chord==="Ctrl+J"&&h.row("folder-layer").chord==="Ctrl+G"&&h.row("zoom-reset").chord==="Ctrl+@"&&h.row("zoom-actual").chord==="Ctrl+Alt+0"&&h.row("open-hotkeys").chord==="Ctrl+?"&&!h.row("open-hotkeys").locked&&h.row("snap-mode-1").chord==="Shift+1"&&h.row("snap-mode-6").chord==="Shift+3"&&h.row("snap-mode-10").chord==="Shift+0"&&h.row("layer-delete-context").locked&&h.row("layer-delete-context").chord==="Delete (Canvas / Layer list)"&&h.row("middle-undo-gesture").locked&&h.row("middle-undo-gesture").chord==="Middle click"&&h.row("clip-layer").chord==="Ctrl+Alt+G"&&h.row("clip-layer").available&&h.row("straight-brush-gesture").chord==="Shift+drag"&&h.row("brush-size-gesture").chord==="Ctrl+Alt+drag"&&h.row("pen").chord==="P"&&h.row("pen").cycle&&h.row("balloon").chord==="T"&&h.row("select-layer").chord==="D"&&h.row("brush-size-smaller").chord==="["&&h.row("brush-size-larger").chord==="]"&&h.row("subtool-previous").chord===","&&h.row("subtool-next").chord==="."&&h.row("hand").chord==="H"&&h.row("hand").available&&h.row("eyedropper").chord==="I"&&h.row("eyedropper").available&&h.row("select-layer-above").chord==="Alt+]"&&h.row("select-layer-below").chord==="Alt+["&&h.row("swap-ink").chord==="X"&&h.row("transparent-ink").chord==="C"&&h.row("copy").available&&h.row("copy").chord==="Ctrl+C"&&h.row("cut").available&&h.row("cut").chord==="Ctrl+X"&&h.row("paste").available&&h.row("paste").chord==="Ctrl+V"&&h.row("deselect-region").chord==="Ctrl+D"&&h.row("help").locked&&h.row("ruler").cycle&&h.row("ruler").available&&h.row("move").available&&h.row("distort").available&&h.row("decoration").available&&h.row("text").available&&h.row("scale-rotate").available&&h.row("free-transform").available&&h.row("delete-outside").available&&h.row("merge-below").available&&h.row("merge-selected").available&&h.row("merge-visible").available&&h.row("raster-layer").available,"complete catalog, pending, fixed recovery and session lifetime"))return;
                h.grabbing=true;h.get("soulHelpPanel").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/soul-hotkeys-help.png");h.grabbing=false;h.step++;});return;
            }
            if(h.step===4){if(!h.check(h.capture("pencil",Qt.Key_Q)&&h.row("pencil").chord==="Q"&&d.paneOneActiveButton==="","native key capture edits local chord without switching tool"))return;h.step++;return;}
            if(h.step===5){if(!h.check(h.capture("brush",Qt.Key_Q)&&h.row("brush").chord==="B"&&h.get("soulHotkeyConfirmShare").enabled,"shared key requires explicit confirmation, no silent override"))return;if(h.click(h.get("soulHotkeyConfirmShare")))h.step++;return;}
            if(h.step===6){if(!h.check(h.row("brush").chord==="Q"&&h.row("brush").cycle&&h.row("pencil").cycle&&h.capture("eraser",Qt.Key_Z,Qt.ControlModifier)&&h.get("soulHotkeyNotice").text.includes("ALREADY USED")&&h.row("eraser").chord==="E","shared cycle retained, command collision refused"))return;pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;}
            if(h.step===7){if(!h.check(window.helpOpen&&h.capture("eraser",Qt.Key_F1)&&h.get("soulHotkeyNotice").text.includes("RESERVED")&&h.row("eraser").chord==="E","reserved F1 refuses binding and does not close Help"))return;pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;}
            if(h.step===8){if(!h.check(h.capture("undo",Qt.Key_H,Qt.ControlModifier)&&h.row("undo").chord==="Ctrl+H","actual native Undo chord capture"))return;if(!h.check(h.capture("swap-ink",Qt.Key_N)&&h.row("swap-ink").chord==="N","actual ink shortcut rebind"))return;if(h.click(h.get("soulHelpBack")))h.step++;return;}
            if(h.step===9){if(!h.check(!window.helpOpen,"back closes Help only"))return;h.step++;return;}
            if(h.step===10){if(!view.activeFocus)return;const ink=d.colorDraft;ink.selectSlot("primary");ink.editHsv(0,1,1);ink.selectSlot("secondary");ink.editHsv(1/3,1,1);ink.selectSlot("primary");pointer.keyClick(Qt.Key_X,0,0);if(!h.check(ink.activeSlot==="primary","rebound old X no longer swaps"))return;pointer.keyClick(Qt.Key_N,0,0);if(!h.check(ink.activeSlot==="secondary"&&ink.selectedHex==="#00FF00","rebound N swaps actual ink"))return;pointer.keyClick(Qt.Key_C,0,0);if(!h.check(ink.selectedAlpha===0&&ink.frontSlot==="secondary","C selects transparent without losing slot"))return;pointer.keyClick(Qt.Key_C,0,0);if(!h.check(ink.selectedAlpha===255&&ink.selectedHex==="#00FF00","C restores exact sub ink"))return;pointer.keyClick(Qt.Key_Q,Qt.NoModifier,0);if(!h.check(d.paneOneActiveButton==="1:1","Q selects actual Pencil"))return;pointer.keyClick(Qt.Key_Q,Qt.NoModifier,0);if(!h.check(d.paneOneActiveButton==="1:2","Q cycles actual Brush"))return;
                pointer.keyClick(Qt.Key_P,Qt.NoModifier,0);if(!h.check(d.paneOneActiveButton==="1:0","old P retains independently bound Pen"))return;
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
            if(h.step===15){if(!h.check(h.reveal("pencil")&&h.click(h.get("soulHotkeyReset_pencil"))&&h.row("pencil").chord==="P"&&h.row("brush").chord==="Q","one-row reset leaves other edits intact"))return;if(!h.check(h.reveal("swap-ink")&&h.click(h.get("soulHotkeyReset_swap-ink"))&&h.row("swap-ink").chord==="X","ink shortcut per-row reset"))return;if(h.click(h.get("soulHelpGuideTab")))h.step++;return;}
            if(h.step===16){if(!h.check(h.get("soulHelpHeading")&&!h.get("soulHotkeysPage")&&h.click(h.get("soulHelpHotkeysTab")),"original Guide retained"))return;h.step++;return;}
            if(h.step===17){if(!h.check(h.click(h.get("soulHotkeysResetAll"))&&Object.keys(short.overrides).length===0&&fresh.shortcutDraft.rows.every(r=>!r.customized),"Reset All and fresh session original"))return;if(h.click(h.get("soulHelpBack")))h.step++;return;}
            if(h.step===18){view.forceActiveFocus();h.step++;return;}
            if(h.step===19){if(!view.activeFocus)return;const ink=d.colorDraft,docBefore=JSON.stringify(a.exportSnapshot(a.selectedId)),slots=JSON.stringify(ink.slots);ink.selectSlot("primary");pointer.keyClick(Qt.Key_X,0,0);if(!h.check(ink.activeSlot==="secondary"&&h.get("soulPaneOneSquareButton_2").selected&&h.get("soulPaneThreeSquareButton_2").selected&&h.get("soulPane3SelectedHex").text==="#00FF00","X brings exact sub-color front in both copies and Wheel"))return;pointer.keyClick(Qt.Key_C,0,0);if(!h.check(h.get("soulPaneOneTransparentInk").selected&&h.get("soulPaneThreeTransparentInk").selected&&h.get("soulPane3SelectedHex").text==="TRANSPARENT","C selects both transparent copies and Wheel"))return;pointer.keyClick(Qt.Key_C,0,0);if(!h.check(ink.selectedAlpha===255&&ink.selectedHex==="#00FF00"&&JSON.stringify(ink.slots)===slots&&JSON.stringify(a.exportSnapshot(a.selectedId))===docBefore,"C restores exact ink without document mutation"))return;pointer.keyClick(Qt.Key_B,0,0);if(!h.check(d.paneOneActiveButton==="1:2","restored original B Brush"))return;pointer.keyClick(Qt.Key_B,0,0);if(!h.check(d.paneOneActiveButton==="1:5","restored original B Decoration"))return;pointer.keyClick(Qt.Key_U,0,0);if(!h.check(d.paneOneActiveButton==="3:1","restored original U Figure"))return;pointer.keyClick(Qt.Key_U,0,0);if(!h.check(d.paneOneActiveButton==="3:4","restored original U Ruler"))return;
                const tab=h.get("soulArtboardTab_square-1");if(!h.check(tab&&tab.visible,"actual native tab text editor"))return;keys.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
            }
            if(h.step===20){const input=h.get("soulArtboardTabRename_square-1");if(!input||!input.activeFocus)return;input.selectAll();const ink=d.colorDraft,prior=ink.activeSlot;pointer.keyClick(Qt.Key_P,0,0);pointer.keyClick(Qt.Key_X,0,0);pointer.keyClick(Qt.Key_C,0,0);
                if(!h.check(input.text.toLowerCase()==="pxc"&&d.paneOneActiveButton==="3:4"&&ink.activeSlot===prior,"native focused text key never switches drawing tool"))return;input.cancel();
                if(!h.check(a.addLayer()&&a.createFolderForSelectedLayer()&&a.addLayer()&&a.selectLayer("layer-1")&&a.addLayer()&&a.setLayerVisible("layer-4",false)&&a.selectLayer("layer-4"),"actual folder and layer row setup"))return;view.forceActiveFocus();h.step++;return;
            }
            if(h.step===21){if(!view.activeFocus)return;const rows=a.layerRows(a.selectedBoard),art=JSON.stringify([a.layerList(a.selectedBoard),a.folders(a.selectedBoard)]);
                const selected=()=>a.selectedBoard.selectedFolderId||a.selectedBoard.selectedLayerId;
                if(!h.check(JSON.stringify(rows.map(r=>r.id))===JSON.stringify(["layer-4","folder-1","layer-3","layer-2","layer-1"]),"actual displayed layer order"))return;
                pointer.keyClick(Qt.Key_BracketRight,Qt.AltModifier,0);if(!h.check(selected()==="layer-4","Alt+] clamps top, eye-hidden row selectable"))return;
                for(const row of rows.slice(1)){pointer.keyClick(Qt.Key_BracketLeft,Qt.AltModifier,0);if(!h.check(selected()===row.id,"Alt+[ selects next displayed row "+row.id))return;}
                pointer.keyClick(Qt.Key_BracketLeft,Qt.AltModifier,0);if(!h.check(selected()==="layer-1","Alt+[ clamps bottom"))return;
                for(const row of rows.slice(0,-1).reverse()){pointer.keyClick(Qt.Key_BracketRight,Qt.AltModifier,0);if(!h.check(selected()===row.id,"Alt+] selects previous displayed row "+row.id))return;}
                if(!h.check(JSON.stringify([a.layerList(a.selectedBoard),a.folders(a.selectedBoard)])===art&&a.toggleFolder("folder-1"),"no layer/art mutation from navigation"))return;
                h.step++;return;
            }
            if(h.step===22){pointer.keyClick(Qt.Key_BracketLeft,Qt.AltModifier,0);if(!h.check(a.selectedBoard.selectedFolderId==="folder-1","collapsed folder selectable"))return;
                pointer.keyClick(Qt.Key_BracketLeft,Qt.AltModifier,0);if(!h.check(a.selectedBoard.selectedLayerId==="layer-1"&&!a.selectedBoard.selectedFolderId,"collapsed descendants skipped"))return;
                console.info("SOUL_HOTKEY_EDITOR_NATIVE_PASS actual_menu=1 key_capture=4 explicit_share=1 reserved_refusal=1 command_collision=1 real_rebind=2 old_keys_removed=2 whole_soul_reopen=1 per_row_reset=1 reset_all=1 native_text=1");Qt.quit();
            }
        }
    }
}
