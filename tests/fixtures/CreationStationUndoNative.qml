import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    property int phase:0
    property string before:""
    property string changed:""
    property string last:""
    property int actions:0
    TestEvent {id:p}
    Window {
        id:window
        visible:true;width:1340;height:900
        CreationStationSurface {
            id:surface;x:30;y:105;width:1120;height:720;menuOpen:true
            // A focused native text field under the same editor root must
            // consume its own undo, never the active Palette history.
            TextInput {id:localText;x:32;y:20;width:180;height:26;z:100;visible:h.phase===6; color:"white"}
        }
        TextInput {id:outside;x:1130;y:30;width:150;height:28;color:"white"}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const child of item.children||[]){const r=find(child,name);if(r)return r;}return null;}
    function check(ok,label){if(!ok){console.error("UNDO_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,f=.5){const item=find(surface,name);return !!item&&p.mouseClick(item,item.width*f,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function key(mod=Qt.ControlModifier){return p.keyClick(Qt.Key_Z,mod,0);}
    Timer {
        interval:200;repeat:true;running:true
        onTriggered:{
            const d=surface.paletteDraftLoader.item;if(!d)return;
            switch(h.phase++){
            case 0:window.requestActivate();return;
            case 1:
                if(!h.check(h.click("creationStationSwatch_orange"),"actual swatch selection"))return;
                h.before=JSON.stringify(d.hsv);
                if(!h.check(h.click("creationStationHsvSlider_0",.64)&&d.canUndoEdit&&d.draftDirty,"actual Palette edit"))return;
                h.changed=JSON.stringify(d.hsv);h.actions=d.undoActions.length;
                if(!h.check(h.changed!==h.before&&h.key()&&JSON.stringify(d.hsv)===h.before&&!d.draftDirty,"Ctrl+Z exact last edit and clean state"))return;
                if(!h.check(h.key(Qt.ControlModifier|Qt.ShiftModifier)&&JSON.stringify(d.hsv)===h.changed&&d.draftDirty,"Ctrl+Shift+Z exact redo"))return;
                return;
            case 2:
                if(!h.check(h.click("creationStationHsvSlider_1",.41),"second real edit"))return;
                h.last=JSON.stringify(d.hsv);
                if(!h.check(h.key()&&JSON.stringify(d.hsv)===h.changed&&h.click("creationStationUndoSwatch")&&JSON.stringify(d.hsv)===h.before,"keyboard and Back use the same chronological history"))return;
                if(!h.check(h.click("creationStationRedoSwatch")&&JSON.stringify(d.hsv)===h.changed&&h.key(Qt.AltModifier)&&JSON.stringify(d.hsv)===h.last,"Forward and keyboard use same history"))return;
                return;
            case 3:
                if(!h.check(h.click("creationStationHsvSlider_2",.21)&&h.key()&&h.click("creationStationHsvSlider_2",.58)&&!d.canRedoEdit,"new real edit clears redo"))return;
                h.last=JSON.stringify(d.hsv);h.actions=d.undoActions.length;
                if(!h.check(h.click("creationStationMode_surface")&&h.key()&&JSON.stringify(d.hsv)===h.last&&d.undoActions.length===h.actions,"other menu does not undo Palette"))return;
                return;
            case 4:
                if(!h.check(h.click("creationStationMode_palette"),"return to Palette"))return;
                if(!h.check(p.mouseClick(outside,12,12,Qt.LeftButton,Qt.NoModifier,0)&&p.keyClick(Qt.Key_A,Qt.NoModifier,0)&&h.key()&&outside.text===""&&JSON.stringify(d.hsv)===h.last,"outside text retains native undo; no global shortcut"))return;
                return;
            case 5:
                // Phase increments before the field becomes visible.
                return;
            case 6:
                h.phase=6;
                if(!h.check(p.mouseClick(localText,12,12,Qt.LeftButton,Qt.NoModifier,0)&&p.keyClick(Qt.Key_B,Qt.NoModifier,0)&&localText.text.toLowerCase()==="b"&&h.key()&&localText.text===""&&JSON.stringify(d.hsv)===h.last,"focused child text consumes native undo"))return;
                if(!h.check(h.key()&&JSON.stringify(d.hsv)===h.last,"exhausted native text undo does not spill to Palette"))return;
                h.phase=7;return;
            case 7:
                if(!h.check(h.click("creationStationSwatch_orange")&&h.key()&&JSON.stringify(d.hsv)!==h.last,"keyboard scope resumes on Palette focus"))return;
                if(!h.check(!surface.archiveOwner,"no archive or apply owner"))return;
                console.info("UNDO_NATIVE_PASS palette=1 text=1 scoped=1 shared_history=1 alt_redo=1");
                Qt.quit();return;
            }
        }
    }
}
