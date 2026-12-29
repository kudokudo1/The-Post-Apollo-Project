import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    TestEvent {id:pointer}
    Window {
        visible:true;width:1340;height:380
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
        const item=find(surface,name);
        return !!item && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    property int phase:0
    property string geometry:""
    property string palette:""
    function geometryState(){return JSON.stringify([surface.x,surface.y,surface.width,surface.height]);}
    function paletteState(){return JSON.stringify(surface.paletteDraftLoader.item.document);}
    function bodyCorrect(mode,event) {
        const editor=find(surface,"creationStationEffectContent_"+mode);
        return !!editor && editor.modeId===mode && editor.eventId===event
            && editor.children.length===0 && paletteState()===palette && geometryState()===geometry;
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
                if(!h.check(top&&lower&&magick&&body&&h.bodyCorrect("animation","open"),"default Animation Open; blank editor"))return;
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
                surface.width=300;
                break;
            case 11:
                const narrow=h.find(surface,"creationStationEffectEventRail");
                const resize=h.find(surface,"creationStationEffectEvent_resize");
                resize.forceActiveFocus();
                if(!h.check(!!narrow && resize.activeFocus && resize.selected,"narrow keyboard focus remains on Resize"))return;
                console.info("FX_EVENTS_NATIVE_PASS");
                Qt.callLater(()=>Qt.exit(0));
                return;
            }
            driver.restart();
        }
    }
}
