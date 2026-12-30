import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    TestEvent {id:p}
    Window {
        visible:true;width:1340;height:780
        Image {
            id:referenceSolarCore
            x:1200;y:25;width:16;height:16;sourceSize:Qt.size(16,16);smooth:false
            source:"file://"+Quickshell.env("PA_SWATCH_CAPTURE")+"/weather-core.svg"
        }
        CreationStationSurface {
            id:surface;x:30;y:105;width:860;height:620;menuOpen:true
            catalogSnapshot:({ok:true,catalogSha256:"a".repeat(64),bundled:[{id:"fixture",kind:"bundled",
                name:"Fixture Imported",entrySha256:"b".repeat(64),provenance:{},
                swatches:[{name:"Muted",hex:"#102030"},{name:"Light",hex:"#E0D0C0"}]}].concat(
                Array.from({length:24},(_,i)=>({id:"extra-"+i,kind:"bundled",name:"Extra "+i,entrySha256:"c".repeat(64),provenance:{},swatches:[{name:"Color",hex:"#123456"}]})))})
        }
    }
    property int phase:-11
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
        return captureItem(name,item);
    }
    function captureItem(name,item) {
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
            case -11:
                const catalog=h.find(surface,"creationStationCatalog");
                const list=h.find(surface,"creationStationCatalogList");
                const rail=h.find(surface,"creationStationPaletteCatalogScrollbar");
                const listEnd=list.mapToItem(catalog,list.width,list.height);
                const railStart=rail.mapToItem(catalog,0,0),railEnd=rail.mapToItem(catalog,rail.width,rail.height);
                if(!h.check(rail.visible&&railStart.x-listEnd.x>=2.9&&Math.abs(railStart.y-list.mapToItem(catalog,0,0).y)<.5
                    &&Math.abs(railEnd.y-listEnd.y)<.5&&railEnd.x<=catalog.width
                    &&p.mouseClick(rail,rail.width/2,rail.height-1,Qt.LeftButton,Qt.NoModifier,0),"wide real track separate from row full footprint"))return;
                break;
            case -10:
                const bottom=h.find(surface,"creationStationCatalogEntry_bundled:extra-23");
                const list2=h.find(surface,"creationStationCatalogList");
                if(!h.check(!!bottom&&list2.contentY>0&&draft.catalogTargetKey==="original"
                    &&p.mouseClick(bottom,bottom.width-4,bottom.height/2,Qt.LeftButton,Qt.NoModifier,0)
                    &&draft.catalogTargetKey==="bundled:extra-23"&&draft.selectedCatalogKey==="bundled:extra-23"&&draft.selectCatalogEntry("original"),"actual final row right edge direct load beside reserved track"))return;
                break;
            case -9:
                if(!h.check(h.click("creationStationPaletteCatalogNew")&&draft.draftDirty&&draft.sourceName==="New Palette", "actual New creates independent clean canonical draft"))return;
                break;
            case -8:
                const listing=h.find(surface,"creationStationCatalogList");
                const newRow=h.find(surface,"creationStationCatalogEntry_draft:new-palette");
                const priorRow=h.find(surface,"creationStationCatalogEntry_original");
                if(!h.check(!!newRow&&newRow.selected&&newRow.labelText==="New Palette / Draft"
                    &&(!priorRow||!priorRow.selected)&&draft.selectedCatalogKey===draft.newDraftCatalogKey&&listing.contentY>0
                    &&newRow.mapToItem(listing,0,0).y>=-1&&newRow.mapToItem(listing,0,newRow.height).y<=listing.height+1
                    &&!h.find(surface,"creationStationPaletteCatalogAdd").enabled&&!h.find(surface,"creationStationPaletteCatalogLoad").enabled,
                    "visible selected New row appended and scrolled; no own-source Add/Load"))return;
                if(!h.check(h.click("creationStationPaletteCatalogDiscard")&&!draft.draftDirty&&draft.sourceName==="Original Post Apollo"
                    && !draft.hasSessionCatalogDraft&&draft.selectedCatalogKey==="original", "actual Discard removes transient draft"))return;
                h.phase=-75;break;
            case -75:
                if(!h.check(h.click("creationStationPaletteCatalogAdd")&&h.click("creationStationCatalogEntry_bundled:fixture")&&draft.catalogTargetKey==="bundled:fixture"
                    && draft.selectedCatalogKey==="original", "explicit Add arm then source row, no replacement"))return;
                h.phase=-7;break;
            case -7:
                if(!h.check(draft.customSwatches.length===2&&draft.draftDirty
                    &&draft.customSwatches[0].hex==="#102030"&&draft.customSwatches[0].origin.entrySha256==="b".repeat(64)
                    &&draft.sourceKind==="original"&&draft.undoEdit()&&draft.customSwatches.length===0
                    &&draft.redoEdit()&&draft.customSwatches.length===2,"actual Add, exact source identity, independent global undo/redo"))return;
                break;
            case -6:
                if(!h.check(!h.find(surface,"creationStationPaletteCatalogLoad").enabled&&!draft.loadCatalogTarget()
                    &&h.click("creationStationPaletteCatalogDiscard")&&!draft.draftDirty&&draft.customSwatches.length===0
                    &&!draft.canUndoEdit,"dirty Load refusal, explicit Discard clears history"))return;
                break;
            case -5:
                if(!h.check(h.click("creationStationSwatch_orange"),"select third color; compare idle faces"))return;
                break;
            case -4:
                const dark=h.find(surface,"creationStationSwatch_dark");
                const light=h.find(surface,"creationStationSwatch_white");
                if(!h.check(!!dark&&!!light&&!dark.selected&&!light.selected&&!dark.hovered&&!light.hovered
                        && dark.width===light.width&&dark.height===light.height&&dark.radius===light.radius
                        && dark.border.width===light.border.width
                        && String(dark.fillColor).toLowerCase()==="#c7d0d2"
                        && String(light.fillColor).toLowerCase()==="#1b0623"
                        && h.captureItem("dark-face",dark),"dark full idle chassis face; dimensions/contour match light"))return;
                break;
            case -3:
                if(!h.check(h.captureItem("light-face",h.find(surface,"creationStationSwatch_white")),"light full idle chassis face"))return;
                break;
            case -2:
                if(referenceSolarCore.status!==Image.Ready){h.phase--;break;}
                if(!h.check(h.captureItem("weather-reference",referenceSolarCore),"exact Weather source reference"))return;
                break;
            case -1:
                const picker=h.find(surface,"creationStationPickerIcon_star");
                const shapeButton=h.find(surface,"creationStationPickerShape_star");
                const glow=h.find(shapeButton,"modePrimaryGlow");
                if(!h.check(!!picker&&picker.artworkReady&&h.click("creationStationPickerShape_star")
                        && draft.pickerShape==="star"&&glow.sourceSharesGlowHost
                        && glow.x===picker.x&&glow.y===picker.y&&glow.width===picker.width&&glow.height===picker.height
                        && h.captureItem("picker-glyph",picker),"actual picker star and single aligned glow"))return;
                break;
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
                        && h.click("creationStationCatalogEntry_bundled:fixture"),"remove custom; choose and load imported palette"))return;
                break;
            case 6:
                if(!h.check(draft.selectedRole==="source-0"&&h.capture("imported","creationStationSwatchArt_source-0",true),"imported exact dark"))return;
                break;
            case 7:
                if(!h.check(h.captureItem("swatch-glyph",h.find(surface,"creationStationSwatchArt_source-0").glyphItem),"actual swatch glyph alpha"))return;
                break;
            case 8:
                if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;
                break;
            case 9:
                if(!h.check(h.click("creationStationMagickMode_fonts"),"Fonts pointer"))return;
                break;
            case 10:
                const ink=h.find(surface,"creationStationFontColor_source-0");
                if(!h.check(!!ink,"font ink imported swatch"))return;
                ink.forceActiveFocus();
                break;
            case 11:
                if(!h.check(h.click("creationStationFontColor_source-0")&&surface.fontDraftLoader.item.colorRole==="source-0"
                        && h.capture("font-ink","creationStationFontColorArt_source-0",true),"font ink exact star and pointer"))return;
                const halo=h.find(surface,"creationStationFontGlowColor_source-0");
                halo.forceActiveFocus();
                break;
            case 12:
                if(!h.check(p.keyClick(Qt.Key_Return,Qt.NoModifier,0)&&surface.fontDraftLoader.item.glowColorRole==="source-0"
                        && h.capture("font-halo","creationStationFontGlowColorArt_source-0",true),"font halo exact star and keyboard"))return;
                break;
            case 13:
                if(!h.check(h.click("creationStationMode_surface"),"Canvas pointer"))return;
                break;
            case 14:
                if(!h.check(h.click("creationStationCanvasMode_layers"),"Positive pointer"))return;
                break;
            case 15:
                if(!h.check(h.click("creationStationPositiveAddLayer"),"Positive add selected Palette color"))return;
                break;
            case 16:
                if(!h.check(surface.canvasDraftLoader.item.selectedPositiveLayer.color==="#102030"
                        && String(h.find(surface,"creationStationPositiveColor").fillColor).toLowerCase()==="#c7d0d2"
                        && h.capture("positive","creationStationPositiveSelectedColorArt",true),"Positive actual ink star and full face"))return;
                break;
            case 17:
                if(!h.check(h.capture("positive-source","creationStationPositivePaletteColorArt",true),"Positive source ink star"))return;
                break;
            case 18:
                if(!h.check(h.click("creationStationCanvasMode_format"),"Format pointer"))return;
                break;
            case 19:
                const border=h.find(surface,"creationStationFormatBorderColor_source-0");
                if(!h.check(!!border,"Format imported swatch"))return;
                border.forceActiveFocus();
                break;
            case 20:
                if(!h.check(h.click("creationStationFormatBorderColor_source-0")
                        && surface.canvasDraftLoader.item.selectedShape.format.borderColor==="#102030"
                        && h.capture("format","creationStationFormatBorderColorArt_source-0",true),"Format star pointer and exact color"))return;
                break;
            case 21:
                if(!h.check(h.click("creationStationFormatPage_Detail"),"Format Detail pointer"))return;
                break;
            case 22:
                const pattern=h.find(surface,"creationStationFormatPattern_star");
                pattern.forceActiveFocus();
                if(!h.check(p.keyClick(Qt.Key_Return,Qt.NoModifier,0),"Format star pattern keyboard"))return;
                break;
            case 23:
                const endpoint=h.find(surface,"creationStationFormatEndpoint_star");
                endpoint.forceActiveFocus();
                if(!h.check(p.keyClick(Qt.Key_Return,Qt.NoModifier,0),"Format star endpoint keyboard"))return;
                break;
            case 24:
                const format=surface.canvasDraftLoader.item.selectedShape.format;
                const divider=h.find(surface,"creationStationFormatDivider_base");
                if(!h.check(format.dividerPattern==="star"&&format.endpoint==="star"&&divider.visible
                        && h.captureItem("format-divider",divider),"actual Format star pattern and endpoint paint"))return;
                break;
            case 25:
                if(!h.check(h.click("creationStationMode_palette"),"reopen Palette for lifecycle witness"))return;
                break;
            case 26:
                if(!h.check(!!h.find(surface,"creationStationCatalogList")&&draft.chooseCatalogEntry("bundled:extra-23")
                    &&surface.selectWorkshopMode("surface")&&!h.find(surface,"creationStationCatalogList"),
                    "same-turn queued catalog reveal then actual Loader teardown"))return;
                break;
            case 27:
                if(!h.check(h.click("creationStationMode_palette"),"actual Palette reopen"))return;
                break;
            case 28:
                const reopened=h.find(surface,"creationStationCatalogList");
                const target=h.find(surface,"creationStationCatalogEntry_bundled:extra-23");
                if(!h.check(!!reopened&&!!target&&target.selected&&reopened.contentY>0
                    &&target.mapToItem(reopened,0,0).y>=-1&&target.mapToItem(reopened,0,target.height).y<=reopened.height+1,
                    "fresh owned reveal scrolls actual target on reopen"))return;
                if(!h.check(draft.chooseCatalogEntry("original")&&surface.selectWorkshopMode("surface"),"second teardown with queued reveal"))return;
                break;
            case 29:
                if(!h.check(h.click("creationStationMode_palette"),"second Palette reopen"))return;
                break;
            case 30:
                const original=h.find(surface,"creationStationCatalogEntry_original");
                if(!h.check(!!original&&original.selected,"reopened owner reveals original target, current source unchanged"))return;
                console.info("SWATCH_CONTRAST_NATIVE_PASS");
                Qt.callLater(()=>Qt.exit(0));
                return;
            }
            driver.restart();
        }
    }
}
