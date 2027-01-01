import QtQuick
import QtQuick.Controls as Controls
import "../../services/notifications/NotificationHistoryProjection.js" as HistoryProjection
import "../../services/notifications/YouTubeNotificationMedia.js" as YouTubeMedia
import "../../services/notifications/NotificationAttachmentPreview.js" as AttachmentPreview
import "../../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import "../../components/NotificationTimeInk.js" as TimeInk
import "../../services/hub/ApolloHubTimePolicy.js" as LocalTime
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.services.camera
import qs.services.notifications
import "../../services/notifications/NotificationFacets.js" as NotificationFacets
import "../../services/notifications/BrowserSiteIdentity.js" as BrowserSiteIdentity
import "../../services/notifications/NotificationNativeIcon.js" as NotificationNativeIcon
import "../../services/notifications/NotificationGroupMedia.js" as GroupMedia
import "../../services/notifications/WeatherNotificationPresentation.js" as WeatherPresentation
import "../../services/notifications/SystemNotificationPresentation.js" as SystemPresentation
import "../../services/notifications/EmailNotificationActions.js" as EmailNotificationActions
import "../ApolloMixerSizePolicy.js" as CustomSize
import ".." as Widgets
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

PanelWindow {
    id: root
    property bool weatherUse24Hour:false

    // Aggregate rebuild costs only; never log notification content or IDs.
    readonly property bool bgLagProbeEnabled:
        String(Quickshell.env("POST_APOLLO_UI_LAG_PROBE") || "").trim() === "1"
    property double bgLastRebuildReportMs: 0

    // Closed-window rebuild suppression is the safe default. Keep the
    // durable notification service and popups live, and defer only this
    // history projection. Set the environment override to 0 to diagnose.
    readonly property bool hiddenHistoryRebuildPauseEnabled:
        String(Quickshell.env("POST_APOLLO_NOTIFICATIONS_HIDDEN_REBUILD_PAUSED") || "").trim() !== "0"
    property bool hiddenHistoryRebuildDeferred: false

    // A small QML ListModel is the render window, not the history archive.
    // Filters scan in bounded event-loop slices before displaying pages.
    property var filteredRows: []
    property var filterScanRows: []
    property int filterScanIndex: 0
    property bool filterBuildInProgress: false
    property int filterVisibleTarget: 0
    // Requested page capacity is not the number of matches currently
    // available. A one-card first page still has room for 99 arrivals.
    property int filterRequestedCapacity: filterPageSize
    property string renderedFilterScope: ""
    property bool sameScopeScan: false
    property var pendingHistoryRows: null
    property int scanRevision: -1
    readonly property int filterPageSize: 100

    // Moving the slider is a preview. APPLY is the only durable mutation,
    // especially important when a smaller limit would discard old records.
    property int pendingHistoryCapacity: 300
    readonly property bool historyCapacityDirty:
        pendingHistoryCapacity !== NotificationsService.maxHistoryEntries

    function reportBgRebuild(startedAtMs, scanned) {
        const now = Date.now();
        const elapsed = now - startedAtMs;
        if (elapsed >= 25 || now - bgLastRebuildReportMs >= 5000) {
            console.warn("SYNTAGMA_BG_PROBE // notifications rebuild synchronous="
                         + elapsed + "ms scanned=" + scanned
                         + " rendered=" + filteredNotifications.count
                         + " menuOpen=" + menuOpen + " tsMs=" + now);
            bgLastRebuildReportMs = now;
        }
    }

    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    property var weatherReportOwner:null
    property var solarReportOwner:null
    property var systemReportOwner:null
    property var githubFeedOwner:null
    readonly property var reportKinds:[{kind:"weather",label:"WEATHER REPORT",available:!!weatherReportOwner},{kind:"solar",label:"SOLAR REPORT",available:!!solarReportOwner},{kind:"system",label:"SYSTEM REPORT",available:!!systemReportOwner},{kind:"github",label:"GITHUB FEED",available:!!githubFeedOwner}].filter(item=>item.available)
    readonly property bool reportOwnersAvailable:reportKinds.length>0
    // Read-only update offers and explicit local reviewer. No update
    // credentials, shell snippets, or arbitrary notification actions.
    property var updatesController: null
    // Koinoikos / shared keyboard-owner compatibility. The menu remains
    // mapped while closed; neither visibility nor visual selection is focus.
    property bool keyboardActive: false
    property bool keyboardLock: false
    property bool relationshipFocusModeActive: false
    property bool relationshipFocused: false
    signal keyboardOwnershipRequested()

    function restoreKeyboardNavigationAnchor() {
        if (!menuOpen || !keyboardActive || searchInput.activeFocus || MenuFocus.protectedFocus(root.activeFocusItem))
            return;
        notificationKeyboardAnchor.forceActiveFocus();
    }

    // A permanent-mapped PanelWindow can receive the owner claim before
    // the compositor has committed its newly opened input region. Retry that
    // *initial* acquisition once after a frame only when Qt still reports
    // that Notifications itself is NOT the active window. This invokes the
    // existing bounded owner pulse; it never installs persistent Exclusive.
    Timer {
        id: notificationOpenFocusRetry
        interval: 48
        repeat: false
        onTriggered: {
            if (!root.menuOpen || !root.keyboardActive
                    || notificationKeyboardAnchor.Window.active)
                return;
            root.keyboardOwnershipRequested();
            Qt.callLater(root.restoreKeyboardNavigationAnchor);
        }
    }

    onKeyboardActiveChanged: {
        if (keyboardActive && menuOpen) {
            Qt.callLater(root.restoreKeyboardNavigationAnchor);
            notificationOpenFocusRetry.restart();
        } else {
            notificationOpenFocusRetry.stop();
        }
    }

    onMenuOpenChanged: {
        // Reconcile every deferred revision before the panel is shown.
        // Never unmap/remap the persistent PanelWindow.
        if (menuOpen && hiddenHistoryRebuildPauseEnabled
                && hiddenHistoryRebuildDeferred) {
            filteredModelRefreshTimer.stop();
            hiddenHistoryRebuildDeferred = false;
            root.rebuildFilteredNotifications();
        }
        if (menuOpen && keyboardActive) {
            Qt.callLater(root.restoreKeyboardNavigationAnchor);
            notificationOpenFocusRetry.restart();
        } else if (!menuOpen) {
            notificationOpenFocusRetry.stop();
            listKeyboardSelectionActive = false;
        }
    }

    BurnReceiptLayer{id:notificationBurnReceiptLayer;objectName:"notificationBurnReceiptLayer";parent:root.contentItem;anchors.fill:parent;visible:root.menuOpen;z:1000}

    // ===== QUICK CONFIG =========================================
    // Keep the native hub right-anchored and full height; only its width
    // is tuned. The first three notches retain the old widths and default.
    property int widthTick: CustomSize.stops[1]
    readonly property var managedWidthIds: ["compact", "standard", "wide", "max"]
    readonly property var widthKnots: [480, 520, 680, 840].map(width => ({width, height: 0, right: 0}))
    readonly property int maxPanelWidth: Math.max(1, (screen ? screen.width : 2560)
        - panelLeftMargin - panelRightMargin)
    readonly property int panelWidth: Math.min(
        CustomSize.frameAt(widthTick, widthKnots).width, maxPanelWidth)
    property string widthSettingsPath: Quickshell.dataDir + "/notifications-hub-width.json"
    property bool widthSettingsReady: !widthSettingsPath
    property bool widthChosen: false
    function requestWindowWidth(level) {
        const index = managedWidthIds.indexOf(level);
        return index >= 0 && requestWidthTick(CustomSize.stops[index]);
    }
    function requestWidthTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !CustomSize.validTick(tick) || tick === widthTick) return false;
        const anchor=placement.custom&&!placement.positionLocked?margins.right:null;
        widthChosen = true;
        widthTick = tick;
        if(anchor!==null&&placement.movable&&screen){const right=Math.min(anchor,Math.max(0,screen.width-implicitWidth));placement.request(screen.name,screen.width-implicitWidth-right,panelTopMargin);}
        if (widthSettingsReady && widthSettingsPath) widthSave.restart();
        return true;
    }
    Timer {
        id: widthSave
        interval: 250
        onTriggered: widthFile.setText(JSON.stringify({version: 1, tick: root.widthTick}) + "\n")
    }
    FileView {
        id: widthFile
        path: root.widthSettingsPath
        preload: !!root.widthSettingsPath
        atomicWrites: true
        printErrors: false
        onLoaded: {
            let record;
            try { record = JSON.parse(text()); } catch (_) { return; }
            if (!record || record.version !== 1 || !CustomSize.validTick(record.tick)) return;
            root.widthSettingsReady = true;
            if (root.widthChosen) widthSave.restart();
            else root.widthTick = record.tick;
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound) return;
            root.widthSettingsReady = true;
            if (root.widthChosen) widthSave.restart();
        }
    }

    property int panelTopMargin: 0
    property int panelBottomMargin: 5
    property int panelLeftMargin: 0
    property int panelRightMargin: 5

    property int frameInset: 8

    // Main purple glass.
    property real backgroundOpacity: 0.64

    // Card opacity compensation:
    //
    // Previous target:
    //     background 0.60 + card 0.76 = ~0.904 effective alpha
    //
    // With background at 0.64:
    //     x + 0.64 * (1 - x) = 0.904
    //     x ~= 0.7333
    //
    // This keeps the notification fill visually close to the previous pass.
    property real cardFillOpacity: 0.7333

    // Header / search / filters.
    property int headerHeight: 122

    property int searchHeight: 32
    property int filterStripHeight: 30
    property int filterButtonHeight: 30
    property int filterButtonSpacing: 5

    property int historyTopGap: 10
    property int historyBottomGap: 12

    // Bottom fixed control bay.
    property int controlBayHeight: 220
    property int controlBaySideMargin: 10
    property int controlBayBottomMargin: 10
    property real controlBayOpacity: 0.64

    // Notification cards.
    readonly property var emailActionOrder: [
        { "kind": "mark-read", "label": "MARK READ" },
        { "kind": "archive", "label": "ARCHIVE" },
        { "kind": "trash", "label": "TRASH" },
        { "kind": "snooze", "label": "SNOOZE" },
        { "kind": "spam", "label": "SPAM" },
        { "kind": "star", "label": "MAIL STAR" }
    ]

    property int cardHeight: 116
    property int reportCardHeight: 352 // solar/weather records need readable multiline history
    property int cardSpacing: 2
    property int cardGlowGutter: 24
    property int cardContentMargin: 10

    // General text glow.
    property real textGlowOpacity: 0.60
    property int textGlowRadius: 14
    property int textGlowSamples: 15

    // Tighter white/cyan text glow.
    property int tightGlowRadius: 7
    property int tightGlowSamples: 9

    // Outer window glow is border-sourced rather than a full-rectangle shadow.
    // This keeps orange light around the perimeter without tinting the
    // translucent purple glass through the center of the Hub.
    property int frameCloseGlowRadius: 6
    property int frameCloseGlowSamples: 9
    property real frameCloseGlowOpacity: 0.58
    property int frameWideGlowRadius: 8
    property int frameWideGlowSamples: 11
    property real frameWideGlowOpacity: 0.16

    // History cards keep only a restrained local aura. Their combined
    // gutter/spacing is intentionally close to the old pre-glow density.
    property int cardGlowVerticalGutter: 5
    property int cardCloseGlowSpread: 2
    property real cardCloseGlowOpacity: 0.28
    property int cardWideGlowSpread: 5
    property real cardWideGlowOpacity: 0.06

    // Typography.
    property int hubTitleFontSize: 20
    property int storedCountFontSize: 14

    property int appNameFontSize: 14
    property int notificationTitleFontSize: 15
    property int notificationMessageFontSize: 13
    property int notificationMetaFontSize: 10

    // App icon.
    property int appIconSize: 36
    property int appIconInnerMargin: 3

    // Scroll bar:
    // cyan track is intentionally 2px thicker than magenta thumb.
    property int scrollBarAreaWidth: 16
    property int scrollTrackWidth: 7
    property int scrollThumbWidth: 5
    property int scrollThumbMinHeight: 34

    // Control Bay scroll speed operates on the HISTORY wheel viewport only.
    // Dragging the star scrollbar and keyboard card selection stay 1:1.
    function requestHistoryScrollSpeed(value) {
        if (NotificationsService.scrollSpeedLocked)
            return;
        NotificationsService.setScrollSpeed(value);
    }

    function previewHistoryCapacity(value) {
        if (!NotificationsService.historyReady || NotificationsService.historyCapacityLocked)
            return;
        pendingHistoryCapacity = NotificationsService.normalizeHistoryCapacity(value);
    }

    // Same faceted, brushed metal and emissive rail mechanism as PX-6;
    // mount the actual STEP instrument horizontally rather than redraw it.
    readonly property var controlBayFaderPlastic: {
        const material=Colors.forestPlastic("post-apollo-black");
        material.shallowSliderBevel=true;material.deeperInnerCornerFacets=true;
        material.solidUnpowered=true;material.unpoweredGrayWash=.10;
        return material;
    }

    component ControlBayFader: SelectorSlider {
        anchors.centerIn: parent
        width:Math.min(26,parent.height)
        height:parent.width
        rotation:90
        horizontalStepPresentation:true
        selectorProfile:"step"
        slimVerticalTrack:true
        quietVerticalGripLight:true
        emissiveVerticalRail:true
        insetMetalVerticalTrack:true
        compactVerticalStep:true
        compactVerticalRailInset:8
        responsiveHardware:true
        insetPlastic:root.controlBayFaderPlastic
        showIndexReadout:false
    }

    // Post-Apollo semantic green.
    // Use this everywhere this file means "green".
    property color omnitrixGreen: "#00F782"

    // ===== SEARCH / FILTER STATE ================================

    property string searchQuery: ""
    property string activeFilter: "all"
    // Eight Main Mode buttons in filterStrip, in visual order.
    // They are Main Modes, not "History" plus six Sub Modes.
    readonly property var mainModeOrder: [
        "all", "favorites", "apps", "social", "apollo", "system", "warning", "manager"
    ]
    property bool listKeyboardSelectionActive: false
    property string managerSelectionSection: "dnd"
    property string managerPolicyMode: "dnd" // dnd | zz | block | favorites

    function cycleManagerPolicyMode(direction) {
        const modes = ["dnd", "zz", "block", "favorites"];
        const index = Math.max(0, modes.indexOf(managerPolicyMode));
        const step = Number(direction) < 0 ? -1 : 1;
        managerPolicyMode = modes[(index + step + modes.length) % modes.length];
    }
    // Do not take mode keys from the search editor or destructive dialogs.
    readonly property bool standardKeysAvailable:
        menuOpen && keyboardActive && !searchInput.activeFocus
        && !MenuFocus.protectedFocus(root.activeFocusItem)
        && pendingClearAllKey === "" && pendingClearAllSource === ""

    // Tab cycles every real filter button in visual order; Shift+Tab
    // reverses. A mouse click changes activeFilter, so the next key
    // continues from the clicked button rather than switching to Manager.
    function cycleMainMode(direction) {
        const count = mainModeOrder.length;
        if (count === 0)
            return;
        const current = Math.max(0, mainModeOrder.indexOf(activeFilter));
        const step = Number(direction) < 0 ? -1 : 1;
        activeFilter = mainModeOrder[(current + step + count) % count];
    }

    function moveCurrentList(direction) {
        const list = activeFilter === "manager"
            ? (managerSelectionSection === "favorites" ? favoriteManagerList : dndManagerList)
            : historyList;
        if (list.count < 1)
            return;
        const step = Number(direction) < 0 ? -1 : 1;
        // Starting from a newly opened or switched page, the first arrow
        // selects an actual visible item rather than skipping index zero.
        const index = !listKeyboardSelectionActive || list.currentIndex < 0
            ? (step < 0 ? list.count - 1 : 0)
            : (list.currentIndex + step + list.count) % list.count;
        listKeyboardSelectionActive = true;
        list.currentIndex = index;
        list.positionViewAtIndex(index, ListView.Contain);
    }

    function activateCurrentHistoryItem() {
        // Manager allows explicit ALLOW clicks only; pressing Enter must
        // never implicitly remove a DND policy.
        if (!listKeyboardSelectionActive || activeFilter === "manager")
            return;
        const index = historyList.currentIndex;
        if (index < 0 || index >= filteredNotifications.count)
            return;
        const row = filteredNotifications.get(index);
        if (row)
            root.openNotificationDestination(
                row.notificationId, row.sourceId, row.source, row.websiteHost);
    }

    // Scope Escape to this window's active keyboard ownership.
    function handleEscape() {
        if (!menuOpen || !keyboardActive)
            return;
        if (pendingClearAllKey !== "") {
            cancelClearAll();
            return;
        }
        if (!notificationChrome.dismissMenus())
            close();
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.menuOpen && root.keyboardActive
        onActivated: root.handleEscape()
    }
    Shortcut {
        sequence: "Left"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && root.activeFilter === "manager"
        onActivated: root.cycleManagerPolicyMode(-1)
    }
    Shortcut {
        sequence: "Right"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && root.activeFilter === "manager"
        onActivated: root.cycleManagerPolicyMode(1)
    }
    Shortcut {
        sequence: "Tab"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
        onActivated: root.cycleMainMode(1)
    }
    Shortcut {
        sequence: "Shift+Tab"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
        onActivated: root.cycleMainMode(-1)
    }
    Shortcut {
        sequence: "Enter"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && root.listKeyboardSelectionActive
                 && root.activeFilter !== "manager"
        onActivated: root.activateCurrentHistoryItem()
    }
    Shortcut {
        sequence: "Return"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && root.listKeyboardSelectionActive
                 && root.activeFilter !== "manager"
        onActivated: root.activateCurrentHistoryItem()
    }
    Shortcut {
        sequence: "Up"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
        onActivated: root.moveCurrentList(-1)
    }
    Shortcut {
        sequence: "Down"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
        onActivated: root.moveCurrentList(1)
    }

    property string pendingClearAllKey: ""
    property string pendingClearAllSource: ""

    // Keep the heavy ListView on an actually filtered model.
    // Zero-height delegates force ListView to walk and construct large
    // stretches of hidden history just to fill the viewport.
    ListModel {
        id: filteredNotifications
    }

    ListModel {
        id: managerDndPolicies
    }

    ListModel {
        id: managerVisiblePolicies
    }

    Timer {
        id: filteredScanTimer
        interval: 1
        repeat: false
        onTriggered: root.scanFilteredNotificationsChunk()
    }

    Timer {
        id: filteredRenderTimer
        interval: 1
        repeat: false
        onTriggered: root.appendFilteredPageBatch()
    }

    Timer {
        id: filteredModelRefreshTimer

        interval: 0
        repeat: false

        onTriggered: {
            // A zero-delay timer can still fire after a close. Suppress that
            // race as well as rebuild requests issued while already hidden.
            if (root.hiddenHistoryRebuildPauseEnabled && !root.menuOpen) {
                root.hiddenHistoryRebuildDeferred = true;
                return;
            }
            root.rebuildFilteredNotifications();
        }
    }

    Connections {
        target: NotificationsService

        function onNotificationsRevisionChanged() {
            root.scheduleFilteredModelRebuild();
        }
        function onHistoryReadyChanged(){
            if(NotificationsService.historyReady)root.pendingHistoryCapacity=NotificationsService.maxHistoryEntries;
        }
        function onMaxHistoryEntriesChanged() {
            if (!root.menuOpen || !root.historyCapacityDirty)
                root.pendingHistoryCapacity = NotificationsService.maxHistoryEntries;
        }

        function onPolicyRevisionChanged() {
            root.rebuildManagerDndPolicies();
        }
        function onFavoritesRevisionChanged() {
            root.scheduleFilteredModelRebuild();
        }
    }

    onActiveFilterChanged: {
        listKeyboardSelectionActive = false;
        if (activeFilter === "manager")
            managerSelectionSection = managerPolicyMode === "favorites" ? "favorites" : "dnd";
        root.scheduleFilteredModelRebuild();
    }

    onSearchQueryChanged: {
        listKeyboardSelectionActive = false;
        root.scheduleFilteredModelRebuild();
    }

    onManagerPolicyModeChanged: {
        managerSelectionSection = managerPolicyMode === "favorites" ? "favorites" : "dnd";
        listKeyboardSelectionActive = false;
        root.rebuildManagerDndPolicies();
    }

    Component.onCompleted: {
        pendingHistoryCapacity = NotificationsService.maxHistoryEntries;
        if (hiddenHistoryRebuildPauseEnabled)
            console.warn("SYNTAGMA_BG_PROBE // notifications hidden-history rebuild PAUSED while closed");
        root.scheduleFilteredModelRebuild();
        root.rebuildManagerDndPolicies();
    }

    // ===== APP-WIDE CARD STATE ==================================
    // Favorite, DND and snooze are independent persistent service preferences.

    // ===== WINDOW ===============================================

    implicitWidth: root.panelWidth

    anchors {
        top: true
        bottom: true
        left: false
        right: true
    }

    Widgets.ManagedTopLeftPlacement {
        id:placement
        widgetId:"notifications";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:root.widthTick!==100&&root.widthSettingsReady
        retainPlacement:root.widthTick!==100
        footprint:({width:root.implicitWidth,height:root.height})
        usableArea:root.screen?({x:0,y:root.panelTopMargin,width:root.screen.width,height:root.height}):null
        defaultOrigin:Qt.point((root.screen?.width??2560)-root.implicitWidth-root.panelRightMargin,root.panelTopMargin)
        // Existing notifications-hub-width.json remains sole width writer.
        allowedLevels:["local-width-owner"];storedLevel:"local-width-owner";restoreLevel:level=>level==="local-width-owner"
    }
    margins {
        top: root.panelTopMargin
        bottom: root.panelBottomMargin
        left: root.panelLeftMargin
        right: placement.custom?Math.max(0,(root.screen?.width??0)-root.implicitWidth-placement.left):root.panelRightMargin
    }

    exclusiveZone: 0

    // The closed surface remains mapped and transparent. On open, promote
    // into Overlay without unmapping: native layer-shell reparenting appends
    // the surface above the already-mapped ordinary hardware overlays.
    WlrLayershell.layer: menuOpen ? WlrLayer.Overlay : WlrLayer.Top
    // Same bounded acquisition pulse as the Git/Hospital owner pilot.
    // Never hold Exclusive merely because this history window stays mapped.
    WlrLayershell.keyboardFocus:
        !root.menuOpen || !root.keyboardActive
        ? WlrKeyboardFocus.None
        : root.keyboardLock
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.OnDemand

    color: "transparent"

    surfaceFormat.opaque: false

    // IMPORTANT:
    // Keep the real PanelWindow mapped permanently.
    //
    // Repeated unmap/remap was what triggered the native Qt/Quickshell
    // second-open crash.
    visible: true

    // Closed = invisible + click-through.
    mask: Region {
        x: 0
        y: 0

        width: root.menuOpen ? root.width : 0
        height: root.menuOpen ? root.height : 0
    }

    // Keyboard anchor is separate from the SEARCH editor. The first Tab
    // after opening switches actual Main Modes, not input-widget focus.
    Item {
        id: notificationKeyboardAnchor
        anchors.fill: parent
        enabled: root.menuOpen
        focus: root.menuOpen && root.keyboardActive
        z: -1000

        // Qt may treat Tab as focus-chain navigation before a WindowShortcut
        // fires. Keep a *local* KeyPress path on the navigation anchor; it
        // only runs once the compositor really delivers keys to this window.
        Keys.priority: Keys.BeforeItem
        Keys.onShortcutOverride: function(event) {
            if (!root.standardKeysAvailable)
                return;
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                    || event.key === Qt.Key_Escape)
                event.accepted = true;
        }
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape && root.menuOpen && root.keyboardActive) {
                root.handleEscape();
                event.accepted = true;
                return;
            }
            if (!root.standardKeysAvailable)
                return;
            if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab)
                return;
            const reverse = event.key === Qt.Key_Backtab
                || (event.modifiers & Qt.ShiftModifier) !== 0;
            root.cycleMainMode(reverse ? -1 : 1);
            event.accepted = true;
        }
    }

    // ===== LOCAL VISUAL TYPE: GLOW TEXT =========================

    component GlowText: Item {
        id: glowText

        property string text: ""

        property color textColor: Colors.cyan
        property color glowColor: textColor

        property int pixelSize: 14

        property real glowOpacity: root.textGlowOpacity
        property real glowRadius: root.textGlowRadius
        property int glowSamples: root.textGlowSamples

        property int elideMode: Text.ElideNone
        property int wrapMode: Text.NoWrap
        property int horizontalAlignment: Text.AlignLeft
        property int textFormat: Text.AutoText
        // Real wrapped Text height, independent of the old fixed card height.
        readonly property real fullTextHeight: glowLabel.contentHeight

        GohuText {
            id: glowLabel

            anchors.fill: parent

            text: glowText.text
            textFormat: glowText.textFormat

            font.pixelSize: glowText.pixelSize

            color: glowText.textColor

            elide: glowText.elideMode
            wrapMode: glowText.wrapMode

            horizontalAlignment: glowText.horizontalAlignment
            verticalAlignment: glowText.wrapMode === Text.NoWrap
                               ? Text.AlignVCenter : Text.AlignTop
        }

        SafeDropShadow {
            anchors.fill: glowLabel

            safeSource: glowLabel
            horizontalOffset: 0
            verticalOffset: 0

            radius: glowText.glowRadius
            samples: glowText.glowSamples

            color: glowText.glowColor

            opacity: glowText.glowOpacity

            transparentBorder: true
        }
    }

    // ===== LOCAL VISUAL TYPE: MINI BUTTON =======================

    component MiniButton: Rectangle {
        id: miniButton

        property string label: ""

        property bool active: false
        property bool danger: false

        property color activeColor: Colors.orange

        property int labelPixelSize: 11
        // Only opt in for symbols missing from the pixel-font character map.
        property string symbolFontFamily: ""

        signal triggered

        readonly property bool hovered: buttonMouse.containsMouse
        readonly property bool pressed: buttonMouse.pressed

        readonly property color normalStateColor: active ? activeColor : Colors.cyan

        readonly property color stateColor: {
            if (danger)
                return Colors.red;

            if (pressed)
                return Colors.magenta;

            if (hovered)
                return Colors.orange;

            return normalStateColor;
        }

        color: {
            if (danger && pressed)
                return Colors.red;

            if (danger)
                return Colors.dark;

            if (pressed)
                return Colors.magenta;

            if (hovered)
                return Colors.yellow;

            if (active)
                return Colors.yellow;

            return Colors.dark;
        }

        border.width: 1

        border.color: {
            if (danger && pressed)
                return Colors.black;

            if (danger && hovered)
                return Colors.red;

            if (active)
                return Colors.orange;

            return stateColor;
        }

        GohuText {
            id: miniButtonText

            anchors.centerIn: parent

            text: miniButton.label

            font.family: miniButton.symbolFontFamily !== ""
                ? miniButton.symbolFontFamily : "GohuFont 11 Nerd Font Mono"
            font.pixelSize: miniButton.labelPixelSize

            color: {
                if (miniButton.danger && miniButton.pressed)
                    return Colors.black;

                if (miniButton.danger && miniButton.hovered)
                    return Colors.red;

                if (miniButton.active)
                    return Colors.orange;

                if (miniButton.pressed)
                    return Colors.black;

                return miniButton.stateColor;
            }
        }

        SafeDropShadow {
            anchors.fill: miniButtonText

            safeSource: miniButtonText
            horizontalOffset: 0
            verticalOffset: 0

            radius: 10
            samples: 13

            color: miniButton.danger && (miniButton.hovered || miniButton.pressed) ? Colors.red : miniButton.stateColor

            opacity: miniButton.pressed ? 0.90 : miniButton.hovered ? 0.70 : 0.55

            transparentBorder: true
        }

        SafeDropShadow {
            anchors.fill: miniButton

            safeSource: miniButton
            horizontalOffset: 0
            verticalOffset: 0

            radius: 9
            samples: 13

            color: miniButton.danger && (miniButton.hovered || miniButton.pressed) ? Colors.red : miniButton.active ? Colors.orange : miniButton.stateColor

            opacity: miniButton.pressed ? 0.60 : miniButton.hovered ? 0.44 : miniButton.active ? 0.32 : 0.10

            z: -1

            transparentBorder: true
        }

        MouseArea {
            id: buttonMouse

            anchors.fill: parent

            hoverEnabled: true

            onClicked: {
                miniButton.triggered();
            }
        }
    }

    // ===== LOCAL VISUAL TYPE: FILTER BUTTON =====================

    component FilterButton: Rectangle {
        id: filterButton

        property string filterId: ""
        property string label: ""

        property color accentColor: Colors.cyan

        readonly property bool active: root.activeFilter === filterId

        readonly property bool hovered: filterMouse.containsMouse

        readonly property bool pressed: filterMouse.pressed

        height: root.filterButtonHeight

        color: active ? Colors.yellow : pressed ? Colors.magenta : Colors.dark

        border.width: 1

        border.color: active ? Colors.orange : pressed ? Colors.magenta : accentColor

        GohuText {
            id: filterLabel

            anchors.centerIn: parent

            text: filterButton.label

            font.pixelSize: 10

            color: filterButton.active ? Colors.orange : filterButton.pressed ? Colors.black : filterButton.accentColor
        }

        SafeDropShadow {
            anchors.fill: filterLabel

            safeSource: filterLabel
            horizontalOffset: 0
            verticalOffset: 0

            radius: filterButton.hovered || filterButton.active ? 12 : 8

            samples: 13

            color: filterButton.active ? Colors.orange : filterButton.pressed ? Colors.magenta : filterButton.accentColor

            opacity: filterButton.active ? 0.82 : filterButton.hovered ? 0.76 : 0.52

            transparentBorder: true
        }

        SafeDropShadow {
            anchors.fill: filterButton

            safeSource: filterButton
            horizontalOffset: 0
            verticalOffset: 0

            radius: 9
            samples: 13

            color: filterButton.active ? Colors.orange : filterButton.pressed ? Colors.magenta : filterButton.accentColor

            opacity: filterButton.active ? 0.52 : filterButton.hovered ? 0.40 : 0.14

            z: -1

            transparentBorder: true
        }

        MouseArea {
            id: filterMouse

            anchors.fill: parent

            hoverEnabled: true

            onClicked: {
                root.activeFilter = filterButton.filterId;
            }
        }
    }

    // ===== FUNCTIONS ============================================

    function open() {
        menuOpen = true;
        keyboardOwnershipRequested();
    }

    function close() {
        menuOpen = false;
    }

    function toggle() {
        menuOpen = !menuOpen;
        if (menuOpen)
            keyboardOwnershipRequested();
    }

    // ===== APP STATE HELPERS ====================================

    function appKeyFor(sourceId, source) {
        return NotificationsService.sourceKey(sourceId, source);
    }

    function scopeTag(kind, detailLabel) {
        if (kind === "conversation")
            return String(detailLabel || "").indexOf("DM // ") === 0
                ? "DM" : "CHAT";
        const labels = {
            "app": "APP", "website": "SITE", "title": "TITLE",
            "sender": "SENDER", "conversation": "CHAT", "group": "GROUP",
            "thread": "THREAD", "account": "ACCT",
            "server": "SERVER", "channel": "CHAN", "event": "EVENT",
            "resource": "RSRC", "resourceEvent": "R+E"
        };
        return labels[String(kind || "")] || "APP";
    }

    // ===== CLASSIFICATION =========================================
    //
    // Legacy sender group remains the presentation/color-tone choice.
    // Filters use independent origin/domain/severity facets below, so one
    // Apollo SYSTEM warning appears in Apollo, System and Warning without
    // duplicating or rewriting its history record.
    // A category like "important" or "reminder" is NOT an Apollo source.

    function isWarning(category, severity) {
        const c = String(category || "").trim().toLowerCase();
        const s = String(severity || "").trim().toLowerCase();
        return s === "warning" || s === "critical" || s === "emergency"
            || c === "warning" || c === "critical" || c === "emergency";
    }

    // Sender name and desktop entry are best-effort identities supplied by
    // the originating app. Do not look at private titles/message bodies to
    // guess classification. Browser-only notifications with no site metadata
    // correctly remain Apps.
    function isCommunicationSource(source, sourceId) {
        const sourceText = String(source || "").trim().toLowerCase();
        const sourceIdText = String(sourceId || "").trim().toLowerCase();
        const tokens = (sourceText + " " + sourceIdText).split(/[^a-z0-9]+/);
        const known = [
            "discord", "vesktop", "equibop", "session", "signal",
            "telegram", "telegramdesktop", "element", "matrix",
            "slack", "teams", "whatsapp", "thunderbird", "gmail",
            "outlook", "protonmail", "skype", "zoom", "mattermost",
            "mastodon", "bluesky", "youtube", "twitch", "reddit"
        ];

        if (sourceText === "proton mail" || sourceText === "proton-mail")
            return true;

        for (let i = 0; i < known.length; i++) {
            if (tokens.indexOf(known[i]) !== -1)
                return true;
        }

        return false;
    }

    function classificationFor(source, sourceId, category, severity) {
        const sourceText = String(source || "").trim().toLowerCase();
        const sourceIdText = String(sourceId || "").trim().toLowerCase();
        const categoryText = String(category || "").trim().toLowerCase();
        const categoryFamily = categoryText.split(".")[0];

        // External desktop notifications often have no category hint.
        // Named communication senders can still be recognized; other
        // browser/app events remain in Apps unless their hint says otherwise.
        let group = "apps";
        if (sourceText.indexOf("apollo") !== -1
                || sourceIdText.indexOf("apollo") !== -1
                || sourceText === "hospital" || sourceText === "git"
                || sourceText === "cpu++" || sourceText === "weather station"
                || sourceText === "appcontrol"
                || categoryText === "apollo" || categoryText === "internal") {
            group = "apollo";
        } else if (root.isCommunicationSource(source, sourceId)
                || categoryFamily === "email" || categoryFamily === "im"
                || categoryFamily === "call" || categoryFamily === "presence"
                || categoryText === "social" || categoryText === "friend"
                || categoryText === "friends" || categoryText === "message"
                || categoryText === "communication" || categoryText === "audio"
                || categoryText === "voice" || categoryText === "media"
                || categoryText === "fullscreen") {
            group = "social";
        } else if (categoryFamily === "device" || categoryFamily === "network"
                || categoryText === "system" || categoryText === "technical"
                || categoryText === "hardware" || categoryText === "resource"
                || categoryText === "telemetry") {
            group = "system";
        }

        // A critical message from Signal stays Social, but also appears in
        // the Warning view. Presentation color can reflect the urgency.
        const tone = root.isWarning(category, severity) ? "warning"
                   : group === "apollo" ? "apollo"
                   : group === "social" ? "social" : "system";
        return { group: group, tone: tone };
    }

    function baseColorForTone(tone) {
        if (tone === "warning")
            return Colors.red;

        if (tone === "apollo")
            return Colors.orange;

        if (tone === "social")
            return root.omnitrixGreen;

        return Colors.cyan;
    }

    // ===== SEARCH / FILTER ======================================

    // Latest receipt/update time, formatted in the local timezone.
    function eventTimestamp(createdAt, updatedAt) {
        return TimeInk.eventLabel(createdAt,updatedAt,weatherUse24Hour);
    }

    function scheduleFilteredModelRebuild() {
        // Cancel any stale partial scan or render from the previous query.
        filteredScanTimer.stop();
        filteredRenderTimer.stop();
        pendingHistoryRows = null;
        if (hiddenHistoryRebuildPauseEnabled && !menuOpen) {
            hiddenHistoryRebuildDeferred = true;
            filteredModelRefreshTimer.stop();
            return;
        }
        filteredModelRefreshTimer.restart();
    }

    // Report identity comes from the stored event, not an inferred message
    // keyword. Existing solar records get the expanded layout after reload.
    function reportKindFor(entry) {
        const context = entry.context || {};
        const eventType = String(context.eventType || "");
        const sourceId = String(entry.sourceId || "").toLowerCase();
        if (SystemPresentation.describe(sourceId,entry.category,context,entry.metrics))
            return "system";
        if (eventType === "solar-daily-report" && sourceId === "weather-space")
            return "solar";
        if (eventType === "weather-daily-report" && sourceId === "weather-brief")
            return "weather";
        return "";
    }

    function reportNumber(value, digits, suffix) {
        if (value === null || value === undefined || value === "")
            return "UNAVAILABLE";
        const number = Number(value);
        if (!isFinite(number))
            return "UNAVAILABLE";
        return number.toFixed(digits) + String(suffix || "");
    }

    function reportObserved(raw) {
        const value = String(raw || "").trim();
        if (!value)
            return "TIME UNAVAILABLE";
        return LocalTime.observedUtcLabel(value,root.weatherUse24Hour);
    }

    function reportDetailsFor(entry, kind) {
        const m = entry.metrics || {};
        const ctx = entry.context || {};
        if (kind === "system") return String(entry.message||"");
        if (kind === "solar") {
            const stamps = ctx.observationTimesUtc || {};
            return [
                "GEOMAGNETIC // Kp " + root.reportNumber(m.kp, 1, "")
                    + "  " + (Number(m.kp) >= 5 ? "STORM RANGE" : "OBSERVED"),
                "SOLAR WIND // " + root.reportNumber(m.solarWindKmS, 0, " km/s"),
                "MAGNETIC Bz // " + root.reportNumber(m.magneticBzNt, 1, " nT"),
                "MAGNETIC Bt // " + root.reportNumber(m.magneticBtNt, 1, " nT"),
                "RADIO FLUX F10.7 // " + root.reportNumber(m.solarFluxSfu, 0, " SFU"),
                "",
                "NOAA OBSERVATIONS // UTC",
                "Kp // " + root.reportObserved(stamps.kp),
                "WIND // " + root.reportObserved(stamps.solarWind),
                "FIELD // " + root.reportObserved(stamps.magneticField),
                "FLUX // " + root.reportObserved(stamps.solarFlux)
            ].join("\n");
        }
        if (kind === "weather") {
            const aqiAvailable = m.aqi !== null && m.aqi !== undefined
                                 && isFinite(Number(m.aqi));
            return [
                "CONDITIONS // " + String(m.condition || "UNKNOWN").toUpperCase(),
                "TEMPERATURE // " + root.reportNumber(m.temperatureF, 0, "°F"),
                "FEELS LIKE // " + root.reportNumber(m.feelsLikeF, 0, "°F"),
                "HUMIDITY // " + root.reportNumber(m.humidityPercent, 0, "%"),
                "WIND // " + (String(m.windDirection || "").toUpperCase())
                    + " " + root.reportNumber(m.windMph, 0, " mph"),
                "",
                "AIR QUALITY // " + (aqiAvailable
                    ? root.reportNumber(m.aqi, 0, "") + "  " + String(m.aqiLabel || "")
                    : "NOT AVAILABLE"),
                "PM2.5 // " + root.reportNumber(m.pm25, 1, " µg/m³"),
                "PM10 // " + root.reportNumber(m.pm10, 1, " µg/m³"),
                "",
                "WEATHER OBSERVED // " + root.reportObserved(ctx.observedAtUtc),
                "DATA // WTTR.IN / OPEN-METEO",
                "AQI // LAST AVAILABLE (SEPARATE)"
            ].join("\n");
        }
        return "";
    }

    function rebuildFilteredNotifications() {
        filteredScanTimer.stop();
        filteredRenderTimer.stop();
        pendingHistoryRows = null;
        const scope=HistoryProjection.scopeKey(root.activeFilter,root.searchQuery);
        const scopeChanged=scope!==renderedFilterScope;
        sameScopeScan=!scopeChanged&&filteredNotifications.count>0;
        if(scopeChanged){
            // A deliberate query/filter switch starts a fresh reading scope.
            filteredNotifications.clear();
            filteredRows=[];
            filterVisibleTarget=0;
            filterRequestedCapacity=filterPageSize;
        }
        renderedFilterScope=scope;
        filterScanRows = [];
        filterScanIndex = 0;
        scanRevision=NotificationsService.notificationsRevision;
        if (root.activeFilter === "manager") {
            filterBuildInProgress = false;
            return;
        }
        filterBuildInProgress = true;
        filteredScanTimer.start();
    }

    function scanFilteredNotificationsChunk() {
        if (!filterBuildInProgress)
            return;
        const traceStartMs = bgLagProbeEnabled ? Date.now() : 0;
        const total = NotificationsService.notifications.count;
        const start = filterScanIndex;
        const end = Math.min(total, filterScanIndex + 64);
        const rows = filterScanRows;
        for (let i = filterScanIndex; i < end; i++) {
            const entry = NotificationsService.notifications.get(i);
            const classification = root.classificationFor(entry.source, entry.sourceId, entry.category, entry.severity);
            const facets = NotificationFacets.facetsFor(entry);
            const reportKind = root.reportKindFor(entry);
            if (!root.notificationMatches(entry.source, entry.sourceId, entry.title, entry.message, entry.category, entry.severity, classification.group, facets, entry))
                continue;
            rows.push({
                ordinal: i,
                data: {
                    "notificationId": String(entry.id || ""),
                    "eventRevision":Number(entry.eventRevision||0),
                    "source": String(entry.source || ""),
                    "sourceId": String(entry.sourceId || ""),
                    "phoneDeviceName":String((entry.context||{}).phoneDeviceName||""),
                    "title": String(entry.title || ""),
                    // Keep the exact title used by the backend policy matcher.
                    "originalTitle": String(entry.originalTitle || entry.title || ""),
                    "message": String(entry.message || ""),
                    "appIcon": String(entry.appIcon || ""),
                    "iconRole":String(entry.iconRole||""),
                    "nativeImage": String(entry.image || ""),
                    "nativeImagePreview": String(entry.imagePreview || ""),
                    "nativeBodyMedia":entry.nativeBodyMedia===true,
                    "attachmentPreviewJson":String(entry.attachmentPreviewJson||""),
                    "youtubeMediaJson":String(entry.youtubeMediaJson||""),
                    "messagePresentation":entry.messagePresentation===true,
                    "groupMediaJson":String(entry.groupMediaJson||""),
                    "messageAvatarProvided":entry.messageAvatarProvided===true,
                    "inlineReplyReceipt":String(entry.inlineReplyReceipt||""),
                    "website": String(entry.website || ""),
                    "websiteHost": String(entry.websiteHost || ""),
                    "websiteIcon": String(entry.websiteIcon || ""),
                    // Flat strings survive ListModel's typed-role conversion;
                    // no QML callback or native action enters the model.
                    "scopeInfoJson": JSON.stringify((entry.context || {}).notificationScope || {}),
                    "eventType": String((entry.context || {}).eventType || ""),
                    "resourceId": String((entry.context || {}).resourceId || ""),
                    "resourceLabel": String((entry.context || {}).resourceLabel || ""),
                    "legacyMetric": String((entry.context || {}).metric || ""),
                    "category": String(entry.category || "generic"),
                    "severity": String(entry.severity || "normal"),
                    "createdAt": Number(entry.createdAt || 0),
                    "updatedAt": Number(entry.updatedAt || 0),
                    "reportKind": reportKind,
                    "weatherDataJson": JSON.stringify(WeatherPresentation.describe(entry.sourceId,entry.category,entry.context,entry.metrics)),
                    "systemDataJson": JSON.stringify(SystemPresentation.describe(entry.sourceId,entry.category,entry.context,entry.metrics)),
                    "reportDetails": root.reportDetailsFor(entry, reportKind),
                    "reportContextJson": (reportKind === "solar"||reportKind === "weather") ? JSON.stringify({metrics:entry.metrics||{},context:entry.context||{}}) : "",
                    "updateKind": entry.sourceId === "apollo-update-monitor"
                                  ? String((entry.context || {}).updateKind || "") : "",
                    "updateToken": entry.sourceId === "apollo-update-monitor"
                                   ? String((entry.context || {}).updateToken || "") : ""
                }
            });
        }
        filterScanIndex = end;
        if (traceStartMs)
            reportBgRebuild(traceStartMs, end - start);
        if (end < total) {
            filteredScanTimer.start();
            return;
        }
        // Sort only the small, in-memory matching metadata array, without
        // touching the durable archive or growing thousands of QML delegates.
        rows.sort(function(a, b) {
            const aTime = Math.max(a.data.updatedAt, a.data.createdAt);
            const bTime = Math.max(b.data.updatedAt, b.data.createdAt);
            return (bTime - aTime) || (b.ordinal - a.ordinal);
        });
        if(scanRevision!==NotificationsService.notificationsRevision){
            scheduleFilteredModelRebuild();return;
        }
        filterScanRows = [];
        filterBuildInProgress = false;
        if(sameScopeScan){pendingHistoryRows=rows;commitPendingHistoryProjection();}
        else {filteredRows=rows;appendNextFilteredPage();}
    }

    function commitPendingHistoryProjection(){
        if(!pendingHistoryRows||historyList.moving||scrollBarArea.pointerInteractionActive)return;
        const rows=pendingHistoryRows;pendingHistoryRows=null;
        // Capture immediately before changing the projection, so wheel or
        // keyboard movement during the asynchronous scan is always respected.
        const anchor=HistoryProjection.capture(historyList,filteredNotifications);
        const focusReceipt=HistoryProjection.focusReceipt(historyList,root.activeFocusItem);
        const oldIds=HistoryProjection.ids(filteredNotifications);
        const resolved=HistoryProjection.locate(anchor,oldIds,rows);
        const anchorCapacity=resolved.index+Math.min(8,Math.max(1,filteredNotifications.count-anchor.index));
        filterRequestedCapacity=Math.max(filterPageSize,filterRequestedCapacity,anchorCapacity);
        const count=Math.min(rows.length,filterRequestedCapacity);
        const currentId=listKeyboardSelectionActive&&historyList.currentIndex>=0
          ?oldIds[historyList.currentIndex]:"";
        const changed=HistoryProjection.reconcile(filteredNotifications,rows,count);
        filteredRows=rows;filterVisibleTarget=count;
        if(changed){
            if(currentId){const selected=rows.findIndex(r=>r.data.notificationId===currentId);if(selected>=0&&selected<count)historyList.currentIndex=selected;else listKeyboardSelectionActive=false;}
            HistoryProjection.restore(historyList,anchor,resolved,ListView.Beginning);
            HistoryProjection.restoreFocus(historyList,focusReceipt);
        }

    }

    function appendNextFilteredPage() {
        if (filterBuildInProgress || pendingHistoryRows || filterVisibleTarget > filteredNotifications.count)
            return;
        filterRequestedCapacity=Math.max(filterPageSize,filterRequestedCapacity,
                                        filteredNotifications.count+filterPageSize);
        filterVisibleTarget = Math.min(filteredRows.length,filterRequestedCapacity);
        if (filterVisibleTarget > filteredNotifications.count)
            filteredRenderTimer.start();
    }

    function appendFilteredPageBatch() {
        const rows = filteredRows;
        const end = Math.min(filterVisibleTarget, filteredNotifications.count + 24);
        for (let j = filteredNotifications.count; j < end; j++)
            filteredNotifications.append(rows[j].data);
        if (filteredNotifications.count < filterVisibleTarget)
            filteredRenderTimer.start();
    }

    function rebuildManagerDndPolicies() {
        managerDndPolicies.clear();
        managerVisiblePolicies.clear();

        for (var i = 0; i < NotificationsService.sourcePolicies.count; i++) {
            var policy = NotificationsService.sourcePolicies.get(i);

            const snoozeUntil = Number(policy.snoozeUntil || 0);
            if (policy.blocked !== true
                    && policy.dnd !== true && snoozeUntil <= Date.now())
                continue;

            const row = {
                "appKey": String(policy.appKey || ""),
                "source": String(policy.source || ""),
                "sourceId": String(policy.sourceId || ""),
                "dnd": policy.dnd === true,
                "snoozeUntil": snoozeUntil,
                "blocked": policy.blocked === true
            };
            managerDndPolicies.append(row);
            if ((managerPolicyMode === "dnd" && row.dnd)
                    || (managerPolicyMode === "zz" && snoozeUntil > Date.now())
                    || (managerPolicyMode === "block" && row.blocked))
                managerVisiblePolicies.append(row);
        }
    }

    function durationLabel(durationMs) {
        var milliseconds = Math.max(0, Number(durationMs || 0));
        var hour = 60 * 60 * 1000;
        var day = 24 * hour;

        if (milliseconds >= day && milliseconds % day === 0) {
            var days = Math.round(milliseconds / day);
            return days + (days === 1 ? " DAY" : " DAYS");
        }

        if (milliseconds >= hour && milliseconds % hour === 0) {
            var hours = Math.round(milliseconds / hour);
            return hours + (hours === 1 ? " HOUR" : " HOURS");
        }

        return Math.round(milliseconds / 60000) + " MIN";
    }

    function notificationMatches(source, sourceId, title, message, category, severity, filterGroup, facets, entry) {
        // Warning is an overlapping severity view, not a source category.
        if (root.activeFilter === "warning") {
            if (!root.isWarning(category, severity))
                return false;
        } else if (root.activeFilter === "favorites") {
            if (!NotificationsService.isFavorite(root.appKeyFor(sourceId, source))
                    && !NotificationsService.isFavoriteForNotification(entry))
                return false;
        } else if (root.activeFilter !== "all"
                   && !NotificationFacets.matches(root.activeFilter, facets, false)) {
            return false;
        }

        var query = String(root.searchQuery || "").trim().toLowerCase();

        if (query === "")
            return true;

        var haystack = [source, title, message, category, severity].join(" ").toLowerCase();

        return haystack.indexOf(query) !== -1;
    }

    // ===== ICON HELPER ==========================================

    function resolveAppIcon(appIcon, sourceId) {
        var icon = String(appIcon || "");

        if (icon === "")
            icon = String(sourceId || "");

        if (icon === "")
            return "";

        if (icon.indexOf("/") === 0 || icon.indexOf("file:") === 0 || icon.indexOf("image:") === 0 || icon.indexOf("data:") === 0)
            return icon;

        return Quickshell.iconPath(icon, true);
    }

    function resolveNotificationIcon(appIcon, sourceId, website, websiteHost) {
        if (website !== "") {
            // Native Notification.image can be arbitrary notification media,
            // not a website logo. Allow only bundled offline site artwork.
            const kind = BrowserSiteIdentity.iconKindFor(websiteHost);
            if (kind === "youtube")
                return Qt.resolvedUrl("../../assets/notifications/youtube.svg");
            if (kind === "proton-mail")
                return Qt.resolvedUrl("../../assets/notifications/proton-mail.svg");
            return ""; // Fall back to the website initials, never Brave media.
        }
        return root.resolveAppIcon(appIcon, sourceId);
    }

    function websiteMonogram(website, websiteHost) {
        return BrowserSiteIdentity.initialsFor(website, websiteHost);
    }

    // ===== DISMISS ==============================================
    //
    // Dismiss is notification-specific.
    // Favorite / snooze / DND are app-wide.

    function dismissNotification(notificationId, expectedRevision) {
        var eventId = String(notificationId || "");

        if (eventId === "")
            return false;
        var exact=false;

        for (var historyIndex = NotificationsService.notifications.count - 1; historyIndex >= 0; historyIndex--) {
            var entry = NotificationsService.notifications.get(historyIndex);

            if (String(entry.id || "") === eventId) {
                if(Number(entry.eventRevision||0)!==expectedRevision)return false;
                exact=true;
                NotificationsService.rememberRollingDismissal(entry);
                NotificationsService.notifications.remove(historyIndex);
                break;
            }
        }

        if(!exact)return false;
        for (var i = NotificationsService.activeNotifications.count - 1; i >= 0; i--) {
            var active = NotificationsService.activeNotifications.get(i);

            if (String(active.id || "") === eventId)
                NotificationsService.activeNotifications.remove(i);
        }

        NotificationsService.markNotificationsChanged();
        NotificationsService.scheduleHistorySave();
        return NotificationsService.indexOfNotification(NotificationsService.notifications,eventId)<0;
    }

    function requestClearAllForApp(appKey, source) {
        root.pendingClearAllKey = String(appKey || "");
        root.pendingClearAllSource = String(source || appKey || "");
    }

    function cancelClearAll() {
        root.pendingClearAllKey = "";
        root.pendingClearAllSource = "";
    }

    function confirmClearAll() {
        if (root.pendingClearAllKey === "")
            return;

        NotificationsService.clearNotificationsForSource(root.pendingClearAllKey);
        root.cancelClearAll();
    }

    // ===== NOTIFICATION DESTINATION =============================
    // Live native senders may provide an actual per-notification target
    // through the freedesktop "default" action. Invoke the exact Qt action,
    // not a guessed URL and not a serialized history callback.
    // A historical website notification only identifies its ORIGIN, so
    // opening that origin is a fallback, never an exact message deep link.
    function openNotificationDestination(notificationId, sourceId, source, websiteHost) {
        if (NotificationsService.invokeExternalDefaultAction(notificationId))
            return "native-default";
        // Internal Apollo event IDs resolve through the existing service,
        // which validates sourceId/eventType and emits a shell-only route.
        if(NotificationsService.requestYoutubeVideoDestination(notificationId))return "youtube-video";
        if(BrowserSiteIdentity.iconKindFor(websiteHost)==="youtube")return "video-unavailable";
        if (NotificationsService.requestApolloDestination(notificationId))
            return "apollo-view";

        if (BrowserSiteIdentity.chromiumFamily(source, sourceId)) {
            const hostname = BrowserSiteIdentity.hostnameFor(websiteHost);
            if (hostname !== "") {
                // Direct argv, no shell evaluation or title/body URL scraping.
                Quickshell.execDetached(["xdg-open", "https://" + hostname + "/"]);
                return "site-home";
            }
        }

        root.takeMeToApp(sourceId, source);
        return "application";
    }

    // ===== APP NAVIGATION =======================================
    //
    // These actions are intentionally limited to:
    //   - focus an exact matching app_id / XWayland class
    //   - move that exact matching window to the current workspace
    //   - launch its desktop entry if no exact window match exists
    //
    // No kill/delete/privileged action lives here.

    function normalizedDesktopId(sourceId) {
        var id = String(sourceId || "").trim();

        if (id.endsWith(".desktop"))
            id = id.slice(0, -8);

        return id;
    }

    function takeMeToApp(sourceId, source) {
        if (ZoomNavigationBridge.requestDesktop(sourceId,"notification")) return;
        var desktopId = root.normalizedDesktopId(sourceId);

        if (desktopId === "") {
            console.warn("Notification Hub: no desktop entry for TAKE ME TO:", source);
            return;
        }

        var script = 'id="$1"; ' + 'tree="$(swaymsg -t get_tree -r)"; ' + 'con="$(printf "%s" "$tree" | jq -r --arg id "$id" ' + '\'.. | objects ' + '| select(((.app_id? // "") | ascii_downcase) == ($id | ascii_downcase) ' + 'or (((.window_properties.class? // "") | ascii_downcase) == ($id | ascii_downcase))) ' + '| .id\' | head -n 1)"; ' + 'if [ -n "$con" ] && [ "$con" != "null" ]; then ' + '  swaymsg "[con_id=$con]" focus >/dev/null; ' + 'else ' + '  gtk-launch "$id" >/dev/null 2>&1 & ' + 'fi';

        Quickshell.execDetached(["bash", "-lc", script, "_", desktopId]);
    }

    function bringAppHere(sourceId, source) {
        if (ZoomNavigationBridge.requestDesktop(sourceId,"notification")) return;
        var desktopId = root.normalizedDesktopId(sourceId);

        if (desktopId === "") {
            console.warn("Notification Hub: no desktop entry for BRING HERE:", source);
            return;
        }

        var script = 'id="$1"; ' + 'tree="$(swaymsg -t get_tree -r)"; ' + 'con="$(printf "%s" "$tree" | jq -r --arg id "$id" ' + '\'.. | objects ' + '| select(((.app_id? // "") | ascii_downcase) == ($id | ascii_downcase) ' + 'or (((.window_properties.class? // "") | ascii_downcase) == ($id | ascii_downcase))) ' + '| .id\' | head -n 1)"; ' + 'if [ -n "$con" ] && [ "$con" != "null" ]; then ' + '  ws="$(swaymsg -t get_workspaces -r ' + '| jq -r \'.[] | select(.focused == true) | .name\' | head -n 1)"; ' + '  if [ -n "$ws" ]; then ' + '    swaymsg "[con_id=$con]" move container to workspace "$ws" >/dev/null; ' + '    swaymsg "[con_id=$con]" focus >/dev/null; ' + '  fi; ' + 'else ' + '  gtk-launch "$id" >/dev/null 2>&1 & ' + 'fi';

        Quickshell.execDetached(["bash", "-lc", script, "_", desktopId]);
    }

    // ===== HUB CONTENT ==========================================
    //
    // This Item never gets destroyed when the menu closes.
    // It only becomes transparent.
    //
    // Heavy animations added later should bind their running/enabled
    // state to root.menuOpen so the persistent hidden window can sleep.

    Item {
        id: hubContent

        anchors.fill: parent

        opacity: root.menuOpen ? 1.0 : 0.0

        // ===== MAIN WINDOW PANEL ================================
        //
        // Notifications now uses the same reusable large-window chassis as the
        // other major menus. The close/wide spreads are intentionally bounded
        // by frameInset so the glow is fully rendered instead of being clipped
        // by the native PanelWindow edge.

        Rectangle {
            id: frameGlowSource

            anchors.fill: parent
            anchors.margins: root.frameInset

            color: "transparent"

            // This border is only the effect source. Making it thicker gives
            // the blur enough orange energy without changing the visible 2px
            // frame rendered by WindowPanelFrame below.
            border.width: 4
            border.color: Colors.orange
            z: -2
        }

        SafeDropShadow {
            anchors.fill: frameGlowSource
            safeSource: frameGlowSource
            horizontalOffset: 0
            verticalOffset: 0
            radius: root.frameCloseGlowRadius
            samples: root.frameCloseGlowSamples
            color: Colors.orange
            opacity: root.relationshipFocusModeActive
                     ? (root.relationshipFocused ? 0.70 : 0.10)
                     : root.frameCloseGlowOpacity
            z: -3
            transparentBorder: true
        }

        SafeDropShadow {
            anchors.fill: frameGlowSource
            safeSource: frameGlowSource
            horizontalOffset: 0
            verticalOffset: 0
            radius: root.frameWideGlowRadius
            samples: root.frameWideGlowSamples
            color: Colors.orange
            opacity: root.frameWideGlowOpacity
            z: -4
            transparentBorder: true
        }

        WindowPanelFrame {
            id: frame

            anchors.fill: parent
            anchors.margins: root.frameInset

            HoverHandler {
                enabled: root.menuOpen
                onHoveredChanged: {
                    if (hovered)
                        root.keyboardOwnershipRequested();
                }
            }

            fillColor: Colors.black
            fillOpacity: root.backgroundOpacity

            borderWidth: 2
            borderColor: Colors.orange

            // The Hub is translucent, so a full rectangular shadow would show
            // through the glass. Its glow comes from frameGlowSource instead.
            glowVisible: false

            // Keep the native mapped window and original translucent frame.
            // Only the top presentation is delegated to canonical chrome.
            WindowPanelFrame {
                id: notificationChrome
                anchors.fill: parent
                z: 110
                visible: root.menuOpen
                fillVisible: false
                borderVisible: false
                glowVisible: false
                managed: true
                widgetName: "NOTIFICATIONS"
                widgetHeading: "NOTIFICATION HUB"
                managedHeadingColor: Colors.magenta
                managedDividerColor: Colors.cyan
                soulExplanation: "Browse stored notifications, filter history and manage notification policies. Closing the hub does not dismiss any notification."
                prismExplanation: "Orange identifies the hub frame and nonzero stored count; cyan identifies navigation; zero stored notifications are white."
                objectName: "notificationsHubManagedFrame"
                currentSize: root.managedWidthIds[CustomSize.stops.indexOf(root.widthTick)] || "custom"
                tesseractResizeParent: true
                tesseractResizeProgress: root.widthTick
                tesseractResizeStops: root.managedWidthIds.map((level,index) => ({
                    tick: CustomSize.stops[index], label: level.toUpperCase()
                }))
                onManagedResizeProgressRequested: tick => root.requestWidthTick(tick)
                sizeOptions: root.managedWidthIds.map(level => ({ id: level, label: level.toUpperCase() }))
                onManagedSizeRequested: level => root.requestWindowWidth(level)
                geometryReady:placement.ready
                positionSupported:placement.movable
                geometryOutputName:root.screen?root.screen.name:""
                geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
                managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"notificationsPositionDrag"
                managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
                positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
                lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
                onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
                onManagedPositionResetRequested:placement.reset()
                onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
                persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
                persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
                onManagedGeometrySaveRequested:replace=>placement.save(replace)
                managedCloseBlackBacking: true
                managedCloseAccessibleName: "Close Notifications Hub"
                onManagedCloseRequested: root.close()
                managedHeaderExtras: Component {
                    Item {
                        implicitWidth: storedStatusRow.implicitWidth
                        Row {
                            id: storedStatusRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            GlowText {
                                id: storedCountNumber
            
                                anchors.verticalCenter: parent.verticalCenter
            
                                width: 36
                                height: 30
            
                                text: String(NotificationsService.notifications.count)
            
                                pixelSize: root.storedCountFontSize
            
                                horizontalAlignment: Text.AlignRight
            
                                textColor: NotificationsService.notifications.count === 0 ? Colors.white : Colors.orange
            
                                glowColor: NotificationsService.notifications.count === 0 ? Colors.cyan : Colors.orange
            
                                glowRadius: NotificationsService.notifications.count === 0 ? root.tightGlowRadius : root.textGlowRadius
            
                                glowSamples: NotificationsService.notifications.count === 0 ? root.tightGlowSamples : root.textGlowSamples
                            }
            
                            GlowText {
                                id: storedLabel
            
                                anchors.verticalCenter: parent.verticalCenter
            
                                width: 56
                                height: 30
            
                                text: "STORED"
            
                                pixelSize: root.storedCountFontSize
            
                                textColor: Colors.cyan
                                glowColor: Colors.cyan
                            }
                        }
                    }
                }
            }

            // ===== HEADER =======================================

            Rectangle {
                id: header

                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }

                height: (notificationChrome.managedBodyHost
                    ? notificationChrome.managedBodyHost.y : 63)
                    + root.searchHeight + 8 + root.filterStripHeight + 7

                color: "transparent"

                border.width: 1
                border.color: Colors.cyan

                // ===== SEARCH ===================================

                Rectangle {
                    id: searchBox

                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                    }

                    anchors.topMargin: notificationChrome.managedBodyHost
                        ? notificationChrome.managedBodyHost.y : 63
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14

                    height: root.searchHeight

                    color: Colors.dark

                    border.width: 1
                    border.color: searchInput.activeFocus ? Colors.orange : searchMouse.containsMouse ? Colors.cyan : Colors.cyan

                    SafeDropShadow {
                        anchors.fill: parent

                        safeSource: searchBox
                        horizontalOffset: 0
                        verticalOffset: 0

                        radius: searchInput.activeFocus ? 10 : 7

                        samples: 13

                        color: searchInput.activeFocus ? Colors.orange : Colors.cyan

                        opacity: searchInput.activeFocus ? 0.42 : searchMouse.containsMouse ? 0.30 : 0.14

                        z: -1

                        transparentBorder: true
                    }

                    Image {
                        objectName: "notificationHubLocalSearchIcon"
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 10
                        width: 18
                        height: 18
                        source: "../../assets/icons/local-search-microscope.svg"
                        fillMode: Image.PreserveAspectFit
                    }

                    TextInput {
                        id: searchInput
                        objectName: "notificationHubSearchInput"

                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            left: parent.left
                            right: parent.right
                        }

                        anchors.leftMargin: 34
                        anchors.rightMargin: 10

                        text: root.searchQuery

                        font.family: "GohuFont 11 Nerd Font Mono"
                        font.pixelSize: 12

                        color: Colors.magenta

                        cursorDelegate: Rectangle {
                            width: 2
                            height: searchInput.cursorRectangle.height
                            color: Colors.orange
                        }

                        verticalAlignment: TextInput.AlignVCenter

                        selectByMouse: true

                        clip: true

                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Escape && root.menuOpen && root.keyboardActive) {
                                root.handleEscape();
                                event.accepted = true;
                            }
                        }
                        onTextChanged: {
                            if (root.searchQuery !== text)
                                root.searchQuery = text;
                        }
                    }

                    SafeDropShadow {
                        anchors.fill: searchInput

                        safeSource: searchInput
                        horizontalOffset: 0
                        verticalOffset: 0

                        radius: root.tightGlowRadius
                        samples: root.tightGlowSamples

                        color: Colors.magenta

                        opacity: 0.52

                        transparentBorder: true
                    }

                    GohuText {
                        anchors {
                            left: searchInput.left
                            verticalCenter: parent.verticalCenter
                        }

                        visible: searchInput.text.length === 0 && !searchInput.activeFocus

                        text: "SEARCH HISTORY..."

                        font.pixelSize: 11

                        color: Colors.cyan

                        opacity: 0.48
                    }

                    MouseArea {
                        id: searchMouse

                        anchors.fill: parent

                        hoverEnabled: true

                        acceptedButtons: Qt.NoButton

                        cursorShape: Qt.IBeamCursor
                    }
                }

                // ===== FILTER STRIP ==============================

                Row {
                    id: filterStrip

                    anchors {
                        top: searchBox.bottom
                        left: parent.left
                        right: parent.right
                    }

                    anchors.topMargin: 8
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14

                    height: root.filterStripHeight

                    spacing: root.filterButtonSpacing

                    readonly property real buttonWidth: (width - (spacing * 7)) / 8

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "all"
                        label: "COMBI"
                        accentColor: Colors.yellow
                    }

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "favorites"
                        label: "FAVS"
                        accentColor: Colors.magenta
                    }

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "apps"
                        label: "APPS"
                        accentColor: Colors.cyan
                    }

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "social"
                        label: "SOCIAL"
                        accentColor: root.omnitrixGreen
                    }

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "apollo"
                        label: "APOLLO"
                        accentColor: Colors.orange
                    }

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "system"
                        label: "SYSTEM"
                        accentColor: Colors.white
                    }

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "warning"
                        label: "WARNING"
                        accentColor: Colors.red
                    }

                    FilterButton {
                        width: filterStrip.buttonWidth
                        height: filterStrip.height
                        filterId: "manager"
                        label: "MANAGER"
                        accentColor: Colors.magenta
                    }
                }

                // New second header divider UNDER the filters.
                Rectangle {
                    id: headerLine

                    anchors {
                        bottom: parent.bottom
                        left: parent.left
                        right: parent.right
                    }

                    height: 1

                    color: Colors.cyan
                }

                SafeDropShadow {
                    anchors.fill: headerLine

                    safeSource: headerLine
                    horizontalOffset: 0
                    verticalOffset: 0

                    radius: 10
                    samples: 13

                    color: Colors.cyan

                    opacity: 0.60

                    transparentBorder: true
                }
            }

            // ===== CONTROL BAY ==================================
            //
            // Fixed physical bottom area.
            //
            // The ListView ends ABOVE this rectangle, so cards can never
            // scroll behind it.
            //
            // Same opacity as the main background, but Colors.dark gives
            // it a distinct control-deck surface.

            Rectangle {
                id: controlBay

                anchors {
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                }

                anchors.bottomMargin: root.controlBayBottomMargin
                anchors.leftMargin: root.controlBaySideMargin
                anchors.rightMargin: root.controlBaySideMargin

                height: root.controlBayHeight+(root.reportOwnersAvailable?8+34*root.reportKinds.length:0)

                color: "transparent"

                border.width: 1
                border.color: Colors.cyan

                Rectangle {
                    anchors.fill: parent

                    color: Colors.dark

                    opacity: root.controlBayOpacity

                    z: -2
                }

                Rectangle {
                    id: controlBayTopLine

                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                    }

                    height: 1

                    color: Colors.cyan
                }

                SafeDropShadow {
                    anchors.fill: controlBayTopLine

                    safeSource: controlBayTopLine
                    horizontalOffset: 0
                    verticalOffset: 0

                    radius: 10
                    samples: 13

                    color: Colors.cyan

                    opacity: 0.60

                    transparentBorder: true
                }

                GlowText {
                    anchors {
                        top: parent.top
                        left: parent.left
                    }

                    anchors.topMargin: 14
                    anchors.leftMargin: 16

                    width: 180
                    height: 24

                    text: "CONTROL BAY"

                    pixelSize: 14

                    textColor: Colors.magenta
                    glowColor: Colors.magenta
                }

                GlowText {
                    anchors {
                        top: parent.top
                        right: parent.right
                    }

                    anchors.topMargin: 14
                    anchors.rightMargin: 16

                    width: 240
                    height: 24

                    text: "HISTORY: " + (NotificationsService.historyEnabled ? "ON" : "OFF") + "  //  " + NotificationsService.historyStatus.toUpperCase()

                    pixelSize: 10

                    textColor: Colors.cyan
                    glowColor: Colors.cyan

                    elideMode: Text.ElideRight
                }

                // Reserved structured deck for future sliders,
                // filters, routing controls, etc.
                Rectangle {
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        left: parent.left
                        right: parent.right
                    }

                    anchors.topMargin: 48
                    anchors.bottomMargin: 12
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12

                    color: "transparent"

                    border.width: 1
                    border.color: Colors.cyan

                    opacity: 0.18
                }

                // Scroll speed belongs to the physical Control Bay, not the
                // history cards or shared NeonScrollBar component.
                Row {
                    id: scrollSpeedControls
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 70
                        leftMargin: 22
                        rightMargin: 22
                    }
                    height: 30
                    spacing: 10

                    GlowText {
                        width: 104
                        height: parent.height
                        text: "SCROLL SPEED"
                        pixelSize: 11
                        textColor: Colors.cyan
                        glowColor: Colors.cyan
                    }

                    GlowText {
                        width: 55
                        height: parent.height
                        text: (scrollSpeedFader.stepPreviewActive?scrollSpeedFader.pendingStepValue:NotificationsService.scrollSpeedMultiplier).toFixed(1) + "×"
                        pixelSize: 12
                        textColor: Colors.white
                        glowColor: Colors.cyan
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Item {
                        id: historySpeedSlider
                        width: Math.max(0, scrollSpeedControls.width - 104 - 55 - 70
                                        - scrollSpeedControls.spacing * 3)
                        height: parent.height
                        ControlBayFader {
                            id:scrollSpeedFader
                            objectName:"notificationScrollSpeedFader"
                            minimumValue:0.5;maximumValue:7;valueStep:0.1;valueDecimals:1
                            currentValue:NotificationsService.scrollSpeedMultiplier
                            enabledSlider:!NotificationsService.scrollSpeedLocked
                            enabled:enabledSlider
                            Accessible.name:"Notification history scroll speed"
                            onValueRequested:value=>root.requestHistoryScrollSpeed(value)
                        }
                    }

                    MiniButton {
                        objectName:"notificationScrollSpeedLock"
                        width: 70
                        height: 28
                        label: NotificationsService.scrollSpeedLocked ? "LOCKED" : "LOCK"
                        labelPixelSize: 10
                        active: NotificationsService.scrollSpeedLocked
                        activeColor: Colors.magenta
                        onTriggered: NotificationsService.toggleScrollSpeedLock()
                    }
                }

                // History capacity is independent of display page size.
                // This slider previews only. Applying a smaller limit can
                // permanently prune older records, so it is never a drag side effect.
                Row {
                    id: historyCapacityControls
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 114
                        leftMargin: 22
                        rightMargin: 22
                    }
                    height: 30
                    spacing: 10

                    GlowText {
                        width: 104
                        height: parent.height
                        text: "HISTORY LIMIT"
                        pixelSize: 11
                        textColor: Colors.cyan
                        glowColor: Colors.cyan
                    }

                    GlowText {
                        width: 55
                        height: parent.height
                        text: String(historyLimitFader.stepPreviewActive?historyLimitFader.pendingStepValue:root.pendingHistoryCapacity)
                        pixelSize: 12
                        textColor: Colors.white
                        glowColor: Colors.cyan
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Item {
                        id: historyCapacitySlider
                        width: Math.max(0, historyCapacityControls.width - 104 - 55 - 70
                                        - historyCapacityControls.spacing * 3)
                        height: parent.height
                        ControlBayFader {
                            id:historyLimitFader
                            objectName:"notificationHistoryLimitFader"
                            minimumValue:300;maximumValue:5000;valueStep:100
                            currentValue:root.pendingHistoryCapacity
                            enabledSlider:NotificationsService.historyReady&&!NotificationsService.historyCapacityLocked
                            enabled:enabledSlider
                            Accessible.name:"Notification history capacity draft; Apply to save"
                            onValueRequested:value=>root.previewHistoryCapacity(value)
                        }
                    }

                    // SAVE/APPLY and LOCK share the original single 70px
                    // control slot. The key means unlocked; the padlock
                    // means edits are blocked. An unsaved preview must be
                    // applied separately before locking to avoid pruning
                    // history as a side effect of the lock.
                    Row {
                        id: historyCapacityActions
                        width: 70
                        height: 28
                        spacing: 3

                        SaveButton {
                            id: historyCapacityApplyButton
                            objectName:"notificationHistoryCapacityApply"
                            width: 43
                            height: 28
                            readonly property bool committed:!root.historyCapacityDirty&&NotificationsService.historyCapacityPersisted===root.pendingHistoryCapacity
                            readonly property bool danger:root.pendingHistoryCapacity<NotificationsService.notifications.count
                            saved:committed
                            label:root.historyCapacityDirty?"APPLY":committed?"SAVED":"UNSAVED"
                            Accessible.name:label+" notification history capacity"
                            // The canonical SD owns upright/committed paint. The existing
                            // explicit prune warning remains below this control.
                            available:root.historyCapacityDirty&&NotificationsService.historyReady&&!NotificationsService.historyCapacityLocked
                            enabled:available
                            unavailableOpacity:saved?1:0.65
                            onSaveRequested:{
                                if(enabled)NotificationsService.setMaxHistoryEntries(root.pendingHistoryCapacity);
                            }
                        }

                        LockButton {
                            id: historyCapacityLockButton
                            objectName:"notificationHistoryCapacityLock"
                            width: 24
                            height: 28
                            locked: NotificationsService.historyCapacityLocked
                            available: NotificationsService.historyReady
                                && !root.historyCapacityDirty
                            enabled:available
                            unavailableOpacity:0.55
                            Accessible.name:(locked?"Unlock":"Lock")+" notification history capacity"
                            onLockRequested:requestedLocked=>{
                                if (enabled && requestedLocked!==NotificationsService.historyCapacityLocked)
                                    NotificationsService.toggleHistoryCapacityLock();
                            }
                        }
                    }
                }

                GlowText {
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 155
                        leftMargin: 22
                        rightMargin: 22
                    }
                    height: 38
                    pixelSize: 10
                    text: root.pendingHistoryCapacity < NotificationsService.notifications.count
                        ? "WARNING // APPLY WILL DELETE OLDEST HISTORY ABOVE NEW LIMIT"
                        : root.historyCapacityDirty
                          ? "UNSAVED // APPLY BEFORE LOCKING"
                          : NotificationsService.historyCapacityLocked
                            ? "LOCKED // USE 🗝 TO ADJUST HISTORY LIMIT"
                            : NotificationsService.notifications.count
                              + " STORED // 300–5000 CAPACITY // 100-ITEM STEPS"
                    textColor: root.pendingHistoryCapacity < NotificationsService.notifications.count
                        ? Colors.orange : Colors.cyan
                    glowColor: textColor
                    wrapMode: Text.WordWrap
                }

                // Existing daily owner, not another weather/solar poller.
                // The physical bay grows only for actual report owners.
                Column{
                    id:reportControls;objectName:"notificationReportControls"
                    visible:root.reportOwnersAvailable
                    anchors.top:parent.top;anchors.topMargin:194
                    anchors.left:parent.left;anchors.leftMargin:22
                    anchors.right:parent.right;anchors.rightMargin:22
                    spacing:6
                    Repeater{
                        model:root.reportKinds
                        Row{
                            id:reportRow;required property var modelData
                            readonly property var owner:modelData.kind==="weather"?root.weatherReportOwner:modelData.kind==="solar"?root.solarReportOwner:modelData.kind==="github"?root.githubFeedOwner:root.systemReportOwner
                            readonly property bool automatic:modelData.kind==="weather"?NotificationsService.weatherReportAuto:modelData.kind==="solar"?NotificationsService.solarReportAuto:modelData.kind==="github"?NotificationsService.githubFeedEnabled:NotificationsService.systemReportAuto
                            width:reportControls.width;height:28;spacing:6
                            GlowText{width:Math.min(122,reportRow.width*.30);height:parent.height;text:reportRow.modelData.label;pixelSize:10;textColor:Colors.cyan;glowColor:Colors.cyan;elideMode:Text.ElideRight}
                            MiniButton{
                                objectName:"reportAutomatic_"+reportRow.modelData.kind;width:76;height:28;label:reportRow.modelData.kind==="github"?(reportRow.automatic?"FEED ON":"FEED OFF"):(reportRow.automatic?"AUTO ON":"AUTO OFF");labelPixelSize:9
                                active:reportRow.automatic;activeColor:Colors.magenta
                                enabled:!!reportRow.owner&&NotificationsService.policyReady&&!["parse-error","load-error"].includes(NotificationsService.policyStatus)
                                opacity:enabled?1:.45
                                onTriggered:NotificationsService.setReportAutomatic(reportRow.modelData.kind,!reportRow.automatic)
                            }
                            MiniButton{
                                objectName:"reportManual_"+reportRow.modelData.kind;width:80;height:28;label:reportRow.modelData.kind==="github"?"CHECK":"SEND NOW";labelPixelSize:9
                                enabled:reportRow.owner?.manualAvailable===true;opacity:enabled?1:.45;active:false
                                onTriggered:reportRow.owner.manualReport()
                            }
                            GlowText{
                                objectName:"reportStatus_"+reportRow.modelData.kind
                                width:Math.max(0,reportRow.width-76-80-Math.min(122,reportRow.width*.30)-18);height:parent.height
                                text:reportRow.owner?.manualStatus|| (reportRow.owner?.manualAvailable?"DATA READY":"DATA UNAVAILABLE")
                                pixelSize:9;textColor:reportRow.owner?.manualAvailable?Colors.cyan:Colors.orange;glowColor:textColor;elideMode:Text.ElideRight
                            }
                        }
                    }
                }
            }

            // ===== CLEAR-ALL CONFIRMATION ========================

            Item {
                id: clearAllConfirmOverlay

                anchors.fill: parent

                visible: root.pendingClearAllKey !== ""

                z: 100

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                Rectangle {
                    id: clearAllConfirmBox

                    anchors.centerIn: parent

                    width: Math.min(parent.width - 40, 360)
                    height: 152

                    color: Colors.dark

                    border.width: 2
                    border.color: Colors.red

                    SafeDropShadow {
                        anchors.fill: parent
                        safeSource: parent
                        horizontalOffset: 0
                        verticalOffset: 0
                        radius: 18
                        samples: 21
                        color: Colors.red
                        opacity: 0.62
                        z: -1
                        transparentBorder: true
                    }

                    GlowText {
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                        }

                        anchors.topMargin: 18
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14

                        height: 26

                        text: "CLEAR ALL NOTIFICATIONS?"
                        pixelSize: 15
                        textColor: Colors.red
                        glowColor: Colors.red
                        horizontalAlignment: Text.AlignHCenter
                    }

                    GohuText {
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                        }

                        anchors.topMargin: 54
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18

                        height: 22

                        text: root.pendingClearAllSource
                        font.pixelSize: 11
                        color: Colors.white
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    Row {
                        anchors {
                            bottom: parent.bottom
                            horizontalCenter: parent.horizontalCenter
                        }

                        anchors.bottomMargin: 18

                        spacing: 12

                        MiniButton {
                            width: 92
                            height: 32

                            label: "NO"
                            labelPixelSize: 11

                            onTriggered: {
                                root.cancelClearAll();
                            }
                        }

                        MiniButton {
                            width: 92
                            height: 32

                            label: "YES"
                            labelPixelSize: 11

                            danger: true

                            onTriggered: {
                                root.confirmClearAll();
                            }
                        }
                    }
                }
            }

            // ===== HISTORY AREA =================================
            //
            // There is always visible glass space between this viewport
            // and the fixed control bay.

            Item {
                id: historyArea

                anchors {
                    top: header.bottom
                    bottom: controlBay.top
                    left: parent.left
                    right: parent.right

                    topMargin: root.historyTopGap
                    bottomMargin: root.historyBottomGap
                    leftMargin: 10
                    rightMargin: 10
                }

                // ===== MANAGER ==================================

                Item {
                    id: managerPanel

                    anchors.fill: parent

                    visible: root.activeFilter === "manager"

                    Rectangle {
                        id: snoozeSettings

                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                        }

                        height: 122

                        color: "transparent"

                        border.width: 1
                        border.color: Colors.orange

                        Rectangle {
                            anchors.fill: parent
                            color: Colors.dark
                            opacity: 0.52
                            z: -1
                        }

                        GlowText {
                            anchors {
                                top: parent.top
                                left: parent.left
                            }

                            anchors.topMargin: 10
                            anchors.leftMargin: 12

                            width: 190
                            height: 22

                            text: "SNOOZE DURATION"
                            pixelSize: 13
                            textColor: Colors.orange
                            glowColor: Colors.orange
                        }

                        GlowText {
                            anchors {
                                top: parent.top
                                right: parent.right
                            }

                            anchors.topMargin: 10
                            anchors.rightMargin: 12

                            width: 210
                            height: 22

                            text: "DEFAULT: " + root.durationLabel(NotificationsService.defaultSnoozeDurationMs)
                            pixelSize: 11
                            textColor: Colors.cyan
                            glowColor: Colors.cyan
                            horizontalAlignment: Text.AlignRight
                        }

                        GohuText {
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                            }

                            anchors.topMargin: 39
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12

                            height: 18

                            text: NotificationsService.policyStatus === "parse-error"
                                    || NotificationsService.policyStatus === "load-error"
                                ? "POLICY FILE ERROR // POPUPS HELD UNTIL RECOVERED"
                                : "ZZ mutes the selected scope; history is retained."
                            font.pixelSize: 10
                            color: NotificationsService.policyStatus === "parse-error"
                                    || NotificationsService.policyStatus === "load-error"
                                ? Colors.red : Colors.white
                            opacity: 0.78
                        }

                        Row {
                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                            }

                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            anchors.bottomMargin: 12

                            height: 30
                            spacing: 6

                            readonly property real presetWidth: (width - spacing * 5) / 6

                            MiniButton {
                                width: parent.presetWidth
                                height: parent.height
                                label: "1H"
                                active: NotificationsService.defaultSnoozeDurationMs === 60 * 60 * 1000
                                onTriggered: NotificationsService.setDefaultSnoozeDurationMs(60 * 60 * 1000)
                            }

                            MiniButton {
                                width: parent.presetWidth
                                height: parent.height
                                label: "6H"
                                active: NotificationsService.defaultSnoozeDurationMs === 6 * 60 * 60 * 1000
                                onTriggered: NotificationsService.setDefaultSnoozeDurationMs(6 * 60 * 60 * 1000)
                            }

                            MiniButton {
                                width: parent.presetWidth
                                height: parent.height
                                label: "12H"
                                active: NotificationsService.defaultSnoozeDurationMs === 12 * 60 * 60 * 1000
                                onTriggered: NotificationsService.setDefaultSnoozeDurationMs(12 * 60 * 60 * 1000)
                            }

                            MiniButton {
                                width: parent.presetWidth
                                height: parent.height
                                label: "1D"
                                active: NotificationsService.defaultSnoozeDurationMs === 24 * 60 * 60 * 1000
                                onTriggered: NotificationsService.setDefaultSnoozeDurationMs(24 * 60 * 60 * 1000)
                            }

                            MiniButton {
                                width: parent.presetWidth
                                height: parent.height
                                label: "3D"
                                active: NotificationsService.defaultSnoozeDurationMs === 3 * 24 * 60 * 60 * 1000
                                onTriggered: NotificationsService.setDefaultSnoozeDurationMs(3 * 24 * 60 * 60 * 1000)
                            }

                            MiniButton {
                                width: parent.presetWidth
                                height: parent.height
                                label: "7D"
                                active: NotificationsService.defaultSnoozeDurationMs === 7 * 24 * 60 * 60 * 1000
                                onTriggered: NotificationsService.setDefaultSnoozeDurationMs(7 * 24 * 60 * 60 * 1000)
                            }
                        }
                    }

                    Rectangle {
                        id: startupPopupSettings
                        objectName: "startupPopupSettings"
                        anchors.top: snoozeSettings.bottom; anchors.topMargin: 6
                        anchors.left: parent.left; anchors.right: parent.right
                        height: 48; color: "transparent"; border.width: 1; border.color: Colors.orange
                        GohuText {
                            anchors.left: parent.left; anchors.leftMargin: 8; anchors.top: parent.top; anchors.topMargin: 4
                            text: "APOLLO / RELOAD POPUP DURATION"; color: Colors.orange; font.pixelSize: 10
                        }
                        Row {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            anchors.margins: 4; height: 23; spacing: 4
                            readonly property bool editable: NotificationsService.policyReady
                                && !["parse-error","load-error"].includes(NotificationsService.policyStatus)
                            Item {
                                width: Math.max(0,parent.width - 68 - parent.spacing)
                                height: parent.height
                                ControlBayFader {
                                    objectName: "startupPopupSecondsFader"
                                    minimumValue: NotificationsService.startupPopupMinimumSeconds
                                    maximumValue: NotificationsService.startupPopupMaximumSeconds
                                    valueStep: 1
                                    currentValue: NotificationsService.startupPopupSeconds
                                    enabledSlider: parent.parent.editable
                                    enabled: enabledSlider
                                    Accessible.name: "Apollo reload popup duration in seconds"
                                    onValueRequested: value => {
                                        startupSecondsInput.editPending = false;
                                        NotificationsService.setStartupPopupSeconds(value);
                                        startupSecondsInput.text = String(NotificationsService.startupPopupSeconds);
                                    }
                                }
                            }
                            Rectangle {
                                width: 68; height: parent.height
                                color: "#101014"
                                border.color: startupSecondsInput.activeFocus ? Colors.magenta : Colors.orange
                                border.width: 1
                                TextInput {
                                    id: startupSecondsInput
                                    objectName: "startupPopupSecondsInput"
                                    anchors.left: parent.left; anchors.right: secondsSuffix.left
                                    anchors.top: parent.top; anchors.bottom: parent.bottom
                                    anchors.margins: 3
                                    color: Colors.white
                                    font.pixelSize: 12
                                    horizontalAlignment: TextInput.AlignHCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    selectByMouse: true
                                    enabled: parent.parent.editable
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    maximumLength: 9
                                    text: String(NotificationsService.startupPopupSeconds)
                                    Accessible.name: "Apollo reload popup seconds"
                                    property bool editPending: false
                                    onTextEdited: editPending = true
                                    function commit() {
                                        if (!editPending) return;
                                        editPending = false;
                                        const raw = text.trim();
                                        if (/^[0-9]+$/.test(raw)) {
                                            const value = Math.max(NotificationsService.startupPopupMinimumSeconds,
                                                Math.min(NotificationsService.startupPopupMaximumSeconds, Number(raw)));
                                            NotificationsService.setStartupPopupSeconds(value);
                                        }
                                        text = String(NotificationsService.startupPopupSeconds);
                                    }
                                    onEditingFinished: commit()
                                    Connections {
                                        target: NotificationsService
                                        function onStartupPopupSecondsChanged() {
                                            if (!startupSecondsInput.editPending)
                                                startupSecondsInput.text = String(NotificationsService.startupPopupSeconds);
                                        }
                                    }
                                }
                                GohuText {
                                    id: secondsSuffix
                                    anchors.right: parent.right; anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "S"; color: Colors.white; font.pixelSize: 10
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: historyRetentionSettings
                        objectName: "historyRetentionSettings"
                        anchors.top: startupPopupSettings.bottom; anchors.topMargin: 6
                        anchors.left: parent.left; anchors.right: parent.right
                        height: 78; color: "transparent"; border.width: 1; border.color: Colors.orange
                        readonly property var config: NotificationsService.historyRetention
                        readonly property bool editable: NotificationsService.policyReady
                            && !["parse-error","load-error","save-error"].includes(NotificationsService.policyStatus)
                        onVisibleChanged: if(!visible)NotificationsService.cancelExistingRetentionReview()
                        GohuText {
                            anchors.left: parent.left; anchors.leftMargin: 8; anchors.top: parent.top; anchors.topMargin: 4
                            text: "DELETE AFTER THIS AMOUNT OF TIME"; color: Colors.orange; font.pixelSize: 10
                        }
                        Row {
                            id: retentionTimingRow
                            anchors.left: parent.left; anchors.right: parent.right
                            anchors.top: parent.top; anchors.topMargin: 18
                            anchors.leftMargin: 4; anchors.rightMargin: 4; height: 24; spacing: 4
                            MiniButton {
                                objectName: "historyRetentionToggle"
                                width: 48; height: parent.height
                                label: historyRetentionSettings.config.enabled ? "ON" : "OFF"
                                active: historyRetentionSettings.config.enabled; activeColor: Colors.magenta
                                enabled: historyRetentionSettings.editable
                                onTriggered: NotificationsService.setHistoryRetention(historyRetentionSettings.config.days,
                                    !historyRetentionSettings.config.enabled,historyRetentionSettings.config.keepFavorites)
                            }
                            Item {
                                width: Math.max(0,parent.width-48-64-parent.spacing*2); height: parent.height
                                ControlBayFader {
                                    objectName: "historyRetentionFader"
                                    minimumValue: 0; maximumValue: 365; valueStep: 1
                                    currentValue: historyRetentionSettings.config.days
                                    enabledSlider: historyRetentionSettings.editable; enabled: enabledSlider
                                    Accessible.name: "Notification history retention days; zero means never"
                                    onValueRequested: value => NotificationsService.setHistoryRetention(value,
                                        historyRetentionSettings.config.enabled,historyRetentionSettings.config.keepFavorites)
                                }
                            }
                            GohuText {
                                width: 64; height: parent.height
                                verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter
                                text: historyRetentionSettings.config.days===0?"NEVER":historyRetentionSettings.config.days+" D"
                                color: Colors.white; font.pixelSize: 11
                            }
                        }
                        Row {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            anchors.leftMargin: 4; anchors.rightMargin: 4; anchors.bottomMargin: 4; height: 27; spacing: 4
                            MiniButton {
                                objectName: "historyRetentionKeepFavorites"
                                width: Math.floor((parent.width-parent.spacing)*.44); height: parent.height
                                label: historyRetentionSettings.config.keepFavorites?"KEEP FAVORITES":"FAVORITES: OFF"
                                active: historyRetentionSettings.config.keepFavorites; activeColor: Colors.magenta
                                enabled: historyRetentionSettings.editable
                                onTriggered: NotificationsService.setHistoryRetention(historyRetentionSettings.config.days,
                                    historyRetentionSettings.config.enabled,!historyRetentionSettings.config.keepFavorites)
                            }
                            MiniButton {
                                objectName: "historyRetentionApplyExisting"
                                width: parent.width-parent.spacing-Math.floor((parent.width-parent.spacing)*.44); height: parent.height
                                label: NotificationsService.historyRetentionClockHold?"RE-ARM RETENTION"
                                    : NotificationsService.historyRetentionReview!==null
                                        ?"APPLY // "+NotificationsService.historyRetentionReview.rows.length+" EXPIRED"
                                        : historyRetentionSettings.config.since===1?"EXISTING INCLUDED":"REVIEW EXISTING"
                                active: NotificationsService.historyRetentionReview!==null
                                activeColor: Colors.orange
                                enabled: historyRetentionSettings.editable
                                    && (NotificationsService.historyRetentionClockHold
                                        || (NotificationsService.historyRetentionActive
                                            && NotificationsService.historyRetentionReady
                                            && historyRetentionSettings.config.since!==1))
                                onTriggered: {
                                    const c=historyRetentionSettings.config;
                                    if(NotificationsService.historyRetentionClockHold)
                                        NotificationsService.setHistoryRetention(c.days,c.enabled,c.keepFavorites);
                                    else if(NotificationsService.historyRetentionReview!==null)
                                        NotificationsService.applyExistingRetention();
                                    else NotificationsService.previewExistingRetention();
                                }
                            }
                        }
                    }

                    // Separate source-management sections. Left/Right selects
                    // the keyboard navigation list, but Enter never silently
                    // changes policy or removes a favorite.
                    Item {
                        id: managerSourceSections
                        anchors {
                            top: historyRetentionSettings.bottom
                            bottom: parent.bottom
                            left: parent.left
                            right: parent.right
                        }
                        anchors.topMargin: 14

                        Row {
                            id: managerRuleTabs
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                            }
                            height: 32
                            spacing: 7
                            readonly property real tabWidth: (width - spacing * 3) / 4
                            MiniButton {
                                width: parent.tabWidth
                                height: 30
                                label: "DND"
                                active: root.managerPolicyMode === "dnd"
                                activeColor: Colors.magenta
                                onTriggered: root.managerPolicyMode = "dnd"
                            }
                            MiniButton {
                                width: parent.tabWidth
                                height: 30
                                label: "ZZ"
                                active: root.managerPolicyMode === "zz"
                                activeColor: Colors.orange
                                onTriggered: root.managerPolicyMode = "zz"
                            }
                            MiniButton {
                                width: parent.tabWidth
                                height: 30
                                label: "BLOCK"
                                active: root.managerPolicyMode === "block"
                                activeColor: Colors.red
                                onTriggered: root.managerPolicyMode = "block"
                            }
                            MiniButton {
                                width: parent.tabWidth
                                height: 30
                                label: "FAVORITES"
                                active: root.managerPolicyMode === "favorites"
                                activeColor: Colors.magenta
                                onTriggered: root.managerPolicyMode = "favorites"
                            }
                        }

                        Item {
                            id: dndManagerSection
                            visible: root.managerPolicyMode !== "favorites"
                            anchors {
                                top: managerRuleTabs.bottom
                                bottom: parent.bottom
                                left: parent.left
                                right: parent.right
                            }
                            anchors.topMargin: 8

                            GlowText {
                                id: dndManagerTitle
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.leftMargin: 4
                                anchors.rightMargin: 4
                                height: 24
                                text: root.managerPolicyMode === "block"
                                    ? "BLOCKED // " + managerVisiblePolicies.count
                                    : root.managerPolicyMode === "zz"
                                        ? "SNOOZED // " + managerVisiblePolicies.count
                                        : "DO NOT DISTURB // " + managerVisiblePolicies.count
                                pixelSize: 13
                                textColor: Colors.magenta
                                glowColor: Colors.magenta
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        root.managerSelectionSection = "dnd";
                                        root.listKeyboardSelectionActive = false;
                                    }
                                }
                            }

                            GohuText {
                                anchors {
                                    top: dndManagerTitle.bottom
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin: 2
                                anchors.leftMargin: 4
                                anchors.rightMargin: 4
                                height: 18
                                text: root.managerPolicyMode === "block"
                                    ? "No new popup or history // UNBLOCK restores future delivery"
                                    : root.managerPolicyMode === "zz"
                                        ? "Timed suppression // WAKE or automatic expiry"
                                        : "Indefinite suppression // ALLOW to restore popups"
                                font.pixelSize: 10
                                color: Colors.white
                                opacity: 0.72
                            }

                            ListView {
                                id: dndManagerList
                                anchors {
                                    top: dndManagerTitle.bottom
                                    bottom: parent.bottom
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin: 28
                                clip: true
                                spacing: 8
                                boundsBehavior: Flickable.StopAtBounds
                                model: managerVisiblePolicies

                                delegate: Rectangle {
                                    id: dndRule
                                    required property string appKey
                                    required property string source
                                    required property string sourceId
                                    required property bool dnd
                                    required property double snoozeUntil
                                    required property bool blocked
                                    width: dndManagerList.width
                                    height: 64
                                    color: "transparent"
                                    border.width: root.listKeyboardSelectionActive
                                        && root.managerSelectionSection === "dnd" && ListView.isCurrentItem ? 2 : 1
                                    border.color: root.listKeyboardSelectionActive
                                        && root.managerSelectionSection === "dnd" && ListView.isCurrentItem
                                        ? Colors.orange : Colors.magenta

                                    Rectangle {
                                        anchors.fill: parent
                                        color: Colors.dark
                                        opacity: 0.52
                                        z: -1
                                    }
                                    GlowText {
                                        anchors {
                                            top: parent.top
                                            left: parent.left
                                            right: allowDndButton.left
                                        }
                                        anchors.topMargin: 9
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        height: 20
                                        text: dndRule.source !== "" ? dndRule.source : dndRule.appKey
                                        pixelSize: 13
                                        textColor: Colors.magenta
                                        glowColor: Colors.magenta
                                        elideMode: Text.ElideRight
                                    }
                                    NotificationTimeText {
                                        use24Hour:root.weatherUse24Hour;formatTime:root.managerPolicyMode==="zz"
                                        anchors {
                                            bottom: parent.bottom
                                            left: parent.left
                                            right: allowDndButton.left
                                        }
                                        anchors.bottomMargin: 9
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        height: 16
                                        rawText: root.managerPolicyMode === "block"
                                            ? "BLOCK // NO NEW HISTORY // "
                                                + (dndRule.sourceId || dndRule.appKey)
                                            : root.managerPolicyMode === "dnd"
                                                ? "DND // " + (dndRule.sourceId || dndRule.appKey)
                                                : "ZZ UNTIL // " + TimeInk.eventLabel(dndRule.snoozeUntil,0,root.weatherUse24Hour,false)
                                        font.pixelSize: 9
                                        color: Colors.cyan
                                        elide: Text.ElideRight
                                    }
                                    MiniButton {
                                        id: allowDndButton
                                        anchors {
                                            verticalCenter: parent.verticalCenter
                                            right: parent.right
                                        }
                                        anchors.rightMargin: 10
                                        width: 72
                                        height: 30
                                        label: root.managerPolicyMode === "block"
                                            ? "UNBLOCK" : root.managerPolicyMode === "dnd"
                                                ? "ALLOW" : "WAKE"
                                        labelPixelSize: 10
                                        active: false
                                        enabled: NotificationsService.policyReady
                                            && NotificationsService.policyStatus !== "parse-error"
                                            && NotificationsService.policyStatus !== "load-error"
                                        onTriggered: {
                                            if (root.managerPolicyMode === "block")
                                                NotificationsService.setBlocked(dndRule.appKey,
                                                    dndRule.sourceId, dndRule.source, false);
                                            else if (root.managerPolicyMode === "dnd")
                                                NotificationsService.setDnd(dndRule.appKey,
                                                    dndRule.sourceId, dndRule.source, false);
                                            else
                                                NotificationsService.clearSnooze(dndRule.appKey);
                                        }
                                    }
                                }
                            }
                            NeonScrollBar {
                                flickable: dndManagerList
                                accountForContentOrigin: true
                                handleStyle: "star"
                                // The shared star's drop shadow must extend
                                // beyond the 16px track, not be clipped to it.
                                containGlow: false
                                handleGlowEnabled: true
                                handleGlowStyle: "drop"
                                handleDropGlowRadius: 12
                                handleDropGlowSamples: 17
                                handleDropGlowIdleOpacity: 0.78
                                handleDropGlowHoverOpacity: 0.95
                                y: dndManagerList.y
                                x: parent.width - width
                                height: dndManagerList.height
                                visible: dndManagerList.visible && scrollable
                            }
                            GlowText {
                                anchors.centerIn: dndManagerList
                                visible: managerVisiblePolicies.count === 0
                                width: dndManagerList.width - 40
                                height: 30
                                text: root.managerPolicyMode === "block"
                                    ? "NO BLOCKED SOURCES"
                                    : root.managerPolicyMode === "zz"
                                        ? "NO ACTIVE ZZ RULES" : "NO ACTIVE DND RULES"
                                pixelSize: 12
                                textColor: Colors.cyan
                                glowColor: Colors.cyan
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        Item {
                            id: favoriteManagerSection
                            visible: root.managerPolicyMode === "favorites"
                            anchors {
                                top: managerRuleTabs.bottom
                                bottom: parent.bottom
                                left: parent.left
                                right: parent.right
                            }
                            anchors.topMargin: 8

                            GlowText {
                                id: favoriteManagerTitle
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.leftMargin: 4
                                anchors.rightMargin: 4
                                height: 24
                                text: "FAVORITES  //  " + NotificationsService.favoriteSources.count
                                pixelSize: 13
                                textColor: Colors.magenta
                                glowColor: Colors.magenta
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        root.managerSelectionSection = "favorites";
                                        root.listKeyboardSelectionActive = false;
                                    }
                                }
                            }
                            GohuText {
                                anchors {
                                    top: favoriteManagerTitle.bottom
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin: 2
                                anchors.leftMargin: 4
                                anchors.rightMargin: 4
                                height: 18
                                text: "APP, SITE, SENDER, SERVER, DM, CHANNEL, TITLE & EVENT"
                                font.pixelSize: 10
                                color: Colors.white
                                opacity: 0.72
                            }
                            ListView {
                                id: favoriteManagerList
                                anchors {
                                    top: favoriteManagerTitle.bottom
                                    bottom: parent.bottom
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin: 28
                                clip: true
                                spacing: 8
                                boundsBehavior: Flickable.StopAtBounds
                                model: NotificationsService.favoriteSources
                                delegate: Rectangle {
                                    id: favoriteRule
                                    required property string appKey
                                    required property string source
                                    required property string sourceId
                                    width: favoriteManagerList.width
                                    height: 64
                                    color: "transparent"
                                    border.width: root.listKeyboardSelectionActive
                                        && root.managerSelectionSection === "favorites" && ListView.isCurrentItem ? 2 : 1
                                    border.color: root.listKeyboardSelectionActive
                                        && root.managerSelectionSection === "favorites" && ListView.isCurrentItem
                                        ? Colors.orange : Colors.magenta
                                    Rectangle {
                                        anchors.fill: parent
                                        color: Colors.dark
                                        opacity: 0.52
                                        z: -1
                                    }
                                    GlowText {
                                        anchors {
                                            top: parent.top
                                            left: parent.left
                                            right: removeFavoriteButton.left
                                        }
                                        anchors.topMargin: 9
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        height: 20
                                        text: "✦  " + (favoriteRule.source !== "" ? favoriteRule.source : favoriteRule.appKey)
                                        pixelSize: 13
                                        textColor: Colors.magenta
                                        glowColor: Colors.magenta
                                        elideMode: Text.ElideRight
                                    }
                                    GohuText {
                                        anchors {
                                            bottom: parent.bottom
                                            left: parent.left
                                            right: removeFavoriteButton.left
                                        }
                                        anchors.bottomMargin: 9
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        height: 16
                                        text: favoriteRule.sourceId !== "" ? favoriteRule.sourceId : favoriteRule.appKey
                                        font.pixelSize: 9
                                        color: Colors.cyan
                                        elide: Text.ElideRight
                                    }
                                    MiniButton {
                                        id: removeFavoriteButton
                                        anchors {
                                            verticalCenter: parent.verticalCenter
                                            right: parent.right
                                        }
                                        anchors.rightMargin: 10
                                        width: 72
                                        height: 30
                                        label: "UNFAV"
                                        labelPixelSize: 10
                                        active: true
                                        activeColor: Colors.magenta
                                        enabled: NotificationsService.favoritesReady
                                            && NotificationsService.favoritesStatus !== "parse-error"
                                            && NotificationsService.favoritesStatus !== "load-error"
                                        onTriggered: {
                                            NotificationsService.setFavorite(favoriteRule.appKey, favoriteRule.sourceId, favoriteRule.source, false);
                                        }
                                    }
                                }
                            }
                            NeonScrollBar {
                                flickable: favoriteManagerList
                                accountForContentOrigin: true
                                handleStyle: "star"
                                containGlow: false
                                handleGlowEnabled: true
                                handleGlowStyle: "drop"
                                handleDropGlowRadius: 12
                                handleDropGlowSamples: 17
                                handleDropGlowIdleOpacity: 0.78
                                handleDropGlowHoverOpacity: 0.95
                                y: favoriteManagerList.y
                                x: parent.width - width
                                height: favoriteManagerList.height
                                visible: favoriteManagerList.visible && scrollable
                            }
                            GlowText {
                                anchors.centerIn: favoriteManagerList
                                visible: NotificationsService.favoriteSources.count === 0
                                width: favoriteManagerList.width - 40
                                height: 30
                                text: "NO FAVORITE SOURCES"
                                pixelSize: 12
                                textColor: Colors.cyan
                                glowColor: Colors.cyan
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                }

                // ===== LIST =====================================

                ListView {
                    id: historyList
                    objectName: "notificationHistoryViewport"
                    onMovingChanged: if(!moving) root.commitPendingHistoryProjection()

                    visible: root.activeFilter !== "manager"

                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        left: parent.left
                        right: scrollBarArea.left
                    }

                    spacing: 0

                    clip: true

                    boundsBehavior: Flickable.StopAtBounds

                    model: filteredNotifications

                    // Report and message cards own window-bound texture
                    // sources, sampled halos, and reply-input holds. Qt can
                    // drain a reusable delegate pool during geometry changes,
                    // destroying those sources after window detachment.
                    // Keep native viewport virtualization and paged projection,
                    // but do not pool these graphics-owning delegates.
                    reuseItems: false

                    // Qt's default wheel path does not provide a per-view
                    // speed property. Intercept wheel/trackpad deltas once,
                    // then use the already verified origin-aware scrollbar
                    // bounds. No extra Flickable or global sensitivity edits.
                    WheelHandler {
                        id: historySpeedWheel
                        target: null
                        blocking: true
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: function(event) {
                            const delta = scrollBarArea.wheelDelta(event);
                            if (delta !== 0 && scrollBarArea.scrollable)
                                scrollBarArea.moveBy(
                                    delta * NotificationsService.scrollSpeedMultiplier,
                                    false);
                            event.accepted = true;
                        }
                    }

                    header: Item {
                        width: 1
                        height: 12
                    }

                    footer: Item {
                        width: historyList.width
                        height: root.filteredRows.length > filteredNotifications.count ? 44 : 12
                        MiniButton {
                            anchors.centerIn: parent
                            width: 152
                            height: 29
                            visible: root.filteredRows.length > filteredNotifications.count
                            label: "MORE HISTORY"
                            labelPixelSize: 10
                            activeColor: Colors.magenta
                            onTriggered: root.appendNextFilteredPage()
                        }
                    }

                    delegate: Item {
                        id: notificationEntry
                        objectName:"notificationHistoryEntry"

                        required property int index
                        required property string notificationId
                        required property int eventRevision
                        required property string source
                        required property string sourceId
                        required property string title
                        required property string originalTitle
                        required property string message
                        required property string appIcon
                        required property string iconRole
                        readonly property bool internalIcon:iconRole==="apollo-reload"||iconRole==="weather-condition"
                        required property string nativeImage
                        required property string nativeImagePreview
                        required property bool nativeBodyMedia
                        readonly property bool bodyMediaInViewport:root.menuOpen&&historyList.visible&&!!hubAttachments
                            &&y+hubAttachments.y+hubAttachments.height>historyList.contentY
                            &&y+hubAttachments.y<historyList.contentY+historyList.height
                        onBodyMediaInViewportChanged:if(bodyMediaInViewport&&hubArtworkArchive)hubArtworkArchive.capture(hubAttachments.nativeArtworkItem,hubAttachments.nativeSource,true)
                        required property string attachmentPreviewJson
                        required property string youtubeMediaJson
                        readonly property var youtubeMedia:YouTubeMedia.parse(youtubeMediaJson,websiteHost)
                        readonly property bool youtubeUnavailable: BrowserSiteIdentity.iconKindFor(websiteHost)==="youtube"&&NotificationsService.externalActionsRevision>=0&&!NotificationsService.hasExternalDefaultAction(notificationId)&&!youtubeMedia?.videoUrl
                        readonly property bool photoOnly:AttachmentPreview.imageOnly(attachmentPreviewJson,message)
                        required property string groupMediaJson
                        readonly property var groupInfo:BrowserSiteIdentity.iconKindFor(websiteHost)==="youtube"?null:GroupMedia.describe(JSON.parse(scopeInfoJson||"{}"),groupMediaJson)
                        required property string phoneDeviceName
                        required property bool messagePresentation
                        required property bool messageAvatarProvided
                        required property string inlineReplyReceipt
                        readonly property var replyCapability:NotificationsService.externalActionsRevision>=0?NotificationsService.inlineReplyCapability(notificationId):null
                        readonly property int replyEpoch:replyCapability?.epoch??-1
                        readonly property string replyUnavailable:NotificationsService.externalActionsRevision>=0?NotificationsService.inlineReplyUnavailable(notificationId):""
                        onReplyEpochChanged:if(replyField){replyField.releaseHold();replyField.text="";}
                        required property string website
                        required property string websiteHost
                        required property string websiteIcon
                        required property string scopeInfoJson
                        required property string eventType
                        required property string resourceId
                        required property string resourceLabel
                        required property string legacyMetric
                        required property string category
                        required property string severity
                        required property double createdAt
                        required property double updatedAt
                        required property string reportKind
                        required property string weatherDataJson
                        readonly property var weatherSnapshot:JSON.parse(weatherDataJson||"null")
                        required property string systemDataJson
                        readonly property var systemSnapshot:JSON.parse(systemDataJson||"null")
                        required property string reportDetails
                        required property string reportContextJson
                        required property string updateKind
                        required property string updateToken
                        readonly property bool isReport: reportKind !== ""
                        readonly property bool isUpdateOffer:
                            root.updatesController !== null
                            && root.updatesController.isCurrent(updateKind, updateToken)

                        readonly property string appKey: root.appKeyFor(notificationEntry.sourceId, notificationEntry.source)

                        // Per-card scope selection never changes the source's
                        // global identity. The exact-title fallback is clearly
                        // distinguished from structured sender/server IDs.
                        readonly property var scopeEntry: ({
                            source: notificationEntry.source,
                            sourceId: notificationEntry.sourceId,
                            website: notificationEntry.website,
                            websiteHost: notificationEntry.websiteHost,
                            title: notificationEntry.title,
                            originalTitle: notificationEntry.originalTitle,
                            context: {
                                notificationScope: JSON.parse(notificationEntry.scopeInfoJson || "{}"),
                                eventType: notificationEntry.eventType,
                                resourceId: notificationEntry.resourceId,
                                resourceLabel: notificationEntry.resourceLabel,
                                metric: notificationEntry.legacyMetric
                            }
                        })
                        readonly property var scopeOptions:
                            NotificationsService.scopeOptionsFor(notificationEntry.scopeEntry)
                        property int targetScopeIndex: 0
                        // Scope must never leak from
                        // one history record into a different notification.
                        property bool emailDeckOpen: false
                        readonly property bool isEmailCard: EmailNotificationActions.isEmail({
                            "source": notificationEntry.source,
                            "sourceId": notificationEntry.sourceId,
                            "websiteHost": notificationEntry.websiteHost,
                            "category": notificationEntry.category
                        })
                        readonly property var availableEmailActions:
                            notificationEntry.isEmailCard
                            && NotificationsService.externalActionsRevision >= 0
                            ? NotificationsService.emailActionsFor(notificationEntry.notificationId) : []
                        onNotificationIdChanged: {
                            targetScopeIndex = 0;
                            emailDeckOpen = false;
                        }
                        readonly property string websiteKey: NotificationsService.websiteKey(
                            notificationEntry.sourceId, notificationEntry.source, notificationEntry.websiteHost)
                        readonly property var targetScope: scopeOptions.length > 0
                            ? scopeOptions[Math.max(0, Math.min(scopeOptions.length - 1, targetScopeIndex))]
                            : ({ kind: "app", key: appKey, label: "APP", verified: true })
                        readonly property bool targetWholeApp: targetScope.kind === "app"
                        readonly property bool targetingWebsite: targetScope.kind === "website"
                        readonly property string targetKey: targetScope.key
                        readonly property string targetLabel: source + " // " + targetScope.label
                        readonly property string inheritedPolicyKey:
                            NotificationsService.policyRevision >= 0
                            ? NotificationsService.inheritedPolicyOwnerKey(scopeEntry, targetKey) : ""
                        readonly property bool inheritedRule: inheritedPolicyKey !== ""
                        readonly property bool snoozed: NotificationsService.policyRevision >= 0
                            && NotificationsService.isSnoozedForNotification(scopeEntry)
                        readonly property bool dnd: NotificationsService.policyRevision >= 0
                            && NotificationsService.isDndForNotification(scopeEntry)
                        readonly property string inheritedBlockKey:
                            NotificationsService.policyRevision >= 0
                            ? NotificationsService.inheritedBlockOwnerKey(scopeEntry, targetKey) : ""
                        readonly property bool blocked: NotificationsService.policyRevision >= 0
                            && NotificationsService.shouldBlockNotification(scopeEntry)
                        readonly property bool selectedBlocked: NotificationsService.policyRevision >= 0
                            && NotificationsService.isBlocked(targetKey)
                        readonly property bool favorite: NotificationsService.favoritesRevision >= 0
                            && NotificationsService.isFavoriteForNotification(scopeEntry)
                        readonly property bool selectedFavorite: NotificationsService.favoritesRevision >= 0
                            && NotificationsService.isFavorite(targetKey)

                        function cycleTargetScope() {
                            if (scopeOptions.length < 2)
                                return;
                            targetScopeIndex = (targetScopeIndex + 1) % scopeOptions.length;
                        }

                        // An inherited APP/SITE/SERVER rule blocked both action
                        // buttons without explaining why. The first click now
                        // selects the actual blocking parent visibly. Only a
                        // subsequent explicit click edits that broader rule.
                        function selectInheritedPolicyScope() {
                            if (inheritedPolicyKey === "")
                                return false;
                            for (let i = 0; i < scopeOptions.length; i++) {
                                if (scopeOptions[i].key === inheritedPolicyKey) {
                                    targetScopeIndex = i;
                                    return true;
                                }
                            }
                            return false;
                        }

                        function selectInheritedBlockScope() {
                            if (inheritedBlockKey === "")
                                return false;
                            for (let i = 0; i < scopeOptions.length; i++) {
                                if (scopeOptions[i].key === inheritedBlockKey) {
                                    targetScopeIndex = i;
                                    return true;
                                }
                            }
                            return false;
                        }

                        readonly property var classification: root.classificationFor(notificationEntry.source, notificationEntry.sourceId, notificationEntry.category, notificationEntry.severity)

                        readonly property string filterGroup: notificationEntry.classification.group

                        readonly property string baseTone: notificationEntry.classification.tone

                        readonly property color baseColor: root.baseColorForTone(notificationEntry.baseTone)

                        // Favorite is a VISUAL OVERRIDE, not a base category.
                        readonly property color notificationColor: notificationEntry.favorite ? Colors.magenta : notificationEntry.baseColor

                        readonly property color sourceColor: notificationEntry.favorite ? Colors.magenta : notificationEntry.baseColor

                        readonly property url resolvedAppIcon: root.resolveNotificationIcon(
                            notificationEntry.appIcon, notificationEntry.sourceId,
                            notificationEntry.website, notificationEntry.websiteHost)

                        // Only multiline ordinary notifications grow; the
                        // 116px one-line cards and report deck retain baseline.
                        readonly property real compactCardHeight: Math.max(
                            root.cardHeight,
                            hubAttachments.visible?hubAttachments.y+hubAttachments.height+root.cardContentMargin+32:0,
                            hubWeather.visible?hubWeather.y+hubWeather.height+root.cardContentMargin+32:0,
                            hubSystem.visible?hubSystem.y+hubSystem.height+root.cardContentMargin+32:0,
                            notificationMessage.y + notificationMessage.height
                            + root.cardContentMargin + 4
                            + (notificationEntry.isUpdateOffer ? 32 : 0)
                        ) + (notificationEntry.emailDeckOpen && notificationEntry.isEmailCard ? 102 : 0)
                          + (notificationEntry.replyCapability||notificationEntry.inlineReplyReceipt||notificationEntry.replyUnavailable?36:0)
                        readonly property real extendedReportCardHeight: Math.max(
                            root.reportCardHeight,
                            reportText.visible?reportText.y + reportText.contentHeight
                            + root.cardContentMargin + 2:0,
                            hubWeather.visible?hubWeather.y+hubWeather.height+root.cardContentMargin+12:0,
                            hubSystem.visible?hubSystem.y+hubSystem.height+root.cardContentMargin+12:0
                        )

                        width: historyList.width
                        height:
                            (notificationEntry.isReport ? notificationEntry.extendedReportCardHeight
                                                        : notificationEntry.compactCardHeight)
                            + (root.cardGlowVerticalGutter * 2)
                            + root.cardSpacing

                        // ===== CARD + RESERVED GLOW GUTTER =======

                        WindowPanelFrame {
                            id: card

                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right

                                topMargin: root.cardGlowVerticalGutter
                                leftMargin: root.cardGlowGutter
                                rightMargin: root.cardGlowGutter
                            }

                            height: notificationEntry.isReport ? notificationEntry.extendedReportCardHeight
                                                               : notificationEntry.compactCardHeight

                            fillColor: Colors.black
                            fillOpacity: root.cardFillOpacity

                            borderWidth: 1
                            borderColor: notificationEntry.notificationColor

                            // A separate orange outline shows where arrows
                            // will act without overriding the card's own tone.
                            Rectangle {
                                anchors.fill: parent
                                color: "transparent"
                                border.width: 2
                                border.color: Colors.orange
                                z: 40
                                visible: root.listKeyboardSelectionActive
                                         && historyList.currentIndex === notificationEntry.index
                            }

                            glowColor: notificationEntry.notificationColor
                            closeGlowSpread: root.cardCloseGlowSpread
                            closeGlowOpacity: root.cardCloseGlowOpacity
                            wideGlowSpread: root.cardWideGlowSpread
                            wideGlowOpacity: root.cardWideGlowOpacity

                            // Open the exact native destination when live.
                            // Otherwise website home, then app fallback.
                            MouseArea {
                                id: cardClickArea
                                property int priorClickRevision:-1
                                onClicked: priorClickRevision=notificationEntry.eventRevision

                                anchors.fill: parent

                                hoverEnabled: true
                                enabled: !notificationEntry.isReport
                                         && !notificationEntry.isUpdateOffer

                                z: 0

                                onDoubleClicked: {
                                    if(priorClickRevision!==notificationEntry.eventRevision)return;
                                    root.openNotificationDestination(
                                        notificationEntry.notificationId,
                                        notificationEntry.sourceId,
                                        notificationEntry.source,
                                        notificationEntry.websiteHost);
                                }
                            }

                            // Small internal accent rail.
                            Rectangle {
                                id: accentRail

                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: parent.left

                                    topMargin: 8
                                    bottomMargin: 8
                                    leftMargin: 6
                                }

                                width: 2

                                color: notificationEntry.notificationColor

                                z: 1
                            }

                            SafeDropShadow {
                                anchors.fill: accentRail

                                safeSource: accentRail
                                horizontalOffset: 0
                                verticalOffset: 0

                                radius: 8
                                samples: 11

                                color: notificationEntry.notificationColor

                                opacity: 0.48

                                transparentBorder: true
                            }

                            // ===== FAVORITE ======================

                            MiniButton {
                                id: favoriteButton

                                anchors {
                                    top: parent.top
                                    left: parent.left
                                }

                                anchors.topMargin: root.cardContentMargin
                                anchors.leftMargin: root.cardContentMargin + 6

                                width: 28
                                height: 28

                                z: 2

                                active: notificationEntry.selectedFavorite
                                enabled: NotificationsService.favoritesReady
                                    && NotificationsService.favoritesStatus !== "parse-error"
                                    && NotificationsService.favoritesStatus !== "load-error"

                                activeColor: Colors.magenta

                                label: active ? "✦" : "✧"

                                labelPixelSize: 17

                                onTriggered: {
                                    NotificationsService.toggleFavorite(notificationEntry.targetKey,
                                        notificationEntry.sourceId, notificationEntry.targetLabel);
                                }
                            }

                            // ===== APP ICON ======================

                            Rectangle {
                                id: appIconBox

                                anchors {
                                    top: parent.top
                                    left: favoriteButton.right
                                }

                                anchors.topMargin: root.cardContentMargin
                                anchors.leftMargin: 7

                                width: root.appIconSize
                                height: root.appIconSize

                                z: 1

                                color: notificationEntry.website !== "" ? Colors.black : Colors.dark

                                border.width: 1
                                border.color: notificationEntry.website !== ""
                                    ? Colors.magenta : notificationEntry.sourceColor

                                Image {
                                    id: nativeAppIconImage
                                    objectName:"notificationHubArtwork"

                                    anchors.fill: parent
                                    anchors.margins: root.appIconInnerMargin
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    source: notificationEntry.internalIcon||notificationEntry.groupInfo?"":notificationEntry.youtubeMedia?.creatorAvatarPng?"data:image/png;base64,"+notificationEntry.youtubeMedia.creatorAvatarPng
                                        : notificationEntry.nativeBodyMedia||notificationEntry.messagePresentation&&!notificationEntry.messageAvatarProvided
                                        ? "" : NotificationNativeIcon.historyImage(
                                        notificationEntry.website, notificationEntry.nativeImage,
                                        !!NotificationsService.liveExternalNotifications[notificationEntry.notificationId],
                                        notificationEntry.nativeImagePreview)
                                    visible: status === Image.Ready
                                }

                                Image {
                                    id: appIconImage

                                    anchors.fill: parent
                                    anchors.margins: root.appIconInnerMargin

                                    source: notificationEntry.internalIcon||notificationEntry.messagePresentation ? "" : notificationEntry.resolvedAppIcon
                                    visible: nativeAppIconImage.status !== Image.Ready&&!notificationEntry.messagePresentation&&!notificationEntry.internalIcon

                                    fillMode: Image.PreserveAspectFit

                                    asynchronous: true
                                    // Native website icons may already contain
                                    // opaque backgrounds or detailed artwork.
                                    // Render their real pixels exactly once;
                                    // forced HSL recoloring flattened some
                                    // favicons into magenta/black blocks.
                                }

                                NotificationSemanticIcon {
                                    objectName:"hubSemanticIcon"
                                    anchors.fill:parent;anchors.margins:root.appIconInnerMargin
                                    role:notificationEntry.iconRole;weatherSnapshot:notificationEntry.weatherSnapshot
                                    visible:root.menuOpen&&notificationEntry.internalIcon
                                }
                                NotificationGroupAvatar {objectName:"hubGroupAvatar";anchors.fill:parent;anchors.margins:root.appIconInnerMargin;visible:!!notificationEntry.groupInfo;groupInfo:notificationEntry.groupInfo}
                                NetworkSatelliteIcon{
                                    objectName:"hubMessageSignalFallback"
                                    anchors.centerIn:parent
                                    width:implicitWidth;height:implicitHeight
                                    fitBoxWidth:Math.max(0,parent.width-2*root.appIconInnerMargin)
                                    fitBoxHeight:Math.max(0,parent.height-2*root.appIconInnerMargin)
                                    stateName:"medium"
                                    coreGlyph:"✦"
                                    coreOutlineStar:true
                                    glyphSize:9
                                    coreGlyphSize:18
                                    markSpacing:1
                                    slotSize:26
                                    visible:!notificationEntry.internalIcon&&!notificationEntry.groupInfo&&notificationEntry.messagePresentation&&nativeAppIconImage.status!==Image.Ready
                                }
                                // ONE icon only:
                                // real app icon when available,
                                // fallback glyph otherwise.
                                GohuText {
                                    anchors.centerIn: parent

                                    visible: nativeAppIconImage.status !== Image.Ready && appIconImage.status !== Image.Ready&&!notificationEntry.messagePresentation&&!notificationEntry.internalIcon

                                    text: notificationEntry.website !== ""
                                        ? root.websiteMonogram(notificationEntry.website, notificationEntry.websiteHost)
                                        : "-⋆♱⋆-"

                                    font.pixelSize: notificationEntry.website !== "" ? 16 : 9

                                    color: notificationEntry.website !== ""
                                        ? Colors.magenta : notificationEntry.sourceColor
                                }
                            }

                            // ===== RECEIVED / UPDATED TIME =====
                            // Right of the app icon and above the source.
                            NotificationTimeText {
                                id: receivedTimestamp;objectName:"historyNotificationTimestamp";use24Hour:root.weatherUse24Hour
                                anchors {
                                    top: appIconBox.top
                                    left: appIconBox.right
                                    right: appControls.left
                                }
                                anchors.topMargin: -1
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                height: 12
                                z: 1
                                rawText: root.eventTimestamp(notificationEntry.createdAt, notificationEntry.updatedAt)
                                font.pixelSize: 9
                                color: Colors.white
                                verticalAlignment:Text.AlignVCenter
                                elide: Text.ElideRight
                            }

                            // ===== APP NAME ======================

                            GlowText {
                                id: appName
                                objectName:"historyNotificationSource"
                                anchors {
                                    top: receivedTimestamp.bottom
                                    left: appIconBox.right
                                    right: appControls.left
                                }
                                anchors.topMargin: 1
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                height: 16
                                z: 1
                                text: notificationEntry.website !== ""
                                    ? notificationEntry.source + " // " + notificationEntry.website
                                    : NotificationNativeIcon.displaySource(notificationEntry.source,notificationEntry.phoneDeviceName)
                                pixelSize: root.appNameFontSize
                                textColor: notificationEntry.sourceColor
                                glowColor: notificationEntry.sourceColor
                                elideMode: Text.ElideRight
                            }

                            // ===== CATEGORY / GROUP ==============

                            GlowText {
                                anchors {
                                    top: appName.bottom
                                    left: appIconBox.right
                                    right: appControls.left
                                }

                                anchors.leftMargin: 9
                                anchors.rightMargin: 9

                                height: 13

                                z: 1

                                text: notificationEntry.filterGroup.toUpperCase()
                                    + "  //  " + notificationEntry.severity.toUpperCase()
                                    + "  //  " + (notificationEntry.targetScope.kind === "title"
                                        ? "TITLE EXACT, NOT VERIFIED SENDER"
                                        : "SCOPE " + root.scopeTag(notificationEntry.targetScope.kind,
                                        notificationEntry.targetScope.label))

                                pixelSize: root.notificationMetaFontSize

                                textColor: notificationEntry.notificationColor
                                glowColor: notificationEntry.notificationColor

                                elideMode: Text.ElideRight
                            }

                            // ===== SOURCE-SCOPED / CARD CONTROLS =====
                            //
                            // The footer cycles exact rule targets: APP,
                            // SITE, account/contact/DM/group/thread/server/channel
                            // and event, RESOURCE, R+E, or literal TITLE matching.
                            // FAVS and BLOCK follow the selected scope.
                            // BLOCK rejects future matching intake BEFORE
                            // history; CLEAR ALL still removes existing
                            // history app-wide;
                            // X dismisses only this notification.

                            Row {
                                id: appControls

                                anchors {
                                    top: parent.top
                                    right: parent.right
                                }

                                anchors.topMargin: root.cardContentMargin
                                anchors.rightMargin: root.cardContentMargin

                                spacing: 5

                                z: 3

                                MiniButton {
                                    width: 32
                                    height: 28

                                    label: "ZZ"

                                    active: notificationEntry.snoozed
                                    // Remain clickable when a parent rule is
                                    // active; first click selects the parent.
                                    enabled: NotificationsService.policyReady
                                        && NotificationsService.policyStatus !== "parse-error"
                                        && NotificationsService.policyStatus !== "load-error"

                                    activeColor: Colors.orange

                                    onTriggered: {
                                        if (notificationEntry.selectInheritedPolicyScope())
                                            return;
                                        if (NotificationsService.isSnoozed(notificationEntry.targetKey))
                                            NotificationsService.clearSnooze(notificationEntry.targetKey);
                                        else
                                            NotificationsService.snoozeApp(notificationEntry.targetKey,
                                                notificationEntry.sourceId, notificationEntry.targetLabel);
                                    }
                                }

                                MiniButton {
                                    width: 38
                                    height: 28

                                    label: "DND"

                                    labelPixelSize: 9

                                    active: notificationEntry.dnd
                                    // An inherited mute routes to the parent
                                    // scope, rather than disabling this button.
                                    enabled: NotificationsService.policyReady
                                        && NotificationsService.policyStatus !== "parse-error"
                                        && NotificationsService.policyStatus !== "load-error"

                                    activeColor: Colors.orange

                                    onTriggered: {
                                        if (notificationEntry.selectInheritedPolicyScope())
                                            return;
                                        NotificationsService.toggleDnd(notificationEntry.targetKey,
                                            notificationEntry.sourceId, notificationEntry.targetLabel);
                                    }
                                }

                                // Permanent scoped intake refusal.
                                // U+271E is a standalone glyph (unlike U+20E0);
                                // render with symbol fallback rather than
                                // relying on the Gohu pixel-font glyph set.
                                // Active inherits MiniButton's yellow fill,
                                // orange border/icon and orange text/frame glow.
                                MiniButton {
                                    width: 28
                                    height: 28
                                    label: "✞"
                                    symbolFontFamily: "Noto Sans Symbols 2"
                                    labelPixelSize: 19
                                    active: notificationEntry.blocked
                                    activeColor: Colors.orange
                                    enabled: NotificationsService.policyReady
                                        && NotificationsService.policyStatus !== "parse-error"
                                        && NotificationsService.policyStatus !== "load-error"
                                    onTriggered: {
                                        if (notificationEntry.selectInheritedBlockScope())
                                            return;
                                        NotificationsService.toggleBlocked(notificationEntry.targetKey,
                                            notificationEntry.sourceId, notificationEntry.targetLabel);
                                    }
                                }

                                MiniButton {
                                    width: 60
                                    height: 28

                                    label: "CLEAR ALL"

                                    labelPixelSize: 9

                                    active: false
                                    danger: true

                                    onTriggered: {
                                        root.requestClearAllForApp(notificationEntry.appKey, notificationEntry.source);
                                    }
                                }

                                BurnButton {
                                    id:notificationBurn
                                    // Stored card deletion, not popup/window close or app-wide CLEAR ALL.
                                    objectName: "dismissNotificationButton"
                                    useStandardActionFace: true
                                    width: 29
                                    Accessible.name: "Delete stored notification"
                                    receiptVisualLayer:notificationBurnReceiptLayer
                                    burnTargetKey:JSON.stringify([notificationEntry.notificationId,notificationEntry.eventRevision])
                                    onBurnCommitRequested:(key,token)=>{
                                        const exact=JSON.parse(key), presentation=notificationBurnReceiptLayer.capture(notificationBurn);
                                        const ok=root.dismissNotification(exact[0],exact[1]);
                                        notificationBurn.finishBurn(key,token,ok,ok?"":"NOTIFICATION CHANGED // RECHECK");
                                        if(ok)notificationBurnReceiptLayer.showReceipt(presentation);
                                    }
                                }
                            }

                            // ===== NOTIFICATION TITLE ============

                            GlowText {
                                id: notificationTitle
                                objectName:"notificationHubTitle"

                                anchors {
                                    top: appIconBox.bottom
                                    left: parent.left
                                    right: parent.right
                                }

                                anchors.topMargin: 7
                                anchors.leftMargin: root.cardContentMargin + 8
                                anchors.rightMargin: root.cardContentMargin

                                height: 20

                                z: 1

                                text: GroupMedia.titleFor(notificationEntry.groupInfo,YouTubeMedia.titleFor(notificationEntry.youtubeMediaJson,notificationEntry.websiteHost,notificationEntry.title))
                                textFormat: notificationEntry.sourceId==="github"?Text.PlainText:Text.AutoText

                                pixelSize: root.notificationTitleFontSize

                                textColor: notificationEntry.notificationColor
                                glowColor: notificationEntry.notificationColor

                                elideMode: Text.ElideRight
                            }

                            NotificationNativeArtworkArchive{id:hubArtworkArchive;eventKey:notificationEntry.notificationId;eventRevision:notificationEntry.eventRevision}
                            NotificationAttachmentStack {
                                id:hubAttachments
                                objectName:"hubAttachmentStack"
                                anchors.top:notificationTitle.bottom
                                anchors.topMargin:2
                                anchors.left:notificationTitle.left
                                anchors.rightMargin:root.cardContentMargin
                                eventKey:notificationEntry.notificationId
                                previewJson:notificationEntry.attachmentPreviewJson
                                videoPng:notificationEntry.youtubeMedia?.videoThumbnailPng||""
                                nativeSource:NotificationNativeIcon.bodyMediaSource(notificationEntry.nativeBodyMedia,notificationEntry.nativeImage,!!NotificationsService.liveExternalNotifications[notificationEntry.notificationId],notificationEntry.nativeImagePreview)
                                onNativeArtworkReady:artwork=>{if(notificationEntry.bodyMediaInViewport)hubArtworkArchive.capture(artwork,nativeSource,true)}
                                accentColor:notificationEntry.notificationColor
                                visible:(photoCount>0||videoAvailable||nativeAvailable)&&!notificationEntry.isReport&&!notificationEntry.isUpdateOffer
                                z:4
                            }

                            // ===== MESSAGE =======================

                            GlowText {
                                id: notificationMessage

                                anchors {
                                    top: notificationTitle.bottom
                                    left: hubAttachments.visible?hubAttachments.right:parent.left
                                    right: cardFooterActions.left
                                }

                                anchors.topMargin: 2
                                anchors.leftMargin: hubAttachments.visible?8:root.cardContentMargin + 8
                                anchors.rightMargin: 8

                                height: Math.max(19, Math.ceil(fullTextHeight))

                                z: 1

                                objectName:"hubNotificationMessage"
                                text: notificationEntry.message+(notificationEntry.youtubeUnavailable?"\nVIDEO LINK UNAVAILABLE":"")
                                visible: !notificationEntry.isReport&&!notificationEntry.photoOnly&&!hubWeather.active&&!hubSystem.active

                                pixelSize: root.notificationMessageFontSize

                                textColor: Colors.white

                                // White text always glows cyan, but tightly.
                                glowColor: Colors.cyan
                                glowRadius: root.tightGlowRadius
                                glowSamples: root.tightGlowSamples

                                wrapMode: Text.Wrap
                                elideMode: Text.ElideNone
                            }


                            // ===== UPDATES // EXPLICIT DECISIONS ======
                            // These actions are available only for a current
                            // matching offer from the private update monitor;
                            // persisted history and external notifications
                            // cannot execute a stale update.
                            Row {
                                id: updateOfferActions
                                visible: notificationEntry.isUpdateOffer
                                anchors {
                                    left: parent.left
                                    bottom: parent.bottom
                                }
                                anchors.leftMargin: root.cardContentMargin + 8
                                anchors.bottomMargin: 8
                                spacing: 8
                                z: 3

                                MiniButton {
                                    width: 86
                                    height: 26
                                    label: notificationEntry.updateKind === "firmware"
                                           ? "OPEN UPDATES"
                                           : notificationEntry.updateKind.indexOf("flatpak-") === 0
                                           ? "DOWNLOAD" : "REVIEW"
                                    active: false
                                    onTriggered: {
                                        root.updatesController.review(
                                            notificationEntry.updateKind,
                                            notificationEntry.updateToken);
                                    }
                                }
                                MiniButton {
                                    width: 86
                                    height: 26
                                    label: "NOT NOW"
                                    active: false
                                    onTriggered: {
                                        root.updatesController.defer(
                                            notificationEntry.updateKind,
                                            notificationEntry.updateToken);
                                    }
                                }
                            }

                            Loader {
                                id:hubWeather;objectName:"hubWeatherDeck";active:!!notificationEntry.weatherSnapshot
                                visible:active;anchors.top:notificationEntry.isReport?reportDivider.bottom:notificationTitle.bottom
                                anchors.topMargin:7;anchors.left:parent.left;anchors.right:parent.right
                                anchors.leftMargin:root.cardContentMargin+8;anchors.rightMargin:root.cardContentMargin+8
                                sourceComponent:WeatherNotificationDeck{snapshot:notificationEntry.weatherSnapshot;compact:false;use24Hour:root.weatherUse24Hour}
                            }
                            Loader {
                                id:hubSystem;objectName:"hubSystemDeck";active:!!notificationEntry.systemSnapshot
                                visible:active;anchors.top:notificationEntry.isReport?reportDivider.bottom:notificationTitle.bottom
                                anchors.topMargin:7;anchors.left:parent.left;anchors.right:parent.right
                                anchors.leftMargin:root.cardContentMargin+8;anchors.rightMargin:root.cardContentMargin+8
                                sourceComponent:SystemNotificationDeck{snapshot:notificationEntry.systemSnapshot;compact:false;use24Hour:root.weatherUse24Hour}
                            }
                            // ===== MULTILINE REPORT DECK ===========
                            // Short app messages stay compact; longer history
                            // messages and report decks expand to fit their text.
                            Rectangle {
                                id: reportDivider
                                visible: notificationEntry.isReport
                                anchors {
                                    top: notificationTitle.bottom
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin: 7
                                anchors.leftMargin: root.cardContentMargin + 8
                                anchors.rightMargin: root.cardContentMargin + 8
                                height: 1
                                color: notificationEntry.notificationColor
                                opacity: 0.48
                            }

                            NotificationTimeText {
                                id: reportText
                                visible: notificationEntry.isReport&&!hubWeather.active&&!hubSystem.active
                                anchors {
                                    top: reportDivider.bottom
                                    bottom: parent.bottom
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin: 8
                                anchors.bottomMargin: 12
                                anchors.leftMargin: root.cardContentMargin + 8
                                anchors.rightMargin: root.cardContentMargin + 8
                                rawText: notificationEntry.reportContextJson?root.reportDetailsFor(JSON.parse(notificationEntry.reportContextJson),notificationEntry.reportKind):notificationEntry.reportDetails
                                use24Hour:root.weatherUse24Hour
                                font.pixelSize: 11
                                lineHeight: 1.25
                                color: Colors.white
                                wrapMode: Text.Wrap
                                elide: Text.ElideNone
                                verticalAlignment: Text.AlignTop
                                z: 1
                            }
                            // ===== MAILBOX ACTIONS =================
                            // Sender callback only: historical notifications
                            // have no authenticated message ID, and the
                            // six mail operations must never mutate our local
                            // Favorites or ZZ notification policies.
                            Rectangle {
                                id: mailActionDeck
                                visible: notificationEntry.isEmailCard
                                         && notificationEntry.emailDeckOpen
                                         && !notificationEntry.isReport
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                }
                                anchors.leftMargin: root.cardContentMargin + 8
                                anchors.rightMargin: root.cardContentMargin
                                anchors.bottomMargin: 8
                                height: 92
                                color: Colors.black
                                border.width: 1
                                border.color: Colors.cyan
                                z: 3

                                GohuText {
                                    id: mailActionStatus
                                    anchors {
                                        top: parent.top
                                        left: parent.left
                                        right: parent.right
                                    }
                                    anchors.topMargin: 6
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    height: 14
                                    font.pixelSize: 9
                                    color: notificationEntry.availableEmailActions.length > 0
                                        ? Colors.cyan : Colors.orange
                                    text: notificationEntry.availableEmailActions.length > 0
                                        ? "MAIL // SENDER ACTIONS AVAILABLE"
                                        : "MAIL // NO LIVE MAILBOX ACTIONS"
                                    elide: Text.ElideRight
                                }

                                Grid {
                                    id: mailActionGrid
                                    anchors {
                                        top: mailActionStatus.bottom
                                        left: parent.left
                                        right: parent.right
                                    }
                                    anchors.topMargin: 4
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 7
                                    columns: 3
                                    spacing: 4
                                    z: 4

                                    Repeater {
                                        model: root.emailActionOrder
                                        delegate: MiniButton {
                                            required property var modelData
                                            width: (mailActionGrid.width - 2 * mailActionGrid.spacing) / 3
                                            height: 26
                                            label: modelData.label
                                            labelPixelSize: 9
                                            active: false
                                            enabled: NotificationsService.externalActionsRevision >= 0
                                                && NotificationsService.hasEmailAction(
                                                    notificationEntry.notificationId,
                                                    modelData.kind)
                                            opacity: enabled ? 1.0 : 0.38
                                            onTriggered: {
                                                // Means callback dispatched, NOT mailbox
                                                // confirmed; original sender owns outcome.
                                                NotificationsService.dispatchEmailAction(
                                                    notificationEntry.notificationId,
                                                    modelData.kind);
                                            }
                                        }
                                    }
                                }
                            }

                            // ===== BRING HERE / OPEN =============
                            //
                            // Card click:
                            //     NATIVE DEFAULT / SITE HOME / APP FALLBACK
                            //
                            // This button:
                            //     BRING APP HERE / OPEN HERE

                            Row {
                                id: replyRow
                                objectName:"notificationInlineReply"
                                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                                anchors.leftMargin:root.cardContentMargin;anchors.rightMargin:root.cardContentMargin;anchors.bottomMargin:6
                                height:28;spacing:5;z:5
                                visible:!!notificationEntry.replyCapability||notificationEntry.inlineReplyReceipt!==""||notificationEntry.replyUnavailable!==""
                                Rectangle {
                                    color:Colors.black;border.color:Colors.cyan;border.width:1
                                    width:Math.max(0,replyRow.width-sendReply.width-replyRow.spacing);height:28
                                    visible:!!notificationEntry.replyCapability
                                    TextInput {
                                        id:replyField;objectName:"notificationInlineReplyField"
                                        anchors.fill:parent;anchors.margins:5;color:Colors.white;selectByMouse:true;maximumLength:4096
                                        clip:true;font.pixelSize:12
                                        Accessible.name:"Reply text"
                                        property string heldReplyId:""
                                        property int heldReplyEpoch:-1
                                        function releaseHold(){
                                            if(heldReplyId!=="")NotificationsService.endReplyFocusHold(heldReplyId,heldReplyEpoch);
                                            heldReplyId="";heldReplyEpoch=-1;
                                        }
                                        onActiveFocusChanged:{
                                            if(activeFocus&&root.menuOpen){
                                                root.keyboardOwnershipRequested();
                                                const id=notificationEntry.notificationId,epoch=notificationEntry.replyEpoch;
                                                if(NotificationsService.beginReplyFocusHold(id,epoch)){heldReplyId=id;heldReplyEpoch=epoch;}
                                            }else releaseHold();
                                        }
                                        Connections{target:root;function onMenuOpenChanged(){if(!root.menuOpen)replyField.releaseHold();}}
                                        Component.onDestruction:releaseHold()
                                    }
                                    GohuText {anchors.fill:replyField;color:Colors.cyan;font.pixelSize:9;text:notificationEntry.replyCapability?.placeholder||"TYPE A REPLY";visible:!replyField.text&&!replyField.activeFocus;elide:Text.ElideRight}
                                }
                                MiniButton {
                                    id:sendReply;objectName:"notificationInlineReplySend"
                                    width:56;height:28;label:"SEND";labelPixelSize:9
                                    visible:!!notificationEntry.replyCapability;enabled:visible&&replyField.text.trim()!==""
                                    onTriggered:{const draft=replyField.text,epoch=notificationEntry.replyEpoch;NotificationsService.dispatchInlineReply(notificationEntry.notificationId,epoch,draft);replyField.text="";}
                                }
                                GohuText {objectName:"notificationInlineReplyStatus";width:replyRow.width;height:28;color:Colors.cyan;font.pixelSize:9;visible:!notificationEntry.replyCapability&&(notificationEntry.inlineReplyReceipt!==""||notificationEntry.replyUnavailable!=="");text:notificationEntry.inlineReplyReceipt==="handed-to-source"?"REPLY HANDED TO SOURCE":notificationEntry.inlineReplyReceipt==="outcome-unknown"?"REPLY OUTCOME UNKNOWN • NO RETRY":notificationEntry.replyUnavailable;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
                            }
                            Row {
                                id: cardFooterActions
                                visible: !notificationEntry.isReport
                                         && !notificationEntry.isUpdateOffer
                                anchors {
                                    bottom: parent.bottom
                                    right: parent.right
                                }
                                anchors.bottomMargin: (notificationEntry.emailDeckOpen
                                    && notificationEntry.isEmailCard ? 110 : 8)
                                    + (replyRow.visible?36:0)
                                anchors.rightMargin: root.cardContentMargin
                                spacing: 5
                                z: 3

                                MiniButton {
                                    width: 44
                                    height: 24
                                    visible: notificationEntry.isEmailCard
                                    label: "MAIL"
                                    labelPixelSize: 10
                                    active: notificationEntry.emailDeckOpen
                                    activeColor: Colors.magenta
                                    onTriggered: notificationEntry.emailDeckOpen
                                        = !notificationEntry.emailDeckOpen
                                }

                                MiniButton {
                                    width: 44
                                    height: 24
                                    visible: notificationEntry.scopeOptions.length > 1
                                    label: notificationEntry.targetWholeApp ? "APP"
                                        : root.scopeTag(notificationEntry.targetScope.kind,
                                        notificationEntry.targetScope.label)
                                            + (notificationEntry.inheritedRule ? "*" : "")
                                    labelPixelSize: 9
                                    active: !notificationEntry.targetWholeApp
                                    activeColor: Colors.magenta
                                    onTriggered: notificationEntry.cycleTargetScope()
                                }

                                MiniButton {
                                    id: bringHereButton
                                    objectName: "notificationBringHere"
                                    border.color: pressed || active ? Colors.magenta : Colors.orange
                                    width: 30
                                    height: 24
                                    label: ""
                                    active: false
                                    Accessible.role: Accessible.Button
                                    Accessible.name: "Bring app here"
                                    Accessible.onPressAction: if (enabled) triggered()
                                    Controls.ToolTip.visible: hovered && visible
                                    Controls.ToolTip.text: "Bring app here"
                                    Controls.ToolTip.delay: 500
                                    OpenControlArtwork {
                                        anchors.centerIn: parent
                                        width: Math.max(0, Math.min(parent.width,parent.height)-4)
                                        height: width
                                        horizontal: false
                                        rightFacing: true
                                        artworkHovered: bringHereButton.enabled && bringHereButton.hovered
                                        artworkPressed: bringHereButton.enabled && bringHereButton.pressed
                                        artworkSelected: bringHereButton.enabled && bringHereButton.active
                                        illuminate: bringHereButton.enabled && !bringHereButton.hovered
                                            && !bringHereButton.pressed && !bringHereButton.active
                                    }
                                    onTriggered: {
                                        if (!NotificationsService.requestSocialDestination(notificationEntry.notificationId))
                                            root.bringAppHere(notificationEntry.sourceId, notificationEntry.source);
                                    }
                                }
                            }
                        }
                    }
                }

                // ===== CUSTOM SCROLL BAR ========================

                NeonScrollBar {
                    id: scrollBarArea
                    onPointerInteractionActiveChanged: if(!pointerInteractionActive) root.commitPendingHistoryProjection()

                    flickable: historyList
                    accountForContentOrigin: true
                    handleStyle: "star"
                    // Reuse NeonScrollBar's star Canvas and SafeDropShadow;
                    // allowing the halo outside its narrow track is essential.
                    containGlow: false
                    starAreaWidth: root.scrollBarAreaWidth
                    starHandleSize: 14

                    x: parent.width - width
                    y: 0
                    height: parent.height
                    z: 0

                    barAreaWidth: root.scrollBarAreaWidth
                    railWidth: root.scrollTrackWidth
                    barHandleWidth: root.scrollThumbWidth
                    minimumHandleHeight: root.scrollThumbMinHeight

                    railColor: Colors.cyan
                    railOpacity: 0.52
                    railRadius: 0
                    railGlowEnabled: true
                    railGlowOpacity: 0.18

                    handleColor: Colors.magenta
                    barHandleRadius: 0
                    handleBorderWidth: 0
                    handleGlowEnabled: true
                    handleGlowStyle: "drop"
                    handleDropGlowRadius: 12
                    handleDropGlowSamples: 17
                    handleDropGlowIdleOpacity: 0.78
                    handleDropGlowHoverOpacity: 0.95

                    wheelEnabled: false
                    pointerCursorShape: Qt.ArrowCursor

                    visible:
                        root.activeFilter !== "manager"
                        && scrollable
                }
            }
        }
    }
}
