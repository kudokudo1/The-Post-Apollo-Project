// Stage at checkout root and run only with isolated HOME/D-Bus/Wayland,
// readonly source, private network/devices and gio/python replaced by no-ops.
import QtQuick
import QtTest
import Quickshell
import "modules" as Dock

ShellRoot {
    id: witness
    TestCase { id: input; when: false }
    QtObject {
        id: syntheticCamera
        property int attemptedActions: 0
        property string activeView: "cleanup"
        property bool cleanupQueueOpen: true
        property string cleanupTechnique: "batch"
        property bool hostedCleanupActive: false  // Never grant review authority.
        property bool busy: false
        property var batchPaths: Array.from({length:36}, (_,i)=>"/synthetic/records/display-only-" + i)
        property string batchReceipt: ""
        property string cleanupSearchQuery: ""
        property string cleanupCustomFolder: ""
        property string cleanupLoadedFolder: ""
        property string cleanupMediaFilter: "all"
        property int cleanupQueueRevision: 1
        property var galleryFiles: []
        property int galleryTotal: 0
        property bool galleryHasMore: false
        property string galleryRequestedView: ""
        property string galleryRequestedFolder: ""
        property string selectedPath: ""
        property var selectedRecord: null
        property bool nativeRegionSelecting: false
        property bool zoomWebBusy: false
        property int swipeIndex: 0
        property var swipeHistory: []
        property var trashPreview: null
        property var huntTargets: []
        property var huntHistory: []
        property color huntMediaTint: "transparent"
        property bool huntAutoPending: false
        property bool huntAutoRounds: false
        property bool huntHitFlash: false
        property bool huntPaused: true
        property bool huntRoundComplete: false
        property bool huntPauseMenuOpen: false
        property bool huntScoped: false
        property bool huntSettingsOpen: false
        property bool huntMouseActive: false
        property bool huntKeepProtected: false
        property var huntShotEffect: null
        property real huntMouseX: 0
        property real huntMouseY: 0
        property real huntScopeScale: 1
        property real huntScopeSwayX: 0
        property real huntScopeSwayY: 0
        property real huntRoundSpeed: 0
        property real huntSecondsLeft: 0
        property int huntMouseMovingTicks: 0
        property int huntScore: 0
        property int huntRound: 0
        property int huntHits: 0
        property int huntMisses: 0
        property int huntTargetDepth: 0
        property int huntShotSerial: 0
        property int huntTargetsEvery: 0
        property int huntTargetsPerTier: 0
        property int huntSpawnCount: 0
        property int huntSpeedEvery: 0
        property int huntSpeedGainPercent: 0
        property string huntLastEvent: ""
        property string huntMediaLabel: ""
        function fileUrl() { return ""; } // never expose even a synthetic path to the loader
        function huntTargetColor() { return "transparent"; }
        function reviewQueuedCameraTrash() { ++attemptedActions; return false; }
        function reviewDesktopCameraTrash() { ++attemptedActions; return false; }
        function loadGallery() { ++attemptedActions; return false; }
        function scheduleCleanupSearch() { ++attemptedActions; return false; }
        function batchRemovePath() { ++attemptedActions; return false; }
        function openCleanupFromTrash() { ++attemptedActions; return false; }
        function suspendHostedCleanup() {} // fixture shutdown only
    }
    Dock.Trash {
        id: panel
        screen: Quickshell.screens[0]
        menuOpen: Quickshell.env("TRASH_TESSERACT_ISOLATED") === "1"
        activeMode: "cleanup"
        cameraCleanupController: syntheticCamera
    }
    property int phase: 0
    property int attempts: 0
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const hit = find(child, name);
            if (hit) return hit;
        }
        return null;
    }
    function check(ok, message) {
        if (!ok) { console.error("TRASH_TESSERACT_FAIL", phase, message); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    function geometry(w,h) {
        return panel.frameWidth === Math.max(320,Math.min(w,panel.screen.width - 55))
            && panel.frameHeight === Math.max(330,Math.min(h,panel.screen.height - 165))
            && panel.margins.left === 10 && panel.margins.bottom === 10;
    }
    function actionInsideViewport(action, outer) {
        const pos = action.mapToItem(outer, 0, action.height);
        return pos.y <= outer.height + 1;
    }
    Timer {
        interval: 180; repeat: true; running: true
        onTriggered: {
            if (++witness.attempts > 85) { witness.check(false, "deadline"); return; }
            const cube = witness.find(panel.contentItem,"managedHeaderCube");
            const menu = witness.find(panel.contentItem,"tesseractMenu");
            const slider = witness.find(menu,"tesseractSizeSlider");
            const outer = witness.find(panel.contentItem,"trashCleanupPageViewport");
            const cleanup = panel.cleanupContentView;
            const list = witness.find(cleanup,"cameraCleanupQueuedList");
            const action = witness.find(cleanup,"cameraCleanupQueueTrashReviewDeck");
            if (!cube || (witness.phase > 0 && !menu) || !outer || !cleanup || !list || !action
                    || panel.width !== panel.implicitWidth || panel.height !== panel.implicitHeight) return;
            if (!witness.check(syntheticCamera.attemptedActions === 0 && !panel.busy && !panel.burnWarning
                    && !action.ownerApproved && panel.activeMode === "cleanup",
                    "no provider call, review, burn or mode mutation during geometry changes")) return;
            switch(witness.phase) {
            case 0:
                if (!witness.check(!menu, "Tesseract is unconstructed before first use")) return;
                if (!witness.check(witness.geometry(420,450) && panel.chassisSize === "compact"
                        && panel.cleanupQueueFocused && cleanup.compactHosted && cleanup.queueFocused
                        && witness.actionInsideViewport(action, outer), "legacy Compact queue and anchor")) return;
                input.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,20);
                break;
            case 1:
                if (!slider?.visible || !menu.open || !menu.dimensionEnabled) return;
                if (!witness.check(slider.maximumValue === 100
                        && menu.ownerResizeStops.map(n=>n.tick).join(",")==="0,33,67,100",
                        "shared full progress and all four old notches")) return;
                slider.valueRequested(32);
                break;
            case 2:
                if (!witness.check(panel.chassisSize === "compact" && cleanup.width > 450
                        && cleanup.compactHosted && cleanup.queueFocused,
                        "intermediate before 33 preserves Compact chrome past physical breakpoint")) return;
                panel.requestChassisSize("medium");
                break;
            case 3:
                if (!witness.check(witness.geometry(620,570) && panel.chassisSize === "medium"
                        && !cleanup.compactHosted && cleanup.queueFocused,
                        "legacy Medium switches only its original chrome category")) return;
                panel.requestSizeTick(66);
                if (menu.open)
                    input.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,20);
                break;
            case 4:
                if (!witness.check(panel.chassisSize === "medium" && cleanup.width > 640
                        && panel.cleanupQueueFocused && cleanup.queueFocused
                        && outer.contentHeight === outer.height && list.contentHeight > list.height
                        && witness.actionInsideViewport(action,outer),
                        "before Large, only inner queue can scroll and action is pinned")) return;
                input.mouseWheel(list,list.width/2,list.height/2,0,-120);
                break;
            case 5:
                if (!witness.check(outer.contentY === 0 && list.contentY > 0,
                        "wheel moves real inner list; outer page remains pinned")) return;
                panel.requestChassisSize("large");
                break;
            case 6:
                if (!witness.check(witness.geometry(900,730) && panel.chassisSize === "large"
                        && !panel.cleanupQueueFocused && !cleanup.queueFocused
                        && outer.contentHeight === Math.max(525, outer.height),
                        "exact Large transitions to original page/queue layout")) return;
                panel.requestSizeTick(99);
                break;
            case 7:
                if (!witness.check(panel.chassisSize === "large", "99 never claims fullscreen tray")) return;
                panel.requestChassisSize("full");
                break;
            case 8:
                if (!witness.check(panel.chassisSize === "full"
                        && witness.geometry(panel.screen.width - 55,panel.screen.height - 165)
                        && syntheticCamera.attemptedActions === 0,
                        "exact Full retains legacy tray marker with no operations")) return;
                panel.menuOpen=false;
                if (!witness.check(!panel.requestSizeTick(0) && panel.sizeTick === 100,
                        "closed panel refuses resize without initiating a review")) return;
                console.warn("TRASH_TESSERACT_NATIVE_PASS", panel.screen.width, panel.screen.height);
                Qt.callLater(() => Qt.quit());
                break;
            }
            ++witness.phase;
        }
    }
}
