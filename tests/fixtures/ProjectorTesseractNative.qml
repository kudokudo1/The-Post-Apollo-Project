import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id: h
    readonly property bool restore: Quickshell.env("PA_TESS_FIXTURE") === "restore"
    property int phase: 0
    property int ticks: 0
    property int dragAttempts: 0
    property var savedBefore: null
    TestEvent { id: pointer }
    TestCase { id: mouse; when: false }
    Spatial.WidgetGeometryStore { id: store }
    Spatial.SpatialWidgetRegistry { id: registry }
    Spatial.SpatialRequestRouter { id: router; registry: registry }
    ProjectorW {
        id: proj
        screen: Quickshell.screens[0]
        geometryStore: store
        spatialRouter: router
        widgetRegistry: registry
        Spatial.SpatialWidgetRegistration {
            registry: registry
            owner: proj
            widgetId: "projector"
            displayName: "PROJECTOR"
        }
    }
    Component.onCompleted: {
        if (!h.restore) {
            // A legacy record, never opened on the real desktop.
            store.acceptLoaded(JSON.stringify({version:2, records:{prism: {
                level:"expanded", position:{output: "HEADLESS-1", x: 120, y: 210},
                positionLocked:true, dimensionLocked:true, keepOpen:false, startupReopen:false
            }}}));
        }
    }
    function find(item, name, predicate) {
        if (!item) return null;
        if (item.objectName === name && (!predicate || predicate(item))) return item;
        for (const child of (item.children || [])) {
            const result = find(child, name, predicate);
            if (result) return result;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) { console.error("PROJECTOR_TESS_FAIL " + label); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    function dragTick(slider, tick) {
        const thumb = h.find(slider, "selectorHardwareThumb");
        if (!h.check(thumb && thumb.width && slider.handleTravel() > 0, "slider pointer target")) return;
        const p = thumb.mapToItem(slider, thumb.width / 2, thumb.height / 2);
        const y = p.y + slider.handleYForValue(tick) - slider.handleYForValue(slider.currentValue);
        mouse.mousePress(slider, p.x, p.y);
        mouse.mouseMove(slider, p.x, y, 20, Qt.LeftButton);
        mouse.mouseRelease(slider, p.x, y);
    }
    Timer {
        interval: 420
        running: true
        repeat: true
        onTriggered: {
            if (++h.ticks > 60) { h.check(false, "timeout: " + h.phase); return; }
            if (!proj.geometryRecovered) return;
            if (h.restore) {
                if (!h.check(proj.sizeTick === 100 && proj.chassisLevel === "large"
                             && proj.positionLocked && proj.dimensionLocked && !proj.menuOpen
                             && proj.requestedPosition.x === 160 && proj.requestedPosition.y === 240,
                             "fresh owner restored strict legacy pose, locks, and no reopen")) return;
                console.info("PROJECTOR_TESS_RESTORE legacy/160,240/locks");
                Qt.callLater(() => Qt.exit(0));
                return;
            }
            if (h.phase === 0) {
                if (!h.check(proj.sizeTick === 33 && proj.frameWidth === 560 && proj.frameHeight === 1020
                             && proj.positionLocked && proj.dimensionLocked && proj.requestedPosition.x === 120,
                             "legacy first recovered expanded and both locks")) return;
                h.savedBefore = JSON.stringify(store.document);
                proj.menuOpen = true;
                h.phase++;
                return;
            }
            const frame = h.find(proj.contentItem, "projectorWidgetFrame");
            const chrome = h.find(frame, "managedWidgetChrome");
            const cube = h.find(chrome, "managedHeaderCube");
            if (!cube || !cube.visible || !cube.width) return;
            switch (h.phase++) {
            case 1:
                if (!h.check(pointer.mouseClick(cube, cube.width / 2, cube.height / 2,
                            Qt.MiddleButton, Qt.NoModifier, 0), "actual cube opens menu")) return;
                break;
            case 2: {
                const slider = h.find(chrome, "tesseractSizeSlider", item => item.maximumValue === 100);
                if (!h.check(proj.tesseractOpen && slider && !slider.enabledSlider
                            && !proj.submitSpatial("size_tick", {tick:48})
                            && !proj.submitSpatial("size_tick", {tick:48, output:"HEADLESS-1"})
                            && proj.setGeometryLocks(true, false),
                            "original dimension lock and strict request")) return;
                break;
            }
            case 3: {
                const slider = h.find(chrome, "tesseractSizeSlider", item => item.maximumValue === 100);
                if (!h.check(slider.enabledSlider && frame.tesseractResizeStops.length === 4,
                            "pointer " + [!!slider, slider?.enabledSlider, slider?.maximumValue, frame.tesseractResizeStops.length, proj.sizeTick, proj.dimensionLocked, proj.tesseractOpen, frame.managedManagementOwnerActive])) return;
                h.dragTick(slider, 48);
                break;
            }
            case 4: {
                if (proj.sizeTick === 33 && ++h.dragAttempts < 4) { h.phase = 3; return; }
                if (!h.check(proj.sizeTick >= 46 && proj.sizeTick <= 50
                             && frame.width > 560 && frame.height > 1020
                             && proj.requestedPosition.x === 120 && proj.requestedPosition.y === 210
                             && proj.positionLocked && !proj.geometrySaveAvailable
                             && !proj.saveGeometry(false) && JSON.stringify(store.document) === h.savedBefore
                             && proj.geometryStorageReadout.includes("SESSION ONLY"),
                             "custom frame without rewriting saved pose " + [proj.sizeTick, frame.width, frame.height])) return;
                console.info("PROJECTOR_TESS_DRAG " + [proj.sizeTick, frame.width, frame.height]);
                chrome.stepSize(1);
                break;
            }
            case 5:
                if (!h.check(proj.sizeTick === 67 && !proj.geometrySaveAvailable
                             && proj.setGeometryLocks(false, false) && frame.dismissMenus(), "Tall is session-only and menu closes")) return;
                break;
            case 6: {
                const title = h.find(chrome, "prismPositionDrag");
                const capture = proj.positionDragSnapshot();
                if (!h.check(title && title.enabled && capture && capture.width === proj.implicitWidth
                             && capture.height === proj.implicitHeight && proj.positionDragStillCurrent(capture),
                             "actual position drag captures custom footprint")) return;
                chrome.stepSize(1);
                if (!h.check(proj.sizeTick === 100 && !proj.positionDragStillCurrent(capture),
                             "changing footprint invalidates old drag snapshot")) return;
                break;
            }
            case 7: {
                const title = h.find(chrome,"prismPositionDrag");
                if (!h.check(proj.sizeTick === 100 && proj.frameWidth === 760 && proj.frameHeight === 1345
                             && title && title.width > 75, "legacy size and draggable title")) return;
                mouse.mousePress(title, 25, title.height / 2);
                mouse.mouseMove(title, 65, title.height / 2 + 30, 20, Qt.LeftButton);
                mouse.mouseRelease(title, 65, title.height / 2 + 30);
                break;
            }
            case 8:
                if (!h.check(proj.requestedPosition.x === 160 && proj.requestedPosition.y === 240
                             && JSON.stringify(store.document) === h.savedBefore,
                             "actual title pointer drag only updates session pose " + JSON.stringify(proj.requestedPosition))) return;
                pointer.mouseClick(cube, cube.width / 2, cube.height / 2,
                                  Qt.MiddleButton, Qt.NoModifier, 0);
                break;
            case 9:
                if (!h.check(proj.tesseractOpen && proj.setGeometryLocks(true, true)
                            && proj.geometrySaveAvailable && proj.saveGeometry(false),
                            "original explicit legacy geometry save")) return;
                break;
            case 10:
                if (store.storageState === "saving") { h.phase--; return; }
                const saved = store.recordForOutput("prism", "HEADLESS-1");
                if (!h.check(store.storageState === "ready" && saved?.level === "large"
                             && saved?.positionLocked && saved?.dimensionLocked
                             && saved?.position.x === 160 && proj.geometryMatchesSaved,
                             "canonical save completes with old fields")) return;
                console.info("PROJECTOR_TESS_SAVE " + JSON.stringify(saved));
                Qt.callLater(() => Qt.exit(0));
                break;
            }
        }
    }
}
