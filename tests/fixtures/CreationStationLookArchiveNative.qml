import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id:h
    readonly property bool reopen:Quickshell.env("PA_LOOK_ARCHIVE_TEST")==="reopen"
    readonly property string title:"Post Apollo Noir"
    property int step:0
    property int ticks:0
    property var firstReceipt:null
    TestEvent {id:pointer}
    Spatial.WidgetGeometryStore {id:store}
    Spatial.SpatialWidgetRegistry {id:registry}
    Spatial.SpatialRequestRouter {id:router;registry:registry}
    CreationStationW {
        id:creation
        screen:Quickshell.screens[0]
        geometryStore:store;spatialRouter:router
        Spatial.SpatialWidgetRegistration { registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION" }
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const match=find(child,name);if(match)return match;}
        return null;
    }
    function require(ok,label){if(!ok){console.error("LOOK_ARCHIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function same(a,b){return JSON.stringify(a)===JSON.stringify(b);}
    function enterLooks(surface) {
        return click(find(surface,"creationStationLibraryMode_archive"));
    }
    Timer {
        repeat:true;running:true;interval:250
        onTriggered:{
            if(++h.ticks>120){h.require(false,"timeout "+h.step);return;}
            if(!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;h.step=1;return;}
            const s=h.find(creation.contentItem,"creationStationWidgetFrame");
            const reader=s?.archiveOwner;
            if(!s||!reader||reader.busy||s.catalogReadState==="loading")return;
            const p=s.paletteDraftLoader.item,c=s.canvasDraftLoader.item,f=s.fontDraftLoader.item,t=s.textureDraftLoader.item;
            switch(h.step) {
            case 1:
                if(!h.require(reader.snapshot?.ok===true&&h.click(h.find(s,"creationStationMode_saved")),"real Archive owner read"))return;
                if(h.reopen) {
                    if(!h.require(reader.snapshot.looks.length===1&&reader.snapshot.user.length===0,"fresh look, hidden internal palette"))return;
                    const entry=reader.snapshot.looks[0];
                    if(!h.require(entry.name===h.title&&entry.ref.revision===1&&entry.palette.palette.black==="#141414"&&entry.activeEligible===false,
                        "fresh owner exact named color receipt"))return;
                    h.firstReceipt=entry;
                    h.step=8;break;
                }
                if(!h.require(reader.snapshot.userStatus==="empty"&&reader.snapshot.looks.length===0,"isolated empty owner"))return;
                h.step=2;break;
            case 2:
                if(!h.require(h.click(h.find(s,"creationStationLoadOriginalLook"))&&s.lookBaseline,"actual Workshop Original pointer"))return;
                if(!h.require(p.selectRole("black")&&p.editHsv(0,0,.08)&&c.setDimension("width",420)&&c.setDimension("height",240)&&
                    c.setRadius(24)&&t.loadPreset("metal")&&c.applyTexture(t.recipe)&&f.setNumber("size",18)&&
                    f.toggleStyle("bold")&&f.setNumber("glow",70)&&f.setGlowColor("blue")&&!s.lookSaveBlock,
                    "derive real Noir color, shape, texture, typography"))return;
                h.step=8;break;
            case 8:
                if(!h.require(h.enterLooks(s),"Archive pointer"))return;
                h.step=9;break;
            case 9:
                if(!h.require(h.click(h.find(s,"creationStationArchiveKind_looks")),"Widget Looks pointer"))return;
                h.step=10;break;
            case 10:{
                const pane=h.find(s,"creationStationLookArchivePane");
                if(!pane)return;
                if(h.reopen) {
                    if(!h.require(h.click(h.find(pane,"creationStationLookArchiveEntry_"+h.firstReceipt.id))&&
                        h.click(h.find(pane,"creationStationLookArchiveLoad")),"native saved look load pointer"))return;
                    h.step=20;break;
                }
                const input=h.find(pane,"creationStationLookArchiveName");
                if(!h.require(h.click(input),"name field pointer"))return;
                input.text=h.title;input.textEdited();
                if(!h.require(pane.presetName===h.title,"exact friendly look title"))return;
                h.step=11;break;
            }
            case 11:
                if(!h.require(h.find(s,"creationStationLookArchiveSave")?.available&&h.click(h.find(s,"creationStationLookArchiveSave")),"real Save Look pointer"))return;
                h.step=12;break;
            case 12:{
                const entry=reader.snapshot?.looks[0];
                if(!h.require(entry?.name===h.title&&entry.ref.revision===1&&entry.colorRef.domain==="colors"&&
                    entry.palette.palette.black==="#141414"&&s.lookSourceRef?.sha256===entry.ref.sha256&&
                    !p.draftDirty&&reader.snapshot.user.length===0,"atomic owner publication and ack "+reader.notice))return;
                console.info("LOOK_ARCHIVE_SAVE_PASS");Qt.callLater(()=>Qt.exit(0));break;
            }
            case 20:{
                const entry=h.firstReceipt;
                if(!h.require(s.lookSourceRef?.sha256===entry.ref.sha256&&p.document.palette.black==="#141414"&&
                    c.logicalWidth===420&&c.logicalHeight===240&&c.cornerRadius===24&&c.textureEnabled&&
                    h.same(c.appliedTexture,t.recipe)&&f.size===18&&f.bold&&f.glow===70&&f.glowColorRole==="blue"&&
                    !s.lookSaveBlock,"real saved look hydrated all supported editor owners "+s.lookNotice))return;
                if(!h.require(p.selectRole("black")&&p.editHsv(0,0,.13)&&c.setRadius(35),"edit exact loaded look revision"))return;
                h.step=21;break;
            }
            case 21:
                if(!h.require(h.find(s,"creationStationLookArchiveSave")?.available&&h.click(h.find(s,"creationStationLookArchiveSave")),"same-name native revision Save"))return;
                h.step=22;break;
            case 22:{
                const entry=reader.snapshot?.looks[0];
                if(!h.require(entry?.ref.revision===2&&entry.colorRef.revision===2&&entry.palette.palette.black==="#212121"&&
                    entry.document.sections.canvas.radius===35&&!p.draftDirty&&s.lookSourceRef?.sha256===entry.ref.sha256,
                    "new exact immutable revision and color receipt "+reader.notice))return;
                if(!h.require(s.loadOriginalLook()&&p.document.palette.black==="#1B0623"&&c.cornerRadius===0&&
                    !c.textureEnabled&&c.appliedTexture===null&&s.lookSourceRef===null&&f.size===16,
                    "reset original without mutating archived revision"))return;
                if(!h.require(reader.snapshot.looks[0].ref.sha256===entry.ref.sha256,"original reset leaves saved revision intact"))return;
                console.info("LOOK_ARCHIVE_REOPEN_EDIT_RESET_PASS actual_process=1 exact_palette=1 texture_restored=1 font_restored=1 revision=2");
                Qt.callLater(()=>Qt.exit(0));break;
            }
            }
        }
    }
}
