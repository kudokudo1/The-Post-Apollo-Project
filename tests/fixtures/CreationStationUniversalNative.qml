import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property bool capturing:false
    property real initialWidth:0
    property real initialHeight:0
    property var originalIdle:null
    TestEvent {id:pointer}
    Spatial.WidgetGeometryStore {id:store}
    Spatial.SpatialWidgetRegistry {id:registry}
    Spatial.SpatialRequestRouter {id:router;registry:registry}
    CreationStationW {
        id:creation
        screen:Quickshell.screens[0]
        geometryStore:store;spatialRouter:router
        Spatial.SpatialWidgetRegistration {registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION"}
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const match=find(child,name);if(match)return match;}
        return null;
    }
    function require(ok,label){if(!ok){console.error("UNIVERSAL_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item,button=Qt.LeftButton){
        if(!item)return false;
        // Preserve native pointer assertions when a narrow palette is
        // horizontally scrolled: use its existing focus/reveal path.
        if(item.objectName.startsWith("creationStationUniversalInk_")||item.objectName.startsWith("creationStationUniversalPlane_")||item.objectName.startsWith("creationStationUniversalFamily_"))item.forceActiveFocus();
        return pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,0);
    }
    function bounds(item,root){
        const p=item.mapToItem(root,0,0);return {left:p.x,right:p.x+item.width,top:p.y,bottom:p.y+item.height};
    }
    function capture(item,name) {
        capturing=true;
        if(!item.grabToImage(img=>{
            if(!require(img.saveToFile(Quickshell.env("PA_UNIVERSAL_OUT")+"/"+name+".png"),"save "+name))return;
            capturing=false;step++;
        }))require(false,"capture "+name);
    }
    Timer {
        repeat:true;running:true;interval:220
        onTriggered: {
            if(++h.ticks>180){h.require(false,"timeout "+h.step);return;}
            if(h.capturing||!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;h.step=1;return;}
            const s=h.find(creation.contentItem,"creationStationWidgetFrame");
            if(!s)return;
            const p=h.find(s,"creationStationUniversalPane");
            const get=name=>h.find(p,"creationStationUniversal"+name);
            const select=name=>h.click(get("Family_"+name));
            switch(h.step) {
            case 1:
                creation.requestSizeTick(100);h.step++;return;
            case 2:
                h.initialWidth=creation.implicitWidth;h.initialHeight=creation.implicitHeight;
                if(h.require(h.click(h.find(s,"creationStationMode_actions")),"enter actual Machine"))h.step++;
                return;
            case 3:
                if(!p||!get("CloseSpecimen"))return;
                const square=h.bounds(get("ControlSquare"),p),ink=h.bounds(get("PaletteRail"),p);
                const dim=h.bounds(get("DimensionRail"),p),parts=h.bounds(get("Parts"),p);
                const states=h.bounds(get("StateRail"),p),paletteBar=h.bounds(get("PaletteScrollbar"),p);
                const partsRail=h.bounds(get("PartsRail"),p),partsBar=h.bounds(get("PartsScrollbar"),p);
                const work=h.bounds(get("Workspace"),p),workBar=h.bounds(get("WorkspaceScrollbar"),p);
                if(!h.require(parts.bottom<ink.top&&ink.bottom<dim.top&&dim.bottom<states.top
                    &&partsBar.top>=partsRail.bottom+1
                    &&Math.abs(get("Plane_fill").y-get("Plane_glow").y)<.1
                    &&Math.abs(states.left-square.left-8)<.1&&Math.abs(states.right-square.right+8)<.1
                    &&Math.abs(states.bottom-square.bottom+8)<.1&&paletteBar.top>=ink.bottom+1
                    &&workBar.left>=work.right+1
                    &&get("Dimension_plus").labelFontSize===20&&get("Dimension_minus").labelFontSize===20
                    &&get("Dimension_plus").height===28&&get("Dimension_minus").height===28,
                    "actual Parts-first color-below and full-width state rail; reserved scroll chrome"))return;
                const header=h.find(creation.contentItem,"managedHeaderClose"), specimen=get("CloseSpecimen");
                if(!h.require(header&&specimen.width===header.width&&specimen.height===header.height
                        &&specimen.label===header.label&&specimen.label.charCodeAt(0)===0x0f12
                        &&specimen.useStandardActionFace===header.useStandardActionFace
                        &&specimen.washSafePerimeter===header.washSafePerimeter
                        &&specimen.labelPixelSize===header.labelPixelSize
                        &&specimen.labelCenterOffsetY===header.labelCenterOffsetY,
                        "actual managed header CrossCloseButton parity"))return;
                h.capture(header,"header-close-reference");return;
            case 4:
                h.capture(get("CloseSpecimen"),"close-reference");return;
            case 5:
                if(!h.require(h.click(get("CloseSpecimen"))&&p.closeRequests===1&&creation.menuOpen,"close local intent only"))return;
                if(h.require(h.click(get("Dimension_plus"))&&get("CloseSpecimen").width===35,"editable close width via actual control"))h.step++;
                return;
            case 6:
                h.capture(get("CloseSpecimen"),"close-edited");return;
            case 7:
                if(!h.require(h.click(get("Reset"))&&get("CloseSpecimen").width===34,"restore canonical close width"))return;
                if(h.require(select("size"),"select size family"))h.step++;
                return;
            case 8:
                if(!h.require(get("SizeSpecimen").width===34&&get("SizeSpecimen").height===32,"canonical size actual dimensions"))return;
                if(!h.require(h.click(get("SizeSpecimen"))&&p.resizeLevel===2,"cube local resize step"))return;
                if(!h.require(h.click(get("SizeSpecimen"),Qt.RightButton)&&p.resizeLevel===1,"cube reverse local step"))return;
                h.capture(get("Specimen"),"size");return;
            case 9:
                if(h.require(select("help"),"select soul"))h.step++;
                return;
            case 10:
                if(!h.require(get("HelpSpecimen").width===32,"managed chrome soul dimension"))return;
                if(!h.require(h.find(get("HelpSpecimen"),"soulArtwork")?.status===Image.Ready,"actual Soul SVG ready"))return;
                if(!h.require(h.click(get("HelpSpecimen"))&&get("HelpSpecimen").pinned,"actual Soul pin"))return;
                h.capture(get("Specimen"),"help");return;
            case 11:
                if(h.require(select("mode"),"select mode"))h.step++;
                return;
            case 12:
                if(!h.require(h.click(get("ModeSpecimen"))&&p.modeSelected,"actual ModeButton activation"))return;
                h.capture(get("Specimen"),"mode");return;
            case 13:
                if(h.require(select("scrollbar"),"select scrollbar"))h.step++;
                return;
            case 14: {
                const bar=get("ScrollBar"),contents=get("ScrollContents");
                if(!h.require(bar&&bar.scrollable&&bar.barHandleWidth===7&&contents.contentY===0,"actual scrollbar default"))return;
                if(!h.require(pointer.mouseClick(bar,bar.width/2,bar.height-8,Qt.LeftButton,Qt.NoModifier,0),"scrollbar pointer"))return;
                h.step++;return;
            }
            case 15:
                if(!h.require(get("ScrollContents").contentY>0,"real scrollbar changed local viewport"))return;
                if(!h.require(h.click(get("Dimension_plus"))&&get("ScrollBar").barHandleWidth===8,"real handle edit"))return;
                h.capture(get("Specimen"),"scrollbar");return;
            case 16:
                if(h.require(select("trash"),"Universal Trash family"))h.step=31;
                return;
            case 31:{
                const t=get("TrashSpecimen"),g=get("TrashGlyph"),pal=p.paletteDraft;
                if(!h.require(t&&g&&t.width===50&&t.height===50&&g.text==="♻︎"&&!t.open
                    &&Qt.colorEqual(t.normalForegroundColor,pal.colorFor("white"))
                    &&Qt.colorEqual(t.normalContentGlowColor,pal.colorFor("omnitrix"))
                    &&Qt.colorEqual(t.normalDockGlowColor,pal.colorFor("green"))&&t.contentGlowSource===g,
                    "real Trash DockButton reference glyph, separate green and Omnitrix planes"))return;
                h.capture(t,"trash-closed");return;
            }
            case 32:
                if(!h.require(h.click(get("TrashSpecimen"))&&p.trashOpen&&p.trashRequests===1
                    &&Qt.colorEqual(get("TrashSpecimen").color,p.paletteDraft.colorFor("yellow"))
                    &&Qt.colorEqual(get("TrashGlyph").color,p.paletteDraft.colorFor("magenta")), "local Open reference; no owner action"))return;
                h.capture(get("TrashSpecimen"),"trash-open");return;
            case 33:
                if(!h.require(h.click(get("TrashSpecimen"))&&!p.trashOpen&&p.trashRequests===2,"local second toggle"))return;
                if(!h.require(creation.menuOpen&&creation.implicitWidth===h.initialWidth&&creation.implicitHeight===h.initialHeight,"no owner window mutation"))return;
                if(h.require(h.click(h.find(s,"creationStationMachineMode_action")),"independent Action mode"))h.step=17;
                return;
            case 17:
                if(!h.require(!p,"Universal retired outside mode"))return;
                if(h.require(h.click(h.find(s,"creationStationMachineMode_universal")),"return Universal"))h.step++;
                return;
            case 18: {
                if(!p)return;
                const c=get("CloseSpecimen");
                if(!h.require(c.authoredStateColors===null,"original unmodified preview"))return;
                h.originalIdle=String(c.idleFillColor);
                if(!h.require(h.click(get("State_idle"))&&h.click(get("Plane_fill"))&&h.click(get("Ink_blue"))
                    &&Qt.colorEqual(c.fillColor,p.paletteDraft.colorFor("blue")),"idle fill star actual paint"))return;
                h.capture(c,"state-idle");return;
            }
            case 19:
                if(!h.require(h.click(get("State_hover"))&&h.click(get("Plane_border"))&&h.click(get("Ink_green"))
                    &&h.click(get("Plane_icon"))&&h.click(get("Ink_cyan"))
                    &&h.click(get("Plane_glow"))&&h.click(get("Ink_orange")),"edit independent hover planes"))return;
                pointer.mouseMove(get("CloseSpecimen"),17,16,0,Qt.NoButton,Qt.NoModifier);
                h.step++;return;
            case 20: {
                const c=get("CloseSpecimen"),pal=p.paletteDraft;
                if(!h.require(c.hovered&&c.authoredPaintState==="hover"
                    &&Qt.colorEqual(c.activeBorderColor,pal.colorFor("green"))
                    &&Qt.colorEqual(c.foregroundColor,pal.colorFor("cyan"))
                    &&Qt.colorEqual(c.contentGlowColor,pal.colorFor("orange")),"actual hover border/icon/glow paint"))return;
                h.capture(c,"state-hover");return;
            }
            case 21:
                if(!h.require(h.click(get("State_press"))&&h.click(get("Plane_fill"))&&h.click(get("Ink_white"))
                    &&h.click(get("Plane_icon"))&&h.click(get("Ink_blue"))
                    &&h.click(get("Plane_border"))&&h.click(get("Ink_green"))
                    &&h.click(get("Plane_glow"))&&h.click(get("Ink_cyan")),"edit independent pressed planes"))return;
                pointer.mousePress(get("CloseSpecimen"),17,16,Qt.LeftButton,Qt.NoModifier,0);
                h.step++;return;
            case 22: {
                const c=get("CloseSpecimen"),pal=p.paletteDraft;
                if(!h.require(c.pressed&&c.authoredPaintState==="press"
                    &&Qt.colorEqual(c.fillColor,pal.colorFor("white"))
                    &&Qt.colorEqual(c.foregroundColor,pal.colorFor("blue"))
                    &&Qt.colorEqual(c.activeBorderColor,pal.colorFor("green"))
                    &&Qt.colorEqual(c.contentGlowColor,pal.colorFor("cyan")),"actual press independent paint"))return;
                h.capture(c,"state-press");return;
            }
            case 23:
                pointer.mouseRelease(get("CloseSpecimen"),17,16,Qt.LeftButton,Qt.NoModifier,0);
                if(!h.require(creation.menuOpen&&select("size"),"local close only; select separate family"))return;
                h.step++;return;
            case 24:
                if(!h.require(get("SizeSpecimen").authoredStateColors===null&&h.click(get("State_idle"))
                    &&h.click(get("Plane_rim"))&&h.click(get("Ink_blue")),"size independent rim edit"))return;
                pointer.mouseMove(get("Family_size"),get("Family_size").width/2,14,0,Qt.NoButton,Qt.NoModifier);
                console.info("UNIVERSAL_SIZE_STATE",get("SizeSpecimen").authoredPaintState,JSON.stringify(p.stateDraft.size),String(get("SizeSpecimen").softGlowColor),p.paletteDraft.colorFor("blue"));
                if(!h.require(Qt.colorEqual(get("SizeSpecimen").softGlowColor,p.paletteDraft.colorFor("blue")),"size actual rim glow"))return;
                if(!h.require(select("help"),"help family independent"))return;
                h.step++;return;
            case 25:
                if(!h.require(get("HelpSpecimen").authoredStateColors===null&&h.click(get("State_idle"))
                    &&h.click(get("Plane_glow"))&&h.click(get("Ink_green")),"help art glow edit"))return;
                pointer.mouseMove(get("Family_help"),get("Family_help").width/2,14,0,Qt.NoButton,Qt.NoModifier);
                if(!h.require(Qt.colorEqual(get("HelpSpecimen").contentGlowColor,p.paletteDraft.colorFor("green")),"help actual art glow"))return;
                if(!h.require(select("mode"),"mode family independent"))return;
                h.step++;return;
            case 26:
                if(!h.require(get("ModeSpecimen").authoredStateColors===null&&get("ModeSpecimen").border.width===0
                    &&h.click(get("State_idle"))&&h.click(get("Plane_border"))&&h.click(get("Ink_green")),"mode independent border edit"))return;
                pointer.mouseMove(get("Family_mode"),get("Family_mode").width/2,14,0,Qt.NoButton,Qt.NoModifier);
                if(!h.require(get("ModeSpecimen").border.width===1&&Qt.colorEqual(get("ModeSpecimen").border.color,p.paletteDraft.colorFor("green")),"mode actual authored border"))return;
                if(!h.require(h.click(h.find(s,"creationStationMachineMode_action")),"switch mode without losing draft"))return;
                h.step++;return;
            case 27:
                if(!h.require(!p&&s.universalStateDirty&&s.currentLookDocument===null
                    &&s.lookSaveBlock.includes("UNIVERSAL CONTROL STATES"),"no silent archived omissions"))return;
                if(!h.require(h.click(h.find(s,"creationStationMachineMode_universal")),"reopen universal"))return;
                h.step++;return;
            case 28:
                if(!p)return;
                if(!h.require(Qt.colorEqual(get("CloseSpecimen").fillColor,p.paletteDraft.colorFor("blue"))
                    &&h.click(get("ResetStates"))&&get("CloseSpecimen").authoredStateColors===null
                    &&Qt.colorEqual(get("CloseSpecimen").fillColor,h.originalIdle)&&s.universalStateDirty,
                    "family reset exact reference and preserve sibling drafts"))return;
                if(!h.require(h.click(h.find(s,"creationStationMode_saved")),"open Library for Original"))return;
                h.step++;return;
            case 29:
                if(!h.require(h.click(h.find(s,"creationStationLoadOriginalLook")),"explicit original reset"))return;
                h.step++;return;
            case 30:
                if(!h.require(!s.universalStateDirty&&Object.keys(s.universalStateDraft).length===0,
                    "Original clears all Universal overrides"))return;
                console.info("MACHINE_UNIVERSAL_NATIVE_PASS actual_components=6 pointer_families=6 trash_local_only=1 editable_width=1 reset=1 scroll=1 isolated=1 states=3 planes=4 family_isolation=1 archive_block=1 original_reset=1");
                Qt.quit();return;
            }
        }
    }
}
