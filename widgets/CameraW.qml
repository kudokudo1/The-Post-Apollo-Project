import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services.social
import qs.services.camera
import "FinanceChassisPolicy.js" as FinanceChassisPolicy
import "CameraHuntMotion.js" as HuntMotion
import "../components"
import "../components/MenuKeyboardFocusPolicy.js" as MenuFocus

// CAMERA M1 // Screenshot shutter + read-only picture gallery + a reversible,
// explicitly confirmed Desktop screenshot cleanup. Separate PanelWindow:
// Social, TV/Media and a native Zoom application may stay open independently.
PanelWindow {
    id: camera

    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    // The Trash++ host, not Camera's top dock, now owns Cleanup visibility.
    property bool hostedCleanupActive: false
    property var hostedCleanupSurface: null
    property bool busy: false
    property string pendingAction: ""
    property var readPhases: ({})
    property bool readResponseStreamed: false
    property bool readResponseExited: false
    property int readResponseCode: -1
    property string readResponseText: ""
    function isReadAction(action) { return ["status","gallery","zoomStatus"].includes(action); }
    function readLifecycle(action) { return {phase:readPhases[action] ?? "idle", progress:-1}; }
    function setReadPhase(action, phase) {
        if (isReadAction(action)) readPhases=Object.assign({},readPhases,{[action]:phase});
    }
    function settleReadResponse() {
        if(!busy || !isReadAction(pendingAction) || !readResponseStreamed || !readResponseExited) return;
        if(readResponseCode===0) consume(readResponseText);
        else consume(JSON.stringify({ok:false,error:"BACKEND_PROCESS_UNAVAILABLE"}));
    }
    property string activeView: "capture"
    property string feedback: "OPEN CAMERA // SELFIE, CAPTURE, GALLERY, ZOOM, MAGICK, OR MACHINE"
    property var statusReport: null
    property var galleryFiles: []
    property int galleryTotal: 0
    property int galleryPageIndex: 0
    property bool galleryHasMore: false
    property bool galleryScanTruncated: false
    property bool galleryShotsOnly: false
    property string pendingCaptureGalleryPath: ""
    property string galleryMediaFilter: "all"
    property string galleryRequestedMediaFilter: "all"
    property bool recording: false
    property string recordingMode: ""
    property string webcamDevice: ""
    property int webcamCountdown:0
    property string webcamMode:"photo"
    property bool webcamShutterSound:false
    property bool webcamGuideLines:false
    property bool webcamRecordAudio:false
    property var cameraTestTransport:null // isolated fixture only
    property var previewTestTransport:null // isolated fixture only
    readonly property var cameraModeEntries: [
        {id:"capture",label:"SELFIE"}, {id:"webcam",label:"CAPTURE"},
        {id:"gallery",label:"GALLERY"}, {id:"zoom",label:"ZOOM"},
        {id:"magick",label:"MAGICK"}, {id:"machine",label:"MACHINE"}
    ]
    property string galleryReturnMode:"capture"
    readonly property bool cameraSettingsOpen:cameraSettings.open
    readonly property bool webcamCountdownArmed:!!webcamPaneLoader.item?.intent
    function openCameraSettings(page="main"){if(!menuOpen||zoomWebVisualHeld)return false;cameraSettings.page=page;cameraSettings.open=true;return true;}
    function closeCameraSettings(){cameraSettings.open=false;}
    onActiveViewChanged:{if(cameraModeEntries.some(entry=>entry.id===activeView&&entry.id!=="gallery"))galleryReturnMode=activeView;if(cameraSettingsOpen)closeCameraSettings();}
    readonly property bool cameraShortcutAvailable:menuOpen&&!nativeRegionSelecting&&!zoomWebVisualHeld&&!MenuFocus.protectedFocus(camera.activeFocusItem)&&!cameraSettingsOpen&&!(webcamPaneLoader.item?.settingsOpen??false)
    readonly property bool webcamShortcutAvailable:cameraShortcutAvailable&&activeView==="webcam"&&!!webcamPaneLoader.item
    function selectCameraView(id){
        if(!menuOpen||(busy&&pendingAction!=="status")||!cameraModeEntries.some(entry=>entry.id===id))return false;
        if(id!=="zoom"){
            zoomNativeOpenQueued=false;zoomInstallChoice="";
            if (camera.activeView === "zoom" && (camera.zoomSurface==="web" || camera.zoomWebBusy || camera.zoomWebVisualHeld || zoomFollowProcess.running))
                camera.hideZoomWeb();
        }
        if(id==="gallery")return loadGallery(false,"gallery");
        if(id==="zoom"){camera.openZoomMode();return true;}
        activeView=id;
        if(id==="webcam"&&!busy)run("status",["status"]);
        return true;
    }
    function openWebcamFromNavigation(){
        if(nativeRegionSelecting||(busy&&pendingAction!=="status"))return false;
        if(menuOpen)return selectCameraView("webcam");
        zoomNativeOpenQueued=false;zoomInstallChoice="";
        if(activeView==="zoom"&&(zoomSurface==="web"||zoomWebBusy||zoomWebVisualHeld||zoomFollowProcess.running))hideZoomWeb();
        activeView="webcam";menuOpen=true;
        if(!busy)run("status",["status"]);
        return true;
    }
    function cycleCameraMode(direction){
        const modes=cameraModeEntries.map(entry=>entry.id);
        return selectCameraView(modes[(Math.max(0,modes.indexOf(activeView))+direction+modes.length)%modes.length]);
    }
    function toggleGallery(){return activeView==="gallery"?selectCameraView(galleryReturnMode):selectCameraView("gallery");}
    function moveGallerySelection(direction){
        if(!filteredFiles.length)return false;
        const i=filteredFiles.findIndex(row=>row.path===selectedPath);
        const next=i<0?(direction>0?0:filteredFiles.length-1):Math.max(0,Math.min(filteredFiles.length-1,i+direction));
        selectImage(filteredFiles[next]);photoList.positionViewAtIndex(next,ListView.Contain);return true;
    }
    readonly property var webcamDevices:statusReport?.videoDevices??[]
    function selectWebcamDevice(device){
        if(webcamDevices.includes(device)){webcamDevice=device;return true}
        return false
    }
    Loader{id:webcamShutter;active:camera.webcamShutterSound&&!camera.cameraTestTransport;sourceComponent:SoundEffect{source:Qt.resolvedUrl("../assets/sounds/interface-press.wav");volume:.35}}
    property string galleryCustomFolder: ""
    property string galleryRequestedQuery: ""
    property string galleryRequestedFolder: ""
    property bool galleryRequestedShotsOnly: false
    property string selectedPath: ""
    property var selectedRecord: null
    property var trashPreview: null
    property var selectedTrashPreview: null
    property string lastTrashReceipt: ""
    // Camera Cleanup modes share ONE queue. One explicit user click on
    // MOVE N TO TRASH invokes validation + recoverable GIO Trash in the
    // backend. Selecting media alone NEVER triggers deletion.
    property string cleanupTechnique: "batch"
    property bool cleanupQueueOpen: false
    // A filter/search rescan preserves marks, but switching the allowed
    // folder invalidates prior marks because backend authorization changes.
    property string cleanupLoadedFolder: ""
    readonly property bool batchMode: activeView === "cleanup"
                                      && cleanupTechnique !== "desktop"
    property string cleanupSearchQuery: ""
    property string cleanupCustomFolder: ""
    property string cleanupMediaFilter: "all"
    property string galleryRequestedView: "gallery"
    property var batchPaths: []
    // U6 // Monotonic, UI-only witness for the shared queue across
    // Batch/Grid/Swipe/Hunt. Every queue mutation replaces the array;
    // no selection gesture ever triggers an actual GIO move.
    property int cleanupQueueRevision: 0
    onBatchPathsChanged: {
        // Saturate rather than wrapping a request token and risking ABA.
        // Once exhausted, the review handler refuses until a fresh session.
        if (cleanupQueueRevision < 2147483647)
            cleanupQueueRevision += 1;
    }
    property var batchPreview: null
    property string batchReviewKey: ""
    property string batchReceipt: ""
    property int swipeIndex: 0
    property var swipeHistory: []
    // Hunt is a presentation over the same queue. A deliberately clicked
    // MOVE N TO TRASH button is the only direct bulk move authority.
    property var huntTargets: []
    property var huntHistory: []
    property var huntSparedPaths: []
    property int huntRound: 0
    property int huntTick: 0
    property int huntSecondsLeft: 25
    property int huntShots: 0
    property int huntHits: 0
    property int huntMisses: 0
    property int huntCombo: 0
    property int huntScore: 0
    property bool huntPaused: true
    property bool huntRoundComplete: false
    property string huntLastEvent: "READY // NEW ROUND"
    // Player choice affects NEW rounds, never existing targets.
    property int huntSpawnCount: 3
    // Hunt M3d progression: baseline +1 target per 5 completed rounds,
    // movement speed +10% per 5 rounds, bounded at 10 and 2.5x.
    property int huntTargetsPerTier: 1
    property int huntTargetsEvery: 5
    property int huntSpeedGainPercent: 10
    property int huntSpeedEvery: 5
    property real huntRoundSpeed: 1.0
    property int huntRoundSpawnCount: 3
    property bool huntAutoRounds: true
    property bool huntAutoPending: false
    property bool huntSettingsOpen: false
    property bool huntPauseMenuOpen: false
    property bool huntScoped: false
    property bool huntHitFlash: false
    // Laser shot VFX is gameplay-only. No filesystem action is bound to it.
    property var huntShotEffect: null
    property int huntShotSerial: 0
    property int huntLaserCycle: 0
    readonly property real huntScopeScale: huntScoped ? 1.85 : 1
    readonly property real huntScopeSwayX: huntScoped ? 2.2 * Math.sin(huntTick * 0.19) : 0
    readonly property real huntScopeSwayY: huntScoped ? 1.8 * Math.cos(huntTick * 0.23) : 0
    property real huntMouseX: 0.5
    property real huntMouseY: 0.5
    property bool huntMouseActive: false
    property int huntMouseMovingTicks: 0
    property real huntMouseVX: 0
    property real huntMouseVY: 0
    property string captureMode: "region"
    // Read Social's active identity and provider alias metadata, not login state.
    readonly property string tomographSocialIdentityStorage: SocialIdentityStore.storageState
    readonly property string tomographSocialAccountStorage: SocialAccountDetailsStore.state
    readonly property var zoomSocialIdentity: SocialIdentityStore.snapshot
    readonly property string zoomIdentityId: String(zoomSocialIdentity.activeId || "")
    readonly property var zoomAccountNames:
        SocialAccountDetailsStore.accountNamesFor(zoomIdentityId, "zoom")
    property string selectedZoomAccountId: ""
    property var zoomClientStatus: null
    property string zoomSurface: "native" // native default, web explicit alternate
    property string zoomInternetState: "NOT_CHECKED"
    property string zoomServiceState: "NOT_CHECKED"
    property string zoomLastChecked: ""
    property bool zoomEnterQueued: false
    property bool zoomNativeOpenQueued: false
    // Camera M4d: X/Instagram-style private browser guest in a measured bay.
    // Only a verified native actor/viewport enables the alpha + input hole.
    property bool zoomWebDocked: false
    // A previously verified guest remains visually presented while Sway
    // repositions it. The input cutout STILL requires zoomWebDocked, and a
    // missing/unverified/failed actor clears this presentation latch.
    property bool zoomWebVisualHeld: false
    property bool zoomWebBusy: false
    property string zoomWebState: "NOT_STARTED"
    // Typed Sway rectangle deltas only; never expose browser titles or logins.
    property var zoomWebRectDelta: null
    property string zoomWebIdentity: "identity-1"
    // Camera's Zoom guest has an independent frame-owned viewport. Do not
    // derive compositor placement from the shared Capture/Gallery page.
    // A single measured rectangle feeds host placement and the input hole.
    // Browser gets near-full-width frame while the header's button row
    // retains its own comfortable inset; no independent Sway coordinates.
    readonly property int zoomWebEdgeInset: 2
    readonly property int zoomBayInset: Math.max(0, Math.round(zoomViewport.x))
    readonly property int zoomBayTop: Math.max(0, Math.round(zoomViewport.y))
    // The previous 4px guest-only bottom clearance was painted BLACK
    // inside Camera's otherwise transparent Zoom frame, visibly making
    // the page end before the lower border. Transfer those same four pixels
    // to Zoom's enclosing frame instead: the guest's measured target size
    // is UNCHANGED, but the outer bottom border follows the guest again.
    // Preserve the 1px standard frame inset, top, controls and Sway safety.
    readonly property int zoomBayBottom: 1
    readonly property int zoomFrameBottomFit: 16
    readonly property int zoomGuestBottomClearance: 0
    // Keep #1505's raised compact controls and common 3px deck spacing.
    // The first 8px rise improved all three sizes; a subsequent native screenshot
    // calls for another 5px. Rise is now 13px total from the #1505 deck.
    // Raise only the browser actor/viewport, retaining its bottom.
    // A short visual underlap is covered by the opaque Camera mode-row matte;
    // the input hole still begins at the real deck bottom, never in buttons.
    readonly property int zoomDeckGap: 3
    readonly property int zoomBrowserRise: 13
    readonly property int zoomControlDeckBottom: Math.max(0, Math.round(
        cameraBodyColumn.y + cameraModes.y + cameraModes.height))
    readonly property int zoomBayWidth: Math.max(0, Math.round(zoomViewport.width))
    readonly property int zoomBayHeight: Math.max(0, Math.round(zoomViewport.height))
    // Sway measured the browser at 92,126 718x514, exactly the old
    // 8px right / 14px up / 16px narrower / 28px shorter adjustment.
    // Those trims, not workspace offset, caused the visible gap.
    // The launcher, live follower and input cutout share this untrimmed
    // viewport rectangle. Host coordinates remain output-relative until
    // converted to absolute Sway coordinates by the existing host.
    readonly property int zoomActorLeft: zoomBayInset
    readonly property int zoomActorTop: zoomBayTop
    readonly property int zoomActorWidth: zoomBayWidth
    readonly property int zoomActorHeight: zoomBayHeight
    // The mode row owns its full button height. No guest overlap into
    // Camera's controls; compact chassis gives the web body room below.
    // The browser can sit behind Camera chrome, but its input cutout must
    // never cut through the row of live Camera mode buttons.
    readonly property int zoomInputTop: Math.max(
        zoomActorTop, zoomControlDeckBottom)
    readonly property int zoomInputHeight: Math.max(
        0, zoomActorHeight - (zoomInputTop - zoomActorTop))
    property bool zoomWebNeedsRealign: false
    property int zoomFollowRevision: 0

    function sendZoomFollowTarget() {
        if (!zoomFollowProcess.running || !menuOpen || activeView !== "zoom" || zoomSurface !== "web")
            return false;
        zoomFollowRevision++;
        zoomFollowProcess.write(JSON.stringify({
            op: "target", revision: zoomFollowRevision,
            output: zoomWebOutput,
            x: Math.round(camera.margins.left + camera.glowGutter + zoomActorLeft),
            y: Math.round(camera.margins.top + camera.frameTopInset + zoomActorTop),
            width: zoomActorWidth, height: zoomActorHeight
        }) + "\n");
        return true;
    }

    function consumeZoomFollow(raw) {
        var reply = null;
        try { reply = JSON.parse(String(raw || "")); } catch (e) {}
        if (!reply || reply.kind !== "zoom-web-follow"
                || !menuOpen || activeView !== "zoom" || zoomSurface !== "web"
                || Number(reply.revision) !== zoomFollowRevision)
            return;
        const aligned = reply.aligned === true && reply.state === "ALIGNED";
        zoomWebDocked = aligned;
        if (aligned) {
            zoomWebVisualHeld = true;
        } else if (reply.state === "MISSING" || reply.state === "UNVERIFIED"
                   || reply.state === "FAILED") {
            // No stale browser should remain exposed on loss of trust.
            zoomWebVisualHeld = false;
        }
        // CHECKING/MISALIGNED during an ordinary resize keep the already
        // authenticated actor visually present, but with input closed.
        zoomWebState = aligned ? "WEB_APP_DOCKED"
                     : "FOLLOWER // " + String(reply.state || "UNVERIFIED");
    }

    function scheduleZoomWebRealign() {
        if (!menuOpen || activeView !== "zoom" || zoomSurface !== "web")
            return;
        // Camera remains the geometry leader, just as Social is before
        // its browser's initial dock. The physical Sway actor follows the
        // latest viewport even when QML geometry did not trigger another
        // one-shot launch.
        zoomWebDocked = false;
        if (zoomFollowProcess.running) {
            // QML emits separate x/y/width/height signals while resizing.
            // Coalesce those before requesting physical Sway movement.
            zoomWebFollowTargetDebounce.restart();
            return;
        }
        if (zoomWebBusy) {
            // Never accept a stale geometry verification after a resize.
            zoomWebNeedsRealign = true;
            return;
        }
        zoomWebRealign.restart();
    }
    readonly property string zoomWebOutput: camera.screen ? String(camera.screen.name || "") : ""
    function zoomWebArgs(action) {
        return ["python3", "-I", "-B", Quickshell.shellPath("scripts/camera/ZoomWebHost.py"),
                action, "--identity", zoomWebIdentity,
                "--output", zoomWebOutput,
                "--x", String(camera.margins.left + camera.glowGutter + zoomActorLeft),
                "--y", String(camera.margins.top + camera.frameTopInset + zoomActorTop),
                "--width", String(zoomActorWidth), "--height", String(zoomActorHeight)];
    }
    function enterZoomWeb() {
        if (!menuOpen || activeView !== "zoom" || zoomSurface !== "web" || zoomWebBusy)
            return false;
        if (zoomFollowProcess.running) {
            zoomWebDocked = false;
            zoomWebFollowTargetDebounce.restart();
            return true;
        }
        // The explicit entry already uses the latest geometry. Cancel a
        // queued pre-entry alignment so it cannot launch a duplicate helper.
        zoomWebRealign.stop();
        zoomWebDocked = false;
        zoomWebVisualHeld = false;
        zoomWebRectDelta = null;
        zoomWebNeedsRealign = false;
        zoomWebBusy = true;
        zoomWebState = "LAUNCHING_WEB_APP";
        zoomWebProcess.exec(zoomWebArgs("enter"));
        return true;
    }
    function hideZoomWeb() {
        zoomWebDocked = false;  // input cutout closes before guest is hidden
        zoomWebVisualHeld = false;
        zoomWebFollowTargetDebounce.stop();
        zoomFollowProcess.running = false;
        zoomWebState = "HIDDEN";
        zoomWebHideProcess.exec(zoomWebArgs("hide"));
    }
    function consumeZoomWeb(raw) {
        zoomWebBusy = false;
        var reply = null;
        try { reply = JSON.parse(String(raw || "")); }
        catch (e) {}
        if (!menuOpen || activeView !== "zoom" || zoomSurface !== "web") {
            hideZoomWeb();
            return;
        }
        if (zoomWebNeedsRealign) {
            // Host checked an older rectangle. Reverify the existing guest
            // without clearing the visual latch during a normal resize.
            zoomWebNeedsRealign = false;
            zoomWebDocked = false;
            zoomWebState = "REALIGNING_WEB_APP";
            zoomWebRealign.restart();
            return;
        }
        const initiallyDocked = !!(reply && reply.ok === true && reply.docked === true);
        zoomWebDocked = false; // follower must verify the current viewport
        zoomWebRectDelta = reply && Array.isArray(reply.rectDelta)
            && reply.rectDelta.length === 4 ? reply.rectDelta : null;
        zoomWebState = initiallyDocked ? "FOLLOWER // STARTING"
                        : "WEB_HOST_UNAVAILABLE // " + String(reply && (reply.error || reply.state) || "NO_RESULT");
        if (initiallyDocked) {
            // First verified alignment is still established by the follower.
            zoomFollowProcess.running = true;
            feedback = "ZOOM WEB // CONTINUOUS SIZE AND POSITION FOLLOW";
        } else {
            zoomWebVisualHeld = false;
            feedback = "ZOOM WEB // " + zoomWebState;
        }
    }
    onZoomActorLeftChanged: scheduleZoomWebRealign()
    onZoomActorTopChanged: scheduleZoomWebRealign()
    onZoomActorWidthChanged: scheduleZoomWebRealign()
    onZoomActorHeightChanged: scheduleZoomWebRealign()
    onZoomWebOutputChanged: scheduleZoomWebRealign()
    onDockCenterXChanged: scheduleZoomWebRealign()
    readonly property point zoomWindowOrigin:Qt.point(camera.margins.left,camera.margins.top)
    onZoomWindowOriginChanged:scheduleZoomWebRealign()
    property var zoomLaunchObservation: null
    property string zoomLaunchState: "NOT_CHECKED"
    property string zoomLaunchMessage: "LAUNCH // NOT CHECKED"
    // Missing installations must show an actionable setup, not a disabled button.
    property bool zoomSetupVisible: false
    // Explicit two-click installer gate; cleared on closing or changing modes.
    property string zoomInstallChoice: ""
    property string zoomInstallNotice: ""
    onZoomIdentityIdChanged: selectedZoomAccountId = ""
    // The native slurp overlay owns the region drag; Camera unmaps while it runs.
    property bool nativeRegionSelecting: false
    // Finance sizing in medium/fullscreen; the compact deck gets enough
    // width and height to contain normal-size buttons and the Zoom browser.
    // One mapped PanelWindow persists across all size changes.
    property string chassisLevel: "compact"
    property real dockCenterX: 0
    readonly property int glowGutter: 12
    // The fixed right-wall RCA bank needs room for a seated plug even when
    // the camera fills the output. Its existing left input gutter stays put.
    readonly property int rcaRightGutter: 50
    readonly property int accessoryWidth: rcaRightGutter - glowGutter
    readonly property int frameTopInset: 9
    readonly property int bottomScreenGap: 8
    readonly property int viewportWidth:
        camera.screen && camera.screen.width > 0 ? camera.screen.width : 2560
    readonly property int viewportHeight:
        camera.screen && camera.screen.height > 0 ? camera.screen.height : 1440
    readonly property var financeSize: FinanceChassisPolicy.frame(
        chassisLevel, Math.max(1,viewportWidth - accessoryWidth), viewportHeight,
        glowGutter, frameTopInset, bottomScreenGap)
    readonly property int frameWidth:
        chassisLevel === "compact"
        ? Math.max(1, Math.min(784, viewportWidth - glowGutter - rcaRightGutter))
        : financeSize.width
    // Finance supplies the expanded/fullscreen *content* height. Camera's
    // Zoom mode also contains a header, divider and four-button deck; it
    // previously deducted that chrome from the browser's 900px budget.
    // Measure the actual live deck rather than stacking guessed Y offsets.
    // Only Zoom gets the extra height; other modes retain Finance sizing.
    readonly property int zoomDeckReserve: Math.max(
        0, zoomControlDeckBottom + zoomDeckGap + zoomBayBottom)
    readonly property int availableFrameHeight: Math.max(
        1, viewportHeight - frameTopInset - bottomScreenGap)
    // Expanded has room to add the mode deck above Finance's 900px content.
    // Fullscreen does NOT: on DP-3 the Sway workarea begins 82px below
    // output Y=0, while viewportHeight still reports the full 1440px.
    // Extending the 1345px Finance fullscreen frame to 1423px made
    // ZoomWebHost reject its physical rectangle as OUTSIDE_WORKAREA.
    // Preserve Finance's fullscreen budget; keep expanded's deck reserve.
    // Finance/chassis baseline is unchanged for Capture, Gallery, Cleanup.
    // Zoom's 16px-only frame reduction includes the former 4px guest
    // clearance. This moves the black-painted frame bottom UP without
    // changing the physical browser's height in any chassis.
    readonly property int frameHeightBase:
        chassisLevel === "compact"
        ? Math.max(1, Math.min(699, availableFrameHeight))
        : camera.activeView === "zoom" && chassisLevel === "expanded"
          ? Math.min(availableFrameHeight,
                     financeSize.height + zoomDeckReserve)
          : financeSize.height
    readonly property int frameHeight: Math.max(
        1, frameHeightBase
           - (camera.activeView === "zoom" ? zoomFrameBottomFit : 0))
    readonly property int gutter: glowGutter
    function expandChassis() {
        return requestChassisLevel(FinanceChassisPolicy.step(chassisLevel, 1));
    }
    function collapseChassis() {
        return requestChassisLevel(FinanceChassisPolicy.step(chassisLevel, -1));
    }
    function requestChassisLevel(level) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || FinanceChassisPolicy.levels.indexOf(level) < 0 || level === chassisLevel)
            return false;
        chassisLevel = level;
        return true;
    }
    // Filename filtering and pagination run against the complete backend
    // inventory, not just the first page of 150 results.
    readonly property var filteredFiles: galleryFiles

    function toggle() {
        // Camera's former Cleanup panel no longer exists. If Camera is
        // reopened after a hosted scan, return to the native Capture page.
        if (nativeRegionSelecting) return;
        if (!menuOpen && activeView === "cleanup")
            activeView = "capture";
        menuOpen = !menuOpen;
    }

    function scheduleCleanupSearch() {
        gallerySearchDebounce.restart();
    }

    // Trash++ is an entry surface, never a second cleanup owner. The existing
    // Camera queue and validated gallery are authoritative for ALL five
    // techniques. "queue" is a view of those same batchPaths, not a copy.
    function selectCleanupTechnique(nextMode) {
        const mode = String(nextMode || "");
        if (busy || ["batch", "grid", "swipe", "hunt", "desktop"].indexOf(mode) < 0)
            return false;
        if (cleanupTechnique === "hunt" && mode !== "hunt") {
            huntPaused = true;
            huntScoped = false;
            huntHitFlash = false;
            huntShotEffect = null;
            huntAutoPending = false;
            huntSettingsOpen = false;
            huntPauseMenuOpen = false;
        }
        cleanupTechnique = mode;
        cleanupQueueOpen = false;
        huntMouseActive = false;
        huntMouseMovingTicks = 0;
        batchPreview = null;
        batchReviewKey = "";
        return true;
    }

    function suspendHostedCleanup() {
        // Leaving Trash++ pauses Hunt's timers/visual effects, but never
        // erases Camera's single validated selection queue.
        huntPaused = true;
        huntAutoPending = false;
        huntScoped = false;
        huntMouseActive = false;
        huntMouseMovingTicks = 0;
        huntHitFlash = false;
        huntShotEffect = null;
        huntSettingsOpen = false;
        huntPauseMenuOpen = false;
    }

    function openCleanupFromTrash(requestedMode) {
        // This selects the actual Cleanup UI HOSTED INSIDE Trash++, not
        // Camera's now-removed page. No Camera window is opened here.
        const request = String(requestedMode || "");
        if (["batch", "grid", "swipe", "hunt", "desktop", "queue"]
                .indexOf(request) < 0 || busy || nativeRegionSelecting
                || zoomWebBusy)
            return false;

        const technique = request === "queue"
                          ? cleanupTechnique === "desktop" ? "batch"
                            : cleanupTechnique : request;
        if (["batch", "grid", "swipe", "hunt", "desktop"].indexOf(technique) < 0)
            return false;

        // A Camera window may already be open for Capture/Zoom. This
        // transition hides Camera without manufacturing a second overlay.
        if (activeView === "zoom")
            hideZoomWeb();
        if (menuOpen)
            menuOpen = false;

        if (!selectCleanupTechnique(technique))
            return false;
        const needsScan = galleryRequestedView !== "cleanup"
                          || cleanupCustomFolder !== cleanupLoadedFolder
                          || galleryFiles.length === 0 && galleryTotal > 0;
        if (needsScan && !loadGallery(false, "cleanup"))
            return false;
        activeView = "cleanup";
        cleanupQueueOpen = request === "queue";
        feedback = "TRASH++ // " + request.toUpperCase()
                   + " // SHARED QUEUE " + batchPaths.length;
        if (technique === "swipe" && request !== "queue")
            Qt.callLater(function() {
                if (camera.hostedCleanupActive
                        && camera.cleanupTechnique === "swipe"
                        && !camera.cleanupQueueOpen
                        && camera.hostedCleanupSurface)
                    camera.hostedCleanupSurface.focusSwipe();
            });
        return true;
    }

    onMenuOpenChanged: {
        if (!menuOpen) {
            closeCameraSettings();
            zoomInstallChoice = "";
            zoomEnterQueued = false;
            zoomNativeOpenQueued = false;
            if (activeView === "zoom" && (zoomSurface==="web" || zoomWebBusy || zoomWebVisualHeld || zoomFollowProcess.running))
                hideZoomWeb();
            return;
        }
        if (activeView === "zoom") {
            // Reopen the last explicitly chosen surface; default is native.
            if (zoomSurface === "web") openZoomWebMode();
            else openZoomMode();
        } else if (statusReport === null && !busy) {
            run("status", ["status"]);
        }
    }

    onBusyChanged: {
        if (!busy && zoomNativeOpenQueued) {
            zoomNativeOpenQueued = false;
            Qt.callLater(function() {
                if (camera.menuOpen && !camera.busy)
                    camera.openZoomDirectly();
            });
            return;
        }
        if (!busy && zoomEnterQueued && menuOpen && activeView === "zoom") {
            zoomEnterQueued = false;
            Qt.callLater(function() {
                if (!camera.busy && camera.menuOpen && camera.activeView === "zoom")
                    camera.run("zoomEnter", ["zoom-enter"]);
            });
        }
    }

    function fileUrl(path) {
        // Encode each path segment; raw "#" or "?" in filenames must not
        // become URL fragments or queries and break thumbnails.
        return "file://" + String(path || "").split("/")
                .map(function(segment) { return encodeURIComponent(segment); }).join("/");
    }

    function run(action, argumentsList) {
        if (busy)
            return false;
        busy = true;
        pendingAction = action;
        if(isReadAction(action)) {
            setReadPhase(action,"running");
            readResponseStreamed=false;readResponseExited=false;readResponseCode=-1;readResponseText="";
        }
        feedback = "CAMERA // " + action.toUpperCase() + " REQUESTED";
        if(cameraTestTransport){cameraTestTransport.submit(action,argumentsList,(payload)=>camera.consume(JSON.stringify(payload)));return true;}
        cameraProcess.exec([
            "python3", "-I", "-B",
            Quickshell.shellPath("scripts/camera/camera_cli.py")
        ].concat(argumentsList));
        return true;
    }

    // Header refresh only interrogates existing read-only sources.
    // Camera capture reads local device availability; Gallery reuses the
    // existing bounded search. Zoom and Cleanup have separate owner-controlled
    // lifecycles, so they deliberately have no global reload.
    function refreshVisibleCamera() {
        if (!menuOpen || busy)
            return false;
        if (activeView === "gallery")
            return loadGallery(false, "gallery");
        if (activeView === "capture" || activeView === "webcam")
            return run("status", ["status"]);
        return false;
    }

    function loadGallery(append, targetView) {
        if (busy)
            return false;
        // The same bounded inventory is displayed independently in Gallery
        // (viewing) or Cleanup (mass selection). Do not force navigation.
        const destination = targetView === "cleanup" || targetView === "gallery"
                            ? targetView
                            : activeView === "cleanup" ? "cleanup" : "gallery";
        activeView = destination;
        const cleaning = destination === "cleanup";
        const nextPage = append === true ? galleryPageIndex + 1 : 0;
        if (append !== true) {
            selectedPath = "";
            selectedRecord = null;
            selectedTrashPreview = null;
            // A routine refresh or filter change must not silently erase
            // selections. The folder boundary is different: switching it
            // clears marks because the backend's permitted scan roots change.
            if (cleaning && cleanupCustomFolder !== cleanupLoadedFolder) {
                batchPaths = [];
                batchReceipt = "";
                cleanupQueueOpen = false;
            }
            batchPreview = null;
            batchReviewKey = "";
            swipeIndex = 0;
            swipeHistory = [];
            // A new inventory invalidates active Hunt targets and history.
            // Never fire a selection for an earlier folder or filter.
            huntTargets = [];
            huntHistory = [];
            huntSparedPaths = [];
            huntPaused = true;
            huntRoundComplete = false;
            huntRound = 0;
            huntTick = 0;
            huntSecondsLeft = 25;
            huntShots = 0;
            huntHits = 0;
            huntMisses = 0;
            huntCombo = 0;
            huntScore = 0;
            huntLastEvent = "READY // NEW ROUND";
            huntAutoPending = false;
            huntScoped = false;
            huntHitFlash = false;
            huntShotEffect = null;
            huntSettingsOpen = false;
            huntPauseMenuOpen = false;
            huntRoundSpeed = 1.0;
            huntRoundSpawnCount = huntSpawnCount;
            huntMouseActive = false;
            huntMouseMovingTicks = 0;
            huntMouseVX = 0;
            huntMouseVY = 0;
            galleryFiles = [];
        } else if (!galleryHasMore) {
            return false;
        }
        if (cleaning && append !== true)
            cleanupLoadedFolder = cleanupCustomFolder;
        galleryRequestedView = destination;
        galleryRequestedQuery = cleaning ? cleanupSearchQuery.trim()
                                         : gallerySearch.text.trim();
        galleryRequestedFolder = cleaning ? cleanupCustomFolder : galleryCustomFolder;
        galleryRequestedShotsOnly = cleaning ? false : galleryShotsOnly;
        galleryRequestedMediaFilter = cleaning ? cleanupMediaFilter : galleryMediaFilter;
        return run("gallery", [
            "gallery",
            "--page", String(nextPage),
            "--query", galleryRequestedQuery,
            "--folder", galleryRequestedFolder,
            "--media-filter", galleryRequestedMediaFilter
        ].concat(galleryRequestedShotsOnly ? ["--shots-only"] : []));
    }

    // Explicit Gallery output only: no screen/device capture, video
    // playback, mirroring of the app window, or automatically sent files.
    property string compositeStillIntent: ""
    readonly property bool compositeStillEligible: menuOpen && activeView==="gallery" && !nativeRegionSelecting
        && !!selectedRecord && typeof selectedRecord.mediaType==="string"
        && !selectedRecord.mediaType.includes("video") && /^\/.+\.(png|jpe?g|webp)$/i.test(selectedPath)
        && selectedRecord.path===selectedPath && galleryFiles.some(row=>row?.path===selectedPath && row.mediaType===selectedRecord.mediaType
            && row.modifiedMs===selectedRecord.modifiedMs)
    readonly property string compositeStillSource: compositeStillEligible && compositeStillIntent===selectedPath
        ? fileUrl(selectedPath) : ""
    onCompositeStillEligibleChanged: if (!compositeStillEligible) compositeStillIntent = ""
    function toggleCompositeStill() {
        if (!compositeStillEligible) return false;
        compositeStillIntent = compositeStillIntent===selectedPath ? "" : selectedPath;
        return true;
    }

    function selectImage(record) {
        compositeStillIntent = "";
        selectedRecord = record;
        selectedPath = String(record && record.path || "");
        selectedTrashPreview = null;
        lastTrashReceipt = "";
        zoomViewer.reset();
    }

    function previewSelectedTrash() {
        if (busy || !selectedPath)
            return false;
        selectedTrashPreview = null;
        return run("previewSelected", ["preview-selected", selectedPath]);
    }

    function confirmSelectedTrash() {
        const plan = selectedTrashPreview;
        if (busy || !plan || !plan.planId || plan.path !== selectedPath)
            return false;
        selectedTrashPreview = null;
        return run("trashSelected", ["trash-selected", plan.planId, "MOVE_TO_TRASH"]);
    }

    // Trash++ U5 // The shared control requests Camera's existing one-use
    // Gallery plan only. The plan and selected path stay inside Camera, never
    // inside the generic UI event. Camera still owns every validation and
    // the backend still consumes its short-lived plan before recoverable GIO.
    function reviewSelectedCameraTrash(ownerId, resourceId, expectedRevision) {
        if (!menuOpen || activeView !== "gallery" || busy
                || nativeRegionSelecting || zoomWebBusy
                || ownerId !== "camera-gio"
                || resourceId !== "camera-gallery-selection"
                || !/^[0-9a-f]{32}$/.test(expectedRevision)
                || !selectedPath || !selectedRecord
                || String(selectedRecord.path || "") !== selectedPath
                || !selectedTrashPreview
                || String(selectedTrashPreview.planId || "") !== expectedRevision
                || selectedTrashPreview.path !== selectedPath
                || galleryFiles.findIndex(function(record) {
                    return record && record.path === selectedPath;
                }) < 0)
            return false;
        return confirmSelectedTrash();
    }

    // The queue is presentation-neutral. Batch checkboxes, Swipe and Hunt
    // must all mark/unmark here, NEVER call gio directly.
    function batchContains(path) {
        return batchPaths.indexOf(String(path || "")) >= 0;
    }

    function batchToggle(record) {
        if (!batchMode || busy || !record || !record.path)
            return false;
        const path = String(record.path);
        const next = batchPaths.slice();
        const index = next.indexOf(path);
        if (index >= 0)
            next.splice(index, 1);
        else if (next.length < 500)
            next.push(path);
        else {
            feedback = "BATCH // 500 FILE LIMIT // REVIEW OR CLEAR";
            return false;
        }
        batchPaths = next;
        batchPreview = null;
        batchReviewKey = "";
        batchReceipt = "";
        swipeHistory = [];
        huntHistory = [];
        return true;
    }

    function batchSelectLoaded(nameNeedle) {
        if (!batchMode || busy)
            return false;
        const needle = String(nameNeedle || "").trim().toLowerCase();
        const next = batchPaths.slice();
        for (let i = 0; i < galleryFiles.length; i++) {
            const record = galleryFiles[i];
            if (!record || !record.path || (needle &&
                    String(record.name || "").toLowerCase().indexOf(needle) < 0))
                continue;
            if (next.indexOf(record.path) < 0) {
                if (next.length >= 500) {
                    feedback = "BATCH // 500 FILE LIMIT // REVIEW OR CLEAR";
                    break;
                }
                next.push(record.path);
            }
        }
        batchPaths = next;
        batchPreview = null;
        batchReviewKey = "";
        batchReceipt = "";
        swipeHistory = [];
        huntHistory = [];
        return true;
    }

    function batchClear() {
        if (busy || !batchMode) return false;
        batchPaths = [];
        batchPreview = null;
        batchReviewKey = "";
        batchReceipt = "";
        swipeHistory = [];
        huntHistory = [];
        feedback = "QUEUE CLEARED // NO FILES MOVED";
        return true;
    }

    function batchRemovePath(path) {
        if (busy || !batchMode || !batchContains(path))
            return false;
        return batchToggle({path: String(path)});
    }

    function cleanupToggleQueue() {
        if (busy || !batchMode)
            return false;
        cleanupQueueOpen = !cleanupQueueOpen;
        // The user can inspect the queue without invalidating an already
        // reviewed plan. Any selection mutation still invalidates that plan.
        return true;
    }

    function swipeDecide(action) {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "swipe"
                || swipeIndex >= galleryFiles.length
                || ["trash", "keep", "skip"].indexOf(action) < 0)
            return false;
        const record = galleryFiles[swipeIndex];
        if (!record || !record.path)
            return false;
        const previousQueue = batchPaths.slice();
        const next = previousQueue.slice();
        const index = next.indexOf(record.path);
        if (action === "trash" && index < 0) {
            if (next.length >= 500) {
                feedback = "SWIPE // 500 FILE LIMIT // REVIEW OR CLEAR";
                return false;
            }
            next.push(record.path);
        } else if (action === "keep" && index >= 0)
            next.splice(index, 1);
        const history = swipeHistory.slice();
        history.push({index: swipeIndex, paths: previousQueue, decision: action});
        swipeHistory = history;
        swipeIndex += 1;
        batchPaths = next;
        batchPreview = null;
        batchReviewKey = "";
        huntHistory = [];
        feedback = "SWIPE // " + action.toUpperCase()
                   + " // " + swipeIndex + "/" + galleryFiles.length
                   + " // QUEUED " + batchPaths.length;
        return true;
    }

    function swipeUndo() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "swipe"
                || swipeHistory.length === 0)
            return false;
        const history = swipeHistory.slice();
        const last = history.pop();
        swipeHistory = history;
        swipeIndex = last.index;
        batchPaths = last.paths.slice();
        batchPreview = null;
        batchReviewKey = "";
        feedback = "SWIPE // UNDID " + last.decision.toUpperCase();
        huntHistory = [];
        return true;
    }

    // Spawn count is strictly bounded, with no filesystem authority. It
    // applies only when starting the next round.
    function huntSetSpawnCount(value) {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || !Number.isFinite(Number(value)))
            return false;
        huntSpawnCount = Math.max(1, Math.min(10, Math.round(Number(value))));
        return true;
    }

    function huntSetProgression(name, value) {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || !Number.isFinite(Number(value)))
            return false;
        const numeric = Math.round(Number(value));
        if (name === "targetGain")
            huntTargetsPerTier = Math.max(0, Math.min(5, numeric));
        else if (name === "targetEvery")
            huntTargetsEvery = Math.max(1, Math.min(50, numeric));
        else if (name === "speedGain")
            huntSpeedGainPercent = Math.max(0, Math.min(50, numeric));
        else if (name === "speedEvery")
            huntSpeedEvery = Math.max(1, Math.min(50, numeric));
        else
            return false;
        return true;
    }

    function huntSetAutoRounds(enabled) {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt")
            return false;
        huntAutoRounds = enabled === true;
        if (!huntAutoRounds)
            huntAutoPending = false;
        else if (huntRoundComplete && huntTargets.length === 0)
            huntAutoPending = true;
        return true;
    }

    // The only route to Settings is through the Pause overlay.
    function huntToggleSettings() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || !huntPauseMenuOpen)
            return false;
        huntSettingsOpen = !huntSettingsOpen;
        huntPaused = true;
        huntScoped = false;
        return true;
    }

    function huntResetDefaults() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || !huntPauseMenuOpen || !huntSettingsOpen)
            return false;
        // Restore options, NOT existing queued file selections, score
        // or live target movement. New difficulty applies next round.
        huntSpawnCount = 3;
        huntTargetsPerTier = 1;
        huntTargetsEvery = 5;
        huntSpeedGainPercent = 10;
        huntSpeedEvery = 5;
        huntAutoRounds = true;
        // If auto-next was previously OFF and the round is finished,
        // restoring its default re-arms exactly one pending handoff.
        // Pause menu still blocks the timer until Resume.
        huntAutoPending = huntRoundComplete && huntTargets.length === 0;
        huntLastEvent = "SETTINGS // DEFAULTS RESTORED // NEXT ROUND";
        feedback = "HUNT // DEFAULT SETTINGS RESTORED";
        return true;
    }

    function huntRestartGame() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || !huntPauseMenuOpen)
            return false;
        // Keep the independent review queue. Restart only gameplay.
        // Resetting the file selection silently would discard the
        // operator's review decisions from earlier rounds or Batch/Swipe.
        huntTargets = [];
        huntHistory = [];
        huntSparedPaths = [];
        huntRound = 0;
        huntTick = 0;
        huntSecondsLeft = 25;
        huntShots = 0;
        huntHits = 0;
        huntMisses = 0;
        huntCombo = 0;
        huntScore = 0;
        huntRoundSpeed = 1.0;
        huntRoundSpawnCount = huntSpawnCount;
        huntRoundComplete = false;
        huntAutoPending = false;
        huntScoped = false;
        huntHitFlash = false;
        huntShotEffect = null;
        huntLaserCycle = 0;
        huntSettingsOpen = false;
        huntPauseMenuOpen = false;
        huntPaused = true;
        batchPreview = null;
        batchReviewKey = "";
        huntLastEvent = "GAME RESTARTED // ROUND 1";
        feedback = "HUNT // GAME RESTART // TRASH QUEUE PRESERVED ("
                   + batchPaths.length + ")";
        const started = huntStartRound();
        if (!started) {
            // Remain on the Pause menu if there is no eligible media.
            huntPauseMenuOpen = true;
            huntPaused = true;
            feedback = "HUNT // RESTARTED // LOAD ELIGIBLE MEDIA // QUEUE PRESERVED";
        }
        return started;
    }

    function huntSetScoped(enabled) {
        if (activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || busy || huntPaused || huntRoundComplete
                || huntTargets.length === 0 || huntSettingsOpen
                || huntPauseMenuOpen) {
            huntScoped = false;
            return false;
        }
        huntScoped = enabled === true;
        return true;
    }

    function huntAutoStartNext() {
        if (!huntAutoPending || !huntAutoRounds || busy
                || huntSettingsOpen || huntPauseMenuOpen
                || activeView !== "cleanup"
                || cleanupTechnique !== "hunt" || !huntRoundComplete)
            return false;
        // One shot only. A depleted library or full queue must NOT start
        // an endless timer loop attempting to launch again.
        huntAutoPending = false;
        return huntStartRound();
    }

    // Cursor motion decays after half a second of inactivity. The fox uses
    // moving vs. stationary state, not absolute pointer coordinates alone.
    function huntSetPointer(x, y, width, height) {
        if (activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || width <= 0 || height <= 0)
            return false;
        const nx = Math.max(0, Math.min(1, x / width));
        const ny = Math.max(0, Math.min(1, y / height));
        const dx = nx - huntMouseX;
        const dy = ny - huntMouseY;
        if (huntMouseActive && Math.sqrt(dx * dx + dy * dy) > 0.007) {
            huntMouseMovingTicks = 5;
            huntMouseVX = Math.max(-0.12, Math.min(0.12, dx));
            huntMouseVY = Math.max(-0.12, Math.min(0.12, dy));
        }
        huntMouseX = nx;
        huntMouseY = ny;
        huntMouseActive = true;
        return true;
    }

    // Front-to-back hierarchy is deliberate: Ox shields small targets,
    // Bird and Deer are middle depth, Fox stays above Frog.
    function huntTargetDepth(profile) {
        if (profile === "ox") return 50;
        if (profile === "bird") return 35;
        if (profile === "deer") return 30;
        if (profile === "fox") return 10;
        if (profile === "frog") return 5;
        return 20;
    }

    function huntTargetColor(profile) {
        if (profile === "frog") return Colors.omnitrix;
        if (profile === "fox") return Colors.orange;
        if (profile === "deer") return Colors.yellow;
        if (profile === "bird") return Colors.cyan;
        if (profile === "ox") return Colors.magenta;
        return Colors.white;
    }

    function huntMediaTint(kind) {
        if (kind === "screenshot") return Colors.orange;
        if (kind === "screen-video") return Colors.yellow;
        if (kind === "webcam-video") return Colors.magenta;
        if (kind === "video") return Colors.red;
        return Colors.cyan;
    }

    function huntMediaLabel(kind) {
        if (kind === "screenshot") return "SCREENSHOT";
        if (kind === "screen-video") return "SCREEN RECORDING · SAFE";
        if (kind === "webcam-video") return "WEBCAM VIDEO";
        if (kind === "video") return "VIDEO";
        return "PHOTO";
    }

    function huntLaserColor(index) {
        // Cyan → Orange → Magenta → Cyan, regardless of target animal.
        const sequence = [Colors.cyan, Colors.orange, Colors.magenta];
        return sequence[Math.abs(Math.floor(index)) % sequence.length];
    }

    function huntKeepProtected(path) {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || huntPaused || huntRoundComplete || !path)
            return false;
        const index = huntTargets.findIndex(function(item) {
            return item.path === path
                   && HuntMotion.protectedHuntMedia(item);
        });
        if (index < 0) return false;
        const history = huntHistory.slice();
        history.push({
            targets: huntTargets.slice(), paths: batchPaths.slice(),
            spared: huntSparedPaths.slice(),
            shots: huntShots, hits: huntHits, misses: huntMisses,
            score: huntScore, combo: huntCombo,
            paused: huntPaused, complete: huntRoundComplete
        });
        if (history.length > 30) history.shift();
        huntHistory = history;
        const next = huntTargets.slice();
        next.splice(index, 1);
        huntTargets = next;
        if (huntSparedPaths.indexOf(path) < 0) {
            const spared = huntSparedPaths.slice();
            spared.push(path);
            huntSparedPaths = spared;
        }
        huntHitFlash = false;
        huntShotEffect = null;
        huntLastEvent = "SAFE // SCREEN RECORDING KEPT // NOT QUEUED";
        feedback = "HUNT // " + huntLastEvent;
        if (next.length === 0) {
            huntRoundComplete = true;
            huntPaused = true;
            huntScoped = false;
            huntAutoPending = huntAutoRounds;
        }
        return true;
    }

    // Duck Hunt-style Cleanup game. Targets come only from the already-loaded
    // safe gallery inventory. Hits mark paths; no game code calls GIO/Trash.
    function huntStartRound() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || (!huntRoundComplete && huntTargets.length > 0))
            return false;
        huntAutoPending = false;
        if (batchPaths.length >= 500) {
            feedback = "HUNT // QUEUE FULL // REVIEW OR CLEAR";
            return false;
        }
        const eligible = [];
        const seen = {};
        for (let i = 0; i < galleryFiles.length; i++) {
            const item = galleryFiles[i];
            if (!item || typeof item.path !== "string" || !item.path
                    || seen[item.path] || batchContains(item.path)
                    || huntSparedPaths.indexOf(item.path) >= 0)
                continue;
            seen[item.path] = true;
            eligible.push(item);
        }
        if (eligible.length === 0) {
            huntPaused = true;
            huntLastEvent = "NO UNQUEUED LOADED FILES // LOAD MORE OR CHANGE FILTER";
            feedback = huntLastEvent;
            return false;
        }
        // Presentation randomness only. Never randomly choose files outside
        // the active, filtered and explicitly scanned gallery inventory.
        for (let i = eligible.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            const tmp = eligible[i];
            eligible[i] = eligible[j];
            eligible[j] = tmp;
        }
        const nextRound = huntRound + 1;
        const requested = HuntMotion.spawnForRound(
            huntSpawnCount, huntTargetsPerTier, huntTargetsEvery, nextRound);
        const picked = eligible.slice(0, Math.min(requested, eligible.length));
        // Deal shuffled sets of all five profiles before repeating.
        // 1-5 spawns are distinct; 6-10 can repeat in a new shuffle.
        let profiles = [];
        const targets = [];
        for (let i = 0; i < picked.length; i++) {
            if (i % HuntMotion.PROFILES.length === 0) {
                profiles = HuntMotion.PROFILES.slice();
                for (let j = profiles.length - 1; j > 0; j--) {
                    const k = Math.floor(Math.random() * (j + 1));
                    const tmp = profiles[j];
                    profiles[j] = profiles[k];
                    profiles[k] = tmp;
                }
            }
            targets.push(HuntMotion.createTarget(
                picked[i], profiles[i % HuntMotion.PROFILES.length], Math.random));
        }
        huntTargets = targets;
        huntHistory = [];
        huntAutoPending = false;
        huntScoped = false;
        huntPauseMenuOpen = false;
        huntSettingsOpen = false;
        huntHitFlash = false;
        huntShotEffect = null;
        huntRoundSpeed = HuntMotion.speedForRound(
            huntSpeedGainPercent, huntSpeedEvery, nextRound);
        huntRoundSpawnCount = targets.length;
        huntRound = nextRound;
        huntTick = 0;
        huntSecondsLeft = 25;
        huntCombo = 0;
        huntRoundComplete = false;
        huntPaused = false;
        huntLastEvent = "ROUND " + huntRound + " // FIRE TO QUEUE";
        feedback = "HUNT // ROUND " + huntRound
                   + " // " + targets.length + " TARGETS // SPEED "
                   + huntRoundSpeed.toFixed(2) + "X";
        return true;
    }

    function huntAdvance() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || huntPaused || huntTargets.length === 0)
            return false;
        // Immutable per-tick snapshots keep shot/Undo history safe. The
        // Repeater binds to the LENGTH so steady motion keeps delegates
        // and image sources alive instead of re-creating every 100ms.
        const pointer = {
            active: huntMouseActive,
            moving: huntMouseMovingTicks > 0,
            x: huntMouseX, y: huntMouseY,
            vx: huntMouseVX, vy: huntMouseVY
        };
        if (huntMouseMovingTicks > 0)
            huntMouseMovingTicks -= 1;
        const nextTargets = [];
        for (let i = 0; i < huntTargets.length; i++)
            nextTargets.push(HuntMotion.advanceTarget(
                huntTargets[i], pointer, huntRoundSpeed, huntTargets));
        huntTargets = nextTargets;
        huntTick++;
        huntSecondsLeft = Math.max(0, 25 - Math.floor(huntTick / 10));
        if (huntTick >= 250) {
            // A timed-out safe screen recording is spared for later rounds,
            // so auto-next cannot loop on the same unshootable target.
            const spared = huntSparedPaths.slice();
            for (let i = 0; i < huntTargets.length; i++) {
                const item = huntTargets[i];
                if (HuntMotion.protectedHuntMedia(item)
                        && spared.indexOf(item.path) < 0)
                    spared.push(item.path);
            }
            huntSparedPaths = spared;
            // Unhit regular files remain eligible; nothing enters Trash.
            huntTargets = [];
            huntHistory = [];
            huntPaused = true;
            huntRoundComplete = true;
            huntAutoPending = huntAutoRounds;
            huntScoped = false;
            huntHitFlash = false;
            huntShotEffect = null;
            huntCombo = 0;
            huntLastEvent = "TIME UP // UNHIT FILES STAY UNTOUCHED";
            feedback = huntLastEvent;
        }
        return true;
    }

    function huntTogglePause() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt")
            return false;
        if (huntPauseMenuOpen) {
            // Resume existing round if it has active targets; if a round
            // ended, return to the board and allow the normal auto-next.
            huntPauseMenuOpen = false;
            huntSettingsOpen = false;
            huntPaused = huntRoundComplete || huntTargets.length === 0;
            huntLastEvent = huntPaused ? "ROUND COMPLETE // READY"
                                      : "RESUMED // HUNT";
        } else {
            huntPauseMenuOpen = true;
            huntSettingsOpen = false;
            huntPaused = true;
            huntScoped = false;
            huntLastEvent = "PAUSED // MENU OPEN";
        }
        return true;
    }

    function huntFire(path, aimX, aimY, boxX, boxY, boxW, boxH) {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || huntPaused || huntRoundComplete || huntTargets.length === 0)
            return false;
        const targetPath = String(path || "");
        let hitIndex = -1;
        for (let i = 0; i < huntTargets.length; i++)
            if (huntTargets[i].path === targetPath && targetPath)
                hitIndex = i;
        if (targetPath && hitIndex < 0)
            return false; // forged/stale hit cannot add an arbitrary path
        if (hitIndex >= 0
                && HuntMotion.protectedHuntMedia(huntTargets[hitIndex]))
            return false; // screen recordings cannot be queued by Hunt
        if (hitIndex >= 0 && !batchContains(targetPath)
                && batchPaths.length >= 500) {
            feedback = "HUNT // QUEUE FULL // REVIEW OR CLEAR";
            huntPaused = true;
            return false;
        }
        const history = huntHistory.slice();
        history.push({
            targets: huntTargets.slice(), paths: batchPaths.slice(),
            spared: huntSparedPaths.slice(),
            shots: huntShots, hits: huntHits, misses: huntMisses,
            score: huntScore, combo: huntCombo,
            paused: huntPaused, complete: huntRoundComplete
        });
        if (history.length > 30)
            history.shift();
        huntHistory = history;
        // The laser cycles on every actual shot, including a miss.
        // Only validated hits trigger an animal flash and arena tint.
        const hitRecord = hitIndex >= 0 ? huntTargets[hitIndex] : null;
        const clamp01 = function(value, fallback) {
            return Number.isFinite(Number(value))
                   ? Math.max(0, Math.min(1, Number(value)))
                   : fallback;
        };
        const hit = hitRecord !== null;
        const shotColor = huntLaserColor(huntLaserCycle);
        huntLaserCycle++;
        huntShotEffect = {
            hit: hit,
            color: shotColor,
            aimX: clamp01(aimX, hit ? hitRecord.xNorm : 0.5),
            aimY: clamp01(aimY, hit ? hitRecord.yNorm : 0.5),
            rectX: clamp01(boxX, hit ? hitRecord.xNorm : 0.4),
            rectY: clamp01(boxY, hit ? hitRecord.yNorm : 0.4),
            rectW: clamp01(boxW, 0.16),
            rectH: clamp01(boxH, 0.18),
            path: hit ? hitRecord.path : "",
            mediaKind: hit ? hitRecord.mediaKind : "",
            profile: hit ? hitRecord.profile : "",
            mediaType: hit ? hitRecord.mediaType : ""
        };
        huntShotSerial++;
        huntHitFlash = false;
        huntShots += 1;
        if (hitIndex < 0) {
            huntMisses += 1;
            huntCombo = 0;
            huntLastEvent = "MISS // TARGETS STILL ACTIVE";
        } else {
            const nextTargets = huntTargets.slice();
            nextTargets.splice(hitIndex, 1);
            huntTargets = nextTargets;
            if (!batchContains(targetPath)) {
                const next = batchPaths.slice();
                next.push(targetPath);
                batchPaths = next;
            }
            huntHits += 1;
            huntCombo += 1;
            huntScore += 100 + Math.min(huntCombo - 1, 5) * 25;
            // The removed animal gets its own red hit echo. The rest of
            // the arena flashes only 4.5% of the laser's current color.
            huntHitFlash = true;
            batchPreview = null;
            batchReviewKey = "";
            swipeHistory = [];
            huntLastEvent = "HIT // QUEUED " + huntTargets.length
                            + " TARGETS REMAIN";
            if (huntTargets.length === 0) {
                huntRoundComplete = true;
                huntPaused = true;
                huntAutoPending = huntAutoRounds;
                huntScoped = false;
                huntLastEvent = "ROUND CLEARED // AUTO NEXT OR REVIEW QUEUE";
            }
        }
        feedback = "HUNT // " + huntLastEvent + " // SCORE " + huntScore;
        return true;
    }

    function huntUndo() {
        if (busy || activeView !== "cleanup" || cleanupTechnique !== "hunt"
                || huntHistory.length === 0)
            return false;
        const history = huntHistory.slice();
        const last = history.pop();
        huntHistory = history;
        huntAutoPending = false;
        huntScoped = false;
        huntHitFlash = false;
        huntShotEffect = null;
        huntTargets = last.targets.slice();
        batchPaths = last.paths.slice();
        huntSparedPaths = last.spared ? last.spared.slice()
                                    : huntSparedPaths;
        huntShots = last.shots;
        huntHits = last.hits;
        huntMisses = last.misses;
        huntScore = last.score;
        huntCombo = last.combo;
        huntPaused = last.paused;
        huntRoundComplete = last.complete;
        batchPreview = null;
        batchReviewKey = "";
        huntLastEvent = "UNDO // TARGET AND QUEUE RESTORED";
        feedback = "HUNT // " + huntLastEvent;
        return true;
    }

    function trashQueuedNow() {
        if (busy || !batchMode || batchPaths.length === 0)
            return false;
        // Scope must match the latest Cleanup scan. We retain the
        // backend's Gallery membership and file-signature checks too.
        if (cleanupCustomFolder !== cleanupLoadedFolder
                || cleanupCustomFolder !== galleryRequestedFolder
                || galleryRequestedView !== "cleanup") {
            feedback = "TRASH // SCAN CURRENT CLEANUP FOLDER FIRST";
            return false;
        }
        // This is the single explicit DELETE click: in one subprocess
        // the backend validates, creates/consumes its one-use plan and
        // sends eligible unchanged files into recoverable system Trash.
        batchPreview = null;
        batchReviewKey = "";
        batchReceipt = "";
        return run("trashBatchNow", [
            "trash-batch-now", JSON.stringify(batchPaths),
            "MOVE_TO_TRASH", "--folder", cleanupCustomFolder
        ]);
    }

    // U6 // One explicit queue-button review. This handler never accepts
    // file paths or operations from the generic ActionDeck. It validates
    // the current queue generation and hands off to the SAME Camera-owned
    // one-click backend, which performs its one-use plan and GIO checks.
    function reviewQueuedCameraTrash(ownerId, resourceId, expectedRevision) {
        if (ownerId !== "camera-gio"
                || resourceId !== "camera-cleanup-queue"
                || !/^(0|[1-9][0-9]{0,9})$/.test(expectedRevision)
                || cleanupQueueRevision >= 2147483647
                || expectedRevision !== String(cleanupQueueRevision)
                || !hostedCleanupActive || !cleanupQueueOpen
                || !batchMode || activeView !== "cleanup"
                || cleanupTechnique === "desktop"
                || busy || nativeRegionSelecting || zoomWebBusy
                || batchPaths.length === 0 || batchPaths.length > 500
                || cleanupCustomFolder !== cleanupLoadedFolder
                || cleanupCustomFolder !== galleryRequestedFolder
                || galleryRequestedView !== "cleanup")
            return false;
        // Queue remains Camera-owned. It can contain records from older
        // gallery pages, so do NOT require membership in the current page.
        // The backend independently re-scans allowed roots and signatures.
        if (batchPaths.some(function(path, i) {
            return typeof path !== "string" || !path.startsWith("/")
                   || batchPaths.indexOf(path) !== i;
        }))
            return false;
        return trashQueuedNow();
    }

    function previewBatchTrash() {
        if (busy || !batchMode || batchPaths.length === 0)
            return false;
        if (cleanupCustomFolder !== galleryRequestedFolder
                || galleryRequestedView !== "cleanup") {
            feedback = "QUEUE // SCAN CLEANUP FOLDER BEFORE REVIEW";
            return false;
        }
        cleanupQueueOpen = true;
        batchPreview = null;
        batchReviewKey = JSON.stringify(batchPaths);
        return run("previewBatch", ["preview-batch", batchReviewKey,
                                    "--folder", cleanupCustomFolder]);
    }

    function confirmBatchTrash() {
        const plan = batchPreview;
        if (busy || !batchMode || !plan || !plan.planId
                || Number(plan.count) !== batchPaths.length
                || batchReviewKey !== JSON.stringify(batchPaths))
            return false;
        batchPreview = null;
        return run("trashBatch", ["trash-batch", plan.planId, "MOVE_TO_TRASH"]);
    }

    function prepareCapture(mode) {
        if (busy || nativeRegionSelecting
                || (mode !== "region" && mode !== "focused" && mode !== "all"))
            return false;
        captureMode = mode;
        if (mode === "region") {
            // The one click hands control to the native Wayland selector.
            // Unmap our persistent overlay so it cannot cover slurp or
            // intercept its pointer/keyboard focus.
            nativeRegionSelecting = true;
            feedback = "REGION // DRAG TO SELECT // RELEASE TO SAVE // ESC CANCELS";
        } else {
            feedback = "CAMERA // HIDING PANEL BEFORE SHUTTER";
        }
        menuOpen = false;
        shutterDelay.restart();
        return true;
    }

    Connections {
        target: ZoomNavigationBridge
        function onActivationRequested(surface,source) {
            camera.openZoomFromNavigation(surface);
        }
    }

    function openZoomMode() {
        // User's native default. The actual provider GUI owns meetings.
        activeView = "zoom";
        zoomInstallChoice = "";
        return openZoomDirectly();
    }
    function openZoomWebMode() {
        zoomNativeOpenQueued = false;
        zoomSurface = "web";
        activeView = "zoom";
        zoomInstallChoice = "";
        // Geometry settles with the mode change. One scheduled entry uses
        // the latest viewport; subsequent realignment reuses the actor.
        zoomWebRealign.restart();
        return true;
    }
    function openZoomFromNavigation(surface) {
        if (nativeRegionSelecting || !["native","web"].includes(surface))
            return false;
        if (!menuOpen) {
            zoomSurface = surface;
            activeView = "zoom";
            menuOpen = true; // exactly one existing on-open route
            return true;
        }
        if (surface === "web" && activeView === "zoom" && zoomSurface === "web"
                && (zoomWebDocked || zoomWebBusy || zoomFollowProcess.running))
            return true;
        return surface === "web" ? openZoomWebMode() : openZoomMode();
    }

    function prepareZoomInstall(choice) {
        if (busy || (choice !== "official-rpm" && choice !== "community-flatpak"))
            return false;
        zoomInstallChoice = choice;
        zoomInstallNotice = "";
        Qt.callLater(function() {
            if (camera.zoomInstallChoice === choice)
                zoomPage.contentY = Math.max(0, zoomPage.contentHeight - zoomPage.height);
        });
        return true;
    }

    function confirmZoomInstall() {
        const choice = zoomInstallChoice;
        if (busy || (choice !== "official-rpm" && choice !== "community-flatpak"))
            return false;
        const started = run("zoomInstall", [
            "zoom-install", choice, "CONFIRM_ZOOM_INSTALL"
        ]);
        if (started) {
            zoomInstallChoice = "";
            zoomInstallNotice = choice === "community-flatpak"
                ? "INSTALL IN PROGRESS // USER FLATPAK // KEEP CAMERA RUNNING"
                : "INSTALL IN PROGRESS // OFFICIAL RPM // AUTH MAY BE REQUIRED";
        }
        return started;
    }

    function launchZoomClient() {
        zoomLaunchState = "CHECKING";
        zoomLaunchMessage = "ZOOM // STARTING CLIENT // VERIFYING WINDOW";
        return run("zoomOpen", ["zoom-open"]);
    }

    function checkZoomWindow() {
        return run("zoomLaunchCheck", ["zoom-launch-check"]);
    }

    function openZoomDirectly() {
        if (zoomSurface === "web") {
            zoomSurface = "native";
            zoomWebRealign.stop();
            if (zoomWebVisualHeld || zoomWebDocked || zoomWebBusy || zoomFollowProcess.running)
                hideZoomWeb();
        }
        if (busy) {
            // One explicit launch intent may wait for a passive check.
            // Never join it to an install, capture, or other write.
            if (["status","zoomStatus","zoomConnectivity","zoomLaunchCheck"].includes(pendingAction)) {
                zoomNativeOpenQueued = true;
                zoomLaunchMessage = "ZOOM // OPEN REQUEST QUEUED AFTER STATUS CHECK";
                return true;
            }
            feedback = "ZOOM // CAMERA BUSY // RETRY OPEN";
            return false;
        }
        // The backend discovers the installed client at the moment of the
        // request. Right click works even before the Zoom page/status loads.
        zoomLaunchState = "CHECKING";
        zoomLaunchMessage = "ZOOM // OPEN OR FOCUS REQUESTED";
        return run("zoomActivate", ["zoom-activate"]);
    }

    function webcamPhoto() {
        if(!menuOpen||activeView!=="webcam"||recording||!webcamDevices.includes(webcamDevice))return false;
        return run("webcamPhoto", ["webcam-photo", "--device", webcamDevice]);
    }

    function startRecording(mode) {
        if (busy || recording) return false;
        if(mode==="webcam"&&(!menuOpen||activeView!=="webcam"||!webcamDevices.includes(webcamDevice)))return false;
        return run("recordStart", ["record-start", mode, "--device", webcamDevice].concat(mode==="webcam"&&webcamRecordAudio?["--audio"]:[]));
    }

    function stopRecording() {
        if (busy || !recording) return false;
        return run("recordStop", ["record-stop"]);
    }

    function previewCleanup() {
        trashPreview = null;
        return run("preview", ["preview-trash"]);
    }

    function confirmCleanup() {
        const plan = trashPreview;
        if (busy || !plan || !plan.planId || plan.count <= 0)
            return false;
        // This action can move files, unlike gallery and preview. Never
        // invoke it from a timer, page change, or automatic action.
        const id = plan.planId;
        trashPreview = null;
        return run("trash", ["trash", id, "MOVE_TO_TRASH"]);
    }

    // Trash++ U7 // Only the Desktop preview's final explicit click enters
    // the shared request deck. No paths or arbitrary operations are accepted
    // from the generic component. Camera's original one-use Desktop plan
    // remains the sole scope/authorization check for recoverable GIO Trash.
    function reviewDesktopCameraTrash(ownerId, resourceId, expectedRevision) {
        const plan = trashPreview;
        if (ownerId !== "camera-gio"
                || resourceId !== "camera-desktop-screenshots"
                || !/^[0-9a-f]{32}$/.test(expectedRevision)
                || !hostedCleanupActive || activeView !== "cleanup"
                || cleanupTechnique !== "desktop" || cleanupQueueOpen
                || busy || nativeRegionSelecting || zoomWebBusy
                || !plan || String(plan.planId || "") !== expectedRevision
                || plan.source !== "Desktop screenshot-like PNG/JPEG/WEBP"
                || !Number.isInteger(plan.count)
                || plan.count < 1 || plan.count > 20000
                || typeof plan.bytes !== "number"
                || !Number.isFinite(plan.bytes) || plan.bytes < 0)
            return false;
        // The existing method consumes the preview UI state and delegates
        // to the original plan-ID/confirmation Camera backend.
        return confirmCleanup();
    }

    function consume(raw) {
        const action = pendingAction;
        if (!action)
            return;
        pendingAction = "";
        busy = false;
        // Restore the Camera surface only after slurp has exited, including
        // cancel and backend-error paths.
        if (action === "capture")
            nativeRegionSelecting = false;
        let payload = null;
        try { payload = JSON.parse(String(raw || "").trim()); }
        catch (error) {
            setReadPhase(action,"failure");
            feedback = "CAMERA // INVALID BACKEND RESPONSE";
            if (action === "capture")
                menuOpen = true;
            return;
        }
        if (!payload || payload.ok !== true) {
            setReadPhase(action,"failure");
            if (action === "zoomOpen" || action === "zoomActivate") {
                zoomLaunchCheckTimer.stop();
                zoomLaunchState = "FAILED";
                zoomLaunchMessage = payload
                    && payload.error === "ZOOM_START_EXITED_NONZERO"
                    ? "ZOOM // PROCESS EXITED WITH ERROR "
                      + String(payload.exitCode || "UNKNOWN")
                      + " // TRY TERMINAL COMMAND BELOW"
                    : "ZOOM // LAUNCH FAILED // CHECK TERMINAL DIAGNOSTICS";
            }
            if (action === "zoomInstall") {
                const error = String(payload && payload.error || "INSTALL_UNAVAILABLE");
                zoomInstallChoice = "";
                zoomSetupVisible = true;
                zoomInstallNotice = error === "ZOOM_RPM_NOT_DOWNLOADED"
                    ? "RPM NOT FOUND // DOWNLOAD OFFICIAL FEDORA RPM TO ~/Downloads/"
                    : error === "ZOOM_RPM_SIGNATURE_UNVERIFIED"
                      ? "RPM SIGNATURE NOT VERIFIED // IMPORT ZOOM'S OFFICIAL KEY FIRST"
                      : error === "RPM_INSTALL_TIMEOUT_CHECK_DEPLOYMENT"
                        || error === "FLATPAK_INSTALL_TIMEOUT_CHECK_STATUS"
                        ? "INSTALL STATUS UNCERTAIN // RECHECK BEFORE RETRYING"
                        : "INSTALL FAILED // " + error;
            }
            if ((action === "zoomOpen" || action === "zoomActivate")
                    && payload && payload.error === "ZOOM_CLIENT_NOT_INSTALLED") {
                zoomClientStatus = {available: false, client: "none"};
                zoomSetupVisible = true;
                zoomLaunchMessage = "ZOOM // CLIENT NOT INSTALLED // SEE SETUP OPTIONS";
                feedback = zoomLaunchMessage;
                return;
            }
            feedback = action === "trashBatchNow"
                       ? "TRASH // NOT MOVED // "
                         + String(payload && payload.error || "ACTION_FAILED")
                       : "CAMERA // " + String(payload && payload.error || "ACTION_FAILED");
            if (action === "capture")
                menuOpen = true;
            if(action==="recordStop"&&["NOT_RECORDING","RECORDING_EMPTY"].includes(payload?.error)){recording=false;recordingMode="";}
            return;
        }
        if (action === "zoomEnter") {
            zoomClientStatus = {
                available: payload.installed === true,
                client: payload.client || "none",
                installation: payload.installation || "none"
            };
            zoomSetupVisible = payload.installed !== true;
            if (payload.launch === "NOT_INSTALLED") {
                zoomLaunchState = "NOT_INSTALLED";
                zoomLaunchMessage = "ZOOM // NOT INSTALLED // USE DOWNLOAD ABOVE";
            } else if (payload.launch === "FAILED") {
                zoomLaunchState = "FAILED";
                zoomLaunchMessage = "ZOOM // START FAILED // "
                                  + String(payload.launchError || "UNAVAILABLE");
            } else if (payload.launch === "ALREADY_RUNNING") {
                zoomLaunchState = payload.windowState === "VISIBLE"
                    ? "VISIBLE" : payload.windowState === "OTHER_WORKSPACE"
                      ? "OTHER_WORKSPACE" : "RUNNING_NO_WINDOW";
                zoomLaunchMessage = zoomLaunchState === "VISIBLE"
                    ? "ZOOM // VISIBLE WINDOW FOUND"
                    : zoomLaunchState === "OTHER_WORKSPACE"
                      ? "ZOOM // WINDOW ON ANOTHER WORKSPACE"
                      : "ZOOM // PROCESS RUNNING // NO WINDOW DETECTED";
            } else {
                zoomLaunchState = "UNVERIFIED";
                zoomLaunchMessage = "ZOOM // STARTED REQUEST // VERIFYING WINDOW";
            }
            feedback = zoomLaunchMessage;
            Qt.callLater(function() {
                if (!camera.busy && camera.menuOpen && camera.activeView === "zoom")
                    camera.run("zoomConnectivity", ["zoom-connectivity"]);
            });
        } else if (action === "zoomConnectivity") {
            zoomInternetState = payload.internet;
            zoomServiceState = payload.zoomService;
            zoomLastChecked = payload.checkedAt || "";
            if (camera.zoomLaunchState !== "NOT_INSTALLED")
                zoomLaunchCheckTimer.restart();
        } else if (action === "zoomInstall") {
            zoomInstallChoice = "";
            if (payload.restartRequired) {
                zoomInstallNotice = "OFFICIAL ZOOM RPM STAGED // REBOOT REQUIRED";
                feedback = "ZOOM // SYSTEM DEPLOYMENT STAGED // NO AUTOMATIC REBOOT";
            } else {
                zoomInstallNotice = "ZOOM FLATPAK INSTALLED // RECHECKING";
                feedback = "ZOOM // USER FLATPAK INSTALLED";
                Qt.callLater(function() {
                    if (!camera.busy && camera.activeView === "zoom")
                        camera.run("zoomStatus", ["zoom-status"]);
                });
            }
        } else if (action === "zoomStatus") {
            if(typeof payload.available!=="boolean") {setReadPhase(action,"failure"); feedback="CAMERA // INVALID ZOOM STATUS";return;}
            zoomClientStatus = payload;
            setReadPhase(action,"success");
            zoomSetupVisible = !payload.available;
            feedback = payload.available ? "ZOOM // CLIENT DETECTED // ACCOUNT UNVERIFIED"
                                         : "ZOOM // NOT INSTALLED // SETUP OPTIONS BELOW";
            if (payload.available)
                Qt.callLater(function() {
                    if (!camera.busy && camera.menuOpen && camera.activeView === "zoom")
                        camera.run("zoomEnter", ["zoom-enter"]);
                });
        } else if (action === "zoomOpen") {
            zoomLaunchState = "UNVERIFIED";
            zoomLaunchMessage = "ZOOM // LAUNCH SUBMITTED // WINDOW NOT VERIFIED YET";
            feedback = "ZOOM // START COMMAND ACCEPTED // CHECKING WINDOW";
            zoomLaunchCheckTimer.restart();
        } else if (action === "zoomActivate") {
            if (payload.client === "native" || payload.client === "flatpak") {
                zoomClientStatus = {available:true,client:payload.client,installation:payload.installation || "none"};
                zoomSetupVisible = false;
            }
            if (payload.activation === "WINDOW_FOCUSED") {
                zoomLaunchState = "VISIBLE";
                zoomLaunchMessage = "ZOOM // EXISTING WINDOW FOCUSED";
            } else {
                zoomLaunchState = "UNVERIFIED";
                zoomLaunchMessage = "ZOOM // OPEN REQUESTED // WINDOW NOT YET CONFIRMED";
                zoomLaunchCheckTimer.restart();
            }
            feedback = zoomLaunchMessage;
        } else if (action === "zoomLaunchCheck") {
            zoomLaunchObservation = payload;
            if (payload.windowState === "VISIBLE") {
                zoomLaunchState = "VISIBLE";
                zoomLaunchMessage = "ZOOM // WINDOW VISIBLE // READY TO USE";
            } else if (payload.windowState === "OTHER_WORKSPACE") {
                zoomLaunchState = "OTHER_WORKSPACE";
                zoomLaunchMessage = "ZOOM // WINDOW FOUND ON ANOTHER WORKSPACE";
            } else if (payload.flatpakRunning === true) {
                zoomLaunchState = "RUNNING_NO_WINDOW";
                zoomLaunchMessage = "ZOOM // FLATPAK RUNNING // WINDOW NOT DETECTED";
            } else if (payload.windowState === "UNKNOWN") {
                zoomLaunchState = "UNKNOWN";
                zoomLaunchMessage = "ZOOM // COMPOSITOR WINDOW CHECK UNAVAILABLE";
            } else {
                zoomLaunchState = "NOT_FOUND";
                zoomLaunchMessage = "ZOOM // NO WINDOW FOUND // SEE TERMINAL DIAGNOSTICS";
            }
            feedback = zoomLaunchMessage;
        } else if (action === "status") {
            if(!Array.isArray(payload.videoDevices) || !payload.recording) {setReadPhase(action,"failure");feedback="CAMERA // INVALID TOOL STATUS";return;}
            statusReport = payload;
            setReadPhase(action,"success");
            if(!webcamDevices.includes(webcamDevice))webcamDevice="";
            recording = payload.recording && payload.recording.recording === true;
            recordingMode = recording ? payload.recording.mode : "";
            feedback = "CAMERA // TOOL STATUS READY";
        } else if (action === "recordStart") {
            recording = true;
            recordingMode = payload.mode;
            feedback = "RECORDING // " + payload.mode.toUpperCase() + " // PRESS STOP TO SAVE";
        } else if (action === "recordStop") {
            recording = false;
            recordingMode = "";
            feedback = "RECORDING SAVED // " + payload.name;
            activeView = "gallery";
            galleryMediaFilter = "videos";
            Qt.callLater(function() { camera.loadGallery(false); });
        } else if (action === "webcamPhoto") {
            if(webcamShutterSound&&!cameraTestTransport&&webcamShutter.item?.status===SoundEffect.Ready)webcamShutter.item.play();
            feedback = "WEBCAM PHOTO SAVED // " + payload.name;
            activeView = "gallery";
            galleryMediaFilter = "webcam";
            Qt.callLater(function() { camera.loadGallery(false); });
        } else if (action === "capture") {
            feedback = "CAPTURE SAVED // " + payload.name;
            menuOpen = true;
            activeView = "gallery";
            galleryMediaFilter = "screenshots";
            galleryShotsOnly = false;
            gallerySearch.text = "";
            gallerySearchDebounce.stop();
            pendingCaptureGalleryPath = String(payload.path || "");
            Qt.callLater(function() { camera.loadGallery(false, "gallery"); });
        } else if (action === "gallery") {
            if(!Array.isArray(payload.files) || !Number.isSafeInteger(payload.total) || payload.total < 0
                    || !Number.isSafeInteger(payload.page) || payload.page < 0) {setReadPhase(action,"failure");feedback="CAMERA // INVALID GALLERY RESPONSE";return;}
            const page = Number(payload.page || 0);
            galleryFiles = page > 0
                ? galleryFiles.concat(payload.files || [])
                : (payload.files || []);
            galleryPageIndex = page;
            galleryTotal = Number(payload.total || 0);
            galleryHasMore = payload.hasMore === true;
            galleryScanTruncated = payload.truncated === true;
            setReadPhase(action,"success");
            if (galleryRequestedView === "gallery" && page === 0 && pendingCaptureGalleryPath) {
                const captureIndex = galleryFiles.findIndex(row => row.path === pendingCaptureGalleryPath);
                pendingCaptureGalleryPath = "";
                if (captureIndex >= 0 && activeView === "gallery") {
                    selectImage(galleryFiles[captureIndex]);
                    Qt.callLater(function() { photoList.positionViewAtIndex(captureIndex, ListView.Contain); });
                }
            }
            feedback = "GALLERY // " + galleryFiles.length + "/" + galleryTotal
                       + (galleryScanTruncated ? " // SCAN LIMIT REACHED" : "");
            // If the user typed while scanning, run the newest query next.
            if ((galleryRequestedView === "cleanup"
                  ? cleanupSearchQuery.trim() !== galleryRequestedQuery
                     || cleanupCustomFolder !== galleryRequestedFolder
                     || cleanupMediaFilter !== galleryRequestedMediaFilter
                  : gallerySearch.text.trim() !== galleryRequestedQuery
                     || galleryCustomFolder !== galleryRequestedFolder
                     || galleryShotsOnly !== galleryRequestedShotsOnly
                     || galleryMediaFilter !== galleryRequestedMediaFilter))
                gallerySearchDebounce.restart();
        } else if (action === "previewBatch") {
            if (batchMode && activeView === "cleanup"
                    && batchReviewKey === JSON.stringify(batchPaths)
                    && cleanupCustomFolder === galleryRequestedFolder) {
                batchPreview = payload;
                feedback = "BATCH // REVIEW " + payload.count
                           + " FILES // NO FILES MOVED";
            }
        } else if (action === "trashBatch" || action === "trashBatchNow") {
            batchReceipt = "TRASH // MOVED " + payload.moved
                           + " // SKIPPED " + payload.skipped
                           + " // FAILED " + payload.failed;
            feedback = batchReceipt
                       + (payload.trashError ? " // " + payload.trashError : "");
            // Preserve paths that could not be moved so the user can
            // remove/re-review them. Never imply all files were trashed
            // when the backend reports a partial result.
            batchPaths = Array.isArray(payload.unmovedPaths)
                         ? payload.unmovedPaths.slice() : [];
            batchReviewKey = "";
            batchPreview = null;
            // Successful empty queue goes away immediately. Only unresolved
            // skipped/failed items stay visible for another action.
            cleanupQueueOpen = batchPaths.length > 0;
            swipeIndex = 0;
            swipeHistory = [];
            huntHistory = [];
            huntTargets = [];
            huntPaused = true;
            huntScoped = false;
            huntHitFlash = false;
            huntShotEffect = null;
            huntAutoPending = false;
            Qt.callLater(function() { camera.loadGallery(false, "cleanup"); });
        } else if (action === "previewSelected") {
            if (payload.path === selectedPath) {
                selectedTrashPreview = payload;
                feedback = "CONFIRM // MOVE ONE IMAGE TO TRASH";
            }
        } else if (action === "trashSelected") {
            selectedPath = "";
            selectedRecord = null;
            selectedTrashPreview = null;
            lastTrashReceipt = "MOVED TO TRASH // " + payload.name;
            feedback = lastTrashReceipt;
            // Always refresh after the confirmed file is moved.
            Qt.callLater(function() { camera.loadGallery(false); });
        } else if (action === "preview") {
            trashPreview = payload;
            feedback = "PREVIEW // " + payload.count
                       + " SCREENSHOT-LIKE DESKTOP IMAGES // NOTHING MOVED";
        } else if (action === "trash") {
            feedback = "TRASH // MOVED " + payload.moved
                       + " // SKIPPED " + payload.skipped
                       + " // FAILED " + payload.failed;
            // Keep the receipt visible in the cleanup view.
        }
    }

    property real usbCPatchTopReservation: 0
    readonly property var usbCPatchPort: {
        const pose = usbCReceptacle.poseIn(camera.contentItem,Qt.point(camera.margins.left,camera.margins.top + camera.usbCPatchTopReservation));
        return {
            id: "camera:usb-c", connector: "usb-c",
            point: pose?.point ?? Qt.point(-1,-1),
            outward: pose?.outward ?? Qt.point(0,-1), visible: !!pose && usbCReceptacle.visible, screen: camera.screen
        };
    }
    MediaDeckUsbCSocket {
        id: usbCReceptacle

        objectName: "cameraUsbCSocket"
        source: "../assets/icons/hifi-usbc-receptacle.svg"
        sourceSize: Qt.size(66, 17)
        width: 33
        height: 8.1
        x: frame.x + (frame.width - width) / 2
        y: frame.y - height + .15
        visible: camera.menuOpen && !camera.nativeRegionSelecting && frame.visible && y >= 0
        z: 3
        Accessible.role: Accessible.Graphic
        Accessible.name: "Camera USB-C receptacle (visual only)"
    }

    readonly property var rcaPatchPorts: cameraRcaBank.patchPorts
    MediaDeckExternalRcaBank {
        id: cameraRcaBank
        hostId: "camera"
        portRole: "out"
        outputScreen: camera.screen
        exposed: camera.menuOpen && !camera.nativeRegionSelecting && frame.visible
            && frame.height >= height + 24
        wall: frame.x + frame.width
        railTop: frame.y + Math.round((frame.height - height) / 2)
        windowOrigin: Qt.point(camera.margins.left,camera.margins.top + camera.usbCPatchTopReservation)
        z: 3
    }

    implicitWidth: frameWidth + glowGutter + rcaRightGutter
    implicitHeight: frameHeight + frameTopInset + bottomScreenGap
    anchors { top: true; bottom: false; left: true; right: false }
    // All three modes' visible frames begin at y=9, matching Finance and
    // other standard menus rather than the former y=103 Camera position.
    // Preserve Camera's original compact horizontal position.
    function defaultCameraOrigin(){
        return Qt.point(chassisLevel === "compact"
              ? Math.max(0, Math.min(54, viewportWidth - implicitWidth))
              : FinanceChassisPolicy.leftMargin(chassisLevel, dockCenterX, viewportWidth, implicitWidth),0);
    }
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"camera";geometryStore:camera.geometryStore;outputScreen:camera.screen;open:camera.menuOpen
        movable:camera.chassisLevel!=="fullscreen"&&!camera.nativeRegionSelecting
        footprint:({width:camera.implicitWidth,height:camera.implicitHeight})
        usableArea:camera.screen?({x:0,y:0,width:camera.screen.width,height:camera.screen.height}):null
        defaultOrigin:camera.defaultCameraOrigin()
        allowedLevels:FinanceChassisPolicy.levels;storedLevel:camera.chassisLevel
        restoreLevel:level=>{camera.chassisLevel=level;return true;}
    }
    margins {
        top: placement.top
        left: placement.left
    }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus:
        menuOpen && !zoomWebVisualHeld ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // Avoid keyboard focus thrash during routine browser geometry changes.
    // The actual input cutout remains guarded by live zoomWebDocked.
    focusable: menuOpen && !zoomWebVisualHeld
    color: "transparent"
    surfaceFormat.opaque: false
    visible: !camera.nativeRegionSelecting
    mask: Region {
        x: camera.glowGutter
        y: camera.frameTopInset
        width: camera.menuOpen ? camera.frameWidth : 0
        height: camera.menuOpen ? camera.frameHeight : 0
        Region {
            // Coordinates relative to the enclosing frame input region.
            // No hole until the browser actor and exact bay are confirmed.
            x: camera.zoomActorLeft
            y: camera.zoomInputTop
            width: camera.zoomWebDocked ? camera.zoomActorWidth : 0
            height: camera.zoomWebDocked ? camera.zoomInputHeight : 0
            intersection: Intersection.Subtract
        }
    }

    // Read-only status check after an explicit launch. No retries or hidden
    // background Zoom starts; the user can click CHECK WINDOW again later.
    // Connectivity is sampled on Zoom entry only. Background HEAD retries
    // made the indicators oscillate despite a working local desktop.
    // Another mode-entry performs a new snapshot; no active network poller.

    Timer {
        id: zoomLaunchCheckTimer
        interval: 4000
        repeat: false
        onTriggered: {
            if (camera.menuOpen && camera.activeView === "zoom" && !camera.busy)
                camera.checkZoomWindow();
        }
    }

    Timer {
        id: zoomWebFollowTargetDebounce
        interval: 90
        repeat: false
        onTriggered: camera.sendZoomFollowTarget()
    }
    Timer {
        id: zoomWebRealign
        interval: 240
        repeat: false
        onTriggered: {
            if (camera.menuOpen && camera.activeView === "zoom" && camera.zoomSurface === "web") {
                if (camera.zoomWebBusy)
                    zoomWebRealign.restart();
                else
                    camera.enterZoomWeb();
            }
        }
    }
    Process {
        id: zoomWebProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: camera.consumeZoomWeb(this.text)
        }
        onExited: function(code, status) {
            // Collector may finish just after process exit. Fall closed if
            // malformed or absent JSON left the host action busy.
            Qt.callLater(function() {
                if (camera.zoomWebBusy) {
                    const retry = camera.zoomWebNeedsRealign;
                    camera.zoomWebBusy = false;
                    camera.zoomWebDocked = false;
                    camera.zoomWebNeedsRealign = false;
                    camera.zoomWebState = retry ? "REALIGNING_WEB_APP"
                                               : "WEB_HOST_PROCESS_UNVERIFIED";
                    if (retry && camera.menuOpen && camera.activeView === "zoom" && camera.zoomSurface === "web")
                        zoomWebRealign.restart();
                }
            });
        }
    }
    // The same direct Sway IPC transport used by Social keeps the actual
    // browser actor in Camera's latest viewport, not just a QML cutout.
    Process {
        id: zoomFollowProcess
        command: ["python3", "-I", "-B",
                  Quickshell.shellPath("scripts/camera/ZoomWebFollow.py"),
                  "--identity", camera.zoomWebIdentity]
        running: false
        stdinEnabled: true
        stdout: SplitParser {
            onRead: function(data) {
                camera.consumeZoomFollow(String(data || "").trim());
            }
        }
        onStarted: camera.sendZoomFollowTarget()
        onExited: function(code, status) {
            if (camera.menuOpen && camera.activeView === "zoom") {
                camera.zoomWebDocked = false;
                camera.zoomWebVisualHeld = false;
                camera.zoomWebState = "FOLLOWER // EXITED";
            }
        }
    }
    Process {
        id: zoomWebHideProcess
        running: false
    }

    Process {
        id: cameraProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if(camera.isReadAction(camera.pendingAction)) {
                    camera.readResponseText=this.text;
                    camera.readResponseStreamed=true;
                    camera.settleReadResponse();
                } else camera.consume(this.text);
            }
        }
        onExited: function(code, status) {
            const action = camera.pendingAction;
            if(camera.isReadAction(action)) {
                camera.readResponseCode=code;camera.readResponseExited=true;
                camera.settleReadResponse();return;
            }
            // The collector normally clears pendingAction on a JSON result.
            // Missing interpreter/abrupt process failures must not wedge
            // all future buttons in a permanent busy state.
            Qt.callLater(function() {
                if (camera.pendingAction === action && camera.busy) {
                    camera.pendingAction = "";
                    camera.busy = false;
                    camera.feedback = "CAMERA // BACKEND PROCESS UNAVAILABLE";
                    if (action === "zoomInstall") {
                        camera.zoomInstallNotice = "INSTALL RESULT UNKNOWN // CHECK ZOOM STATUS";
                        camera.zoomSetupVisible = true;
                    }
                    if (action === "capture") {
                        camera.nativeRegionSelecting = false;
                        camera.menuOpen = true;
                    }
                }
            });
        }
    }

    Timer {
        id: shutterDelay
        // Allow the Camera layer-shell surface to fully unmap before slurp
        // requests compositor focus. Other screenshot modes are unaffected.
        interval: 350
        repeat: false
        onTriggered: camera.run("capture", ["capture", camera.captureMode])
    }

    Timer {
        id: gallerySearchDebounce
        interval: 330
        repeat: false
        onTriggered: {
            if ((camera.activeView === "gallery"
                    || camera.activeView === "cleanup") && !camera.busy)
                camera.loadGallery(false);
        }
    }

    // Scroll through old screenshots continuously. Only fetch the next
    // bounded page on reaching the end, and keep a visible manual fallback.
    Timer {
        id: galleryAutoNext
        interval: 120
        repeat: false
        onTriggered: {
            if ((camera.activeView === "gallery"
                    || camera.activeView === "cleanup") && !camera.busy
                    && camera.galleryHasMore)
                camera.loadGallery(true);
        }
    }

    WindowPanelFrame {
        id: frame
        anchors.fill: parent
        anchors.leftMargin: camera.glowGutter
        anchors.rightMargin: camera.rcaRightGutter
        anchors.topMargin: camera.frameTopInset
        anchors.bottomMargin: camera.bottomScreenGap
        visible: camera.menuOpen
        focus: camera.menuOpen
        fillColor: Colors.black
        // Expose the web app ONLY through a compositor-measured slot.
        // Clipping applies to Camera's own QML content, not the separate
        // Sway browser actor; retain its explicitly verified geometry.
        fillOpacity: camera.zoomWebVisualHeld ? 0.0 : 0.97
        clipContent: camera.zoomWebVisualHeld
        borderColor: Colors.cyan
        borderWidth: 1
        glowVisible: camera.menuOpen
        glowColor: Colors.magenta
        managed: true
        widgetName: "CAMERA"
        widgetHeading: (camera.activeView === "zoom" ? "CAMERA // ZOOM " + (camera.zoomSurface === "web" ? "WEB" : "APP")
                        : camera.activeView === "magick" ? "CAMERA // MAGICK" : camera.activeView === "machine" ? "CAMERA // MACHINE" : "CAMERA // CAPTURE + LIBRARY")
                       + " [" + camera.chassisLevel.toUpperCase() + "]"
        managedHeadingColor: Colors.magenta
        managedDividerColor: Colors.cyan
        soulExplanation: "Camera captures and reads local media; Zoom is a separately measured browser. Existing capture and cleanup owners retain authority."
        prismExplanation: "Cyan frames Camera; magenta identifies the active view. Yellow marks read-only refresh."
        currentSize: camera.chassisLevel
        sizeOptions: FinanceChassisPolicy.levels.map(level => ({
            id: level, label: level === "fullscreen" ? "FULL" : level.toUpperCase()
        }))
        onManagedSizeRequested: level => camera.requestChassisLevel(level)
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:camera.screen?camera.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"cameraPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!camera.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        reloadSupported: true
        reloadLoadingArtwork: camera.activeView === "capture" || camera.activeView === "webcam" || camera.activeView === "gallery"
        reloadLoadingPhase: camera.readLifecycle(camera.activeView === "gallery"?"gallery":"status").phase
        reloadAvailable: camera.menuOpen && !camera.busy
                         && (camera.activeView === "capture" || camera.activeView === "webcam" || camera.activeView === "gallery")
        managedReloadAccessibleName: camera.activeView === "capture" || camera.activeView === "webcam"
                     ? "Resync local Camera device status" : "Refresh local Camera gallery"
        onManagedReloadRequested: camera.refreshVisibleCamera()
        onManagedCloseRequested: camera.menuOpen = false
        managedHeaderExtras: camera.activeView === "zoom" ? zoomDownloadComponent : null
        Component {
            id: zoomDownloadComponent
            Item {
                implicitWidth: 102
                ActionButton {
                    width: 102
                    anchors.verticalCenter: parent.verticalCenter
                    height: 31
                    label: "↓ DOWNLOAD"
                    labelPixelSize: 10
                    accentColor: Colors.magenta
                    onLeftClicked: {
                        if (camera.zoomWebDocked)
                            camera.hideZoomWeb();
                        camera.zoomSetupVisible = !camera.zoomSetupVisible;
                        if (!camera.zoomSetupVisible && camera.activeView === "zoom" && camera.zoomSurface === "web")
                            camera.enterZoomWeb();
                    }
                }
            }
        }
        // Keep native viewport and backing frame-local; contextual menus
        // are raised above the existing controls and backing.
        Component.onCompleted: managedChrome.z = 1
        Shortcut{sequence:"Tab";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable;onActivated:camera.cycleCameraMode(1)}
        Shortcut{sequence:"Shift+Tab";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable;onActivated:camera.cycleCameraMode(-1)}
        Shortcut{sequence:"Ctrl+G";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable&&!camera.busy;onActivated:camera.toggleGallery()}
        Shortcut{sequences:["Ctrl+?","Ctrl+Shift+/","Ctrl+Shift+?"];context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable;onActivated:camera.openCameraSettings("shortcuts")}
        Shortcut{sequence:"P";context:Qt.WindowShortcut;enabled:camera.webcamShortcutAvailable;onActivated:webcamPaneLoader.item.chooseMode("photo")}
        Shortcut{sequence:"R";context:Qt.WindowShortcut;enabled:camera.webcamShortcutAvailable;onActivated:webcamPaneLoader.item.chooseMode("video")}
        Shortcut{sequence:"T";autoRepeat:false;context:Qt.WindowShortcut;enabled:camera.webcamShortcutAvailable;onActivated:webcamPaneLoader.item.trigger()}
        Shortcut{sequence:"C";autoRepeat:false;context:Qt.WindowShortcut;enabled:camera.webcamShortcutAvailable;onActivated:camera.webcamGuideLines=!camera.webcamGuideLines}
        Shortcut{sequence:"Left";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable&&camera.activeView!=="zoom";onActivated:camera.activeView==="gallery"?camera.moveGallerySelection(-1):cameraContentKeys.move(-1,0)}
        Shortcut{sequence:"Right";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable&&camera.activeView!=="zoom";onActivated:camera.activeView==="gallery"?camera.moveGallerySelection(1):cameraContentKeys.move(1,0)}
        Shortcut{sequence:"Up";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable&&camera.activeView!=="zoom";onActivated:camera.activeView==="gallery"?camera.moveGallerySelection(-1):cameraContentKeys.move(0,-1)}
        Shortcut{sequence:"Down";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable&&camera.activeView!=="zoom";onActivated:camera.activeView==="gallery"?camera.moveGallerySelection(1):cameraContentKeys.move(0,1)}
        Shortcut{sequence:"Return";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable&&cameraContentKeys.hasContentSelection;onActivated:cameraContentKeys.activate()}
        Shortcut{sequence:"Enter";context:Qt.WindowShortcut;enabled:camera.cameraShortcutAvailable&&cameraContentKeys.hasContentSelection;onActivated:cameraContentKeys.activate()}

        Keys.onPressed:event=>{
            if(!camera.cameraShortcutAvailable)return;
            const ctrl=(event.modifiers&Qt.ControlModifier)!==0;
            const shift=(event.modifiers&Qt.ShiftModifier)!==0;
            const other=(event.modifiers&(Qt.AltModifier|Qt.MetaModifier))!==0;
            if(other)return;
            if(ctrl&&(event.key===Qt.Key_Question||shift&&event.key===Qt.Key_Slash)){
                if(!event.isAutoRepeat)camera.openCameraSettings("shortcuts");event.accepted=true;return;
            }
            if(ctrl&&!shift&&event.key===Qt.Key_G){if(!event.isAutoRepeat)camera.toggleGallery();event.accepted=true;return;}
            if(ctrl)return;
            if(event.key===Qt.Key_Tab||event.key===Qt.Key_Backtab){if(!event.isAutoRepeat)camera.cycleCameraMode(shift||event.key===Qt.Key_Backtab?-1:1);event.accepted=true;return;}
            if(shift)return;
            if(camera.webcamShortcutAvailable&&[Qt.Key_P,Qt.Key_R,Qt.Key_T,Qt.Key_C].includes(event.key)){
                if(!event.isAutoRepeat){
                    if(event.key===Qt.Key_P)webcamPaneLoader.item.chooseMode("photo");
                    else if(event.key===Qt.Key_R)webcamPaneLoader.item.chooseMode("video");
                    else if(event.key===Qt.Key_T)webcamPaneLoader.item.trigger();
                    else camera.webcamGuideLines=!camera.webcamGuideLines;
                }
                event.accepted=true;return;
            }
            if(camera.activeView==="zoom")return;
            if([Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(event.key)){
                if(camera.activeView==="gallery")camera.moveGallerySelection(event.key===Qt.Key_Left||event.key===Qt.Key_Up?-1:1);
                else cameraContentKeys.handleDirectionKey(event.key,event.modifiers);
                event.accepted=true;
            }else if((event.key===Qt.Key_Return||event.key===Qt.Key_Enter)&&cameraContentKeys.hasContentSelection){
                if(!event.isAutoRepeat)cameraContentKeys.activate();event.accepted=true;
            }
        }
        Keys.onEscapePressed: function(event) {
            if(camera.cameraSettingsOpen){camera.closeCameraSettings();event.accepted=true;return;}
            if (camera.activeView==="webcam"&&webcamPaneLoader.item?.cancelContext()) {event.accepted=true;return;}
            if (camera.activeFocusItem
                    && camera.activeFocusItem !== frame) {
                camera.activeFocusItem.focus = false;
            } else if (!frame.dismissMenus()) {
                camera.menuOpen = false;
            }
            event.accepted = true;
        }

        CameraSettingsPopup{
            id:cameraSettings
            parent:frame
            x:Math.max(6,Math.min(frame.width-width-6,20))
            width:Math.min(Math.max(0,frame.width-12),255)
            cameraOwner:camera
        }
        WidgetContentKeyboardNavigator {
            id:cameraContentKeys
            anchors.fill:parent
            contentRoot:cameraPage
            navigationActive:camera.cameraShortcutAvailable&&camera.activeView!=="gallery"&&camera.activeView!=="zoom"
        }
        Rectangle {
            // Preserve opaque chrome above and below the live browser bay.
            x: 0
            y: 0
            width: parent.width
            height: camera.zoomActorTop
            color: Colors.black
            visible: camera.zoomWebVisualHeld
        }
        Rectangle {
            x: 0
            y: camera.zoomActorTop + camera.zoomActorHeight
            width: parent.width
            height: Math.max(0, parent.height - y)
            color: Colors.black
            visible: camera.zoomWebVisualHeld
        }

        // The native browser intentionally has a 2px inset on EACH side.
        // With frame.fillOpacity=0, those strips otherwise expose whichever
        // unrelated desktop windows happen to be behind Camera. Seal only
        // the frame-local perimeter; never draw outside the Camera surface.
        // The external browser window and the mask remain untouched.
        Rectangle {
            id: zoomWebLeftEdgeSeal
            x: 0
            y: camera.zoomActorTop
            width: Math.max(0, camera.zoomActorLeft)
            height: Math.max(0, camera.zoomActorHeight)
            color: Colors.black
            visible: camera.zoomWebVisualHeld
        }
        Rectangle {
            id: zoomWebRightEdgeSeal
            x: camera.zoomActorLeft + camera.zoomActorWidth
            y: camera.zoomActorTop
            width: Math.max(0, frame.width - x)
            height: Math.max(0, camera.zoomActorHeight)
            color: Colors.black
            visible: camera.zoomWebVisualHeld
        }

        // One frame-owned viewport for the real web actor, its input mask
        // and the local fallback UI. It is independent of cameraPage's
        // size/visibility, so the browser fills the body in every chassis.
        Item {
            id: zoomViewport
            // Zoom is a separate physical Sway guest. Fit its client to the
            // frame's inner edges rather than the narrower content Column,
            // and keep the actual browser, mask and host on this one rect.
            // Keep controls in their #1505 positions. Lift the physical
            // browser 13px total (8px previous + 5px additional) in all three
            // sizes. Its bottom follows the Zoom-mode Camera frame itself.
            // The opaque deck covers its small overlap and the input mask
            // stays clamped below the buttons. Follower uses this same rect.
            x: camera.zoomWebEdgeInset
            y: camera.zoomControlDeckBottom + camera.zoomDeckGap
               - camera.zoomBrowserRise
            width: Math.max(0, frame.width - 2 * camera.zoomWebEdgeInset)
            // The browser ends at the normal 1px bottom frame inset.
            // The 4px opaque gutter was removed by shortening the outer
            // Zoom-only Camera frame, NOT by enlarging the physical guest.
            // Strict Sway physical-bottom verification remains in effect.
            height: Math.max(0, frame.height - y - camera.zoomBayBottom
                             - camera.zoomGuestBottomClearance)
            visible: camera.menuOpen && camera.activeView === "zoom"

            Flickable {
                id: zoomPage
                anchors.fill: parent
                visible: camera.activeView === "zoom" && !camera.zoomWebVisualHeld
                clip: true
                contentHeight: zoomContent.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: zoomContent
                    width: zoomPage.width
                    spacing: 12

                    GohuText {
                        width: parent.width
                        color: Colors.yellow
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        text: camera.zoomSurface === "web" ? "ZOOM WEB // " + camera.zoomWebState
                              + " // Login and Join/New Meeting live in the hosted browser view when docked."
                              : "ZOOM APP // LEFT CLICK NATIVE • RIGHT CLICK WEB"
                    }
                    GohuText {
                        width: parent.width
                        visible: camera.zoomWebRectDelta !== null
                        color: Colors.orange
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        text: camera.zoomWebRectDelta
                              ? "DOCK DELTA // X " + camera.zoomWebRectDelta[0]
                                + " / Y " + camera.zoomWebRectDelta[1]
                                + " / W " + camera.zoomWebRectDelta[2]
                                + " / H " + camera.zoomWebRectDelta[3]
                              : ""
                    }

                    ResetButton {
                        width: parent.width
                        height: 38
                        label: "RETRY ZOOM WEB HOST"
                        labelPixelSize: 11
                        accentColor: Colors.magenta
                        available: !camera.zoomWebBusy
                        onLeftClicked: camera.openZoomWebMode()
                    }
                    Row {
                        id: zoomHeaderRow
                        width: parent.width
                        height: 35
                        spacing: 8
                        GohuText {
                            width: parent.width - 136
                            height: 33
                            font.pixelSize: 16
                            color: Colors.magenta
                            verticalAlignment: Text.AlignVCenter
                            text: "ZOOM // MEETINGS"
                        }
                        ActionButton {
                            width: 128
                            height: 33
                            label: "↓ DOWNLOAD"
                            visible: false // Canonical control is the Camera top-right header.
                            labelPixelSize: 11
                            accentColor: Colors.magenta
                            onLeftClicked: {
                                camera.zoomSetupVisible = !camera.zoomSetupVisible;
                                if (camera.zoomSetupVisible)
                                    Qt.callLater(function() {
                                        zoomPage.contentY = Math.max(0, zoomPage.contentHeight - zoomPage.height);
                                    });
                            }
                        }
                    }

                    Row {
                        id: zoomStatusRail
                        width: parent.width
                        height: 39
                        spacing: 5
                        Repeater {
                            model: [
                                {name: "APP", value: camera.zoomClientStatus === null
                                        ? "CHECKING" : camera.zoomClientStatus.available
                                          ? "INSTALLED" : "MISSING"},
                                {name: "WEB CHECK", value: camera.zoomInternetState},
                                {name: "ZOOM CHECK", value: camera.zoomServiceState},
                                {name: "LOGIN", value: "UNKNOWN"}
                            ]
                            Rectangle {
                                width: (zoomStatusRail.width - 3 * zoomStatusRail.spacing) / 4
                                height: 37
                                color: Colors.dark
                                border.width: 1
                                border.color: modelData.value === "REACHABLE"
                                              || modelData.value === "INSTALLED"
                                              ? Colors.cyan : modelData.value === "UNREACHABLE"
                                                || modelData.value === "MISSING"
                                                ? Colors.red : Colors.orange
                                GohuText {
                                    anchors.centerIn: parent
                                    width: parent.width - 4
                                    font.pixelSize: 9
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    color: Colors.white
                                    text: modelData.name + " // " + modelData.value
                                }
                            }
                        }
                    }
                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 10
                        color: Colors.cyan
                        text: "ONE WEB CHECK ON ENTRY // FAILED HTTPS PROBES MEAN UNVERIFIED, NOT OFFLINE // ZOOM LOGIN NOT VERIFIED"
                    }

                    ActionButton {
                        width: parent.width
                        height: 48
                        label: "OPEN / FOCUS ZOOM APP"
                        labelPixelSize: 14
                        accentColor: Colors.magenta
                        available: !camera.busy && (camera.zoomClientStatus === null
                                   || camera.zoomClientStatus.available)
                        onLeftClicked: camera.openZoomDirectly()
                    }
                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                        color: Colors.white
                        text: "THEN IN ZOOM: SIGN IN IF NEEDED → NEW MEETING OR JOIN. CAMERA CANNOT START A ZOOM CALL WITHOUT THE PROVIDER'S AUTHENTICATED MEETING CONTROLS."
                    }

                    Rectangle {
                        width: parent.width
                        height: 2
                        color: Colors.cyan
                    }

                    GohuText {
                        width: parent.width
                        font.pixelSize: 13
                        color: Colors.white
                        text: "SOCIAL IDENTITY // " + camera.zoomIdentityId
                    }

                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 10
                        color: Colors.cyan
                        text: "ACCOUNT NAMES LIVE FROM SOCIAL // USER SETTINGS // ACCOUNT NAMES // ZOOM"
                    }

                    GohuText {
                        width: parent.width
                        font.pixelSize: 11
                        color: Colors.yellow
                        text: camera.zoomAccountNames.length
                              ? "SAVED ZOOM NAMES // " + camera.zoomAccountNames.length
                              : "NO ZOOM ACCOUNT NAMES FOR THIS SOCIAL IDENTITY"
                    }

                    Repeater {
                        model: camera.zoomAccountNames
                        ActionButton {
                            width: zoomContent.width
                            height: 38
                            label: modelData.label + " // ALIAS ONLY"
                            labelPixelSize: 11
                            accentColor: Colors.white
                            selected: camera.selectedZoomAccountId === modelData.id
                            onLeftClicked: camera.selectedZoomAccountId = modelData.id
                        }
                    }

                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 10
                        color: Colors.orange
                        text: "ZOOM SIGN-IN // UNVERIFIED. The native Zoom client owns sign-in and meeting controls. Social identities and aliases never block opening this mode or prove Zoom login."
                    }

                    Rectangle {
                        width: parent.width
                        height: 2
                        color: Colors.cyan
                    }

                    GohuText {
                        width: parent.width
                        font.pixelSize: 12
                        color: camera.zoomClientStatus && camera.zoomClientStatus.available
                               ? Colors.cyan : Colors.orange
                        text: camera.zoomClientStatus === null
                              ? "ZOOM CLIENT // NOT CHECKED"
                              : camera.zoomClientStatus.available
                                ? "ZOOM CLIENT // INSTALLED (" + camera.zoomClientStatus.client.toUpperCase() + ")"
                                : "ZOOM CLIENT // NOT FOUND"
                    }

                    // OPEN / FOCUS above also works when Flatpak has a
                    // background process but no detected window.

                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                        color: camera.zoomLaunchState === "VISIBLE"
                               ? Colors.cyan
                               : camera.zoomLaunchState === "FAILED"
                                 || camera.zoomLaunchState === "NOT_FOUND"
                                 ? Colors.red : Colors.yellow
                        text: camera.zoomLaunchMessage
                    }

                    ActionButton {
                        width: parent.width
                        height: 34
                        visible: camera.zoomLaunchState === "FAILED"
                                 || camera.zoomLaunchState === "NOT_FOUND"
                                 || camera.zoomLaunchState === "RUNNING_NO_WINDOW"
                        label: "CHECK ZOOM WINDOW / PROCESS"
                        labelPixelSize: 10
                        accentColor: Colors.cyan
                        available: !camera.busy
                        onLeftClicked: camera.checkZoomWindow()
                    }

                    Column {
                        width: parent.width
                        spacing: 5
                        visible: camera.zoomClientStatus !== null
                                 && camera.zoomClientStatus.client === "flatpak"
                                 && (camera.zoomLaunchState === "FAILED"
                                     || camera.zoomLaunchState === "NOT_FOUND"
                                     || camera.zoomLaunchState === "RUNNING_NO_WINDOW"
                                     || camera.zoomLaunchState === "UNKNOWN")
                        GohuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: 10
                            color: Colors.orange
                            text: "STARTUP DIAGNOSTICS // RUN IN TERMINAL TO SEE ZOOM'S REAL ERROR OUTPUT. NO AUTOMATIC PERMISSION CHANGES."
                        }
                        TextField {
                            width: parent.width
                            height: 32
                            readOnly: true
                            selectByMouse: true
                            font.pixelSize: 10
                            color: Colors.white
                            text: !camera.zoomClientStatus ? ""
                                  : camera.zoomClientStatus.installation === "system"
                                  ? "flatpak run --system us.zoom.Zoom"
                                  : "flatpak run --user us.zoom.Zoom"
                            background: Rectangle {
                                color: Colors.black
                                border.width: 1
                                border.color: Colors.cyan
                            }
                        }
                    }

                    // Stay inside Camera: an absent client gets explicit
                    // local setup guidance rather than a dead launch control.
                    Column {
                        id: zoomInstallGuide
                        width: parent.width
                        spacing: 10
                        visible: camera.zoomSetupVisible

                        Rectangle {
                            width: parent.width
                            height: 2
                            color: Colors.magenta
                        }
                        GohuText {
                            width: parent.width
                            height: 22
                            font.pixelSize: 13
                            color: Colors.magenta
                            text: "ZOOM // INSTALL REQUIRED"
                        }
                        GohuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: 11
                            color: Colors.white
                            text: "A Zoom desktop client must be installed to start meetings. The Zoom mode stays available, and no installation starts automatically."
                        }

                        GohuText {
                            width: parent.width
                            font.pixelSize: 11
                            color: Colors.cyan
                            text: "OPTION A // OFFICIAL FEDORA RPM"
                        }
                        GohuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: 10
                            color: Colors.white
                            text: "Download Zoom Workplace for Linux (Fedora, 64-bit) from Zoom. On Silverblue, install the saved RPM using rpm-ostree and reboot when ready."
                        }
                        ActionButton {
                            width: parent.width
                            height: 36
                            label: "ZOOM OFFICIAL DOWNLOAD // OPENS BROWSER"
                            labelPixelSize: 10
                            accentColor: Colors.cyan
                            // User-clicked navigation only; do not open browser on tab entry.
                            onLeftClicked: Qt.openUrlExternally("https://zoom.us/download?os=linux")
                        }
                        TextField {
                            width: parent.width
                            height: 34
                            readOnly: true
                            selectByMouse: true
                            font.pixelSize: 10
                            color: Colors.white
                            text: "sudo rpm-ostree install ~/Downloads/zoom_x86_64.rpm"
                            background: Rectangle {
                                color: Colors.black
                                border.width: 1
                                border.color: Colors.cyan
                            }
                        }
                        GohuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: 10
                            color: Colors.orange
                            text: "Use the actual downloaded RPM filename. The rpm-ostree command stages a new deployment; it does not change the running system until reboot."
                        }
                        ActionButton {
                            width: parent.width
                            height: 38
                            label: "INSTALL DOWNLOADED OFFICIAL RPM"
                            labelPixelSize: 11
                            accentColor: Colors.magenta
                            available: !camera.busy
                            onLeftClicked: camera.prepareZoomInstall("official-rpm")
                        }

                        GohuText {
                            width: parent.width
                            font.pixelSize: 11
                            color: Colors.cyan
                            text: "OPTION B // FLATHUB COMMUNITY PACKAGE"
                        }
                        TextField {
                            width: parent.width
                            height: 34
                            readOnly: true
                            selectByMouse: true
                            font.pixelSize: 10
                            color: Colors.white
                            text: "flatpak install flathub us.zoom.Zoom"
                            background: Rectangle {
                                color: Colors.black
                                border.width: 1
                                border.color: Colors.cyan
                            }
                        }
                        GohuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: 10
                            color: Colors.orange
                            text: "The Zoom package on Flathub is community-maintained and unverified by Zoom. No installation is automatic."
                        }
                        ActionButton {
                            width: parent.width
                            height: 38
                            label: "INSTALL COMMUNITY FLATPAK"
                            labelPixelSize: 11
                            accentColor: Colors.magenta
                            available: !camera.busy
                            onLeftClicked: camera.prepareZoomInstall("community-flatpak")
                        }

                        Column {
                            id: zoomInstallConfirm
                            width: parent.width
                            spacing: 8
                            visible: camera.zoomInstallChoice !== ""

                            Rectangle {
                                width: parent.width
                                height: 2
                                color: Colors.yellow
                            }
                            GohuText {
                                width: parent.width
                                height: 22
                                font.pixelSize: 12
                                color: Colors.yellow
                                text: "CONFIRM // INSTALL ZOOM"
                            }
                            GohuText {
                                width: parent.width
                                font.pixelSize: 11
                                color: Colors.white
                                wrapMode: Text.WordWrap
                                text: camera.zoomInstallChoice === "official-rpm"
                                      ? "Install the signed Zoom RPM already downloaded to ~/Downloads/zoom_x86_64.rpm. May request administrator authorization. Stages a system deployment; reboot is manual."
                                      : "Install the community-maintained, unverified Zoom Flatpak into your user account. Adds the per-user Flathub repository if needed and downloads dependencies. No system-wide install."
                            }
                            Row {
                                width: parent.width
                                height: 42
                                spacing: 9
                                ActionButton {
                                    width: (parent.width - parent.spacing) * 0.62
                                    height: 40
                                    label: "CONFIRM INSTALL"
                                    labelPixelSize: 12
                                    accentColor: Colors.magenta
                                    available: !camera.busy
                                    onLeftClicked: camera.confirmZoomInstall()
                                }
                                CancelButton { keyboardActivationSignal: "leftClicked";
                                    width: (parent.width - parent.spacing) * 0.38
                                    height: 40
                                    label: "CANCEL"
                                    labelPixelSize: 11

                                    available: !camera.busy
                                    onLeftClicked: camera.zoomInstallChoice = ""
                                }
                            }
                        }
                        ActionButton {
                            width: parent.width
                            height: 38
                            repeatArtwork: true; repeatLifecycle: camera.readLifecycle("zoomStatus"); label: "RECHECK ZOOM AFTER INSTALL"
                            labelPixelSize: 11
                            accentColor: Colors.yellow
                            available: !camera.busy
                            onLeftClicked: camera.run("zoomStatus", ["zoom-status"])
                        }
                    }

                    GohuText {
                        width: parent.width
                        visible: camera.zoomInstallNotice !== ""
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                        color: Colors.yellow
                        text: camera.zoomInstallNotice
                    }

                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                        color: Colors.white
                        text: "Zoom opens its official local app. Sign in, start, and join meetings there. No passwords or OAuth tokens are shared with Camera."
                    }

                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 10
                        color: Colors.orange
                        text: "EMBEDDED VIDEO // NOT YET CONNECTED. Requires separately validated Zoom SDK and Stage Director containment."
                    }
                }
            }

        }

        // The physical browser rises 13px relative to the original deck slot.
        // Cover the FULL 42px row independently of viewport.y, including
        // the 10px visual underlap, without affecting input.
        // Matte is still behind all Camera buttons and has no handlers.
        Rectangle {
            id: zoomModeDeckMatte
            x: 0
            y: cameraBodyColumn.y + cameraModes.y
            width: frame.width
            // The measured button boundary, not the raised browser top,
            // decides matte height; 1px seals compositor rounding.
            height: Math.max(0, camera.zoomControlDeckBottom - y + 1)
            color: Colors.black
            visible: camera.menuOpen && camera.activeView === "zoom"
                     && camera.zoomWebVisualHeld
        }

        Column {
            id: cameraBodyColumn
            // Keep frame-local coordinates for the native browser mask.
            // The default header supplies the body rectangle for every mode.
            x: frame.managedBodyHost ? frame.managedBodyHost.x : 0
            y: frame.managedBodyHost ? frame.managedBodyHost.y : 0
            width: frame.managedBodyHost ? frame.managedBodyHost.width : 0
            height: frame.managedBodyHost ? frame.managedBodyHost.height : 0
            visible: !!frame.managedBodyHost
            spacing: 10

            Row {
                id: cameraModes
                width: parent.width
                // Leave breathing room below 34px action buttons rather
                // than positioning the hosted browser inside the button row.
                height: 42
                spacing: 8

                Repeater {
                    model: camera.cameraModeEntries
                    ActionButton {
                        id:cameraModeButton
                        readonly property bool magickMode:modelData.id==="magick"
                        readonly property real magickSize:Math.max(1,Math.min(30,height-4,width*.29))
                        readonly property real magickCaption:Math.min(labelItem.implicitWidth,Math.max(0,width-magickSize-6))
                        contentPadding:magickMode?Math.max(0,width-magickCaption):8
                        labelCenterOffsetX:magickMode?(magickSize+2)/2:0
                        Loader {
                            active:cameraModeButton.magickMode&&camera.menuOpen&&cameraModeButton.visible
                            width:cameraModeButton.magickSize;height:width
                            x:(parent.width-cameraModeButton.magickSize-2-cameraModeButton.magickCaption)/2
                            anchors.verticalCenter:parent.verticalCenter
                            sourceComponent:MagickArtwork{
                                wandState:cameraModeButton.pressed?"press":cameraModeButton.selected?"active":cameraModeButton.hovered?"hover":"idle"
                                wandGlowState:cameraModeButton.selected?"active":cameraModeButton.hovered?"hover":"idle"
                            }
                        }
                        objectName: "cameraMode_" + modelData.id
                        width: Math.max(1,(cameraModes.width - (camera.cameraModeEntries.length-1)*cameraModes.spacing) / camera.cameraModeEntries.length)
                        height: 34
                        label: modelData.label
                        Accessible.description: modelData.id === "zoom" ? "Left click opens the installed Zoom app; right click opens Zoom web." : ""
                        onRightClicked: if (modelData.id === "zoom") camera.openZoomWebMode();
                        labelPixelSize: Math.min(12,Math.max(7,(width-6)/Math.max(1,label.length)*1.6))
                        accentColor: Colors.white
                        selected: camera.activeView === modelData.id
                        selectedFillColor: Colors.yellow
                        selectedForegroundColor: Colors.magenta
                        selectedBorderColor: Colors.magenta
                        onLeftClicked: camera.selectCameraView(modelData.id)
                    }
                }
            }

            Item {
                id: cameraPage
                width: parent.width
                // Capture and Gallery keep Camera's shared content page.
                // Cleanup now renders in Trash++; Zoom uses its native bay.
                visible: camera.activeView !== "zoom"
                height: Math.max(0, cameraBodyColumn.height - cameraModes.height - 2 * cameraBodyColumn.spacing - 20)

                Flickable {
                    id: capturePage
                    objectName:"cameraSelfiePage"
                    anchors.fill: parent
                    visible: camera.activeView === "capture"
                    clip: true
                    contentHeight: captureContent.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: captureContent
                        width: capturePage.width
                        spacing: 10

                    GohuText {
                        width: parent.width
                        font.pixelSize: 14
                        color: Colors.white
                        text: "SHUTTER // WHAT SHOULD BE CAPTURED?"
                    }
                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                        color: Colors.cyan
                        text: "Capture one focused monitor, select a rectangle, or capture the entire desktop. The Camera panel hides before the shutter."
                    }

                    Row {
                        width: parent.width
                        height: 57
                        spacing: 12
                        ActionButton {
                            width: (parent.width - 2 * parent.spacing) / 3
                            height: 55
                            label: "REGION"
                            labelPixelSize: 13
                            accentColor: Colors.white
                            available: !camera.busy
                            onLeftClicked: camera.prepareCapture("region")
                        }
                        ActionButton {
                            width: (parent.width - 2 * parent.spacing) / 3
                            height: 55
                            label: "ONE SCREEN"
                            labelPixelSize: 12
                            accentColor: Colors.white
                            available: !camera.busy
                            onLeftClicked: camera.prepareCapture("focused")
                        }
                        ActionButton {
                            width: (parent.width - 2 * parent.spacing) / 3
                            height: 55
                            label: "BOTH"
                            labelPixelSize: 13
                            accentColor: Colors.white
                            available: !camera.busy
                            onLeftClicked: camera.prepareCapture("all")
                        }
                    }

                    ActionButton {
                        objectName:"cameraSelfieRecordScreen"
                        width:Math.min(parent.width,220);height:42
                        label: "RECORD SCREEN"
                        labelPixelSize: 11
                        accentColor: Colors.yellow
                        available: !camera.busy && !camera.recording && camera.statusReport?.wfRecorder===true
                        onLeftClicked: camera.startRecording("screen")
                    }
                    Row {
                        width: parent.width
                        height: 42
                        spacing: 10
                        GohuText {
                            width: parent.width - 180
                            height: 40
                            verticalAlignment: Text.AlignVCenter
                            color: camera.recording ? Colors.red : Colors.cyan
                            font.pixelSize: 12
                            text: camera.recording
                                  ? "● RECORDING // " + camera.recordingMode.toUpperCase()
                                  : "RECORDER // STANDBY"
                        }
                        ActionButton {
                            width: 170
                            height: 40
                            label: "STOP + SAVE"
                            labelPixelSize: 12
                            destructive: true
                            accentColor: Colors.red
                            available: camera.recording && !camera.busy
                            onLeftClicked: camera.stopRecording()
                        }
                    }
                    GohuText {
                        width: parent.width
                        height: 23
                        font.pixelSize: 10
                        color: Colors.cyan
                        text: "SCREEN // " + (camera.statusReport && camera.statusReport.wfRecorder ? "READY" : "MISSING")
                        elide: Text.ElideRight
                    }
                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                        color: Colors.white
                        text: "SAVE TO // ~/Pictures/Screenshots/Post-Apollo"
                    }

                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 10
                        color: Colors.cyan
                        text: "The image is a normal PNG file on disk. Camera displays the same file later; no duplicate picture database."
                    }

                    ActionButton {
                        width: 160
                        height: 34
                        label: "CHECK TOOLS"
                        labelPixelSize: 11
                        accentColor: Colors.yellow
                        available: !camera.busy
                        onLeftClicked: camera.run("status", ["status"])
                    }

                    GohuText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: Colors.white
                        font.pixelSize: 11
                        text: camera.statusReport === null
                              ? "TOOLS // UNKNOWN"
                              : "GRIM " + (camera.statusReport.grim ? "READY" : "MISSING")
                              + " // SLURP " + (camera.statusReport.slurp ? "READY" : "MISSING")
                              + " // SWAY " + (camera.statusReport.swaymsg ? "READY" : "MISSING")
                              + " // GIO TRASH " + (camera.statusReport.gio ? "READY" : "MISSING")
                    }
                    }
                }

                Loader {
                    id:webcamPaneLoader
                    anchors.fill:parent
                    active:camera.menuOpen&&camera.activeView==="webcam"
                    sourceComponent:CameraWebcamPane{cameraOwner:camera}
                }

                Loader {
                    id:magickPaneLoader
                    anchors.fill:parent
                    active:camera.menuOpen&&camera.activeView==="magick"
                    sourceComponent:CameraMagickPane{}
                }

                Loader {
                    id:machinePaneLoader
                    anchors.fill:parent
                    active:camera.menuOpen&&camera.activeView==="machine"
                    sourceComponent:CameraMachinePane{}
                }

                Row {
                    id: galleryPage
                    anchors.fill: parent
                    visible: camera.activeView === "gallery"
                    spacing: 12

                    Column {
                        width: Math.floor(parent.width * 0.30)
                        height: parent.height
                        spacing: 8

                        Row {
                            width: parent.width
                            height: 34
                            spacing: 8
                            GohuText {
                                width: parent.width - 92
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                                color: Colors.white
                                font.pixelSize: 11
                                text: "LIBRARY // " + camera.galleryFiles.length
                                      + "/" + camera.galleryTotal
                                elide: Text.ElideRight
                            }
                            ActionButton {
                                width: 84
                                height: 32
                                objectName: "cameraGalleryRefresh"; repeatArtwork: true; repeatLifecycle: camera.readLifecycle("gallery"); label: "REFRESH"
                                labelPixelSize: 10
                                available: !camera.busy
                                accentColor: Colors.cyan
                                onLeftClicked: camera.loadGallery(false)
                            }
                        }

                        TextField {
                            id: gallerySearch
                            objectName:"cameraGallerySearch"
                            width: parent.width
                            height: 35
                            placeholderText: "SEARCH ALL FILES BY NAME"
                            placeholderTextColor: Colors.cyan
                            color: Colors.magenta
                            font.family: "GohuFont 11 Nerd Font Mono"
                            font.pixelSize: 11
                            selectByMouse: true
                            background: Rectangle {
                                color: Colors.black
                                border.width: 1
                                border.color: gallerySearch.activeFocus
                                              ? Colors.magenta : Colors.cyan
                            }
                            onTextChanged: {
                                if (camera.activeView === "gallery")
                                    gallerySearchDebounce.restart();
                            }
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    gallerySearch.focus = false;
                                    event.accepted = true;
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            height: 34
                            spacing: 8

                            TextField {
                                id: galleryFolderInput
                                width: parent.width - 154
                                height: 32
                                color: Colors.white
                                placeholderText: "MORE FOLDERS: ~/Pictures/old"
                                placeholderTextColor: Colors.cyan
                                font.pixelSize: 10
                                selectByMouse: true
                                background: Rectangle {
                                    color: Colors.black
                                    border.width: 1
                                    border.color: galleryFolderInput.activeFocus
                                                  ? Colors.magenta : Colors.cyan
                                }
                                Keys.onPressed: function(event) {
                                    if (event.key === Qt.Key_Escape) {
                                        galleryFolderInput.focus = false;
                                        event.accepted = true;
                                    }
                                }
                                onAccepted: {
                                    camera.galleryCustomFolder = text.trim();
                                    camera.loadGallery(false);
                                }
                            }
                            ActionButton {
                                width: 72
                                height: 32
                                label: "SCAN"
                                labelPixelSize: 10
                                accentColor: Colors.cyan
                                available: !camera.busy
                                onLeftClicked: {
                                    camera.galleryCustomFolder =
                                        galleryFolderInput.text.trim();
                                    camera.loadGallery(false);
                                }
                            }
                            ActionButton {
                                width: 66
                                height: 32
                                label: "CLEAR"
                                labelPixelSize: 10
                                accentColor: Colors.white
                                available: !camera.busy
                                onLeftClicked: {
                                    galleryFolderInput.text = "";
                                    camera.galleryCustomFolder = "";
                                    camera.loadGallery(false);
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: [
                                    [{id: "all", label: "ALL IMAGES"},
                                     {id: "screenshots", label: "SCREENSHOTS"},
                                     {id: "webcam", label: "WEBCAM"}],
                                    [{id: "videos", label: "VIDEOS"},
                                     {id: "screen-recordings", label: "SCREEN VIDEO"}]
                                ]
                                Row {
                                    id: filterRow
                                    property var rowItems: modelData
                                    width: galleryPage.width * 0.30
                                    height: 29
                                    spacing: 4
                                    Repeater {
                                        model: filterRow.rowItems
                                        ActionButton {
                                            width: (filterRow.width - (filterRow.rowItems.length - 1) * filterRow.spacing) / filterRow.rowItems.length
                                            height: 27
                                            label: modelData.label
                                            labelPixelSize: 8
                                            selected: camera.galleryMediaFilter === modelData.id
                                            accentColor: Colors.white
                                            onLeftClicked: {
                                                camera.galleryShotsOnly = false;
                                                camera.galleryMediaFilter = modelData.id;
                                                camera.loadGallery(false);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            width: parent.width
                            height: Math.max(120, galleryPage.height - 241)

                            ListView {
                                id: photoList
                                anchors.fill: parent
                                anchors.rightMargin: 17
                                spacing: 5
                                clip: true
                                model: camera.filteredFiles
                                boundsBehavior: Flickable.StopAtBounds
                                onAtYEndChanged: {
                                    if (atYEnd && camera.activeView === "gallery"
                                            && camera.galleryHasMore && !camera.busy)
                                        galleryAutoNext.restart();
                                }

                                delegate: ActionButton {
                                    width: photoList.width
                                    height: 48
                                    label: "        " + modelData.name
                                    labelPixelSize: 9
                                    labelHorizontalAlignment: Text.AlignLeft
                                    contentPadding: 6
                                    accentColor: Colors.white
                                    selected: camera.selectedPath === modelData.path
                                    selectedFillColor: Colors.yellow
                                    selectedForegroundColor: Colors.magenta
                                    selectedBorderColor: Colors.magenta
                                    onLeftClicked: camera.selectImage(modelData)

                                    Image {
                                        width: 35
                                        height: 35
                                        x: 5
                                        y: 5
                                        source: modelData.mediaType && modelData.mediaType.indexOf("video") >= 0
                                                ? "" : camera.fileUrl(modelData.path)
                                        sourceSize.width: 94
                                        sourceSize.height: 94
                                        fillMode: Image.PreserveAspectFit
                                        cache: false
                                        asynchronous: true
                                    }
                                }
                            }

                            NeonScrollBar {
                                flickable: photoList
                                x: parent.width - width - 1
                                height: photoList.height
                                geometryMode: "viewport"
                                handleStyle: "star"
                                visible: scrollable
                            }
                        }

                        Row {
                            width: parent.width
                            height: 32
                            spacing: 8
                            GohuText {
                                width: parent.width - 123
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                                text: camera.galleryScanTruncated
                                      ? "SCAN LIMIT // SELECT A FOLDER"
                                      : camera.galleryHasMore
                                      ? "MORE OLD PHOTOS AVAILABLE"
                                      : "ALL MATCHES LOADED"
                                elide: Text.ElideRight
                                font.pixelSize: 9
                                color: camera.galleryScanTruncated
                                       ? Colors.yellow : Colors.cyan
                            }
                            ActionButton {
                                width: 115
                                height: 30
                                label: "LOAD 120 MORE"
                                labelPixelSize: 10
                                accentColor: Colors.white
                                available: camera.galleryHasMore && !camera.busy
                                onLeftClicked: camera.loadGallery(true)
                            }
                        }
                    }

                    Column {
                        width: parent.width - Math.floor(parent.width * 0.30)
                               - parent.spacing
                        height: parent.height
                        spacing: 7

                        GohuText {
                            width: parent.width
                            height: 18
                            text: "VIEWFINDER // WHEEL ZOOM · DRAG PAN"
                            font.pixelSize: 10
                            color: Colors.cyan
                        }

                        CameraImageViewer {
                            id: zoomViewer
                            width: parent.width
                            height: galleryPage.height - 230
                            source: camera.selectedPath && camera.selectedRecord
                                    && camera.selectedRecord.mediaType.indexOf("video") < 0
                                    ? camera.fileUrl(camera.selectedPath) : ""
                        }

                        GohuText {
                            width: parent.width
                            height: 21
                            visible: camera.selectedRecord !== null
                                     && camera.selectedRecord.mediaType.indexOf("video") >= 0
                            color: Colors.magenta
                            font.pixelSize: 11
                            text: "VIDEO SELECTED // OPEN IN LOCAL VIDEO PLAYER"
                        }
                        ActionButton {
                            width: parent.width
                            height: 30
                            visible: camera.selectedRecord !== null
                                     && camera.selectedRecord.mediaType.indexOf("video") >= 0
                            label: "PLAY VIDEO"
                            labelPixelSize: 11
                            accentColor: Colors.cyan
                            onLeftClicked: Qt.openUrlExternally(camera.fileUrl(camera.selectedPath))
                        }
                        Row {
                            width: parent.width
                            height: 32
                            spacing: 7
                            ActionButton {
                                width: (parent.width - 95 - 14) / 2
                                height: 30
                                label: "ZOOM -"
                                labelPixelSize: 10
                                accentColor: Colors.white
                                available: !!camera.selectedPath
                                onLeftClicked: zoomViewer.changeZoom(
                                    0.8, zoomViewer.width / 2, zoomViewer.height / 2)
                            }
                            ResetButton {
                                width: 95
                                height: 30
                                label: "FIT / RESET"
                                labelPixelSize: 10
                                accentColor: Colors.cyan
                                available: !!camera.selectedPath
                                onLeftClicked: zoomViewer.reset()
                            }
                            ActionButton {
                                width: (parent.width - 95 - 14) / 2
                                height: 30
                                label: "ZOOM +"
                                labelPixelSize: 10
                                accentColor: Colors.white
                                available: !!camera.selectedPath
                                onLeftClicked: zoomViewer.changeZoom(
                                    1.25, zoomViewer.width / 2, zoomViewer.height / 2)
                            }
                        }

                        GohuText {
                            width: parent.width
                            height: 36
                            font.pixelSize: 10
                            color: Colors.white
                            wrapMode: Text.WrapAnywhere
                            text: camera.selectedRecord !== null
                                ? camera.selectedRecord.name + "\n"
                                  + "FILE MODIFIED // " + Qt.formatDateTime(
                                      new Date(camera.selectedRecord.modifiedMs),
                                      "yyyy-MM-dd HH:mm:ss")
                                : "SELECT A PICTURE // ALL ORIGINAL FILES STAY ON DISK"
                        }

                        Row {
                            width: parent.width
                            height: 36
                            spacing: 7
                            ActionButton {
                                width: (parent.width-parent.spacing)/2
                                height: parent.height
                                label: camera.compositeStillSource ? "STOP RCA" : "SEND STILL TO RCA"
                                labelPixelSize: 10
                                accentColor: Colors.omnitrix
                                available: camera.compositeStillEligible
                                Accessible.name: camera.compositeStillSource
                                    ? "Stop Camera RCA still output" : "Send selected picture on Camera yellow RCA"
                                onLeftClicked: camera.toggleCompositeStill()
                            }
                            ActionButton {
                                width: (parent.width-parent.spacing)/2
                                height: parent.height
                                label: "MOVE SELECTED TO TRASH"
                                labelPixelSize: 10
                                accentColor: Colors.red
                                destructive: true
                                available: !camera.busy && !!camera.selectedPath
                                onLeftClicked: camera.previewSelectedTrash()
                            }
                        }

                        Row {
                            width: parent.width
                            height: 34
                            visible: camera.selectedTrashPreview !== null
                            spacing: 8
                            CancelButton { keyboardActivationSignal: "leftClicked";
                                width: (parent.width - parent.spacing) / 2
                                height: 33
                                label: "CANCEL"
                                labelPixelSize: 11

                                onLeftClicked: camera.selectedTrashPreview = null
                            }
                            // U5 // One scoped, recoverable Camera Gallery
                            // TRASH action. This never offers RESTORE/BURN and
                            // cannot operate before a backend preview plan.
                            TrashLifecycleActionDeck {
                                id: cameraSelectedTrashReviewDeck
                                width: (parent.width - parent.spacing) / 2
                                height: 33
                                actionWidth: width
                                actionHeight: 33
                                ownerId: "camera-gio"
                                resourceId: "camera-gallery-selection"
                                resourceRevisionKind: "camera-plan"
                                resourceRevision: camera.selectedTrashPreview
                                    ? String(camera.selectedTrashPreview.planId || "")
                                    : ""
                                showTrash: camera.selectedTrashPreview !== null
                                trashCapable: camera.selectedTrashPreview !== null
                                showRestore: false
                                showBurn: false
                                ownerApproved: camera.selectedTrashPreview !== null
                                policyReviewed: camera.selectedTrashPreview !== null
                                protectedResource: camera.selectedTrashPreview === null
                                retentionHold: camera.selectedTrashPreview === null
                                requestInFlight: !camera.menuOpen
                                    || camera.activeView !== "gallery"
                                    || camera.busy
                                    || camera.nativeRegionSelecting
                                    || camera.zoomWebBusy
                                onTrashReviewRequested: function(ownerId, resourceId, expectedRevision) {
                                    camera.reviewSelectedCameraTrash(
                                        ownerId, resourceId, expectedRevision);
                                }
                            }
                        }

                        GohuText {
                            width: parent.width
                            height: 24
                            font.pixelSize: 9
                            color: camera.selectedTrashPreview
                                   ? Colors.red : Colors.cyan
                            wrapMode: Text.WordWrap
                            text: camera.selectedTrashPreview
                                ? "CONFIRM ONE FILE // " + camera.selectedTrashPreview.name
                                : camera.lastTrashReceipt
                                  ? camera.lastTrashReceipt
                                  : "TRASH IS REVERSIBLE // NOT PERMANENT DELETE"
                        }
                    }
                }

                // CLEANUP // relocated to widgets/CameraCleanupView.qml and
                // mounted in the Trash++ PanelWindow. Camera keeps only its
                // validated gallery/queue/process controller.

            }

            GohuText {
                width: parent.width
                // Zoom owns the full body both before and after docking.
                // Keep Camera's global footer in Capture/Gallery only.
                visible: camera.activeView !== "zoom"
                font.pixelSize: 10
                color: Colors.yellow
                elide: Text.ElideRight
                text: camera.busy ? "CAMERA // PROCESSING" : camera.feedback
            }
        }
    }
}
