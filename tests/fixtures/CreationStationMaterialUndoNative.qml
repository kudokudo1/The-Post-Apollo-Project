import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:h
    TestEvent{id:pointer}
    Window {visible:true;width:1480;height:960;CreationStationSurface{id:s;x:20;y:40;width:1380;height:830;menuOpen:true}}
    property int phase:0
    property string prior:""
    property string linkedRaw:""
    property string authored:""
    property string paletteBytes:""
    property int historyCount:0
    function find(o,n){if(!o)return null;if(o.objectName===n)return o;for(const c of o.children||[]){const r=find(c,n);if(r)return r;}return null;}
    function item(n){return find(s,n);}
    function check(ok,label){if(!ok){console.error("MATERIAL_UNDO_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(n,f=.5){
        const i=item(n);if(!i)return false;
        const scroll=item("creationStationTextureBuildScroll");
        if(n.indexOf("creationStationMaterialTint")===0&&scroll){
            const at=i.mapToItem(scroll.contentItem,0,0);
            if(at.y<scroll.contentY||at.y+i.height>scroll.contentY+scroll.height)scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,at.y-8));
        }
        return pointer.mouseClick(i,i.width*f,i.height/2,Qt.LeftButton,Qt.NoModifier,20);
    }
    function key(mod=Qt.ControlModifier){return pointer.keyClick(Qt.Key_Z,mod,20);}
    Timer {
        interval:260;running:true;repeat:true
        onTriggered:{
            const d=s.textureDraftLoader.item,p=s.paletteDraftLoader.item;if(!d||!p)return;
            switch(h.phase++){
            case 0:if(!h.check(h.click("creationStationMode_textures"),"Magick route"))return;return;
            case 1:
                if(!h.check(h.click("creationStationMagickMode_textures")&&d.loadFactoryMaterial("aluminum",true)&&!d.canUndoEdit,"factory source boundary"))return;return;
            case 2:
                h.prior=JSON.stringify(d.rawMaterialDocument);
                if(!h.check(h.click("creationStationMaterialTint_dark")&&d.selectedTint?.mode==="fixed"&&d.canUndoEdit,"real fixed tint action"))return;
                if(!h.check(h.key()&&JSON.stringify(d.rawMaterialDocument)===h.prior&&h.key(Qt.AltModifier)&&d.selectedTint?.mode==="fixed","tint pointer sets keyboard undo focus"))return;
                if(!h.check(h.click("creationStationMaterialHistoryUndo")&&JSON.stringify(d.rawMaterialDocument)===h.prior&&!d.materialDirty&&h.click("creationStationMaterialHistoryRedo")&&d.selectedTint?.mode==="fixed","actual visible Material Back/Forward"))return;
                return;
            case 3:
                if(!h.check(h.click("creationStationMaterialTintLinked")&&d.selectedTint.mode==="linked","actual linked tint action"))return;
                h.linkedRaw=JSON.stringify(d.rawMaterialDocument);
                h.historyCount=d.editHistory.current.undo.length;
                if(!h.check(p.selectRole("dark")&&p.editHsv(.52,.7,.48)&&JSON.stringify(d.rawMaterialDocument)===h.linkedRaw&&d.editHistory.current.undo.length===h.historyCount,"Palette update is not material history"))return;
                h.paletteBytes=JSON.stringify(p.document);
                return;
            case 4:
                if(!h.check(h.click("creationStationMaterialTintSlider_brightness",.7)&&d.selectedTint.brightness>0&&d.editHistory.current.undo.length===h.historyCount+1,"actual derivation fader"))return;
                h.authored=JSON.stringify(d.rawMaterialDocument);
                if(!h.check(h.key()&&JSON.stringify(d.rawMaterialDocument)===h.linkedRaw&&d.selectedTint.color===String(p.colorFor("dark")).toUpperCase()&&JSON.stringify(p.document)===h.paletteBytes,"undo raw linked fallback; resolution still follows palette"))return;
                if(!h.check(h.key(Qt.AltModifier)&&JSON.stringify(d.rawMaterialDocument)===h.authored&&JSON.stringify(p.document)===h.paletteBytes,"linked raw exact redo without changing Palette"))return;
                return;
            case 5:
                {
                    const scroll=h.item("creationStationTextureBuildScroll");scroll.contentY=0;
                }
                return;
            case 6:
                if(!h.check(h.click("creationStationTextureAddLayer")&&d.layers.length===2,"actual layer add"))return;
                h.authored=JSON.stringify(d.rawMaterialDocument);
                if(!h.check(h.click("creationStationMaterialHistoryUndo")&&d.layers.length===1&&h.click("creationStationMaterialHistoryRedo")&&d.layers.length===2&&JSON.stringify(d.rawMaterialDocument)===h.authored,"exact layer identity undo and redo"))return;
                return;
            case 7:
                h.historyCount=d.editHistory.current.undo.length;
                if(!h.check(h.click("creationStationTextureLayer_layer-1")&&d.selectedLayerId==="layer-1"&&d.editHistory.current.undo.length===h.historyCount,"layer selection not authored history"))return;
                if(!h.check(h.click("creationStationTexturePreview_relief")&&d.reliefEnabled&&h.click("creationStationMaterialHistoryUndo")&&!d.reliefEnabled&&h.click("creationStationMaterialHistoryRedo")&&d.reliefEnabled,"actual durable inspection toggle history"))return;
                if(!h.check(d.loadFactoryMaterial("water",true)&&!d.canUndoEdit&&!d.canRedoEdit,"material source change clears history"))return;
                return;
            case 8:{
                if(!h.check(d.setWaterMode(true)&&d.setWaterParameter("amplitude",88)&&d.toggleWaterPlaying()&&d.advanceWater(.17),"real local motion controls"))return;
                const phase=d.waterPhase,actions=d.editHistory.current.undo.length;
                if(!h.check(d.advanceWater(.1)&&d.editHistory.current.undo.length===actions,"inspection time advance not authored history"))return;
                const last=d.waterPhase;
                if(!h.check(last!==phase&&d.undoEdit()&&d.waterSettings.amplitude!==88&&d.waterPhase===last&&!d.waterPlaying,"undo authored inspection while preserving phase and stopping playback"))return;
                if(!h.check(d.redoEdit()&&d.waterSettings.amplitude===88&&d.waterPhase===last,"redo preserves independent phase"))return;
                if(!h.check(!s.archiveOwner,"no archive or apply owner"))return;
                console.info("MATERIAL_UNDO_NATIVE_PASS raw_link=1 palette_isolation=1 keyboard=1 buttons=1 layers=1 inspection=1 phase=1 source=1");Qt.quit();return;
            }
            }
        }
    }
}
