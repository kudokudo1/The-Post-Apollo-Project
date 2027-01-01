import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
import "components"
ShellRoot {
    id:h
    property int step:0
    onStepChanged:console.info("SOUL_OPEN_HOTKEYS_PHASE",step)
    property int ticks:0
    property bool grabbing:false
    TestEvent{id:pointer}
    TestCase{id:keys;when:false}
    SoulLayoutDraft{id:layout}
    SoulArtboardDraft{id:document}
    SoulCanvasArchiveReader{id:archive;doc:document}
    Window {
        id:window
        visible:true;width:1400;height:900;color:"#14101f"
        property bool menuOpen:true
        property bool helpOpen:false
        property bool settingsOpen:false
        property bool artboardOpen:false
        readonly property var layoutDraft:layout
        SoulWorkspace{
            id:workspace;anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archive
            editorOpen:window.settingsOpen;helpOpen:window.helpOpen;artboardOpen:window.artboardOpen
            onHelpRequested:on=>window.helpOpen=on
            onEditorRequested:on=>window.settingsOpen=on
            onArtboardRequested:on=>window.artboardOpen=on
        }
        // Real shared workspace; ordinary Qt Window supplies compositor focus
        // for the native synthetic keyboard, with exact production callbacks.
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
    function get(name){return find(window.contentItem,name);}
    function click(i){return i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,why){if(!ok){timer.stop();console.error("SOUL_OPEN_HOTKEYS_FAIL",step,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function row(id){return window.layoutDraft.shortcutDraft.rows.find(r=>r.id===id);}
    function reveal(id){const line=h.get("soulHotkeyRow_"+id),list=h.get("soulHotkeysScroll");if(!line||!list)return false;list.reveal(line);return true;}
    function sample(id,next){
        if(!h.reveal(id))return false;
        const button=h.get("soulHotkeyCapture_"+id);
        if(!button||!button.shortcutOperator)return false;
        const markup=button.labelTextFormatter(button.labelText),orange=String(Colors.orange),white=String(Colors.white);
        const operator=id==="zoom-in"?"+":"−";
        if(!h.check(markup.includes('<font color="'+white+'">+</font>')&&markup.endsWith('<font color="'+orange+'">'+operator+'</font>')&&String(button.primaryGlowColor)===orange,"actual key face and existing orange hash semantic "+markup))return false;
        h.grabbing=true;button.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+id+".png");h.grabbing=false;h.step=next;});return true;
    }
    Timer{id:timer;interval:260;repeat:true;running:true;onTriggered:{
        if(h.grabbing)return;if(++h.ticks>100){h.check(false,"timeout");return;}
        if(h.step===0){window.requestActivate();if(window.active)h.step++;return;}
        const view=h.get("soulWorkspaceViewport"),work=h.get("soulWorkspace"),short=window.layoutDraft.shortcutDraft;
        if(!work||!view)return;
        if(h.step===1){
            const d=window.layoutDraft;
            if(d.paneOneActiveButton==="1:1")d.togglePaneButton(1,1);
            if(!h.click(view))return;
            h.step=11;return;
        }
        if(h.step===11){
            if(!view.activeFocus)return;
            pointer.keyClick(Qt.Key_Slash,Qt.ControlModifier|Qt.ShiftModifier,0);
            h.step=2;return;
        }
        if(h.step===2){
            if(!h.check(window.helpOpen&&h.get("soulHelpPanel").page==="hotkeys"&&h.get("soulHotkeysPage")&&h.row("open-hotkeys").chord==="Ctrl+?"&&!h.row("open-hotkeys").locked,"direct real editable Hotkeys page"))return;
            if(!h.sample("zoom-in",3))h.check(false,"zoom-in sample");return;
        }
        if(h.step===3){if(!h.sample("zoom-out",4))h.check(false,"zoom-out sample");return;}
        if(h.step===4){
            const editor=h.get("soulHotkeysPage");
            if(!h.check(!!editor,"actual editable row owner"))return;
            // Same real beginCapture method as clicking the scrolled row;
            // generic row hit testing is covered by the editor's own fixture.
            editor.beginCapture("open-hotkeys");h.step=13;return;
        }
        if(h.step===13){
            const focus=h.get("soulHotkeyCaptureFocus");
            if(!focus?.activeFocus)return;
            pointer.keyClick(Qt.Key_J,Qt.ControlModifier,0);h.step=16;return;
        }
        if(h.step===16){
            if(!h.check(h.row("open-hotkeys").chord==="Ctrl+J","native rebind through editor "+h.row("open-hotkeys").chord+" "+(h.get("soulHotkeyNotice")?.text??"")))return;
            h.step=14;return;
        }
        if(h.step===14){
            workspace.helpRequested(false);h.step=5;return;
        }
        if(h.step===5){
            if(!view.activeFocus||window.helpOpen)return;
            if(!h.check(h.row("open-hotkeys").chord==="Ctrl+J","remapped shortcut survives close: "+h.row("open-hotkeys").chord))return;
            pointer.keyClick(Qt.Key_Slash,Qt.ControlModifier|Qt.ShiftModifier,0);
            if(!h.check(!window.helpOpen,"old shortcut removed after rebind "+h.row("open-hotkeys").chord))return;
            pointer.keyClick(Qt.Key_J,Qt.ControlModifier,0);
            if(!h.check(window.helpOpen&&h.get("soulHotkeysPage"),"rebound native key opens same Hotkeys"))return;
            h.step++;return;
        }
        if(h.step===6){
            // Reset the same existing editor owner; its shared Reset button
            // is covered by the general SoulHotkeysEditorNative fixture.
            if(!h.check(short.resetRow("open-hotkeys")&&h.row("open-hotkeys").chord==="Ctrl+?","actual shortcut owner resets row"))return;
            workspace.helpRequested(false);h.step=7;return;
        }
        if(h.step===7){
            if(!view.activeFocus||window.helpOpen)return;
            pointer.keyClick(Qt.Key_Slash,Qt.ControlModifier|Qt.ShiftModifier,0);
            if(!h.check(window.helpOpen&&h.get("soulHotkeysPage"),"native physical Ctrl+Shift+/ alias"))return;
            h.step=71;return;
        }
        if(h.step===71){
            // Real newly opened scope must own focus before delivering the
            // next physical key; do not conflate RHI loader settling with
            // the dismissal event itself.
            const panel=h.get("soulHelpPanel");
            if(!panel?.activeFocus)return;
            pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step=8;return;
        }
        if(h.step===8){
            if(!h.check(!window.helpOpen&&window.menuOpen,"Esc closes Hotkeys, not Soul"))return;
            // The existing actual Help rail still opens Guide.
            if(!h.click(h.get("soulRailTool_help")))return;
            if(!h.check(window.helpOpen&&h.get("soulHelpPanel").page==="guide"&&!h.get("soulHotkeysPage"),"ordinary Help still opens Guide"))return;
            workspace.helpRequested(false);h.step++;return;
        }
        if(h.step===9){
            if(!view.activeFocus)return;const tab=h.get("soulArtboardTab_square-1");
            if(!h.check(tab&&tab.visible,"actual native rename field"))return;
            keys.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
        }
        if(h.step===10){
            const input=h.get("soulArtboardTabRename_square-1");if(!input||!input.activeFocus)return;
            pointer.keyClick(Qt.Key_Slash,Qt.ControlModifier|Qt.ShiftModifier,0);
            if(!h.check(!window.helpOpen&&input.activeFocus,"text input owns focus, shortcut not captured"))return;
            input.cancel();timer.stop();console.info("SOUL_OPEN_HOTKEYS_NATIVE_PASS");Qt.quit();
        }
    }}
}
