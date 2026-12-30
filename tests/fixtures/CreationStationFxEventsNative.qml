import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    TestEvent {id:pointer}
    Window {
        visible:true;width:1340;height:900
        CreationStationSurface {id:surface;x:30;y:105;width:860;height:240;menuOpen:true}
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const value=find(child,name);if(value)return value;}
        return null;
    }
    function check(ok,label) {
        if(!ok){console.error("FX_EVENTS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    function click(name) {
        if(name.startsWith("creationStationFxSource_")){
            const sections=find(surface,"creationStationMagickEffectsSections");
            const list=find(surface,"creationStationFxCatalogList");
            const id=name.slice("creationStationFxSource_".length);
            const index=sections?.sources.findIndex(row=>row.id===id)??-1;
            if(!list||index<0)return false;
            list.positionViewAtIndex(index,ListView.Contain);list.forceLayout();
        }
        const item=find(surface,name);
        return !!item && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    property int phase:0
    property string geometry:""
    property real wearTotal:0
    property string palette:""
    function geometryState(){return JSON.stringify([surface.x,surface.y,surface.width,surface.height]);}
    function paletteState(){return JSON.stringify(surface.paletteDraftLoader.item.document);}
    function bodyCorrect(mode,event) {
        const editor=find(surface,"creationStationEffectContent_"+mode);
        return !!editor && editor.modeId===mode && editor.eventId===event
            && !!find(editor,"creationStationFxCatalog") && !!find(editor,"creationStationFxPreview")
            && !!find(editor,"creationStationFxImport") && paletteState()===palette && geometryState()===geometry;
    }
    Timer {
        id:driver;interval:180;repeat:false;running:true
        onTriggered:{
            switch(h.phase++) {
            case 0:
                h.geometry=h.geometryState();h.palette=h.paletteState();
                if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;
                break;
            case 1:
                if(!h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))return;
                break;
            case 2:
                const top=h.find(surface,"creationStationEffectModeRail");
                const lower=h.find(surface,"creationStationEffectEventRail");
                const magick=h.find(surface,"creationStationMagickSubModeRail");
                const body=h.find(surface,"creationStationEffectContent_animation");
                if(!h.check(top&&lower&&magick&&body&&h.bodyCorrect("animation","open"),"default Animation Open; actual catalog/preview/import"))return;
                const topEnd=top.mapToItem(surface,0,top.height).y;
                const lowerStart=lower.mapToItem(surface,0,0).y;
                const lowerEnd=lower.mapToItem(surface,0,lower.height).y;
                const magickStart=magick.mapToItem(surface,0,0).y;
                if(!h.check(topEnd<body.mapToItem(surface,0,0).y && body.mapToItem(surface,0,body.height).y<lowerStart
                        && lowerEnd<magickStart && lower.height===22,"top category, body, lower event, bottom Magick ordered"))return;
                if(!h.check(h.click("creationStationEffectEvent_close"),"Close event pointer"))return;
                break;
            case 3:
                if(!h.check(h.bodyCorrect("animation","close"),"Close event changed only selection"))return;
                const move=h.find(surface,"creationStationEffectEvent_move");
                move.forceActiveFocus();
                if(!h.check(pointer.keyClick(Qt.Key_Return,Qt.NoModifier,0),"Move event keyboard"))return;
                break;
            case 4:
                if(!h.check(h.bodyCorrect("animation","move")&&h.click("creationStationEffectMode_sound"),"Sound pointer"))return;
                break;
            case 5:
                if(!h.check(h.bodyCorrect("sound","move")&&h.click("creationStationEffectEvent_resize"),"Resize in Sound"))return;
                break;
            case 6:
                if(!h.check(h.bodyCorrect("sound","resize")&&h.click("creationStationEffectMode_glow"),"Glow preserves Resize"))return;
                break;
            case 7:
                if(!h.check(h.bodyCorrect("glow","resize")&&h.click("creationStationEffectMode_glitter"),"Glitter preserves Resize"))return;
                break;
            case 8:
                if(!h.check(h.bodyCorrect("glitter","resize")&&h.click("creationStationMagickMode_fonts"),"Fonts pointer"))return;
                break;
            case 9:
                if(!h.check(!h.find(surface,"creationStationEffectEvents")&&!surface.selectEffectEvent("open")
                        && h.click("creationStationMagickMode_effects"),"outside FX refuses, return"))return;
                break;
            case 10:
                if(!h.check(h.bodyCorrect("glitter","resize")&&!surface.selectEffectEvent("invalid"),"independent persisted selection; invalid refuses"))return;
                // Taller local specimen: real source preview controls.
                surface.height=650;surface.width=1120;h.geometry=h.geometryState();
                if(!h.check(h.click("creationStationEffectMode_animation")&&h.click("creationStationEffectEvent_open"),"animation source selection"))return;
                break;
            case 11: {
                const es=h.find(surface,"creationStationMagickEffectsSections");
                if(!h.check(es.sources.length===16&&es.sources.some(r=>r.id==="manifest-fx")&&!es.importAvailable&&h.click("creationStationFxSource_sway-crt"),"actual SwayPX CRT source row"))return;
                break;
            }
            case 12:{
                const motion=h.find(surface,"creationStationFxMotionSpecimen"),box=h.find(surface,"creationStationFxMotionRectangle");
                if(!h.check(motion&&motion.durationMs===250&&box&&box.height===1&&h.click("creationStationFxMotionPlay"),"actual local CRT open 1px line and Play"))return;
                break;
            }
            case 13:{
                const motion=h.find(surface,"creationStationFxMotionSpecimen");
                const box=h.find(surface,"creationStationFxMotionRectangle");
                if(!h.check(motion.progress>0&&box.height>1&&h.bodyCorrect("animation","open"),"cubic motion advances local specimen only"))return;
                break;
            }
            case 14:{
                const motion=h.find(surface,"creationStationFxMotionSpecimen");
                if(!h.check(!motion.running&&motion.progress===1&&h.click("creationStationEffectEvent_close"),"finite native source projection settles; Close context separate"))return;
                break;
            }
            case 15:{
                const es=h.find(surface,"creationStationMagickEffectsSections");
                if(!h.check(es.selectedSourceId===""&&h.click("creationStationEffectEvent_open"),"Close context did not inherit local Open choice"))return;
                break;
            }
            case 16:{
                const es=h.find(surface,"creationStationMagickEffectsSections");
                if(!h.check(es.selectedSourceId==="sway-crt"&&h.click("creationStationFxSource_weather-motion"),"Open choice restored; actual module data-motion source"))return;
                break;
            }
            case 17:{
                const weather=h.find(surface,"creationStationFxWeatherSpecimen");
                if(!h.check(weather&&weather.weatherService.tempF==="48"&&h.click("creationStationFxWeatherPlay"),"actual isolated Weather module test input"))return;
                break;
            }
            case 18:{
                const weather=h.find(surface,"creationStationFxWeatherSpecimen");
                if(!h.check(weather.weatherService.tempF==="82"&&h.bodyCorrect("animation","open")&&h.click("creationStationEffectMode_sound"),"module updates only local test reading; Sound separate"))return;
                break;
            }
            case 19:{
                const es=h.find(surface,"creationStationMagickEffectsSections");
                if(!h.check(es.sources.length===4&&es.selectedSourceId===""&&h.click("creationStationFxSource_sound-hover"),"actual original H7 hover asset"))return;
                break;
            }
            case 20:
                if(!h.check(!h.find(surface,"creationStationFxSoundAudition")&&h.click("creationStationFxSoundPlay"),"sound selection does not autoplay, explicit audition in disconnected fixture"))return;
                break;
            case 21:{
                const sound=h.find(surface,"creationStationFxSoundAudition");
                if(!h.check(sound&&sound.requestId.length>0&&!sound.feedbackEnabled&&h.click("creationStationEffectMode_glow"),"H7 exact preview receipt without enabling feedback"))return;
                break;
            }
            case 22:{
                const es=h.find(surface,"creationStationMagickEffectsSections");
                if(!h.check(es.sources.length===6&&es.selectedSourceId===""&&h.click("creationStationFxSource_prism-border"),"actual Prism source row"))return;
                break;
            }
            case 23:{
                const p=h.find(surface,"creationStationFxPrismBorderSpecimen");
                if(!h.check(p&&p.palette.length===7&&p.width>0&&h.click("creationStationEffectMode_glitter"),"actual Prism perimeter with shared spectrum"))return;
                break;
            }
            case 24:
                if(!h.check(h.click("creationStationFxSource_hub-glint"),"actual module ornament source"))return;
                break;
            case 25:{
                const hub=h.find(surface,"creationStationFxHubSpecimen");
                if(!h.check(hub&&h.click("creationStationFxHubSpecimen")&&hub.menuOpen&&hub.ornamentGlintRunning,"actual finite unconnected module glint"))return;
                break;
            }
            case 26:
                break;
            case 27:
                break;
            case 28:{
                const hub=h.find(surface,"creationStationFxHubSpecimen");
                if(!h.check(!hub.ornamentGlintRunning&&hub.ornamentGlint===0&&h.bodyCorrect("glitter","open"),"module pulse settles with unchanged geometry/palette"))return;
                surface.width=300;
                break;
            }
            case 29:{
                const narrow=h.find(surface,"creationStationEffectEventRail");
                const resize=h.find(surface,"creationStationEffectEvent_resize");
                const work=h.find(surface,"creationStationFxWorkspace");
                const cat=h.find(surface,"creationStationFxCatalog"),pre=h.find(surface,"creationStationFxPreview"),imp=h.find(surface,"creationStationFxImport");
                resize.forceActiveFocus();
                if(!h.check(!!narrow&&resize.activeFocus&&work.contentWidth>work.width
                    &&pre.x>=cat.x+cat.width+9&&imp.x>=pre.x+pre.width+9,"narrow horizontal reflow groups and event keyboard"))return;
                surface.width=860;h.geometry=h.geometryState();
                break;
            }
            case 30:
                if(!h.check(!surface.wearDraftLoader.item&&h.click("creationStationEffectMode_wear"),"Wear lazy owner first real FX rail click"))return;
                break;
            case 31:{
                const wear=h.find(surface,"creationStationWearPane"),draft=surface.wearDraftLoader.item;
                if(!h.check(wear&&wear.eventId==="open"&&draft&&draft.affectedCells===0&&h.click("creationStationWearTouch"),"actual Wear specimen local pointer"))return;
                break;
            }
            case 32:{
                const draft=surface.wearDraftLoader.item;
                if(!h.check(draft.affectedCells>0&&draft.exposureAt(.5,.5)>0&&draft.exposureAt(.9,.9)===0,"localized actual wear, no far cells"))return;
                h.wearTotal=draft.totalWear;
                if(!h.check(h.click("creationStationEffectMode_glow"),"leave Wear for existing Glow catalog"))return;
                break;
            }
            case 33:
                if(!h.check(!h.find(surface,"creationStationWearPane")&&surface.wearDraftLoader.item.totalWear===h.wearTotal&&h.click("creationStationEffectMode_wear"),"Wear specimen unloaded; lifetime draft retained"))return;
                break;
            case 34:
                if(!h.check(h.find(surface,"creationStationWearPane")&&h.click("creationStationEffectEvent_resize"),"Wear returns and event remains contextual"))return;
                break;
            case 35:{
                const wear=h.find(surface,"creationStationWearPane");
                if(!h.check(wear?.eventId==="resize"&&surface.wearDraftLoader.item.totalWear===h.wearTotal
                    &&h.geometryState()===h.geometry&&h.paletteState()===h.palette,"Wear not event-driven, no geometry/palette mutation"))return;
                console.info("FX_EVENTS_NATIVE_PASS motion=1 sound_preview=1 glow=1 glitter=1 context=1 reflow=1 wear=1");
                Qt.callLater(()=>Qt.exit(0));return;
            }
            }
            driver.restart();
        }
    }
}
