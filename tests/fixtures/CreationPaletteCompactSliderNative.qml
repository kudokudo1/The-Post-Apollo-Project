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
        CreationStationSurface {
            id:surface;x:30;y:105;width:860;height:240;menuOpen:true
            catalogSnapshot:({ok:true,bundled:Array.from({length:8},(_,i)=>({id:"fixture-"+i,kind:"bundled",name:"Fixture "+i})),user:[]})
        }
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
    Timer { id:finish;interval:400;onTriggered:Qt.exit(0) }
    Timer {
        id:driver
        interval:300;running:true;repeat:false
        onTriggered: {
            const pane=h.find(surface,"creationStationPalettePane");
            const draft=surface.paletteDraftLoader.item;
            if(!h.check(!!pane&&!!draft,"mount"))return;
            if(h.phase===0 || h.phase===1) {
                const catalog=h.find(pane,"creationStationCatalog");
                const listing=h.find(pane,"creationStationCatalogList");
                const actions=h.find(pane,"creationStationPaletteCatalogActions");
                const status=h.find(pane,"creationStationCatalogStatus");
                const catalogRail=h.find(pane,"creationStationPaletteCatalogScrollbar");
                const listEdge=listing.mapToItem(catalog,listing.width,listing.height);
                const railStart=catalogRail.mapToItem(catalog,0,0),railEnd=catalogRail.mapToItem(catalog,catalogRail.width,catalogRail.height);
                if(!h.check(catalogRail.visible&&railStart.x-listEdge.x>=2.9
                    &&Math.abs(railStart.y-listing.mapToItem(catalog,0,0).y)<.5&&Math.abs(railEnd.y-listEdge.y)<.5
                    &&railEnd.x<=catalog.width,"compact full independent catalog track footprint"))return;
                const top=actions.mapToItem(catalog,0,0).y;
                if(!h.check(listing.height>20 && listing.mapToItem(catalog,0,listing.height).y<=top
                    && actions.mapToItem(catalog,0,actions.height).y<=status.mapToItem(catalog,0,0).y,
                    "compact list, rail, status remain distinct "+[listing.height,listing.mapToItem(catalog,0,listing.height).y,top,actions.mapToItem(catalog,0,actions.height).y,status.mapToItem(catalog,0,0).y,pane.height,catalog.height]))return;
                for(const id of ["New","Add","Discard","Load"]) {
                    const button=h.find(pane,"creationStationPaletteCatalog"+id);
                    if(!h.check(button&&button.width>=30&&button.height===20,"compact catalog action "+id))return;
                }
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
                // Individual controls are beside their own physical bar at
                // both widths, while the global toolbar remains independent.
                const neighbor=draft.colorFor("red");
                const baseline=Object.assign({},draft.channelBaselines.orange);
                const f=[.42,.54,.63];
                for(let i=0;i<3;i++){
                    const slider=h.find(pane,"creationStationHsvSlider_"+i);
                    if(!h.check(h.click(slider,f[i]),"channel edit "+i))return;
                }
                const edited=Object.assign({},draft.hsv);
                for(let i=0;i<3;i++){
                    const key=draft.channelKeys[i];
                    const reset=h.find(pane,"creationStationChannel_"+i+"_reset");
                    const back=h.find(pane,"creationStationChannel_"+i+"_undo");
                    const forward=h.find(pane,"creationStationChannel_"+i+"_redo");
                    const prior=Object.assign({},draft.hsv);
                    const label=h.find(pane,"creationStationChannelLabel_"+i);
                    const slider=h.find(pane,"creationStationHsvSlider_"+i);
                    if(!h.check(label&&back&&reset&&slider&&forward
                            && label.x+label.width<=reset.x && reset.x+reset.width<=back.x
                            && back.x+back.width<=slider.x && slider.x+slider.width<=forward.x,
                            "label, Reset, Back, slider, Forward placement "+i))return;
                    if(!h.check(reset&&back&&forward&&h.click(reset,.5)
                            && Math.abs(draft.hsv[key]-baseline[key])<1e-10,"channel reset "+i))return;
                    for(const other of draft.channelKeys)if(other!==key&&!h.check(draft.hsv[other]===prior[other],"reset neighbor "+other))return;
                    if(!h.check(h.click(back,.5) && Math.abs(draft.hsv[key]-prior[key])<1e-10
                            && h.click(forward,.5) && Math.abs(draft.hsv[key]-baseline[key])<1e-10
                            && h.click(back,.5) && Math.abs(draft.hsv[key]-prior[key])<1e-10,
                            "channel back/forward "+i))return;
                }
                if(!h.check(draft.colorFor("red")===neighbor&&draft.canRedoChannel(0)&&draft.canRedoChannel(1)&&draft.canRedoChannel(2),
                        "independent redo stacks and neighbor color"))return;
                const saturationBefore=draft.saturation, brightnessBefore=draft.brightness;
                if(!h.check(h.click(h.find(pane,"creationStationHsvSlider_0"),.83)
                        && !draft.canRedoChannel(0)&&draft.canRedoChannel(1)&&draft.canRedoChannel(2)
                        && draft.saturation===saturationBefore&&draft.brightness===brightnessBefore,
                        "new hue edit invalidates only hue redo"))return;
                const exact=JSON.stringify(draft.hsv);
                if(!h.check(h.click(h.find(pane,"creationStationSwatch_red"),.5) && !draft.canUndoChannel(0)
                        && h.click(h.find(pane,"creationStationSwatch_orange"),.5)
                        && JSON.stringify(draft.hsv)===exact && draft.canRedoChannel(1),
                        "per-swatch identity isolation and exact HSV"))return;
                const priorState=JSON.stringify(draft.channelHistories), priorHsv=JSON.stringify(draft.hsv);
                if(!h.check(h.click(h.find(pane,"creationStationChannel_1_redo"),.5),"per-channel redo action"))return;
                const afterState=JSON.stringify(draft.channelHistories), afterHsv=JSON.stringify(draft.hsv);
                if(!h.check(h.click(h.find(pane,"creationStationUndoSwatch"),.5)
                        && JSON.stringify(draft.channelHistories)===priorState && JSON.stringify(draft.hsv)===priorHsv
                        && h.click(h.find(pane,"creationStationRedoSwatch"),.5)
                        && JSON.stringify(draft.channelHistories)===afterState && JSON.stringify(draft.hsv)===afterHsv,
                        "global undo/redo restores coherent per-channel stacks"))return;
                const wheel=h.find(pane,"creationStationColorWheel");
                const hCount=draft.channelState("h").undo.length;
                const sCount=draft.channelState("s").undo.length;
                const vCount=draft.channelState("v").undo.length;
                p.mousePress(wheel,wheel.centerX,wheel.centerY,Qt.LeftButton,Qt.NoModifier,0);
                p.mouseMove(wheel,wheel.centerX+wheel.fieldRadius*.2,wheel.centerY-wheel.fieldRadius*.2,15,Qt.LeftButton,Qt.NoModifier);
                p.mouseMove(wheel,wheel.centerX-wheel.fieldRadius*.2,wheel.centerY+wheel.fieldRadius*.15,15,Qt.LeftButton,Qt.NoModifier);
                p.mouseRelease(wheel,wheel.centerX-wheel.fieldRadius*.2,wheel.centerY+wheel.fieldRadius*.15,Qt.LeftButton,Qt.NoModifier,0);
                if(!h.check(draft.channelState("h").undo.length===hCount
                        && draft.channelState("s").undo.length===Math.min(sCount+1,draft.historyLimit)
                        && draft.channelState("v").undo.length===Math.min(vCount+1,draft.historyLimit),
                        "SV field drag records one independent action per affected channel"))return;
                if(!h.check(h.click(h.find(pane,"creationStationResetSwatch"),.5) && !draft.draftDirty,"global reset after per-channel actions"))return;
                if(h.phase===0){surface.width=720;h.phase++;driver.restart();return;}
                // Latent hue is retained when black and between selections.
                if(!h.check(h.click(h.find(pane,"creationStationSwatch_white"),.5),"select white"))return;
                draft.editHsv(.21,0,0);const black=draft.selectedHex;
                draft.editHsv(.72,0,0);
                if(!h.check(h.click(h.find(pane,"creationStationSwatch_orange"),.5)
                        && h.click(h.find(pane,"creationStationSwatch_white"),.5)
                        && Math.abs(draft.hue-.72)<1e-10&&draft.selectedHex===black
                        && h.click(h.find(pane,"creationStationChannel_0_undo"),.5)
                        && Math.abs(draft.hue-.21)<1e-10&&draft.selectedHex===black,
                        "latent hue across swatch changes and independent undo"))return;
                console.info("COMPACT_PALETTE_PASS");
                h.phase++;driver.stop();finish.start();
            }
        }
    }
}
