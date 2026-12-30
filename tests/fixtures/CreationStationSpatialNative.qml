import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id: h
    readonly property bool restore: Quickshell.env("PA_CREATION_TEST") === "restore"
    property int phase: 0
    property int ticks: 0
    property var dockBefore: null
    property var projectorBefore: null
    property var dragBefore: null
    property int dragAttempts: 0
    TestEvent { id: pointer }
    TestCase { id: mouse; when:false }
    Spatial.WidgetGeometryStore { id: store }
    Spatial.SpatialWidgetRegistry { id: registry }
    Spatial.SpatialRequestRouter { id: router; registry: registry }
    ProjectorW {
        id: projector
        screen: Quickshell.screens[0]
        geometryStore: store
        spatialRouter: router
        widgetRegistry: registry
        dockCenterX: 166
        Spatial.SpatialWidgetRegistration {
            registry: registry; owner: projector; widgetId:"projector"; displayName:"PROJECTOR"
        }
    }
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
            const match=find(child,name);
            if (match) return match;
        }
        return null;
    }
    function require(ok,label) {
        if (!ok) { console.error("CREATION_SPATIAL_FAIL",label); Qt.callLater(()=>Qt.exit(1)); }
        return ok;
    }
    function pose(owner) {
        return JSON.stringify([owner.positionLeft,owner.positionBottom,owner.implicitWidth,
            owner.implicitHeight,owner.requestedPosition,owner.chassisLevel,owner.sizeTick]);
    }
    function unchanged(owner,snapshot) { return pose(owner)===snapshot; }
    Timer {
        interval: 350; repeat: true; running: true
        onTriggered: {
            if (++h.ticks>75) { h.require(false,"timeout step "+h.phase);return; }
            if (!creation.geometryRecovered || !projector.geometryRecovered || !creation.screen || !projector.screen) return;
            if (h.restore) {
                if (!h.require(creation.chassisLevel==="compact" && creation.sizeTick===0 && creation.implicitWidth===1120 && creation.implicitHeight===400
                    && creation.positionLocked && creation.dimensionLocked
                    && creation.requestedPosition?.x===468 && creation.requestedPosition?.y===85
                    && projector.chassisLevel==="expanded" && projector.requestedPosition?.x===75
                    && projector.requestedPosition?.y===120 && projector.positionLocked && projector.dimensionLocked
                    && !creation.menuOpen && !projector.menuOpen,"fresh independent restored records "+JSON.stringify(store.document))) return;
                console.info("CREATION_SPATIAL_RESTORE_PASS "+JSON.stringify(store.document));
                Qt.callLater(()=>Qt.exit(0)); return;
            }
            if (h.phase===0) {
                if(!h.require(!creation.menuOpen&&creation.chassisLevel==="expanded"&&creation.sizeTick===33
                    &&creation.implicitWidth===1440&&creation.implicitHeight===600
                    &&creation.toggle()&&creation.menuOpen,"fresh default is actual Tesseract Expanded 33"))return;
                projector.menuOpen=true;h.phase=1;return;
            }
            // Close intentionally hides widget chrome, so reopen before
            // the normal visible-cube guard below.
            if(h.phase===50){
                if(!h.require(creation.toggle()&&creation.menuOpen&&creation.sizeTick===0
                    &&creation.implicitWidth===1120&&creation.implicitHeight===400
                    &&h.unchanged(projector,h.projectorBefore),"dock reopen retains explicit Compact"))return;
                h.phase=51;return;
            }
            const cf=h.find(creation.contentItem,"creationStationWidgetFrame");
            const pf=h.find(projector.contentItem,"projectorWidgetFrame");
            const cc=h.find(cf,"managedWidgetChrome");
            const pc=h.find(pf,"managedWidgetChrome");
            const cube=h.find(cc,"managedHeaderCube");
            const pcube=h.find(pc,"managedHeaderCube");
            if (!cf || !pf || !cc || !pc || !cube || !pcube || !cube.visible || !pcube.visible) return;
            switch(h.phase) {
            case 1:{
                if(cf.catalogReadState==="loading") return;
                if (!h.require(cf.catalogReadState==="ready" && cf.catalogSnapshot?.bundled.length===6,
                    "actual readonly catalog process loaded six pinned entries")) return;
                const sourceEntry=h.find(cf,"creationStationCatalogEntry_bundled:dracula-oss");
                if(!sourceEntry) return;
                if(!h.require(pointer.mouseClick(sourceEntry,sourceEntry.width/2,sourceEntry.height/2,Qt.LeftButton,Qt.NoModifier,0),
                    "pinned palette pointer press"))return;
                h.phase=10;break;
            }
            case 10:{
                if(!h.require(cf.paletteDraftLoader.item.selectedCatalogKey==="bundled:dracula-oss"
                    && cf.paletteDraftLoader.item.selectedHex==="#282A36"
                    && cf.paletteDraftLoader.item.selectCatalogEntry("original"),"actual pinned palette pointer load with exact source color"))return;
                if (!h.require(creation.positionLeft===464 && creation.implicitWidth===1440
                    && creation.implicitHeight===600 && creation.chassisLevel==="expanded" && creation.sizeTick===33 && creation.requestedPosition===null &&
                    registry.ownerFor("creation-station")===creation &&
                    registry.ownerFor("projector")===projector,"distinct default dock and registrations")) return;
                h.dockBefore=h.pose(creation);
                if (!h.require(router.request("projector","move",{output:"HEADLESS-1",x:75,y:120}).accepted
                    && router.request("projector","size",{level:"expanded"}).accepted,"projector independently moves and sizes"))return;
                h.phase=2;break;
            }
            case 2:{
                h.projectorBefore=h.pose(projector);
                if (!h.require(h.unchanged(creation,h.dockBefore),"Projector changed but Creation Station followed"))return;
                const title=h.find(cc,"creationStationPositionDrag");
                const capture=creation.positionDragSnapshot();
                if (!h.require(title && title.enabled && title.width>90 && capture,"native Creation Station title drag exists"))return;
                h.dragBefore=capture;
                mouse.mousePress(title,25,title.height/2);
                mouse.mouseMove(title,85,title.height/2,20,Qt.LeftButton);
                mouse.mouseRelease(title,85,title.height/2);
                h.phase=3;break;
            }
            case 3:
                if (!creation.requestedPosition && ++h.dragAttempts<4) { h.phase=2;return; }
                if (!h.require(creation.requestedPosition?.x===h.dragBefore.left+60 &&
                    creation.requestedPosition?.y===h.dragBefore.screenHeight-h.dragBefore.bottom-h.dragBefore.height &&
                    h.unchanged(projector,h.projectorBefore),"actual Creation Station title drag independently changed session pose "+JSON.stringify(creation.requestedPosition)))return;
                if (!h.require(pointer.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,0),"actual Creation Station cube opens Tesseract"))return;
                h.phase=4;break;
            case 4:
                if (!h.require(creation.tesseractOpen && cf.widgetName==="CREATION STATION" &&
                    cf.tesseractResizeParent && cf.positionSupported && cf.lockSupported &&
                    cf.persistenceSupported && cc.stepSize(-1),"Creation Station actual Tesseract independent controls, Compact remains available"))return;
                h.phase=5;break;
            case 5:
                if(!h.require(creation.chassisLevel==="compact"&&creation.sizeTick===0
                    &&creation.implicitWidth===1120&&creation.implicitHeight===400
                    &&creation.requestClose(true)&&!creation.menuOpen,"explicit Compact and close"))return;
                h.phase=50;break;
            case 51:
                if(!creation.tesseractOpen){
                    if(!h.require(pointer.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,0),"reopen Tesseract after independent dock reopen"))return;
                    h.phase=52;break;
                }
                h.phase=52;break;
            case 52:
                if(!h.require(creation.tesseractOpen&&cc.stepSize(1),"actual Tesseract step returns to Expanded 33"))return;
                h.phase=53;break;
            case 53:
                if (!h.require(creation.chassisLevel==="expanded" && creation.implicitWidth===1440 &&
                    creation.implicitHeight===600 && creation.sizeTick===33 && h.unchanged(projector,h.projectorBefore) &&
                    cf.requestPreset(1,0),"Creation Station resized independently then own position preset"))return;
                h.phase=6;break;
            case 6:
                if (!h.require(creation.requestedPosition?.x===468 && creation.requestedPosition?.y===85 &&
                    h.unchanged(projector,h.projectorBefore) && cc.stepSize(-1),"right preset retained; choose explicit Compact before saving"))return;
                h.phase=60;break;
            case 60:
                if(!h.require(creation.sizeTick===0&&creation.implicitWidth===1120&&creation.implicitHeight===400
                    &&creation.setGeometryLocks(true,true) &&
                    !router.request("creation-station","move",{output:"HEADLESS-1",x:1,y:1}).accepted &&
                    !router.request("creation-station","size",{level:"large"}).accepted &&
                    creation.saveGeometry(false),"Creation Station own lock and explicit save"))return;
                console.info("CREATION_SPATIAL_INDEPENDENT "+h.pose(creation)+" PROJECTOR "+h.pose(projector));
                h.phase=7;break;
            case 7:
                if (store.storageState==="saving") return;
                if (!h.require(store.recordForOutput("creation-station","HEADLESS-1")?.level==="compact"
                    && !store.recordForOutput("prism","HEADLESS-1") && h.unchanged(projector,h.projectorBefore)
                    && pointer.mouseClick(pcube,pcube.width/2,pcube.height/2,Qt.MiddleButton,Qt.NoModifier,0),
                    "only Creation Station saved, then open own Projector controls"))return;
                h.phase=8;break;
            case 8:
                if (!h.require(projector.tesseractOpen && projector.setGeometryLocks(true,true) &&
                    projector.saveGeometry(false),"Projector independently saves its own record"))return;
                h.phase=9;break;
            case 9:
                if (store.storageState==="saving") return;
                const c=store.recordForOutput("creation-station","HEADLESS-1");
                const p=store.recordForOutput("prism","HEADLESS-1");
                if (!h.require(c?.position.x===468 && c.position.y===85 && p?.position.x===75 && p.position.y===120 &&
                    c.dimensionLocked && p.dimensionLocked && c.positionLocked && p.positionLocked
                    && creation.geometryMatchesSaved && projector.geometryMatchesSaved,
                    "one V2 writer persisted two independent original owner receipts "+JSON.stringify(store.document))) return;
                console.info("CREATION_SPATIAL_PASS actual_title_pointer=1 actual_tesseract=1 independent_move_resize=1 preset=1 locks=1 records=2");
                Qt.callLater(()=>Qt.exit(0));break;
            }
        }
    }
}
