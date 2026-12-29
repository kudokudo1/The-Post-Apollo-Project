import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    TestEvent {id:p}
    Window {
        visible:true;width:1340;height:780
        CreationStationSurface {
            id:surface;x:30;y:105;width:860;height:620;menuOpen:true
            catalogSnapshot:({ok:true,catalogSha256:"a".repeat(64),bundled:[{id:"fixture",kind:"bundled",
                name:"Fixture Imported",entrySha256:"b".repeat(64),provenance:{},
                swatches:[{name:"Muted",hex:"#102030"},{name:"Light",hex:"#E0D0C0"}]}]})
        }
    }
    property int phase:0
    property string customId:""
    property string customHex:""
    property bool waiting:false
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const result=find(child,name);if(result)return result;}
        return null;
    }
    function check(ok,label) {
        if(!ok){console.error("SWATCH_CONTRAST_FAIL",label);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    function click(name) {
        const item=find(surface,name);
        return !!item && p.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function capture(name,id,dark) {
        const item=find(surface,id);
        if(!check(!!item && item.contrastNeeded===dark && item.glyphItem.status===Image.Ready,"art and threshold "+id))return false;
        waiting=true;
        return item.grabToImage(result=>{
            const ok=result.saveToFile(Quickshell.env("PA_SWATCH_CAPTURE")+"/"+name+".png");
            check(ok,"save actual specimen "+name);
            waiting=false;
        });
    }
    Timer {
        id:driver;interval:160;repeat:false;running:true
        onTriggered:{
            if(h.waiting){driver.restart();return;}
            const draft=surface.paletteDraftLoader.item;
            switch(h.phase++) {
            case 0:
                if(!h.check(h.click("creationStationSwatch_black")&&draft.selectedRole==="black","black click"))return;
                if(!h.check(h.capture("black","creationStationSwatchArt_black",true),"black capture"))return;
                break;
            case 1:
                if(!h.check(h.click("creationStationSwatch_dark")&&draft.selectedRole==="dark","dark click"))return;
                if(!h.check(h.capture("dark","creationStationSwatchArt_dark",true),"dark capture"))return;
                break;
            case 2:
                if(!h.check(h.click("creationStationSwatch_white")&&draft.selectedRole==="white","white click"))return;
                if(!h.check(h.capture("white","creationStationSwatchArt_white",false),"white capture"))return;
                break;
            case 3:
                if(!h.check(h.click("creationStationSwatch_black")&&h.click("creationStationAddSwatch"),"custom add pointer"))return;
                h.customId=draft.selectedRole;
                if(!h.check(draft.editHsv(.7,.6,.12),"custom dark color"))return;
                h.customHex=draft.selectedHex;
                break;
            case 4:
                const custom=h.find(surface,"creationStationSwatch_"+h.customId);
                custom.forceActiveFocus();
                if(!h.check(h.capture("custom","creationStationSwatchArt_"+h.customId,true),"custom capture"))return;
                console.info("SWATCH_CUSTOM_HEX",h.customHex);
                break;
            case 5:
                if(!h.check(h.click("creationStationRemoveSwatch")&&!draft.draftDirty
                        && h.click("creationStationCatalogEntry_bundled:fixture"),"remove custom; choose imported palette"))return;
                break;
            case 6:
                if(!h.check(draft.selectedRole==="source-0"&&h.capture("imported","creationStationSwatchArt_source-0",true),"imported exact dark"))return;
                break;
            case 7:
                if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;
                break;
            case 8:
                if(!h.check(h.click("creationStationMagickMode_fonts"),"Fonts pointer"))return;
                break;
            case 9:
                const ink=h.find(surface,"creationStationFontColor_source-0");
                if(!h.check(!!ink,"font ink imported swatch"))return;
                ink.forceActiveFocus();
                break;
            case 10:
                if(!h.check(h.click("creationStationFontColor_source-0")&&surface.fontDraftLoader.item.colorRole==="source-0"
                        && h.capture("font-ink","creationStationFontColorArt_source-0",true),"font ink exact star and pointer"))return;
                const halo=h.find(surface,"creationStationFontGlowColor_source-0");
                halo.forceActiveFocus();
                break;
            case 11:
                if(!h.check(p.keyClick(Qt.Key_Return,Qt.NoModifier,0)&&surface.fontDraftLoader.item.glowColorRole==="source-0"
                        && h.capture("font-halo","creationStationFontGlowColorArt_source-0",true),"font halo exact star and keyboard"))return;
                break;
            case 12:
                if(!h.check(h.click("creationStationMode_surface"),"Canvas pointer"))return;
                break;
            case 13:
                if(!h.check(h.click("creationStationCanvasMode_layers"),"Positive pointer"))return;
                break;
            case 14:
                if(!h.check(h.click("creationStationPositiveAddLayer"),"Positive add selected Palette color"))return;
                break;
            case 15:
                if(!h.check(surface.canvasDraftLoader.item.selectedPositiveLayer.color==="#102030"
                        && h.capture("positive","creationStationPositiveSelectedColorArt",true),"Positive actual ink star"))return;
                break;
            case 16:
                if(!h.check(h.capture("positive-source","creationStationPositivePaletteColorArt",true),"Positive source ink star"))return;
                break;
            case 17:
                console.info("SWATCH_CONTRAST_NATIVE_PASS");
                Qt.callLater(()=>Qt.exit(0));
                return;
            }
            driver.restart();
        }
    }
}
