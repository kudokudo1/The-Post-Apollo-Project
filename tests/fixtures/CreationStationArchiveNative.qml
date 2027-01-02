import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

// Actual CreationStationW and its real Quickshell Process reader/writer.
// Test runner provides an isolated new XDG data root, never operator data.
ShellRoot {
    id: h
    readonly property bool reopening: Quickshell.env("PA_CREATION_ARCHIVE_TEST")==="reopen"
    readonly property string title: "Original Post Apollo"
    readonly property string expectedId: "original-post-apollo-2"
    property int phase: 0
    property int ticks: 0
    TestEvent { id: pointer }
    Spatial.WidgetGeometryStore { id: store }
    Spatial.SpatialWidgetRegistry { id: registry }
    Spatial.SpatialRequestRouter { id: router; registry: registry }
    CreationStationW {
        id: creation
        screen: Quickshell.screens[0]
        geometryStore: store
        spatialRouter: router
        Spatial.SpatialWidgetRegistration {
            registry: registry; owner: creation; widgetId:"creation-station"; displayName:"CREATION STATION"
        }
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children || []) {
            const hit=find(child,name); if(hit) return hit;
        }
        return null;
    }
    function require(ok,label) {
        if(!ok) { console.error("CREATION_ARCHIVE_FAIL",label); Qt.callLater(()=>Qt.exit(1)); }
        return ok;
    }
    function click(item) {
        return !!item && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    Timer {
        interval: 250; repeat: true; running: true
        onTriggered: {
            if (++h.ticks>100) { h.require(false,"timeout phase "+h.phase); return; }
            if (!creation.geometryRecovered || !creation.screen) return;
            if(h.phase===0) { creation.menuOpen=true;h.phase=1;return; }
            const surface=h.find(creation.contentItem,"creationStationWidgetFrame");
            if(!surface) return;
            const reader=surface.archiveOwner;
            if(!reader || reader.busy || surface.catalogReadState==="loading")return;
            const draft=surface.paletteDraftLoader.item;
            switch(h.phase) {
            case 1:{
                if(!h.require(surface.catalogReadState==="ready" && reader.snapshot?.ok===true,
                    "actual archive Process read "+reader.notice))return;
                if(h.reopening) {
                    const row=reader.snapshot.user.find(entry=>entry.id===h.expectedId);
                    if(!h.require(row?.name===h.title && row.ref.revision===1 && row.ref.domain==="colors",
                        "fresh Process exact title/revision"))return;
                } else {
                    if(!h.require(reader.snapshot.userStatus==="empty" && reader.snapshot.archiveReason==="BOOTSTRAP_PENDING" && reader.snapshot.user.length===0
                        && draft.sourceKind==="original" && !draft.draftDirty,
                        "empty read with unchanged Original draft"))return;
                }
                if(!h.require(h.click(h.find(surface,"creationStationMode_saved")),"Library pointer"))return;
                h.phase=2;break;
            }
            case 2:
                if(!h.require(h.click(h.find(surface,"creationStationLibraryMode_archive")),"Archive pointer"))return;
                h.phase=3;break;
            case 3:{
                const pane=h.find(surface,"creationStationArchivePane");
                if(!pane)return;
                const reload=h.find(pane,"creationStationArchiveRefresh");
                if(!h.require(reload?.repeatLifecycle?.phase==="success" && h.click(reload)
                    && reader.readPhase==="running" && !reader.read(),"actual catalog refresh one-flight"))return;
                h.phase=31;break;
            }
            case 31:{
                const pane=h.find(surface,"creationStationArchivePane");
                const reload=h.find(pane,"creationStationArchiveRefresh");
                if(!h.require(reader.readPhase==="success" && reload?.repeatLifecycle?.phase==="success","actual archive read receipt"))return;
                if(h.reopening) {
                    const row=h.find(surface,"creationStationArchiveEntry_"+h.expectedId);
                    if(!h.require(row?.label===h.title+" // R1","fresh native catalog title"))return;
                    console.info("CREATION_ARCHIVE_REOPEN_PASS");Qt.callLater(()=>Qt.exit(0));return;
                }
                const input=h.find(pane,"creationStationArchiveName");
                if(!h.require(h.click(input),"native name field pointer"))return;
                // Stage exact title text; native Qt keyboard fixture separately
                // exercises mixed-case character events. Save itself is the
                // actual SD-button pointer through real runtime Process.
                input.text=h.title;
                input.textEdited();
                if(!h.require(pane.presetName===h.title,"human title field"))return;
                h.phase=4;break;
            }
            case 4:{
                const button=h.find(surface,"creationStationArchiveSave");
                if(!h.require(button?.available && button.enabled,"unchanged Original Save available"))return;
                if(!h.require(h.click(button),"real SD Save pointer"))return;
                h.phase=5;break;
            }
            case 5:{
                if(reader.busy)return;
                const row=reader.snapshot?.user.find(entry=>entry.id===h.expectedId);
                if(!h.require(row?.name===h.title && row.ref.revision===1 && row.ref.domain==="colors",
                    "actual owner named publication "+reader.notice))return;
                if(!h.require(draft.sourceKind==="user" && draft.sourceName===h.title && !draft.draftDirty,
                    "exact saved draft acknowledged"))return;
                const entry=h.find(surface,"creationStationArchiveEntry_"+h.expectedId);
                if(!h.require(entry?.label===h.title+" // R1","native Archive row"))return;
                console.info("CREATION_ARCHIVE_SAVE_PASS");Qt.callLater(()=>Qt.exit(0));break;
            }
            }
        }
    }
}
