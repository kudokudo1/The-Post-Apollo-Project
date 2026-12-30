import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial
ShellRoot {
    id:h
    readonly property bool reopening:Quickshell.env("PA_TYPOGRAPHY_MODE")==="reopen"
    readonly property string title:"Fixture Typography"
    readonly property string presetId:"fixture-typography"
    property int step:0
    property int ticks:0
    TestEvent{id:pointer}
    Spatial.WidgetGeometryStore{id:store}
    Spatial.SpatialWidgetRegistry{id:registry}
    Spatial.SpatialRequestRouter{id:router;registry:registry}
    CreationStationW {
        id:creation;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router
        Spatial.SpatialWidgetRegistration{registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION"}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;
        for(const child of item.children||[]){const r=find(child,name);if(r)return r;}return null;}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,label){if(!ok){console.error("TYPOGRAPHY_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function name(pane,v){const field=find(pane,"creationStationTypographyName");if(!click(field))return false;field.text=v;field.textEdited();return pane.title===v;}
    Timer {
        interval:260;running:true;repeat:true
        onTriggered:{
            if(++h.ticks>100){h.check(false,"timeout "+h.step);return;}
            if(!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;creation.requestSizeTick(100);h.step++;return;}
            const s=h.find(creation.contentItem,"creationStationWidgetFrame"),owner=s?.archiveOwner;
            if(!s||!owner||owner.busy||s.catalogReadState!=="ready")return;
            const f=s.fontDraftLoader.item,t=s.typographySessionLoader.item;
            const cat=h.find(s,"creationStationFontCatalog"),pane=h.find(s,"creationStationTypographyCatalog");
            const rows=owner.snapshot.assets?.["authoring-typography"]??[];
            switch(h.step){
            case 1:
                if(h.check(h.click(h.find(s,h.reopening?"creationStationMode_saved":"creationStationMode_textures")),"Library / Magick pointer"))h.step++;return;
            case 2:
                if(h.check(h.click(h.find(s,h.reopening?"creationStationLibraryMode_archive":"creationStationMagickMode_fonts")),"Archive / Fonts pointer"))h.step++;return;
            case 3:
                if(h.reopening){if(h.check(h.click(h.find(s,"creationStationArchiveKind_typography")),"Library Typography pointer"))h.step++;return;}
                if(!cat)return;
                if(!h.reopening){
                    f.setNumber("size",23);f.setNumber("glow",147);f.toggleStyle("bold");
                    f.fixedInk={plain:"#4231CC",styled:"#1322FF"};f.setColor("preset-ink");
                    f.fixedGlow="#FF3511";f.setGlowColor("preset-glow");
                    if(!h.check(t.document?.ink.plain==="#4231CC"&&t.dirty,"actual font draft colors"))return;
                }
                if(h.check(h.click(h.find(cat,"creationStationFontSavedTab")),"Saved tab pointer"))h.step++;return;
            case 4:
                if(!pane)return;
                if(h.reopening){
                    if(!h.check(rows.length===1&&rows[0].id===h.presetId&&rows[0].ref.revision===1,"saved entry after restart"))return;
                    if(h.check(h.click(h.find(pane,"creationStationTypographyEntry_"+rows[0].id)),"single saved row pointer"))h.step=7;
                    return;
                }
                if(!h.check(rows.length===0&&h.name(pane,h.title),"human title"))return;
                if(h.check(h.click(h.find(pane,"creationStationTypographySave")),"actual SD Save pointer"))h.step++;
                return;
            case 5:
                if(!h.check(rows.length===1&&t.sourceRef?.revision===1&&!t.dirty,"real immutable receipt"))return;
                console.info("TYPOGRAPHY_NATIVE_SAVE_PASS");Qt.callLater(()=>Qt.exit(0));return;
            case 7:
                if(!cat)return;
                if(!h.check(s.selectedModeId==="textures"&&s.selectedMagickModeId==="fonts"&&t.sourceRef?.id===h.presetId&&!t.dirty&&f.size===23&&f.glow===147&&f.bold
                    &&String(f.plainColor).toUpperCase()==="#4231CC"
                    &&String(f.effectsColor).toUpperCase()==="#1322FF"
                    &&String(f.chosenGlowColor).toUpperCase()==="#FF3511","exact loaded font and halo values"))return;
                if(h.check(h.click(h.find(cat,"creationStationFontSavedTab")),"loaded preview returns to Fonts, Saved tab"))h.step=11;return;
            case 11:
                if(!pane)return;f.setNumber("size",30);
                if(h.check(t.dirty&&h.click(h.find(pane,"creationStationTypographySave")),"same-title revise pointer"))h.step=8;return;
            case 8:
                if(!h.check(rows.length===1&&t.sourceRef?.revision===2&&!t.dirty,"stable existing catalog entry"))return;
                if(!h.check(h.name(pane,"Fixture Typography Copy"),"new name Save As"))return;
                if(h.check(h.click(h.find(pane,"creationStationTypographySave")),"actual Save As pointer"))h.step++;
                return;
            case 9:
                if(!h.check(rows.length===2&&t.sourceRef?.id!==h.presetId&&t.sourceRef?.revision===1&&!t.dirty,"new independent id"))return;
                f.importedActive=true;
                if(!h.check(!t.document&&!h.find(pane,"creationStationTypographySave").available,"imported font is not durable"))return;
                f.importedActive=false;
                creation.requestSizeTick(0);h.step++;return;
            case 10: {
                const list=h.find(pane,"creationStationTypographyList");
                if(!h.check(list&&list.height>=24&&list.width>0&&h.find(pane,"creationStationTypographyLoad").width>20,"compact saved controls reachable"))return;
                console.info("TYPOGRAPHY_NATIVE_REOPEN_PASS");Qt.callLater(()=>Qt.exit(0));return;
            }
            }
        }
    }
}
