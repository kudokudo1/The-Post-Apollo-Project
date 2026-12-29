import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    TestEvent {id:p}
    property int phase:0
    Window {
        visible:true;width:1340;height:380
        CreationStationSurface {id:surface;x:30;y:105;width:860;height:240;menuOpen:true}
    }
    function find(item,name) {
        if (!item) return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const x=find(child,name);if(x)return x;}
        return null;
    }
    function check(ok,label) {
        if(!ok){console.error("COMPACT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    function click(item,fraction) {
        return p.mouseClick(item,item.width*fraction,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    Timer {
        interval:300;running:true;repeat:true
        onTriggered: {
            const pane=h.find(surface,"creationStationPalettePane");
            const draft=surface.paletteDraftLoader.item;
            if(!h.check(!!pane&&!!draft,"mount"))return;
            if(h.phase===0 || h.phase===1) {
                // Same real chassis as the existing PySide6 fixture.
                // Brightness starts at zero after a prior field drag.
                draft.selectRole("orange");draft.editHsv(.19,.24,0);
                const fractions=[.55,.62,.88];
                for(let i=0;i<3;i++){
                    const slider=h.find(pane,"creationStationHsvSlider_"+i);
                    const location=slider.mapToItem(pane,slider.width*fractions[i],slider.height/2);
                    const before=[draft.hue,draft.saturation,draft.brightness];
                    if(!h.check(location.y<pane.height-38,"fader clipped "+i+" "+location.y))return;
                    if(!h.check(h.click(slider,fractions[i]),"click "+i))return;
                    const after=[draft.hue,draft.saturation,draft.brightness];
                    if(!h.check(Math.abs(after[i]-fractions[i])<.12 && Math.abs(after[i]-before[i])>.07,
                            "fader "+i+" "+before+" → "+after))return;
                    for(let j=0;j<3;j++)if(j!==i&&!h.check(after[j]===before[j],"neighbor channel changed"))return;
                }
                if(!h.check(h.click(h.find(pane,"creationStationResetSwatch"),.5) && !draft.draftDirty,
                        "compact reset click"))return;
                if(!h.check(h.click(h.find(pane,"creationStationUndoSwatch"),.5) && draft.draftDirty
                        && h.click(h.find(pane,"creationStationRedoSwatch"),.5) && !draft.draftDirty,
                        "compact Back and Forward clicks"))return;
                if(h.phase===0){surface.width=720;h.phase++;return;}
                console.info("COMPACT_PALETTE_PASS");
                Qt.callLater(()=>Qt.exit(0));
                h.phase++;
            }
        }
    }
}
