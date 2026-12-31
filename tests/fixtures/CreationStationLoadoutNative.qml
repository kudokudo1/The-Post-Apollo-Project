import QtQuick
import QtTest
import Quickshell
import "widgets"
import "modules"
import "components"
import "services/tesseract" as Spatial

ShellRoot {
    id:h
    readonly property bool reopen:Quickshell.env("PA_LOADOUT_MODE")==="reopen"
    property int step:0
    property int ticks:0
    property string changedBlue:""
    TestEvent{id:pointer}
    Spatial.WidgetGeometryStore{id:store}
    Spatial.SpatialWidgetRegistry{id:registry}
    Spatial.SpatialRequestRouter{id:router;registry:registry}
    Window {
        id:sample
        visible:true;width:220;height:140
        property bool menuOpen:true
        WindowPanelFrame {
            anchors.fill:parent;managed:true;widgetName:"PRIVATE FIXTURE HEADING"
            fillColor:"#123456";borderColor:"#654321";borderWidth:3
            managedHeaderPlasticMaterial:({base:"#112233",edge:"#223344",highlight:"#334455",recess:"#001122"})
        }
        Spatial.SpatialWidgetRegistration{registry:registry;owner:sample;widgetId:"loadout-fixture";displayName:"LOADOUT FIXTURE"}
    }
    Window {
        visible:true;width:260;height:80
        ProjectorDock{id:projector;Component.onCompleted:buttonItem.idleBorderColor="#A1B2C3"}
        CreationStationDock{id:creationDock;x:80}
        MusicCreationStationDock{id:musicDock;x:160}
    }
    CreationStationW {
        id:creation
        screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router;frameColor:"#234567"
        loadoutRegistry:registry
        loadoutModules:[{id:"projector",owner:projector},{id:"creation-station",owner:creationDock},{id:"music-creation-station",owner:musicDock}]
        Spatial.SpatialWidgetRegistration{registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION"}
    }
    function find(item,name){
        if(!item)return null;if(item.objectName===name)return item;
        for(const c of item.children||[]){const result=find(c,name);if(result)return result;}return null;
    }
    function check(ok,label){if(!ok){console.error("LOADOUT_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function witness(doc){
        const sample=doc?.widgets.find(w=>w.id==="loadout-fixture")?.frames[0];
        const cs=doc?.widgets.find(w=>w.id==="creation-station")?.frames[0];
        const mod=doc?.modules.find(m=>m.id==="projector")?.recipe;
        return sample?.fill.color==="#123456"&&sample.border.color==="#654321"&&sample.border.width===3
            &&sample.material.base==="#112233"&&sample.heading.font.pixelSize===16&&sample.heading.font.resolvedFamily.length>0
            &&cs?.optical.borderColor==="#234567"&&mod?.paint[0].border==="#A1B2C3"
            &&!JSON.stringify(doc).includes("PRIVATE FIXTURE HEADING")&&doc.omissions.length===8;
    }
    Timer {
        interval:230;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>125){h.check(false,"timeout "+h.step);return;}
            if(!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;creation.requestSizeTick(100);h.step++;return;}
            const surface=h.find(creation.contentItem,"creationStationWidgetFrame"),owner=surface?.archiveOwner;
            if(!surface||!owner||owner.busy||surface.catalogReadState==="loading")return;
            switch(h.step){
            case 1:
                if(!h.check(h.click(h.find(surface,"creationStationMode_saved")),"Library"))return;h.step++;return;
            case 2:
                if(!h.check(h.click(h.find(surface,"creationStationLibraryMode_archive")),"Archive"))return;h.step++;return;
            case 3:
                if(!h.check(h.click(h.find(surface,"creationStationArchiveKind_loadouts")),"Loadouts type"))return;h.step++;return;
            case 4:{
                const pane=h.find(surface,"creationStationLoadoutPane");if(!pane)return;
                if(h.reopen){
                    if(!h.check(owner.snapshot.loadouts.length===1&&owner.snapshot.loadouts[0].ref.revision===1&&!pane.opened,"fresh catalog"))return;
                    if(!h.check(h.click(h.find(pane,"creationStationLoadoutEntry_live-look"))&&h.click(h.find(pane,"creationStationLoadoutOpen")),"actual Inspect"))return;
                }else{
                    if(!h.check(owner.snapshot.userStatus==="empty"&&owner.snapshot.loadouts.length===0&&!pane.opened,"no implicit capture"))return;
                    const field=h.find(pane,"creationStationLoadoutName");
                    if(!h.check(h.click(field),"name field"))return;
                    field.text="Live Look";field.textEdited();
                    if(!h.check(h.click(h.find(pane,"creationStationLoadoutSave")),"explicit capture Save"))return;
                }
                h.step++;return;
            }
            case 5:{
                const pane=h.find(surface,"creationStationLoadoutPane");
                if(!h.check(pane.opened&&h.witness(pane.opened.document)&&owner.snapshot.loadouts[0].activeEligible===false,
                    "exact mounted live overrides "+owner.notice))return;
                if(!h.reopen){console.info("LOADOUT_NATIVE_SAVE_PASS");Qt.quit();return;}
                console.info("LOADOUT_NATIVE_REOPEN_PASS");
                if(!h.check(h.click(h.find(pane,"creationStationLoadoutConsumers")),"actual consumer selector"))return;
                h.step=9;return;
            }
            case 9:{
                const consumer=h.find(surface,"creationStationConsumerPreviewPane");if(!consumer)return;
                if(!h.check(h.click(h.find(consumer,"creationStationConsumerPreview")),"explicit native consumer preview"))return;
                h.step=10;return;
            }
            case 10:{
                const pane=h.find(surface,"creationStationLoadoutPane");
                const consumer=h.find(pane,"creationStationConsumerPreviewPane");
                if(!h.check(consumer?.receiptCurrent&&consumer.receipt.targetFamily==="lunar-landing"
                        &&consumer.receipt.sourceRef.sha256===pane.opened.ref.sha256
                        &&consumer.receipt.canApply===false&&consumer.receipt.activeEligible===false
                        &&JSON.parse(consumer.artifact.text).palette.blue===pane.opened.document.palette.blue
                        &&owner.snapshot.loadouts[0].ref.revision===1,
                        "actual archive Process consumer receipt "+owner.notice))return;
                if(!h.check(h.click(h.find(consumer,"creationStationConsumerCopyArtifact"))&&consumer.notice.includes("COPIED"),
                    "explicit native artifact export"))return;
                console.info("LOADOUT_NATIVE_CONSUMER_PASS");
                const back=h.find(pane,"creationStationLoadoutConsumers"),glyph=h.find(back,"backDaggerGlyph");
                if(!h.check(glyph?.rotation===90&&back.contentGlowSource===h.find(back,"backDaggerArtwork")&&h.click(back)&&!pane.consumerOpen,"actual canonical Back returns from consumer review"))return;
                if(!h.check(h.click(h.find(pane,"creationStationLoadoutEdit")),"explicit Edit"))return;
                h.step=6;return;
            }
            case 6:{
                if(!surface.loadoutActive||surface.selectedModeId!=="palette")return;
                // The Palette owner is a QtObject in a lifetime Loader, not
                // a visual child. Use the same actual owner as the editor.
                const palette=surface.paletteDraftLoader.item;
                if(!h.check(!!palette,"loaded Palette owner"))return;
                if(!h.check(palette.loadoutBound,"exact saved source binding"))return;
                if(!h.check(!surface.loadoutDirty,"loaded draft is clean"))return;
                if(!h.check(Object.keys(surface.loadoutEntry.document.palette).every(k=>palette.document.palette[k]===surface.loadoutEntry.document.palette[k]),
                    "exact source palette values"))return;
                if(!h.check(h.click(h.find(surface,"creationStationSwatch_blue"))&&palette.editHsv(.11,.9,.8),"actual editor palette edit"))return;
                h.changedBlue=palette.document.palette.blue;
                if(!h.check(surface.loadoutDirty&&h.click(h.find(surface,"creationStationMode_saved")),"dirty draft Library"))return;
                h.step++;return;
            }
            case 7:{
                const pane=h.find(surface,"creationStationLoadoutPane");if(!pane)return;
                if(!h.check(h.click(h.find(pane,"creationStationLoadoutSave")),"Save edited Loadout"))return;
                h.step++;return;
            }
            case 8:{
                if(!h.check(owner.snapshot.loadouts[0].ref.revision===2&&surface.loadoutEntry.document.version===2
                    &&surface.loadoutEntry.document.derivedFrom.revision===1&&surface.loadoutEntry.document.palette.blue===h.changedBlue
                    &&!surface.loadoutDirty&&surface.loadoutEntry.document.widgets.find(w=>w.id==="loadout-fixture").frames[0].border.color==="#654321",
                    "exact derived palette edit "+owner.notice))return;
                console.info("LOADOUT_NATIVE_EDIT_PASS");Qt.quit();return;
            }
            }
        }
    }
}
