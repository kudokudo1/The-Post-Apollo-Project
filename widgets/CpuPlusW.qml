import Quickshell
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import QtQuick
import qs.services.storage
import "../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import "../components/SystemResourceRecipe.js" as ResourceRecipe
import "MediaDeckCordGeometry.js" as CordGeometry
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import "../components"
import "../services/kill" as KillBackend
import "appcontrol"
import "cpuplus"
import "cpuplus/CpuPlusFluoroscopePolicy.js" as FluoroscopePolicy
import qs.services.location
import qs.services.input
import qs.services.time
import qs.services.favorites
import qs.services.notifications
import "../services/favorites/FavoritesManagementPolicy.js" as FavoritesManagement
import "../services/favorites/FavoritesInternetStatusPolicy.js" as InternetStatusPolicy
import qs.services.social
import "thermal"

PanelWindow {
    id: cpuPlusWindow
    // Canonical owner display identity. SpatialWidgetRegistry republishes
    // this value for AppControl native destinations and other consumers.
    readonly property string displayName: "APOLLO CONSOLE"

    // Fixed provider navigation only. Shell owns Social instance and routing.
    signal telegramAccessRequested()
    signal telegramRecheckRequested()
    // U7a shell-owned widget navigation, never a provider action.
    signal favoriteOwnerNavigationRequested(string owner,string view)
    // U7b: this never carries saved resource keys, only one fixed HOME route.
    signal favoriteExactNavigationRequested(string owner,string route)
    // Separate narrowly validated numeric Clock item navigation.
    signal favoriteClockItemRequested(string kind,string id)
    // APPS selection only; no commands/actions or arbitrary favorite keys.
    signal favoriteAppSelectionRequested(string desktopId)
    // U7b-D: one fixed core SYSTEM metric token, not a monitor action.
    signal favoriteSystemSelectionRequested(string metric)
    signal favoriteSystemWatchSelectionRequested(string token)
    // U7b-E: short opaque thermal selector, never hardware/process action.
    signal favoriteThermalSelectionRequested(string token)
    property var telegramConnectionObservation: null
    // U8d // Read-only status from the EXISTING Network dock probe.
    property var internetHealthObservation: null
    property double internetStatusClockMs: Date.now()
    readonly property var internetStatus:
        InternetStatusPolicy.plan(internetHealthObservation,internetStatusClockMs)
    readonly property color internetStatusColor:
        internetStatus.code==="online" ? Colors.omnitrix
        : internetStatus.code==="offline" ? Colors.red
        : internetStatus.code==="limited" ? Colors.orange : Colors.cyan
    // Age-check only: no extra network requests, subprocesses or probes.
    Timer {
        interval: 60000
        repeat: true
        running: cpuPlusWindow.menuOpen
        onTriggered: cpuPlusWindow.internetStatusClockMs=Date.now()
    }
    property var appControlWindow
    property var dockClockAngles: null
    required property var systemTelemetry
    // Existing Forest manual diagnostic owner, borrowed without a refresh path.
    property var forestCapacityReport: null
    property bool systemDetailSubscribed: true
    // View-local selection, never a process action or a saved identity.
    property var cpuThreadTarget: null
    readonly property bool cpuThreadInspectionAvailable: menuOpen && selectedModeIndex===3
        && systemSubMode==="CPU" && systemDetailSubscribed && systemDetailSettled
    onCpuThreadInspectionAvailableChanged: if (!cpuThreadInspectionAvailable) cpuThreadTarget=null
    function inspectCpuThreadContributor(entry) {
        if (!cpuThreadInspectionAvailable || !entry || !Number.isSafeInteger(entry.pid)
                || entry.pid<=1 || !Number.isSafeInteger(entry.startTicks) || entry.startTicks<=0 || !entry.comm) return false;
        const observed=monitorHost.contributorRows(selectedMonitorEntry()).find(row=>
            row.pid===entry.pid && row.startTicks===entry.startTicks && row.comm===entry.comm);
        if (!observed) return false;
        cpuThreadTarget={pid:observed.pid,startTicks:observed.startTicks,comm:String(observed.comm)};
        if (cpuResourceDiagnosticsLoader.item) cpuResourceDiagnosticsLoader.item.cpuCapacityOpen=true;
        return true;
    }

    property double systemDetailMinimumAttempt: 0
    readonly property bool systemDetailSettled: !!systemTelemetry
        && systemTelemetry.detailPublishedAttempt >= systemDetailMinimumAttempt
    function toggleSystemDetail() {
        if (!systemDetailSubscribed && systemTelemetry)
            systemDetailMinimumAttempt = systemTelemetry.acquisitionAccounting.attempts + 1;
        systemDetailSubscribed = !systemDetailSubscribed;
        if (systemDetailSubscribed)
            refreshSharedMonitors();
    }
    property var hardwareNameplates: null
    required property var fanControl
    // Shell owns display preference and persistence; CPU++ only presents it.
    property var shellDisplaySettings: null
    property var swayDisplayControl: null
    TabletMappingSettings{id:tabletMappingSettings}
    property var tabletPadOwner:null
    property bool tabletPadMode:false
    TabletCalibrationWindow{id:tabletCalibrationWindow;owner:tabletMappingSettings}
    readonly property bool tabletCalibrationOpen:tabletCalibrationWindow.visible
    property string screenSettingsSubject: ""

    property bool menuOpen: false
    property var geometryStore:null
    property var launcherOutput:null
    property rect launcherFace:Qt.rect(0,0,0,0)
    property real dockTopReservation:0
    readonly property real respectedDockTop:screen&&launcherOutput&&screen.name===launcherOutput.name?Math.max(0,dockTopReservation):0
    readonly property alias placementOwner:placement
    property bool relationshipFocusModeActive: false
    property bool relationshipFocused: false
    property int selectedModeIndex: 0
    property int thermalSelectedIndex: 0
    property int systemSelectedIndex: 0

    // TEMPORARY CPU++ ONLY GLOW PROBE.
    // POST_APOLLO_CPU_GLOW_TEST=C|D selects the cold-start sampler BEFORE
    // ModeButton instances are built. An absent/unrecognized value defaults
    // to BASE (0). The in-menu selector remains changeable at runtime.
    // 0 BASE, 1 A: both off, 2 B: reattach after close,
    // 3 C: icon sampler only, 4 D: caption sampler only,
    // 5 E: both sampled glows ON but whole-button scale locked at 1.0.
    readonly property string glowStartupChoice:
        String(Quickshell.env("POST_APOLLO_CPU_GLOW_TEST") || "")
        .trim().toUpperCase()
    property int modeGlowExperiment:
        glowStartupChoice === "C" ? 3
        : glowStartupChoice === "D" ? 4
        : glowStartupChoice === "E" ? 5
        : 0

    // Target-list submodes. THERMAL mirrors AppControl's TEMP/FAN split.
    // SYSTEM extends the same interaction pattern to hardware categories.
    property int thermalSubMode: 0 // 0 = temperature, 1 = fans
    property string systemSubMode: "ALL"
    property string settingsSubMode: "LOCATION"

    Loader {
        id: soundEndpointLoader
        active: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
            && cpuPlusWindow.settingsSubMode === "AUDIO"
        sourceComponent: CpuPlusAudioEndpointOwner {}
    }
    readonly property var soundEndpointState: soundEndpointLoader.item
        ? soundEndpointLoader.item.endpointState : null
    // UI-only selection, not a provider login or permission grant.
    property string selectedConnectionId: "social"
    // UI-only inspection selection; never changes the active Social layout.
    property string selectedLocalIdForManagement: ""
    // UI section and local editing focus, never provider login or tenant switch.
    property string idManagementSection: "IDS"
    // Local editor action filter only, never a real account/tenant switch.
    property string idManagementTask: "EDITOR"
    property string selectedFavoriteKey: ""
    // U6b presentation state shared by the three Favorites bays. The v1
    // CollectionsStore remains the only grouping writer.
    property string selectedFavoriteCollectionId: ""
    // U6c: one navigation path for the left index, right-side collection
    // name and newly-created collection. This only changes UI selection.
    function openFavoriteCollection(collectionId,memberKey) {
        const section=favoritesOverviewPane.collectionView.groups.find(
            function(group) { return group.id===collectionId; });
        if(!section) return;
        const key=String(memberKey || "");
        if(key && !section.rows.some(function(row) {
            return row.key===key;
        })) return;
        selectedFavoriteCollectionId=collectionId;
        favoritesSelectorPane.filterMode="GROUP";
        favoritesSelectorPane.menuFilter="ALL";
        selectedFavoriteKey=key || (section.rows.length
            ? section.rows[0].key : "");
    }
    // U8a // Presentation-only cleanup after an authorized CollectionsStore
    // deletion; it never deletes an owner's original favorite.
    function favoriteCollectionDeleted(id) {
        if(selectedFavoriteCollectionId!==id)return;
        selectedFavoriteCollectionId="";
        selectedFavoriteKey="";
        favoritesSelectorPane.menuFilter="ALL";
        favoritesSelectorPane.filterMode="ALL";
    }
    // U5a injection point only. WeatherStationW owns the sole bookmark
    // writer and must explicitly expose its existing store before live use.
    property var weatherHomeFavoritesSource: null
    readonly property var weatherHomeFavoritesSnapshot:
        weatherHomeFavoritesSource ? ({
            storageState:String(weatherHomeFavoritesSource.storageState || "unknown"),
            panelRoutes:cpuFavoritesCatalog.copyValues(
                weatherHomeFavoritesSource.panelRoutes),
            cardKeys:cpuFavoritesCatalog.copyValues(
                weatherHomeFavoritesSource.cardKeys)
        }) : null
    // U5b: inspect the existing NotificationsService singleton. Its
    // favoritesRevision is the reactivity edge for ListModel changes. Never
    // copy sourceId, message text, history, DND/snooze, URLs or actions.
    readonly property var notificationFavoritesSnapshot: {
        const ready=NotificationsService.favoritesReady;
        const status=NotificationsService.favoritesStatus;
        const revision=NotificationsService.favoritesRevision;
        const model=NotificationsService.favoriteSources;
        const rows=[];
        if (ready && (status==="ready" || status==="saved") && model) {
            const bound=Math.min(Number(model.count || 0),129);
            for(let i=0;i<bound;i++) {
                const item=model.get(i);
                rows.push({
                    appKey:String(item.appKey || ""),
                    source:String(item.source || "")
                });
            }
        }
        return ({ready:ready,status:status,revision:revision,sources:rows});
    }
    // U5c explicit, owner-approved Radio bridge only. The original
    // StationRadio FileView and MPD/Hi-Fi controller stay inside Weather.
    // Input contract: {state, favorites:[{ref,title}], recents:[{ref,title}]}.
    property var radioFavoritesSource: null
    readonly property var radioFavoritesSnapshot: {
        const source=cpuPlusWindow.radioFavoritesSource;
        if (!source) return null;
        function namesOnly(items,cap) {
            if (!Array.isArray(items)) return null;
            // Preserve overflow evidence (cap+1) so the strict projection
            // rejects over-limit sources instead of silently truncating them.
            return items.slice(0,cap+1).map(function(item) {
                return ({
                    ref: item && item.ref ? ({
                        source:item.ref.source,
                        kind:item.ref.kind,
                        id:item.ref.id
                    }) : null,
                    title:item ? item.title : null
                });
            });
        }
        return ({
            state:String(source.state || "loading"),
            favorites:namesOnly(source.favorites,10),
            recents:namesOnly(source.recents,8)
        });
    }
    // U5d // HospitalW injects only an already-sanitized Reception pin
    // snapshot. The original activity key, report title/body and room context
    // never enter this CPU++ surface or its normalized resource IDs.
    property var hospitalPinnedFavoritesSource: null
    readonly property var hospitalPinnedFavoritesSnapshot: {
        const source=cpuPlusWindow.hospitalPinnedFavoritesSource;
        if (!source) return null;
        const input=source.pins;
        return ({
            state:String(source.state || "loading"),
            pins:Array.isArray(input)
                ? input.slice(0,6).map(function(item) {
                    return ({
                        ref:item && item.ref,
                        source:item && item.source,
                        kind:item && item.kind,
                        recordedAt:item && item.recordedAt
                    });
                }) : null
        });
    }
    readonly property var favoriteCandidates:
        FavoritesManagement.list(
            TimeSettings.worldFavoriteZones,
            PlaceRegistry.savedPlaces,
            FavoritesDefaultStore.favoriteKeys,
            FavoritesDefaultStore.pinnedKeys,
            // Read ORIGINAL AppControl list<string> aliases without moving
            // favorites, HUNTER privileges or source owner mutations.
            ({
                favoriteKeys:cpuFavoritesCatalog.copyValues(
                    FavoritesStore.favoriteKeys),
                favoriteDetailActionKeys:cpuFavoritesCatalog.copyValues(
                    FavoritesStore.favoriteDetailActionKeys),
                favoriteMonitorBoxKeys:cpuFavoritesCatalog.copyValues(
                    FavoritesStore.favoriteMonitorBoxKeys),
                favoriteTaskMetricKeys:cpuFavoritesCatalog.copyValues(
                    FavoritesStore.favoriteTaskMetricKeys)
            }), FavoritesStore.favoriteDisplayLabels,
            cpuAppFavoriteDescriptions.records,
            cpuPlusWindow.weatherHomeFavoritesSnapshot,
            cpuPlusWindow.notificationFavoritesSnapshot,
            cpuPlusWindow.radioFavoritesSnapshot,
            cpuPlusWindow.hospitalPinnedFavoritesSnapshot,
            AlarmManagerService.document.alarms)
    readonly property var selectedFavoriteResource:
        FavoritesManagement.recordFor(favoriteCandidates,selectedFavoriteKey)
    // Original AppControl provides display-only menu/item/type descriptors.
    // Its persisted favorites and process control permissions remain untouched.
    AppControlFavoriteDisplaySource {
        id: cpuAppFavoriteDescriptions
        appControlOwner: cpuPlusWindow.appControlWindow
        favoritesStore: FavoritesStore
    }
    FavoritesUnifiedCatalog {
        id: cpuFavoritesCatalog
        appControlSource: FavoritesStore
        worldSource: TimeSettings
        placesSource: PlaceRegistry
    }
    property string selectedLocalOrganizationForManagement: ""
    property string selectedLocalPortfolioForManagement: ""
    readonly property var availableLocalManagementOrganizations:
        SocialOrganizationDirectoryStore.state === "ready"
        ? SocialOrganizationDirectoryStore.saved.organizations.filter(function(entry) {
            return !entry.archived;
        }) : []
    readonly property var availableLocalManagementPortfolios:
        SocialLocalPortfoliosStore.state === "ready"
        ? SocialLocalPortfoliosStore.saved.portfolios.filter(function(entry) {
            return !entry.archived;
        }) : []
    readonly property string effectiveLocalManagementOrganizationId: {
        const saved = availableLocalManagementOrganizations;
        const chosen = saved.find(function(entry) {
            return entry.id === selectedLocalOrganizationForManagement;
        });
        return chosen ? chosen.id : (saved.length ? saved[0].id : "");
    }
    readonly property string effectiveLocalManagementPortfolioId: {
        const saved = availableLocalManagementPortfolios;
        const chosen = saved.find(function(entry) {
            return entry.id === selectedLocalPortfolioForManagement;
        });
        return chosen ? chosen.id : (saved.length ? saved[0].id : "");
    }
    function selectLocalManagementSection(section) {
        if (["IDS", "ORGANIZATIONS", "STRUCTURE", "PORTFOLIOS"].indexOf(section) === -1)
            return;
        if (idManagementSection !== section)
            idManagementTask = "EDITOR";
        idManagementSection = section;
    }
    function selectLocalManagementTask(task) {
        const allowed = idManagementSection === "ORGANIZATIONS"
            ? ["EDITOR", "BRANCH_LOCATIONS", "LINK_MODIFIERS"]
            : idManagementSection === "STRUCTURE"
              ? ["EDITOR", "UNIT_LOCATIONS", "REPORTING"]
              : ["EDITOR"];
        if (allowed.indexOf(task) === -1)
            return;
        idManagementTask = task;
    }
    readonly property var localIdManagementSnapshot: SocialIdentityStore.snapshot
    readonly property string effectiveLocalIdForManagement: {
        const snap = localIdManagementSnapshot;
        const ids = snap && Array.isArray(snap.identities) ? snap.identities : [];
        const chosen = ids.find(function(item) {
            return item.id === selectedLocalIdForManagement;
        });
        return chosen ? chosen.id : String(snap ? snap.activeId : "");
    }

    // A prepared resync is an explicit, view-scoped confirmation request.
    // Closing or leaving this CPU++ TIME surface must not leave it armed.
    onMenuOpenChanged: {
        if(!menuOpen)tabletCalibrationWindow.close();
        // Refresh age semantics immediately when the indicator becomes
        // visible, not only on the next 60s display timer.
        if (menuOpen)
            internetStatusClockMs=Date.now();
        if (menuOpen) {
            cpuFluoroscopeHistoryRequested = true;
            enableCpuFluoroscopeHistory();
        }
        if (!menuOpen && selectedModeIndex === 6
                && settingsSubMode === "TIME")
            TimeSettings.cancelResync();
    }
    onSelectedModeIndexChanged: {
        if (selectedModeIndex !== 6 && settingsSubMode === "TIME")
            TimeSettings.cancelResync();
    }
    onSettingsSubModeChanged: {
        if (settingsSubMode !== "TIME")
            TimeSettings.cancelResync();
    }

    readonly property var thermalSubModes: [
        { name: "TEMP", key: 0, symbol: "🌡" },
        { name: "FAN", key: 1, symbol: "✇" }
    ]

    readonly property var systemSubModes: ResourceRecipe.categories()

    // SETTINGS categories do not own SYSTEM monitor filters.
    // Both surfaces consume existing single-owner services, never new writers.
    readonly property var settingsSubModes: [
        { name: "LOCATION", key: "LOCATION", symbol: "⌖" },
        { name: "TIME", key: "TIME", symbol: "🕰" },
        { name: "CONNECTIONS", key: "CONNECTIONS", symbol: "⛓" },
        // Navigation modes. KEYBOARD now owns startup-policy controls;
        // MOUSE, ACCESSIBILITY and LIGHTING remain read-only placeholders.
        { name: "KEYBOARD", key: "KEYBOARD", symbol: "⌨" },
        { name: "MOUSE", key: "MOUSE", symbol: "🖱" },
        { name: "TABLET", key: "TABLET", symbol: "▱" },
        { name: "ACCESSIBILITY", key: "ACCESSIBILITY", symbol: "♿" },
        { name: "LIGHTING", key: "LIGHTING", symbol: "✦" },
        { name: "SOUND", key: "AUDIO", symbol: "♫" },
        { name: "SCREENS", key: "SCREENS", symbol: "▣" }
    ]
    readonly property bool settingsInputPreviewSelected:
        settingsSubMode === "KEYBOARD"
        || settingsSubMode === "MOUSE"
        || settingsSubMode === "TABLET"
        || settingsSubMode === "ACCESSIBILITY"
        || settingsSubMode === "LIGHTING"
        || settingsSubMode === "AUDIO"
        || settingsSubMode === "SCREENS"
    readonly property string settingsInputPreviewTitle:
        settingsSubMode === "MOUSE" ? "MOUSE & TOUCHPAD"
        : settingsSubMode === "TABLET" ? "TABLET / PEN"
        : settingsSubMode === "AUDIO" ? "SOUND"
        : settingsSubMode === "SCREENS" ? "SCREENS"
        : settingsSubMode === "LIGHTING" ? "LIGHTING / RGB"
        : settingsSubMode === "ACCESSIBILITY" ? "ACCESSIBILITY"
        : "KEYBOARD"

    // Rail-face animation state, matching AppControl's FAVORITES behavior.
    property bool favoritesFaceClickPulse: false
    property bool favoritesFaceBlinking: false
    property bool favoritesFaceDoubleBlinkPending: false

    readonly property var thermalRows:
        systemTelemetry && Array.isArray(systemTelemetry.thermalRows)
        ? systemTelemetry.thermalRows
        : []

    readonly property var fanRows:
        systemTelemetry && Array.isArray(systemTelemetry.fanRows)
        ? systemTelemetry.fanRows
        : []

    readonly property var systemRows:
        systemTelemetry && Array.isArray(systemTelemetry.systemRows)
        ? systemTelemetry.systemRows.concat(systemTelemetry.psuSystemRow ? [systemTelemetry.psuSystemRow] : [])
        : []

    // Legacy THERMAL / SYSTEM indices 2/3 retain existing IPC compatibility.
    readonly property var modes: [
        { name: "OVERVIEW", symbol: "(˵✧ᴗ✧˵)", kind: "text" },
        { name: "PROCESS", displayName: "KILL", symbol: "(-_•)︻デ═一", kind: "text" },
        { name: "THERMAL", symbol: "", kind: "thermal" },
        { name: "SYSTEM", symbol: "", kind: "system" },
        { name: "FAVORITES", symbol: "★", kind: "text" },
        { name: "ID MANAGEMENT", symbol: "", kind: "contact" },
        { name: "SETTINGS", symbol: "⚙", kind: "text" }
    ]

    readonly property string currentModeDisplayName: {
        const mode=modes[selectedModeIndex];
        if (selectedModeIndex===6) {
            const category=settingsSubModes.find(entry=>entry.key===settingsSubMode);
            if(category) return category.displayName || category.name;
        }
        if (selectedModeIndex===3 && systemSubMode!=="ALL") {
            const category=systemSubModes.find(entry=>entry.key===systemSubMode);
            if(category) return category.displayName || category.key;
        }
        if (selectedModeIndex===2) {
            const category=thermalSubModes.find(entry=>entry.key===thermalSubMode);
            if(category) return category.displayName || category.name;
        }
        return mode?.displayName || mode?.name || "";
    }

    function open() {
        menuOpen = true;
        scheduleFavoritesFaceBlink();

        if (selectedModeIndex === 2 || selectedModeIndex === 3)
            refreshSharedMonitors();
    }

    function openSettings() {
        selectMode(6);
        if (!menuOpen)
            open();
        return menuOpen && selectedModeIndex === 6;
    }

    function close() {
        menuOpen = false;
        favoritesFaceBlinkTimer.stop();
        favoritesFaceBlinkEndTimer.stop();
        favoritesFaceSecondBlinkGapTimer.stop();
        favoritesFaceSecondBlinkEndTimer.stop();
        favoritesFaceClickPulseTimer.stop();
        favoritesFaceBlinking = false;
        favoritesFaceClickPulse = false;
    }

    function toggle() {
        menuOpen = !menuOpen;

        if (menuOpen) {
            scheduleFavoritesFaceBlink();

            if (selectedModeIndex === 2 || selectedModeIndex === 3)
                refreshSharedMonitors();
        } else {
            favoritesFaceBlinkTimer.stop();
            favoritesFaceBlinkEndTimer.stop();
            favoritesFaceSecondBlinkGapTimer.stop();
            favoritesFaceSecondBlinkEndTimer.stop();
            favoritesFaceClickPulseTimer.stop();
            favoritesFaceBlinking = false;
            favoritesFaceClickPulse = false;
        }
    }

    function selectMode(index) {
        if(index!==6)tabletCalibrationWindow.close();
        selectedModeIndex = Math.max(
            0,
            Math.min(modes.length - 1, Number(index || 0))
        );

        if (selectedModeIndex === 2 || selectedModeIndex === 3) {
            monitorSelectorScroll.contentY = 0;
            sharedInstrumentScroll.contentY = 0;
            refreshSharedMonitors();
        }
    }

    // Nurse 3c // AppControl-based internal navigation. These keys are
    // window-local and cannot take over another visible widget's controls.
    readonly property bool standardKeysAvailable:
        menuOpen && (!relationshipFocusModeActive || relationshipFocused)
        && !MenuFocus.protectedFocus(cpuPlusWindow.activeFocusItem)
        && !systemMonitorBody.psuEditingText
        && !(psuActuatorLoader.item && psuActuatorLoader.item.editingText)
        && !(selectedModeIndex === 6 && settingsSubMode === "LOCATION"
             && (settingsLocationPane.editingText
                 || settingsLocationOverviewPane.editingText
                 || settingsLocationSelectionPane.editingText))
        && !(selectedModeIndex === 6 && settingsSubMode === "CONNECTIONS"
             && settingsConnectionsDetails.editingText)
        && !(selectedModeIndex === 4
             && (favoritesDetailsPane.editingText
                 || favoritesSelectorPane.editingText))
        && !(selectedModeIndex === 6 && settingsSubMode === "TIME"
             && settingsTimeBasicsPane.zoneSearchFocused)
        && !(selectedModeIndex === 5
             && (idManagementSection !== "IDS"
                 || idManagementSelectorPane.editingText
                 || idManagementDetailsPane.editingText))

    function cycleMainMode(direction) {
        const count = modes.length;
        if (count < 1)
            return;
        const step = Number(direction) < 0 ? -1 : 1;
        selectMode((selectedModeIndex + step + count) % count);
    }

    function cycleTopSubMode(direction) {
        const choices = selectedModeIndex === 2
            ? thermalSubModes
            : selectedModeIndex === 3
            ? systemSubModes.filter(function(choice) { return !choice.spacer; })
            : selectedModeIndex === 6 ? settingsSubModes : [];
        if (choices.length < 2)
            return;
        const value = selectedModeIndex === 2
            ? String(thermalSubMode)
            : selectedModeIndex === 3 ? String(systemSubMode)
            : String(settingsSubMode);
        const current = Math.max(0, choices.findIndex(function(choice) {
            return String(choice.key) === value;
        }));
        const step = Number(direction) < 0 ? -1 : 1;
        const choice = choices[(current + step + choices.length) % choices.length];
        if (selectedModeIndex === 2)
            selectThermalSubMode(choice.key);
        else if (selectedModeIndex === 3)
            selectSystemSubMode(choice.key);
        else if (selectedModeIndex === 6)
            selectSettingsSubMode(choice.key);
    }

    function cycleMonitorRow(direction) {
        if (selectedModeIndex === 1 && sharedKillWorkspaceLoader.item) {
            sharedKillWorkspaceLoader.item.cycleTarget(direction);
            return;
        }
        if (selectedModeIndex !== 2 && selectedModeIndex !== 3)
            return;
        const rows = selectedMonitorRows();
        if (rows.length < 1)
            return;
        const step = Number(direction) < 0 ? -1 : 1;
        selectMonitorRow((selectedMonitorIndex() + step + rows.length) % rows.length);
    }

    Shortcut {
        sequence: "Tab"
        context: Qt.WindowShortcut
        enabled: cpuPlusWindow.standardKeysAvailable
        onActivated: cpuPlusWindow.cycleMainMode(1)
    }
    Shortcut {
        sequence: "Shift+Tab"
        context: Qt.WindowShortcut
        enabled: cpuPlusWindow.standardKeysAvailable
        onActivated: cpuPlusWindow.cycleMainMode(-1)
    }
    Shortcut {
        sequence: "Shift+Left"
        context: Qt.WindowShortcut
        enabled: cpuPlusWindow.standardKeysAvailable
        onActivated: cpuPlusWindow.cycleTopSubMode(-1)
    }
    Shortcut {
        sequence: "Shift+Right"
        context: Qt.WindowShortcut
        enabled: cpuPlusWindow.standardKeysAvailable
        onActivated: cpuPlusWindow.cycleTopSubMode(1)
    }
    Shortcut {
        sequence: "Up"
        context: Qt.WindowShortcut
        enabled: cpuPlusWindow.standardKeysAvailable
        onActivated: cpuPlusWindow.cycleMonitorRow(-1)
    }
    Shortcut {
        sequence: "Down"
        context: Qt.WindowShortcut
        enabled: cpuPlusWindow.standardKeysAvailable
        onActivated: cpuPlusWindow.cycleMonitorRow(1)
    }
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: cpuPlusWindow.standardKeysAvailable
        onActivated: if (!cpuChrome.dismissMenus()) cpuPlusWindow.close()
    }

    readonly property var activeMemoryPane: memoryActuatorLoader.active ? memoryActuatorLoader.item : null
    readonly property string cpuHeaderStatus: selectedModeIndex === 1
        ? "KILL // " + (sharedKillWorkspaceLoader.item ? String(sharedKillWorkspaceLoader.item.displayedTargetCount) : "—") + " TARGETS"
        : activeMemoryPane ? activeMemoryPane.scanBadge
        : selectedModeIndex===2 || selectedModeIndex===3 ? ((selectedMonitorRows().length>0)?"OBSERVED":"WAITING")
        : (modes[selectedModeIndex].displayName || modes[selectedModeIndex].name)
    readonly property bool showCpuObservation: selectedModeIndex<=3
    readonly property color cpuHeaderColor: selectedModeIndex === 1 ? Colors.red : !showCpuObservation ? internetStatusColor : (cpuHeaderStatus==="OBSERVED" || cpuHeaderStatus.startsWith("LIVE")) ? Colors.omnitrix
        : cpuHeaderStatus==="PAUSED" ? Colors.yellow
        : cpuHeaderStatus==="MANUAL" ? Colors.red
        : cpuHeaderStatus==="UNAVAILABLE" || cpuHeaderStatus.startsWith("STALE") ? Colors.orange : Colors.cyan
    readonly property var cpuFluoroscopeObservation: FluoroscopePolicy.plan(
        selectedModeIndex, activeMemoryPane,
        sharedKillWorkspaceLoader.item ? sharedKillWorkspaceLoader.item.displayedTargetCount : null,
        selectedMonitorEntry(), systemRows.find(entry => entry && entry.id === "system:cpu"),
        thermalSubMode, systemSubMode, internetStatus)
    // Kudo-approved first-use activation. Once requested, the resident shared
    // owner keeps a bounded in-memory session history of its existing scans.
    // Never create a new acquisition, timer, or competing history source.
    readonly property string cpuFluoroscopeTrendKey: menuOpen
        ? (cpuFluoroscopeObservation.selectedKind || "") + ":" + (cpuFluoroscopeObservation.selectedId || "") : ""
    onCpuFluoroscopeTrendKeyChanged: syncCpuFluoroscopeTrend()
    function syncCpuFluoroscopeTrend() {
        const telemetry=systemTelemetry;
        if (!telemetry || !telemetry.observationHistoryBank || typeof telemetry.selectObservationTrend !== "function") return;
        if (telemetry.selectObservationTrend(menuOpen ? cpuFluoroscopeObservation.selectedKind || "" : "",
                menuOpen ? cpuFluoroscopeObservation.selectedId || "" : ""))
            cpuFluoroscopeHistoryRevision++;
    }
    property bool cpuFluoroscopeHistoryRequested: false
    property int cpuFluoroscopeHistoryRevision: 0
    function enableCpuFluoroscopeHistory() {
        const telemetry = systemTelemetry;
        if (!cpuFluoroscopeHistoryRequested || !telemetry || telemetry.observationHistoryBank
                || telemetry.monitorSettlement || telemetry.loading
                || typeof telemetry.configureObservationHistory !== "function") return;
        telemetry.configureObservationHistory(128, 6000);
        syncCpuFluoroscopeTrend();
    }
    Connections {
        target: cpuPlusWindow.systemTelemetry
        ignoreUnknownSignals: true
        function onRefreshed() {
            // Publication callback runs while custody remains held. Read
            // only after the owner appended, and retry configuration deferred.
            cpuPlusWindow.cpuFluoroscopeHistoryRevision++;
            Qt.callLater(cpuPlusWindow.enableCpuFluoroscopeHistory);
        }
        function onMonitorSettlementChanged() {
            if (!cpuPlusWindow.systemTelemetry.monitorSettlement)
                Qt.callLater(cpuPlusWindow.enableCpuFluoroscopeHistory);
        }
    }
    readonly property var cpuFluoroscopeFrame: {
        const telemetry = systemTelemetry;
        const metric = cpuFluoroscopeObservation.metric;
        const kind = cpuFluoroscopeObservation.selectedKind || "";
        const revision = cpuFluoroscopeHistoryRevision;
        if (!menuOpen || !telemetry || !telemetry.observationHistoryBank || revision<0)
            return FluoroscopePolicy.traceFrame([],metric,kind);
        const rows=metric && typeof telemetry.readObservationHistory === "function" ? telemetry.readObservationHistory()
            : kind && typeof telemetry.readObservationTrend === "function"
                ? telemetry.readObservationTrend(kind,cpuFluoroscopeObservation.selectedId) : [];
        return FluoroscopePolicy.traceFrame(rows,metric,kind);
    }
    readonly property var cpuFluoroscopePoints: cpuFluoroscopeFrame.points
    // System is an observation domain, not a health verdict. Its chassis
    // stays whole-system white; actual selected resource sets trace/value ink.
    readonly property color cpuFluoroscopeSemanticColor:
        selectedModeIndex===3 ? Colors.white : cpuHeaderColor
    readonly property color cpuFluoroscopeSignalColor:
        cpuFluoroscopeObservation.state==="offline" ? Colors.red
        : cpuFluoroscopeObservation.state==="stalled" ? Colors.yellow
        : selectedModeIndex===3
            ? (cpuFluoroscopeObservation.evidence ? Colors.resourceColor((selectedMonitorEntry() || {}).category || "SYSTEM") : Colors.white)
            : selectedModeIndex===2 && cpuFluoroscopeObservation.evidence ? monitorEntryAccent(selectedMonitorEntry()) : cpuHeaderColor
    Connections {
        target: StorageReclaim
        function onRevisionChanged() { cpuPlusWindow.refreshSharedMonitors(); }
    }
    CpuPlusRefreshAggregate {
        id: headerReadback
        telemetryOwner:cpuPlusWindow.systemTelemetry
        memoryOwner:cpuPlusWindow.activeMemoryPane
        scopeOpen:cpuPlusWindow.menuOpen && (!memoryActuatorLoader.active || !!cpuPlusWindow.activeMemoryPane)
        scopeIdentity:cpuPlusWindow.selectedModeIndex+":"+cpuPlusWindow.systemSubMode
    }
    function refreshCpuMenu() { return headerReadback.request(); }
    function refreshSharedMonitors() {
        if (systemTelemetry)
            systemTelemetry.refresh();
    }

    function selectedMonitorRows() {
        if (selectedModeIndex === 2) {
            const sourceRows =
                thermalSubMode === 1 ? fanRows : thermalRows;

            return sourceRows.filter(function(entry) {
                const isFan = entry && entry.sensorKind === "fan";
                return thermalSubMode === 1 ? isFan : !isFan;
            });
        }

        if (selectedModeIndex === 3) {
            if (systemSubMode === "ALL")
                return systemRows;

            return systemRows.filter(function(entry) {
                return String(entry && entry.category || "").toUpperCase()
                       === systemSubMode;
            });
        }

        return [];
    }

    function selectThermalSubMode(mode) {
        thermalSubMode = Number(mode) === 1 ? 1 : 0;
        thermalSelectedIndex = 0;
        monitorSelectorScroll.contentY = 0;
        sharedInstrumentScroll.contentY = 0;
        refreshSharedMonitors();
    }

    function selectSystemSubMode(category) {
        const next = String(category || "ALL").toUpperCase();
        if (next.indexOf("__SPACER_") === 0)
            return;

        systemSubMode = next;
        systemSelectedIndex = 0;
        monitorSelectorScroll.contentY = 0;
        sharedInstrumentScroll.contentY = 0;
        systemMonitorBody.resetContributorScroll();
        refreshSharedMonitors();
    }

    function selectSettingsSubMode(key) {
        const next = String(key || "");
        if (!settingsSubModes.some(function(choice) {
            return choice.key === next;
        }))
            return;
        settingsSubMode = next;
        if(next==="TABLET")tabletMappingSettings.refresh();else tabletCalibrationWindow.close();
    }

    function selectedMonitorIndex() {
        return selectedModeIndex === 2
               ? thermalSelectedIndex
               : systemSelectedIndex;
    }

    function selectMonitorRow(index) {
        const rows = selectedMonitorRows();
        if (!rows || rows.length <= 0)
            return;

        const next = Math.max(
            0,
            Math.min(rows.length - 1, Number(index || 0))
        );

        if (selectedModeIndex === 2)
            thermalSelectedIndex = next;
        else if (selectedModeIndex === 3)
            systemSelectedIndex = next;
    }

    function selectedMonitorEntry() {
        const rows = selectedMonitorRows();

        if (!rows || rows.length <= 0)
            return null;

        const index = Math.max(
            0,
            Math.min(rows.length - 1, selectedMonitorIndex())
        );

        return rows[index] || null;
    }

    function monitorEntryTitle(entry) {
        const fallback = String(entry && (entry.label || entry.name) || "UNKNOWN").toUpperCase();
        return hardwareNameplates ? hardwareNameplates.titleFor(entry, fallback) : fallback;
    }

    function monitorEntryMetric(entry) {
        if (!entry)
            return "";

        if (entry._thermalRecord) {
            if (entry.sensorKind === "fan") {
                if (entry.rpmAvailable === false || entry.rpmReadAvailable === false)
                    return "RPM N/A";

                return Number(entry.rpm || 0).toFixed(0) + " RPM";
            }

            return entry.tempAvailable === false ? "TEMP N/A" : Number(entry.tempC || 0).toFixed(1) + "°C";
        }

        return String(entry.metric || entry.secondary || "");
    }

    function monitorEntryIcon(entry) {
        if (!entry)
            return "";

        if (appControlWindow && appControlWindow.monitorResultIcon)
            return appControlWindow.monitorResultIcon(entry);

        if (entry._thermalRecord)
            return entry.sensorKind === "fan" ? "【✇】" : "₊˚⊹🌡 ๋࣭⭑";

        if (entry._systemRecord) {
            return ResourceRecipe.glyph(entry.category, entry.drmKind);
        }

        return "";
    }

    function monitorEntryAccent(entry) {
        if (!entry)
            return Colors.cyan;

        if (entry._thermalRecord)
            return thermalController.thermalAccent(entry);

        if (entry._systemRecord && String(entry.category || "").toUpperCase() === "PSU")
            return Colors.yellow;

        if (entry._systemRecord && appControlWindow
                && appControlWindow.systemIconAccent)
            return appControlWindow.systemIconAccent(entry);

        return Colors.cyan;
    }

    function monitorIdentityMetric(entry) {
        if (!entry)
            return "";

        if (entry._thermalRecord) {
            if (entry.sensorKind === "fan") {
                const rpm =
                    (entry.rpmAvailable === false || entry.rpmReadAvailable === false)
                    ? "RPM N/A"
                    : Number(entry.rpm || 0).toFixed(0) + " RPM";

                return rpm + " • " + String(entry.chip || "FAN");
            }

            if (entry.tempAvailable === false) return "TEMP N/A • " + String(entry.chip || "SENSOR");
            const c = Number(entry.tempC || 0);
            const f = (c * 9 / 5) + 32;

            return f.toFixed(1)
                   + "°F / "
                   + c.toFixed(1)
                   + "°C • "
                   + String(entry.chip || "SENSOR");
        }

        if (entry._systemRecord) {
            return String(entry.category || "SYSTEM")
                   + " • "
                   + String(entry.metric || entry.secondary || "");
        }

        return "";
    }

    function monitorIdentityRole(entry) {
        return String(entry && entry.role || "");
    }

    function monitorIdentityDetail(entry) {
        if (!entry)
            return "";

        if (entry._thermalRecord)
            return "SOURCE • " + String(entry.source || "UNKNOWN");

        if (entry._systemRecord)
            return String(entry.detail || entry.secondary || "");

        return "";
    }

    function monitorIdentityPurpose(entry) {
        if (!entry || !entry._thermalRecord)
            return "";

        return String(thermalController.thermalSimplePurpose(entry) || "");
    }

    function scheduleFavoritesFaceBlink() {
        if (!menuOpen)
            return;

        favoritesFaceBlinkTimer.interval =
            6500 + Math.floor(Math.random() * 6000);
        favoritesFaceBlinkTimer.restart();
    }

    Timer {
        id: favoritesFaceBlinkTimer
        repeat: false

        onTriggered: {
            cpuPlusWindow.favoritesFaceDoubleBlinkPending =
                Math.random() < 0.38;
            cpuPlusWindow.favoritesFaceBlinking = true;
            favoritesFaceBlinkEndTimer.restart();
        }
    }

    Timer {
        id: favoritesFaceBlinkEndTimer
        interval: 170
        repeat: false

        onTriggered: {
            cpuPlusWindow.favoritesFaceBlinking = false;

            if (cpuPlusWindow.favoritesFaceDoubleBlinkPending) {
                cpuPlusWindow.favoritesFaceDoubleBlinkPending = false;
                favoritesFaceSecondBlinkGapTimer.restart();
            } else {
                cpuPlusWindow.scheduleFavoritesFaceBlink();
            }
        }
    }

    Timer {
        id: favoritesFaceSecondBlinkGapTimer
        interval: 125
        repeat: false

        onTriggered: {
            cpuPlusWindow.favoritesFaceBlinking = true;
            favoritesFaceSecondBlinkEndTimer.restart();
        }
    }

    Timer {
        id: favoritesFaceSecondBlinkEndTimer
        interval: 170
        repeat: false

        onTriggered: {
            cpuPlusWindow.favoritesFaceBlinking = false;
            cpuPlusWindow.scheduleFavoritesFaceBlink();
        }
    }

    Timer {
        id: favoritesFaceClickPulseTimer
        interval: 420
        repeat: false

        onTriggered: cpuPlusWindow.favoritesFaceClickPulse = false
    }

    // ============================================================
    // SHARED THERMAL ICON
    // AppControl and CPU++ use the same widgets/thermal/ThermalIcon.qml
    // source; do not duplicate its glyph/effect implementation here.
    // ============================================================

    // Reuse the AppControl/CPU++ shared glyph construction.
    // All positioners own slots; the thermal composition owns its effects.
    Component {
        id: thermalIconComponent
        ThermalIcon { }
    }

    // ============================================================
    // WINDOW
    // AppControlW: 834 wide x 674 tall
    // CPU++:       1000 wide x 834 tall
    //
    // Lower body:
    //   390px shared instrument
    //   260px target/selector
    //   ~326px CPU++ actuator surface
    //
    // The wider chassis deliberately gives target names, monitor icons,
    // filters, and future actuator controls room to breathe.
    // ============================================================

    // Keep the established 1000x834 default and preserve the same CPU++ actor.
    // Size steps affect the existing panel only, not monitors or control state.
    property int sizeTick: 33
    // Existing shell integrations only treat exact 100% as fullscreen.
    readonly property int resizeLevel: sizeTick === 100 ? 3 : sizeTick >= 67 ? 2 : sizeTick >= 33 ? 1 : 0
    readonly property var resizeSteps: [
        { width: 960, height: 834 },
        { width: 1000, height: 834 },
        { width: 1180, height: 980 },
        { width: 99999, height: 99999 }
    ]
    // The visible frame begins at y=-3+12=9. On the fourth level,
    // preserve the top and align its actual bottom with the compositor-
    // resolved Notifications surface, not the physical screen height.
    property var notificationsReference: null
    // Shell-owned recovery-only session; null until trusted integration.
    property var memoryRecoverySession: null
    readonly property int visualBottomGap: notificationsReference
        ? notificationsReference.panelBottomMargin + notificationsReference.frameInset
        : 13
    readonly property int visualBottomY: notificationsReference
        ? Math.max(1, Math.floor(notificationsReference.panelTopMargin
                                  + notificationsReference.height
                                  - notificationsReference.frameInset))
        : Math.max(1, (screen ? screen.height : 1440) - visualBottomGap)
    readonly property int rcaFullscreenGutter: 38
    readonly property int chassisRightMargin:
        resizeLevel === resizeSteps.length - 1 ? 1 + rcaFullscreenGutter : 220
    readonly property int chassisBottomInset:
        resizeLevel === resizeSteps.length - 1
        ? Math.max(0, visualBottomGap - 3) : 12
    readonly property int fullscreenHeightBudget:
        Math.max(1, visualBottomY + chassisBottomInset + 3)
    readonly property int normalWidthBudget: Math.max(1, (screen ? screen.width : 2560) - 220)
    readonly property int heightBudget: Math.max(1, (screen ? screen.height : 1440) - respectedDockTop - 12 - minimumChassisTop)
    readonly property int fullWidthBudget: Math.max(1,
        (screen ? screen.width : 2560) - 2 - rcaFullscreenGutter)
    implicitWidth: sizeTick === 100 ? fullWidthBudget : normalSize.width
    readonly property int chassisSurfaceHeight: sizeTick === 100
        ? Math.min(Math.max(1, screen ? screen.height : 1440), fullscreenHeightBudget)
        : normalSize.height
    // The actual painted lower border sits on the adjacent 32px header-key
    // bottom, not the center. Reserve enough transparent surface for its
    // 85px visible design extent (plus three pixels above the old surface).
    readonly property int instrumentTopReservation: Math.max(0, Math.ceil(cpuPlusFluoroscope.paintedBottom-32-12-12+3))
    // Placement owns the chassis, not the transparent instrument headroom.
    readonly property int minimumChassisTop: Math.max(0, Math.ceil(instrumentTopReservation-rcaTopReservation))
    readonly property int defaultChassisTop: Math.max(-3, Math.ceil(instrumentTopReservation-rcaTopReservation))
    implicitHeight: Math.min(Math.max(1,screen?.height??1440),chassisSurfaceHeight+instrumentTopReservation)
    readonly property var managedSizeIds: ["compact", "standard", "large", "fullscreen"]
    readonly property var sizeTicks: [0, 33, 67, 100]
    // Stay inside the regular viewport through 99%. FULL retains its
    // longstanding discrete change of placement and bottom alignment.
    readonly property var sizeStops: resizeSteps.map((size, i) => ({
        tick: sizeTicks[i],
        label: i === 3 ? "FULL" : managedSizeIds[i].toUpperCase(),
        width: Math.min(size.width, normalWidthBudget),
        height: Math.min(size.height, heightBudget)
    }))
    readonly property var normalSize: ResizeCurve.sample(sizeTick, sizeStops) || sizeStops[1]
    function requestSizeTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !ResizeCurve.validTick(tick) || tick === sizeTick
                || (cpuChrome.managedManagementOpen && !cpuChrome.managedManagementOwnerActive))
            return false;
        sizeTick = tick;
        return true;
    }
    function requestWindowSize(level) {
        const index = managedSizeIds.indexOf(level);
        return index >= 0 && requestSizeTick(sizeTicks[index]);
    }
    function stepWindowSize(delta) {
        if (delta !== -1 && delta !== 1)
            return false;
        const next = delta > 0 ? sizeTicks.find(tick => tick > sizeTick)
            : sizeTicks.slice().reverse().find(tick => tick < sizeTick);
        return requestSizeTick(next);
    }

    property real rcaTopReservation: 0
    readonly property var rcaPatchPorts: cpuRcaBank.patchPorts
    MediaDeckExternalRcaBank {
        id: cpuRcaBank
        hostId: "cpu-plus"
        portRole: "out"
        outputScreen: cpuPlusWindow.screen
        exposed: cpuPlusWindow.menuOpen && background.visible && background.height >= height + 24
        wall: background.x + background.width
        // Keep this bank above the shared MIC / SPEAKER / audio-out rail.
        railTop: background.y + 26
        windowOrigin: Qt.point((cpuPlusWindow.screen?.width ?? 0) - cpuPlusWindow.margins.right - cpuPlusWindow.width,
            cpuPlusWindow.margins.top + cpuPlusWindow.rcaTopReservation)
        z: 3
    }

    // Host uplink endpoint; the Hi-Fi scope owns actual internet admission.
    readonly property var ethernetPatchPort: {
        const output = cpuPlusWindow.screen;
        const mouth = CordGeometry.mountedSocketFrame(cpuEthernetJack,cpuEthernetJack.contactCenter,
            (item,x,y) => CordGeometry.mountedPoint(item,cpuPlusWindow.contentItem,x,y));
        const point = mouth ? Qt.point(
            (output?.width ?? 0) - cpuPlusWindow.margins.right - cpuPlusWindow.width + mouth.point.x,
            cpuPlusWindow.margins.top + cpuPlusWindow.rcaTopReservation + mouth.point.y) : Qt.point(-1,-1);
        return {id:"cpu-plus:ethernet",connector:"ethernet",screen:output,point,angle:mouth?.angle ?? 0,
            visible:cpuEthernetJack.visible && !!output && point.x>=0 && point.y>=0
                && point.x<output.width && point.y<output.height};
    }
    MediaDeckEthernetSocket {
        id: cpuEthernetJack
        objectName: "cpuPlusEthernetObserverSocket"
        portScale: .8
        // Same right rail as RCA, a little below it, inside the existing gutter.
        x: cpuRcaBank.wall - width/2
        y: cpuRcaBank.y + cpuRcaBank.height + 9
        rotation: -90
        visible: cpuRcaBank.visible && y + height <= background.y + background.height
        z: 3
        Accessible.name: cpuPlusWindow.displayName + " Ethernet observer socket (physical patch only)"
    }

    readonly property rect audioPatchFace: menuOpen && screen
        ? Qt.rect(screen.width - margins.right - width + background.x,
                  margins.top + background.y, background.width, background.height)
        : Qt.rect(0, 0, 0, 0)

    ManagedTopLeftPlacement {
        id:placement
        widgetId:"cpu";geometryStore:cpuPlusWindow.geometryStore;outputScreen:cpuPlusWindow.screen;open:cpuPlusWindow.menuOpen
        movable:cpuPlusWindow.sizeTick!==100
        footprint:({width:cpuPlusWindow.implicitWidth,height:cpuPlusWindow.chassisSurfaceHeight})
        usableArea:cpuPlusWindow.screen?({x:0,y:cpuPlusWindow.minimumChassisTop,width:cpuPlusWindow.screen.width-cpuPlusWindow.rcaFullscreenGutter,height:Math.max(1,cpuPlusWindow.screen.height-(cpuPlusWindow.sizeTick===100?0:cpuPlusWindow.respectedDockTop)-cpuPlusWindow.minimumChassisTop)}):null
        useDockAnchor:cpuPlusWindow.sizeTick!==100;launcherOutput:cpuPlusWindow.launcherOutput;launcherFace:cpuPlusWindow.launcherFace
        defaultOrigin:Qt.point((cpuPlusWindow.screen?.width??2560)-cpuPlusWindow.chassisRightMargin-cpuPlusWindow.implicitWidth,cpuPlusWindow.defaultChassisTop)
        storedLevel:cpuPlusWindow.sizeTick===0?"compact":cpuPlusWindow.sizeTick===33?"expanded":cpuPlusWindow.sizeTick===67?"large":""
        restoreLevel:level=>{cpuPlusWindow.sizeTick=level==="compact"?0:level==="expanded"?33:67;return true;}
    }
    anchors {
        top: true
        right: true
    }

    // Keep the established CPU++ right-edge position. Growing the chassis
    // now expands it leftward into the available DP-5 workspace.
    margins {
        // Negative local margin is harmless within the real top dock
        // reservation; only clamp when the physical screen edge is reached.
        top: Math.max(-cpuPlusWindow.rcaTopReservation, placement.top-cpuPlusWindow.instrumentTopReservation)
        right: Math.max(0,(screen?.width??2560)-implicitWidth-placement.left)
    }

    color: "transparent"
    surfaceFormat.opaque: false
    focusable: !relationshipFocusModeActive || relationshipFocused
    visible: menuOpen
    // The transparent top extension must not intercept the dock outside the
    // instrument. Preserve the original surface input region below it.
    mask: Region {
        x:0; y:cpuPlusWindow.instrumentTopReservation
        width:cpuPlusWindow.menuOpen?cpuPlusWindow.width:0
        height:Math.max(0,cpuPlusWindow.height-y)
        Region {
            readonly property point origin:Qt.point(cpuPlusFluoroscope.x,cpuPlusFluoroscope.y)
            x:Math.floor(origin.x); y:Math.max(0,Math.floor(origin.y))
            width:cpuPlusWindow.menuOpen?Math.ceil(cpuPlusFluoroscope.width):0
            height:Math.max(0,Math.ceil(Math.min(cpuPlusWindow.instrumentTopReservation-origin.y,cpuPlusFluoroscope.height)))
            intersection:Intersection.Combine
        }
    }

    // ============================================================
    // OUTER CHASSIS GLOW
    // Structural glow remains orange at every interaction state.
    // ============================================================

    WindowPanelFrame {
        id: background

        anchors.fill: parent
        anchors.margins: 12
        // Fullscreen frame ends at screen.height-visualBottomGap.
        // Preserve the existing physical frame top by paying for overflow in
        // the transparent surface margin, not the chassis.
        anchors.topMargin: 12 + cpuPlusWindow.instrumentTopReservation
        anchors.bottomMargin: cpuPlusWindow.chassisBottomInset

        fillVisible: false
        borderVisible: false

        glowColor: Colors.orange
        closeGlowSpread: 6
        closeGlowOpacity: relationshipFocusModeActive
                          ? (relationshipFocused ? 0.68 : 0.12) : 0.38
        wideGlowSpread: 12
        wideGlowOpacity: relationshipFocusModeActive
                         ? (relationshipFocused ? 0.22 : 0.03) : 0.12

        z: -20
    }

    // ============================================================
    // TOP MODE SELECTOR
    // ============================================================

    Rectangle {
        id: modeRail

        // Restore canonical divider-to-body gap; the actual instrument has
        // its own horizontal seat, not an old empty vertical rail reservation.
        height: modeButtonRow.y + modeButtonRow.height + 8

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top

        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: 12 + cpuPlusWindow.instrumentTopReservation

        // Swapped with the CPU++ native control panel.
        color: Colors.dark

        border.width: 1
        border.color: Colors.orange

        RectangularShadow {
            anchors.fill: parent

            spread: 4
            z: -1

            opacity: 0.22
            color: Colors.orange
        }

        // U8a // Hide the temporary GLOW TEST selector. Keep its exact
        // source for later diagnostics, together with the live env sampler,
        // modeGlowExperiment state and independent ModeButton effects.
        /*
        // Temporary test controls; do not replace the normal Main Mode rail.
        // Selecting B requires a close and reopen to exercise the detach.
        Row {
            id: sampledGlowTestControls
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 12
            anchors.topMargin: 6
            spacing: 5
            z: 5

            GohuText {
                anchors.verticalCenter: parent.verticalCenter
                text: "GLOW TEST //"
                font.pixelSize: 10
                color: Colors.cyan
            }

            Repeater {
                model: [
                    { value: 0, label: "BASE" },
                    { value: 1, label: "A / OFF" },
                    { value: 2, label: "B / REATTACH" },
                    { value: 3, label: "C / ICON" },
                    { value: 4, label: "D / LABEL" },
                    { value: 5, label: "E / FIXED" }
                ]

                Rectangle {
                    required property var modelData
                    width: Math.max(64, sampledGlowTestLabel.implicitWidth + 14)
                    height: 20
                    color: cpuPlusWindow.modeGlowExperiment === modelData.value
                           ? Colors.yellow : Colors.black
                    border.width: 1
                    border.color: cpuPlusWindow.modeGlowExperiment === modelData.value
                                  ? Colors.magenta : Colors.cyan

                    GohuText {
                        id: sampledGlowTestLabel
                        anchors.centerIn: parent
                        text: modelData.label
                        font.pixelSize: 10
                        color: cpuPlusWindow.modeGlowExperiment === modelData.value
                               ? Colors.black : Colors.cyan
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: cpuPlusWindow.modeGlowExperiment = modelData.value
                    }
                }
            }
        }

        */

        // Keep the existing mode rail and all monitor surfaces in place.
        WindowPanelFrame {
            id: cpuChrome
            objectName: "cpuChrome"
            x: 0
            y: -8
            width: modeRail.width
            height: cpuPlusWindow.height - 4 - cpuPlusWindow.instrumentTopReservation - cpuPlusWindow.chassisBottomInset
            z: 20
            fillVisible: false
            borderVisible: false
            glowVisible: false
            managed: true
            widgetName: cpuPlusWindow.displayName
            widgetHeading: cpuPlusWindow.displayName + " // " + cpuPlusWindow.currentModeDisplayName
            managedHeadingColor: Colors.magenta
            managedWashSafePerimeter: true
            // Keep the frame origin for menus. Apply the standard 12 px
            // header inset relative to the orange rail, not this offset frame.
            managedHeaderTop: 12 - y
            // The painted instrument ends above this line, so restore the
            // unchanged full-width canonical divider.
            managedDividerColor: Colors.cyan
            managedCloseAccessibleName: "Close " + cpuPlusWindow.displayName + " window"
            managedCloseBlackBacking: true
            soulExplanation: "Observe resources, inspect processes and use explicit owner-controlled actuators. Header refresh reads observations."
            prismExplanation: "Orange identifies the APOLLO CONSOLE chassis. Fluoroscope follows the selected subject and existing observations; an empty trace means no measured history."
            currentSize: cpuPlusWindow.managedSizeIds[cpuPlusWindow.resizeLevel]
            sizeOptions: cpuPlusWindow.managedSizeIds.map(level => ({ id: level, label: level.toUpperCase() }))
            tesseractResizeParent: true
            tesseractResizeProgress: cpuPlusWindow.sizeTick
            tesseractResizeStops: cpuPlusWindow.sizeStops
            onManagedResizeProgressRequested: tick => cpuPlusWindow.requestSizeTick(tick)
            onManagedSizeRequested: level => cpuPlusWindow.requestWindowSize(level)
            geometryReady:placement.ready
            positionSupported:placement.movable
            geometryOutputName:cpuPlusWindow.screen?cpuPlusWindow.screen.name:""
            geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
            managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"cpuPositionDrag"
            managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
            positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
            lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
            onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
            onManagedPositionResetRequested:placement.reset()
            onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
            persistenceSupported:!!cpuPlusWindow.geometryStore;persistenceAvailable:placement.saveAvailable
            persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
            onManagedGeometrySaveRequested:replace=>placement.save(replace)
            onManagedCloseRequested: cpuPlusWindow.close()
            // The orange instrument cuff is the same owner-controlled
            // refresh path. Retain availability and the signal contract;
            // the duplicate header Reload key is no longer mounted visibly.
            reloadSupported: false
            reloadAvailable: headerReadback.available
            managedReloadAccessibleName: "Refresh " + cpuPlusWindow.displayName + " observations"
            onManagedReloadRequested: cpuPlusWindow.refreshCpuMenu()
            managedHeaderExtrasItem: cpuHeaderExtras
        }

        // Header extras reserves one actual instrument width in its normal
        // 34px control row. The unchanged F37+T7A lower visible border aligns
        // with the adjacent key bottoms; the upper band protrudes intentionally.
        Item {
            id: cpuHeaderExtras
            objectName: "cpuHeaderFluoroscopeSeat"
            parent: cpuChrome.managedHeaderExtrasHost
            anchors.top: parent ? parent.top : undefined
            implicitWidth: Math.min(186, Math.max(64, cpuChrome.width - 190))
            width: implicitWidth
            height: parent ? parent.height : 34
            visible: !!parent
        }

        Fluoroscope {
            id: cpuPlusFluoroscope
            objectName: "cpuPlusFluoroscope"
            // Attach to the whole local surface: both real cuffs now extend
            // above the rail parent, which must not clip their pointer path.
            parent: cpuPlusWindow.contentItem
            readonly property Item alignmentButton: cpuHeaderExtras.parent?.parent?.children.find(c=>c.objectName==="managedHeaderClose")??null
            readonly property point seatOrigin: {
                const slot=cpuHeaderExtras.parent;
                if(!slot)return Qt.point(0,0);
                const placementRevision=slot.x+slot.y+(slot.parent?.x??0)+(slot.parent?.y??0)
                    +cpuChrome.x+cpuChrome.y+modeRail.x+modeRail.y+modeRail.width;
                return cpuHeaderExtras.mapToItem(cpuPlusWindow.contentItem,0,0);
            }
            readonly property real headerButtonBottom: {
                const seat=seatOrigin;
                const key=alignmentButton;
                if(!key)return seat.y+32;
                const revision=key.x+key.y+key.height;
                return key.mapToItem(cpuPlusWindow.contentItem,0,key.height).y;
            }
            x:seatOrigin.x
            y:headerButtonBottom-paintedBottom
            width: cpuHeaderExtras.width
            height: width*100/186
            visible: cpuHeaderExtras.visible
            enabled: !cpuChrome.managedContextualMenuOpen
            // When a managed contextual popup opens, the ornament and cuffs
            // yield entirely to that existing owner, just as ordinary keys do.
            z: cpuChrome.managedContextualMenuOpen ? -1 : 21
            powered: cpuPlusWindow.menuOpen
            semanticColor: cpuPlusWindow.cpuFluoroscopeSemanticColor
            signalColor: cpuPlusWindow.cpuFluoroscopeSignalColor
            calibrationText: cpuPlusWindow.cpuFluoroscopeFrame.axis
            diagnosticsOpen: !!cpuPlusWindow.activeMemoryPane && cpuPlusWindow.activeMemoryPane.scanDiagnosticsOpen
            diagnosticState: cpuPlusWindow.cpuFluoroscopeObservation.state
            evidenceAvailable: cpuPlusWindow.cpuFluoroscopeObservation.evidence
            telemetryLabel: cpuPlusWindow.cpuFluoroscopeObservation.label
            telemetryValue: cpuPlusWindow.cpuFluoroscopeObservation.value
            signalPoints: cpuPlusWindow.cpuFluoroscopePoints
            signalIdentity: cpuPlusWindow.selectedModeIndex + ":" + cpuPlusWindow.cpuFluoroscopeObservation.label + ":" + cpuPlusWindow.cpuFluoroscopeObservation.metric + ":" + String((cpuPlusWindow.selectedMonitorEntry() || {}).id || "")
            diagnosticEnabled: cpuPlusWindow.menuOpen && !!cpuPlusWindow.activeMemoryPane
            refreshEnabled: cpuChrome.reloadAvailable
            refreshLifecycle: headerReadback.lifecycle
            onDiagnosticRequested: if(cpuPlusWindow.activeMemoryPane)
                cpuPlusWindow.activeMemoryPane.scanDiagnosticsOpen = !cpuPlusWindow.activeMemoryPane.scanDiagnosticsOpen
            onRefreshRequested: cpuPlusWindow.refreshCpuMenu()
        }

        Row {
            id: modeButtonRow
            objectName: "cpuPlusModeButtons"

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top

            anchors.leftMargin: 8
            // The visible instrument no longer intersects the divider/body
            // gap, so the seven ordinary navigation buttons use full width.
            anchors.rightMargin: 8
            anchors.topMargin: cpuChrome.y + cpuChrome.managedBodyTop

            height: 58
            spacing: 8

            Repeater {
                model: cpuPlusWindow.modes

                ModeButton {
                    id: modeButton

                    required property int index
                    required property var modelData

                    selected: index === cpuPlusWindow.selectedModeIndex
                    objectName: modelData.kind === "system" ? "cpuPlusSystemModeButton"
                              : modelData.kind === "contact" ? "cpuPlusIdManagementModeButton" : ""
                    bordered: true
                    customArtwork: true
                    settingsArtwork: modelData.name === "SETTINGS"
                    persistentArtworkRim: !settingsArtwork
                    settingsIdleRimGlow: settingsArtwork

                    // Each inactive sampler loses its source reference;
                    // merely setting its opacity to zero is insufficient.
                    // B retains the original close/reopen detach experiment.
                    readonly property bool sampledTextActive:
                        cpuPlusWindow.modeGlowExperiment !== 1
                        && (cpuPlusWindow.modeGlowExperiment !== 2
                            || cpuPlusWindow.menuOpen)
                    readonly property bool sampledPrimaryActive:
                        sampledTextActive
                        && cpuPlusWindow.modeGlowExperiment !== 4
                    readonly property bool sampledCaptionActive:
                        sampledTextActive
                        && cpuPlusWindow.modeGlowExperiment !== 3
                    customPrimaryGlowSource:
                        sampledPrimaryActive
                        ? (modelData.kind === "system" ? systemModeArtwork : textModeIcon)
                        : null
                    customLabelGlowSource:
                        sampledCaptionActive ? modeCaption : null
                    // Keep each sampled shadow in its own source's local
                    // coordinate space. The shared TextHashGlow now follows
                    // direct sibling x/y reactively, like AppControl KILL.
                    // These are the slot wrappers, never the source itself.
                    primaryGlowHost: modeIconSlot
                    labelGlowHost: modeCaptionSlot
                    primaryGlowEnabled:
                        sampledPrimaryActive && modelData.kind !== "thermal" && modelData.kind !== "contact" && modelData.name !== "SETTINGS"
                    labelGlowEnabled: sampledCaptionActive
                    readonly property bool isSelected: selected
                    readonly property bool isHovered: hovered
                    readonly property bool isPressed: pressed
                    readonly property color contentColor: primaryColor
                    labelGlowColor: isSelected || isHovered ? primaryGlowColor : Colors.white

                    width:
                        (
                            modeButtonRow.width
                            - modeButtonRow.spacing
                              * (cpuPlusWindow.modes.length - 1)
                        )
                        / cpuPlusWindow.modes.length

                    height: parent.height

                    // E tests whether scaling the button around a live
                    // sampled text effect causes texture/geometry scattering.
                    // It keeps BOTH icon + caption glows enabled.
                    scale:
                        cpuPlusWindow.modeGlowExperiment === 5
                        ? 1.0
                        : isPressed
                        ? 0.99
                        : isHovered
                        ? 1.025
                        : isSelected
                        ? 1.01
                        : 1.0

                    // The close halo and front wash extend beyond the face.
                    clip: false

                    Behavior on scale {
                        NumberAnimation {
                            duration: 90
                            easing.type: Easing.OutQuad
                        }
                    }

                    onTriggered: {
                        if (index === 0) {
                            cpuPlusWindow.favoritesFaceClickPulse = true;
                            favoritesFaceClickPulseTimer.restart();
                        }
                        cpuPlusWindow.selectMode(index);
                    }

                    Column {
                        width: parent.width
                        anchors.centerIn: parent
                        clip: false

                        spacing: 1

                        Item {
                            id: modeIconSlot
                            width: parent.width
                            height: 29
                            clip: false

                            Loader {
                                id: thermalModeIcon

                                anchors.centerIn: parent

                                visible: modelData.kind === "thermal"
                                sourceComponent:
                                    visible
                                    ? thermalIconComponent
                                    : undefined

                                onLoaded: {
                                    item.iconScale = 0.82;
                                    item.iconColor = Qt.binding(function() {
                                        return modeButton.contentColor;
                                    });
                                    item.pressed = Qt.binding(function() {
                                        return modeButton.isPressed;
                                    });
                                    item.glowOpacity = 0.46;
                                }
                            }

                            Loader {
                                anchors.centerIn: parent
                                width: Math.min(parent.width-4,parent.height)
                                height: width
                                active: modelData.name === "SETTINGS"
                                sourceComponent: SettingsControlArtwork {
                                    idleCyan: true
                                    activeInk: modeButton.isSelected
                                    hoverInk: modeButton.isHovered
                                    pressedInk: modeButton.isPressed
                                    hoverContrast: true
                                }
                            }
                            Loader {
                                id: systemModeArtwork
                                anchors.centerIn: parent
                                width: Math.max(0, Math.min(parent.width - 4, parent.height))
                                height: width
                                active: modelData.kind === "system"
                                sourceComponent: ApolloConsoleArtwork {
                                    idleCyan: true
                                    buttonFaceInk: cpuPlusWindow.menuOpen && (modeButton.isSelected || modeButton.isHovered || modeButton.isPressed)
                                        ? modeButton.primaryColor : "transparent"
                                }
                            }
                            // Same bounded outlined star + medium waves used
                            // by the Notification Hub's no-avatar Social contact.
                            Loader {
                                anchors.centerIn: parent
                                active: modelData.kind === "contact"
                                sourceComponent: NetworkSatelliteIcon {
                                    objectName: "cpuPlusIdContactArtwork"
                                    anchors.centerIn: parent
                                    width: implicitWidth
                                    height: implicitHeight
                                    fitBoxWidth: Math.max(0, modeIconSlot.width - 4)
                                    fitBoxHeight: modeIconSlot.height
                                    stateName: "medium"
                                    coreGlyph: "✦"
                                    coreOutlineStar: true
                                    idleWaveInk: Colors.cyan
                                    glyphSize: 9
                                    coreGlyphSize: 18
                                    markSpacing: 1
                                    slotSize: 26
                                    overrideInk: modeButton.isHovered || modeButton.isSelected || modeButton.isPressed
                                    foregroundOverride: modeButton.contentColor
                                }
                            }
                            GohuText {
                                id: textModeIcon

                                anchors.centerIn: parent
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter

                                visible: modelData.kind === "text" && modelData.name !== "SETTINGS"
                                opacity: 1.0

                                text:
                                    modelData.name === "FAVORITES"
                                    ? (
                                          modeButton.isHovered
                                          || modeButton.isPressed
                                          || cpuPlusWindow.favoritesFaceClickPulse
                                          ? "(˶ˆᗜˆ˵)"
                                          : cpuPlusWindow.favoritesFaceBlinking
                                          ? "(˵-ᴗ-˵)"
                                          : "(˵✧ᴗ✧˵)"
                                      )
                                    : modelData.name === "PROCESS"
                                    ? (
                                          modeButton.isPressed
                                          ? "(=ᗜ=)デ╾━ ๋࣭⭑"
                                          : modeButton.isHovered
                                            || modeButton.isSelected
                                          ? "ദ്ദി(-_•)︻デ═一"
                                          : "(-_•)︻デ═一"
                                      )
                                    : modelData.symbol

                                font.pixelSize:
                                    modelData.name === "PROCESS"
                                    ? 15
                                    : modelData.name === "FAVORITES"
                                    ? 17
                                    : 18
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 10

                                color: modeButton.contentColor
                            }

                            // AppControl's icon carries the strong state glow.
                            // The sampled source is disconnected during reload.
                            
                        }

                        // Secondary captions stay quieter than the icon but
                        // use its semantic ink when hovered, selected or pressed.
                        // Column lays out a semantic caption slot, not its
                        // source-attached glow as an independent child.
                        Item {
                            id: modeCaptionSlot
                            width: Math.min(Math.max(0,modeButton.width-4),modeCaption.implicitWidth)
                            height: modeCaption.implicitHeight
                            anchors.horizontalCenter: parent.horizontalCenter
                            clip: false

                            QuietText {
                                id: modeCaption
                                anchors.centerIn: parent
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 8

                                text: modelData.displayName || modelData.name
                                font.pixelSize: 10
                                color: modeButton.isPressed || modeButton.isSelected || modeButton.isHovered
                                       ? modeButton.primaryColor : Colors.white
                                quietOpacity:
                                    modeButton.isPressed ? 0.42
                                    : modeButton.isHovered || modeButton.isSelected
                                    ? 0.48 : 0.34
                            }

                            
                        }
                    }

                    

                    // MODE halo recipe: close orange perimeter behind the
                    // face, wide wash IN FRONT, matching AppControl.
                    

                    
                }
            }
        }
    }

    // ============================================================
    // TWO-BODY MONITOR ADAPTER + SHARED REFRESH PACEMAKER
    // ============================================================

    ThermalController {
        id: thermalController

        telemetry: cpuPlusWindow.systemTelemetry
        fanControl: cpuPlusWindow.fanControl
    }

    CpuPlusMonitorHost {
        id: monitorHost

        appControlWindow: cpuPlusWindow.appControlWindow
        cpuPlusWindow: cpuPlusWindow
        thermalController: thermalController
    }

    // The session SystemTelemetry owns the one shared periodic clock.
    // This view still requests immediate samples for explicit navigation.

    // ============================================================
    // SHARED APPCONTROL INSTRUMENT BAY
    // ============================================================

    Rectangle {
        id: sharedInstrumentPane

        width: 390

        anchors.left: parent.left
        anchors.top: modeRail.bottom
        anchors.bottom: parent.bottom

        anchors.leftMargin: 12
        anchors.bottomMargin: cpuPlusWindow.chassisBottomInset

        color: Qt.rgba(
            Colors.black.r,
            Colors.black.g,
            Colors.black.b,
            0.95
        )

        border.width: 1
        border.color: Colors.orange

        RectangularShadow {
            anchors.fill: parent

            spread: 4
            z: -1

            opacity: 0.18
            color: Colors.orange
        }

        GohuText {
            id: sharedInstrumentHeader

            anchors.left: parent.left
            anchors.top: parent.top

            anchors.leftMargin: 16
            anchors.topMargin: 16

            text:
                cpuPlusWindow.selectedModeIndex === 2
                ? "THERMAL MONITOR"
                : cpuPlusWindow.selectedModeIndex === 3
                ? "SYSTEM MONITOR"
                : cpuPlusWindow.selectedModeIndex === 6
                ? (cpuPlusWindow.settingsInputPreviewSelected
                   ? cpuPlusWindow.settingsInputPreviewTitle + " // OVERVIEW"
                   : cpuPlusWindow.settingsSubMode === "TIME"
                     ? "TIME // BASIC CONTROLS"
                   : cpuPlusWindow.settingsSubMode === "CONNECTIONS"
                     ? "CONNECTIONS // OVERVIEW"
                     : "SHARED CONTEXT // "
                       + String(PlaceRegistry.contextKind || "UNKNOWN"))
                : cpuPlusWindow.selectedModeIndex === 4
                ? "FAVORITES++ // SOURCES"
                : cpuPlusWindow.selectedModeIndex === 5
                ? (cpuPlusWindow.idManagementSection === "IDS"
                   ? "ID MANAGEMENT // OVERVIEW"
                   : "SOCIAL MANAGEMENT // OVERVIEW")
                : "SHARED INSTRUMENT"

            font.pixelSize: 13
            color: Colors.magenta
        }

        Rectangle {
            id: sharedHeaderLine

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedInstrumentHeader.bottom

            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 6

            height: 2

            color:
                cpuPlusWindow.selectedModeIndex === 2
                ? Colors.orange
                : Colors.cyan

            RectangularShadow {
                anchors.fill: parent
                spread: 3
                z: -1
                opacity: 0.38
                color: parent.color
            }
        }

        Item {
            id: selectedMonitorIdentity

            readonly property var entry:
                cpuPlusWindow.selectedMonitorEntry()

            readonly property bool showingThermal:
                !!entry && !!entry._thermalRecord

            readonly property bool showingSystem:
                !!entry && !!entry._systemRecord

            readonly property bool showingTemperature:
                showingThermal
                && entry.sensorKind !== "fan"

            visible:
                (cpuPlusWindow.selectedModeIndex === 2
                 || cpuPlusWindow.selectedModeIndex === 3)
                && entry !== null

            height: visible ? (showingSystem ? 74 : 122) : 0

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedHeaderLine.bottom

            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 8

            Row {
                id: selectedMonitorIdentityTop

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top

                height: 54
                spacing: 12

                Item {
                    id: selectedMonitorIdentityIconBox

                    width: 54
                    height: 54

                    Loader {
                        id: selectedMonitorThermalIcon

                        anchors.centerIn: parent

                        active:
                            selectedMonitorIdentity.showingTemperature

                        visible: active

                        sourceComponent:
                            active ? thermalIconComponent : undefined

                        onLoaded: {
                            item.iconScale = 1.08;
                            item.iconColor = Qt.binding(function() {
                                return cpuPlusWindow.monitorEntryAccent(
                                    selectedMonitorIdentity.entry
                                );
                            });
                            item.glowOpacity = 0.50;
                        }
                    }

                    GohuText {
                        anchors.centerIn: parent
                        width: parent.width

                        visible:
                            !selectedMonitorIdentity.showingTemperature

                        horizontalAlignment: Text.AlignHCenter

                        text:
                            cpuPlusWindow.monitorEntryIcon(
                                selectedMonitorIdentity.entry
                            )

                        font.pixelSize:
                            selectedMonitorIdentity.showingSystem
                            ? (
                                  String(
                                      selectedMonitorIdentity.entry
                                      && selectedMonitorIdentity.entry.category
                                      || ""
                                  ).toUpperCase() === "NETWORK"
                                  ? 26 : 31
                              )
                            : 23

                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 10

                        color:
                            cpuPlusWindow.monitorEntryAccent(
                                selectedMonitorIdentity.entry
                            )

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 8
                            samples: 7
                            opacity: 0.58
                            color:
                                cpuPlusWindow.monitorEntryAccent(
                                    selectedMonitorIdentity.entry
                                )
                            transparentBorder: true
                        }
                    }
                }

                Column {
                    width:
                        Math.max(
                            0,
                            parent.width
                            - selectedMonitorIdentityIconBox.width
                            - parent.spacing
                            - (systemSoulCrevice.visible ? systemSoulCrevice.width + parent.spacing : 0)
                        )

                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    GohuText {
                        width: parent.width

                        text:
                            cpuPlusWindow.monitorEntryTitle(
                                selectedMonitorIdentity.entry
                            )

                        font.pixelSize: 15
                        color:
                            cpuPlusWindow.monitorEntryAccent(
                                selectedMonitorIdentity.entry
                            )

                        elide: Text.ElideRight

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 7
                            samples: 7
                            opacity: 0.48
                            color:
                                cpuPlusWindow.monitorEntryAccent(
                                    selectedMonitorIdentity.entry
                                )
                            transparentBorder: true
                        }
                    }

                    SystemSlashText {
                        width: parent.width
                        useSlashInk:false
                        useDataInk:true
                        halo:false

                        plainValue:
                            cpuPlusWindow.monitorIdentityMetric(
                                selectedMonitorIdentity.entry
                            )

                        font.pixelSize: 10
                        color: cpuPlusWindow.monitorEntryAccent(selectedMonitorIdentity.entry)
                        opacity: 0.92
                        elide: Text.ElideRight
                    }
                }
            }

            GohuText {
                id: selectedMonitorIdentityRole

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.rightMargin: systemSoulCrevice.visible ? systemSoulCrevice.width + 4 : 0
                anchors.top: selectedMonitorIdentityTop.bottom
                anchors.topMargin: 5

                text:
                    cpuPlusWindow.monitorIdentityRole(
                        selectedMonitorIdentity.entry
                    )

                font.pixelSize: 9
                color: Colors.white
                opacity: 0.50
                elide: Text.ElideRight
            }

            GohuText {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: selectedMonitorIdentityRole.bottom
                anchors.topMargin: 3

                text:
                    cpuPlusWindow.monitorIdentityPurpose(
                        selectedMonitorIdentity.entry
                    )

                visible: text.length > 0

                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight

                font.pixelSize: 9
                color: Colors.white
                opacity: 0.42
                lineHeightMode: Text.ProportionalHeight
                lineHeight: 1.10
            }

            GohuText {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                visible: !selectedMonitorIdentity.showingSystem

                text:
                    cpuPlusWindow.monitorIdentityDetail(
                        selectedMonitorIdentity.entry
                    )

                font.pixelSize: 8
                color:
                    selectedMonitorIdentity.showingThermal
                    ? Colors.orange
                    : Colors.cyan

                opacity: 0.68
                elide: Text.ElideMiddle
            }
        }

        // SETTINGS → CONNECTIONS now uses the previously empty upper-left
        // identity region. The line and SHARED // STATUS section stay below.
        // Thermal/System continue to use selectedMonitorIdentity unchanged.
        CpuPlusUniversalSignInHeaderPane {
            id: universalSignInUpperPane
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "CONNECTIONS"
            // Closing the menu or changing modes revokes the read-only
            // Identity Center status view and any in-flight response.
            panelActive: cpuPlusWindow.menuOpen
                         && cpuPlusWindow.selectedModeIndex === 6
                         && cpuPlusWindow.settingsSubMode === "CONNECTIONS"
            height: visible ? implicitHeight : 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedHeaderLine.bottom
            anchors.topMargin: visible ? 6 : 0
            onIdManagementRequested: {
                if (cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
                        && cpuPlusWindow.settingsSubMode === "CONNECTIONS") {
                    cpuPlusWindow.selectMode(5);
                    cpuPlusWindow.selectLocalManagementSection("IDS");
                }
            }
        }

        Item {
            id: sharedStateHeader

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: universalSignInUpperPane.visible
                         ? universalSignInUpperPane.bottom
                         : selectedMonitorIdentity.bottom

            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 8

            visible: cpuPlusWindow.selectedModeIndex !== 3
            height: visible ? 30 : 0

            GohuText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 8

                text:
                    cpuPlusWindow.selectedModeIndex === 2
                    ? "THERMAL STATE"
                    : cpuPlusWindow.selectedModeIndex === 3
                    ? "SYSTEM STATE"
                    : cpuPlusWindow.selectedModeIndex === 6
                    ? (cpuPlusWindow.settingsInputPreviewSelected
                       ? cpuPlusWindow.settingsInputPreviewTitle + " // STATUS"
                       : cpuPlusWindow.settingsSubMode === "TIME"
                         ? "CLOCK // CONTROL"
                       : cpuPlusWindow.settingsSubMode === "CONNECTIONS"
                         ? "SHARED // STATUS" : "LOCATION // EXPLORE")
                    : cpuPlusWindow.selectedModeIndex === 4
                    ? "FAVORITES // SAVED STATE"
                    : cpuPlusWindow.selectedModeIndex === 5
                    ? "IDENTITY // LOCAL STATUS" : "INSTRUMENT STATE"

                font.pixelSize: 13
                color:
                    cpuPlusWindow.selectedModeIndex === 2
                    ? Colors.orange
                    : Colors.cyan

                layer.enabled: true
                layer.effect: DropShadow {
                    radius: 10
                    samples: 9
                    opacity: 0.84
                    color:
                        cpuPlusWindow.selectedModeIndex === 2
                        ? Colors.orange
                        : Colors.cyan
                    transparentBorder: true
                }
            }

            // U9b // Shared-context name and coordinates occupy the
            // previously unused right portion of the LOCATION section bar.
            QuietText {
                visible: cpuPlusWindow.selectedModeIndex === 6
                         && cpuPlusWindow.settingsSubMode === "LOCATION"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: 10
                width: Math.max(0,parent.width-170)
                font.pixelSize: 9
                elide: Text.ElideRight
                text: PlaceRegistry.effectivePlace
                      ? String(PlaceRegistry.effectivePlace.label || "")
                        +" // "+Number(PlaceRegistry.effectivePlace.latitude).toFixed(3)
                        +"°, "+Number(PlaceRegistry.effectivePlace.longitude).toFixed(3)+"°"
                      : "NO HOME CONFIGURED"
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom

                height: 1
                color:
                    cpuPlusWindow.selectedModeIndex === 2
                    ? Colors.orange
                    : Colors.cyan

                RectangularShadow {
                    anchors.fill: parent
                    spread: 2
                    z: -1
                    opacity: 0.30
                    color: parent.color
                }
            }
        }

        Flickable {
            id: sharedInstrumentScroll

            // SETTINGS/TIME owns this left slot with the shared Clock basic
            // control pane, not the inert instrument placeholder.
            visible: !(cpuPlusWindow.selectedModeIndex === 6
                       && (cpuPlusWindow.settingsSubMode === "TIME"
                           || cpuPlusWindow.settingsSubMode === "CONNECTIONS"
                           || cpuPlusWindow.settingsSubMode === "LOCATION"))
                     && cpuPlusWindow.selectedModeIndex !== 5
                     && cpuPlusWindow.selectedModeIndex !== 4
                     && !(cpuPlusWindow.selectedModeIndex === 6
                          && cpuPlusWindow.settingsInputPreviewSelected)
                     && cpuPlusWindow.selectedModeIndex !== 3
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom

            anchors.leftMargin: 8
            anchors.rightMargin: 14 // 10px track plus equal 2px clearance
            anchors.topMargin: 10
            anchors.bottomMargin: 8

            clip: true
            contentWidth: width
            contentHeight:
                cpuPlusWindow.selectedModeIndex === 2
                ? Math.max(
                      height,
                      thermalMonitorBody.implicitHeight
                  )
                : height

            Item {
                width: sharedInstrumentScroll.width
                height: sharedInstrumentScroll.contentHeight

                ThermalMonitorView {
                    id: thermalMonitorBody

                    width: parent.width
                    controller: monitorHost
                    thermalController: thermalController
                }

                GohuText {
                    anchors.centerIn: parent

                    visible:
                        cpuPlusWindow.selectedModeIndex !== 2
                        && cpuPlusWindow.selectedModeIndex !== 3

                    text:
                        cpuPlusWindow.selectedModeIndex === 0
                        ? "OVERVIEW BAY"
                        : cpuPlusWindow.selectedModeIndex === 1
                        ? "PROCESS BAY"
                        : "LOCATION // SETTINGS"

                    font.pixelSize: 14
                    color: Colors.magenta
                    opacity: 0.62
                }
            }
        }
        NeonScrollBar {
            flickable: sharedInstrumentScroll
            gutterContent: thermalMonitorBody
            gutterHost: sharedInstrumentPane
            visible: sharedInstrumentScroll.visible && scrollable
        }

        // SYSTEM uses a fixed upper instrument with an independently
        // scrolling contributor viewport. Other modes retain their old host.
        Item {
            id: systemSoulCrevice
            objectName: "cpuPlusSystemSoulCrevice"
            visible: selectedMonitorIdentity.visible && selectedMonitorIdentity.showingSystem
            anchors.right: selectedMonitorIdentity.right
            width: 26
            height: width
            // Match the last visible System caption, not the taller title row.
            y: Math.max(selectedMonitorIdentity.y, Math.min(systemMonitorBody.y - height,
                selectedMonitorIdentity.y + selectedMonitorIdentityRole.y
                + (selectedMonitorIdentityRole.height - height) / 2))
            z: 2
        }

        SystemMonitorView {
            id: systemMonitorBody
            pinnedInstrument: true
            detailSubscriptionControl: true
            detailSubscribed: cpuPlusWindow.systemDetailSubscribed
            detailSettled: cpuPlusWindow.systemDetailSettled
            onDetailSubscriptionRequested: cpuPlusWindow.toggleSystemDetail()
            threadInspectionEnabled: cpuPlusWindow.cpuThreadInspectionAvailable
            inspectedThreadTarget: cpuPlusWindow.cpuThreadTarget
            onThreadInspectRequested: entry => cpuPlusWindow.inspectCpuThreadContributor(entry)

            soulButtonMount: systemSoulCrevice
            soulOverlayHost: sharedInstrumentPane
            psuTelemetry: cpuPlusWindow.systemTelemetry
            psuActive: cpuPlusWindow.menuOpen
            controller: monitorHost
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: selectedMonitorIdentity.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 5
            anchors.bottomMargin: 8
        }

        // SETTINGS // LOCATION uses all three existing CPU++ bays.
        // The wide left side is for search and transient Explore controls.
        CpuPlusSettingsLocationOverviewPane {
            id: settingsLocationOverviewPane
            registry: PlaceRegistry
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "LOCATION"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 11
            anchors.rightMargin: 11
            anchors.topMargin: 8
            anchors.bottomMargin: 9
        }

        CpuPlusTabletSettingsPane {
            area: "output";owner:tabletMappingSettings
            padAvailable:!!cpuPlusWindow.tabletPadOwner
            visible:!cpuPlusWindow.tabletPadMode&&cpuPlusWindow.menuOpen&&cpuPlusWindow.selectedModeIndex===6&&cpuPlusWindow.settingsSubMode==="TABLET"
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.top:sharedStateHeader.bottom;anchors.margins:10
            onCalibrationRequested:tabletCalibrationWindow.open()
            onPadRequested:cpuPlusWindow.tabletPadMode=true
        }

        CpuPlusTabletPadPane {
            area:"controls";owner:cpuPlusWindow.tabletPadOwner
            visible:!!owner&&cpuPlusWindow.tabletPadMode&&cpuPlusWindow.menuOpen&&cpuPlusWindow.selectedModeIndex===6&&cpuPlusWindow.settingsSubMode==="TABLET"
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.top:sharedStateHeader.bottom;anchors.margins:10
            onBackRequested:cpuPlusWindow.tabletPadMode=false
        }

        // Mouse scroll factor lives in the left/overview bay. No scrollbar
        // host or unrelated Settings mode changes are introduced here.
        CpuPlusSettingsSoundPane {
            area: "overview"
            owner: cpuPlusWindow.soundEndpointState
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "AUDIO"
            panelVisible: cpuPlusWindow.menuOpen && visible
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.margins: 10
            anchors.topMargin: 9
        }

        CpuPlusSettingsMouseScrollPane {
            id: settingsMouseScrollFactorPane
            buttonControlsOpen: settingsMouseScrollDevicePane.buttonControlsOpen
            panelVisible: cpuPlusWindow.menuOpen && visible
            cursorControlsOpen: settingsMouseScrollDevicePane.cursorControlsOpen
            area: "factor"
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "MOUSE"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 13
            anchors.rightMargin: 13
            anchors.topMargin: 9
            anchors.bottomMargin: 9
        }

        CpuPlusSettingsKeyboardPane {
            id: settingsKeyboardControlsPane
            area: "controls"
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "KEYBOARD"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 13
            anchors.rightMargin: 13
            anchors.topMargin: 9
            anchors.bottomMargin: 9
        }

        CpuPlusSettingsConnectionsOverviewPane {
            id: settingsConnectionsOverview
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "CONNECTIONS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 11
            anchors.rightMargin: 11
            anchors.topMargin: 8
            anchors.bottomMargin: 9
        }

        CpuPlusSettingsScreensPane {
            area: "overview"
            displaySettings: cpuPlusWindow.shellDisplaySettings
            swayDisplayControl: cpuPlusWindow.swayDisplayControl
            subjectName: cpuPlusWindow.screenSettingsSubject
            visible: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "SCREENS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 9
            anchors.bottomMargin: 10
        }

        // One reused Clock pane, not a second calibration or timezone owner.
        // Keep it entirely inside the existing left instrument bay.
        TimeSettingsPane {
            id: settingsTimeBasicsPane
            compactActionPerimeter: true
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "TIME"
            panelVisible: visible && cpuPlusWindow.menuOpen
            showClockPreview: false
            showTimezoneDetails: true
            showResyncTrigger: true
            showSharedServiceCaption: false
            showHostDiagnostics: false
            showResyncDiagnostics: false
            showReferenceExplanation: false
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 13
            anchors.rightMargin: 13
            anchors.topMargin: 8
            anchors.bottomMargin: 9
        }

        CpuPlusIdManagementPane {
            id: idManagementOverviewPane
            area: "overview"
            selectedId: cpuPlusWindow.effectiveLocalIdForManagement
            visible: cpuPlusWindow.selectedModeIndex === 5
                     && cpuPlusWindow.idManagementSection === "IDS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 7
            anchors.bottomMargin: 9
        }
        CpuPlusFavoritesHubPane {
            id: favoritesOverviewPane
            area: "overview"
            visible: cpuPlusWindow.selectedModeIndex === 4
            catalogSnapshot: cpuFavoritesCatalog.snapshot
            candidates: cpuPlusWindow.favoriteCandidates
            selectedResource: cpuPlusWindow.selectedFavoriteResource
            timeOwner: TimeSettings
            placesOwner: PlaceRegistry
            defaultOwner: FavoritesDefaultStore
            collectionsOwner: FavoritesCollectionsStore
            selectedCollectionId: cpuPlusWindow.selectedFavoriteCollectionId
            onIndexSelectionRequested: function(key, category) {
                // The left dossier navigates only existing candidates.
                // The middle selector keeps the actual filter/selection UI.
                favoritesSelectorPane.filterMode = category;
                favoritesSelectorPane.menuFilter = "ALL";
                cpuPlusWindow.selectedFavoriteKey = key;
            }
            onCollectionRequested: function(collectionId) {
                cpuPlusWindow.openFavoriteCollection(collectionId,"");
            }
            onCollectionMemberRequested: function(collectionId,key) {
                cpuPlusWindow.openFavoriteCollection(collectionId,key);
            }
            onCollectionDeleteAccepted: function(collectionId) {
                cpuPlusWindow.favoriteCollectionDeleted(collectionId);
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 8
            anchors.bottomMargin: 10
        }
        CpuPlusLocalManagementPane {
            id: localManagementOverviewPane
            area: "overview"
            section: cpuPlusWindow.idManagementSection
            task: cpuPlusWindow.idManagementTask
            selectedOrganizationId: cpuPlusWindow.effectiveLocalManagementOrganizationId
            selectedPortfolioId: cpuPlusWindow.effectiveLocalManagementPortfolioId
            visible: cpuPlusWindow.selectedModeIndex === 5
                     && cpuPlusWindow.idManagementSection !== "IDS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: sharedStateHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 7
            anchors.bottomMargin: 9
        }
    }

    // ============================================================
    // TARGET BAY
    // ============================================================

    Rectangle {
        id: targetPane

        width: 260

        anchors.left: sharedInstrumentPane.right
        anchors.top: modeRail.bottom
        anchors.bottom: parent.bottom

        anchors.bottomMargin: cpuPlusWindow.chassisBottomInset

        color: Colors.black

        border.width: 1
        border.color: Colors.orange

        RectangularShadow {
            anchors.fill: parent
            spread: 4
            z: -1
            opacity: 0.18
            color: Colors.orange
        }

        GohuText {
            id: targetHeader

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 16

            text:
                cpuPlusWindow.selectedModeIndex === 2
                ? "THERMAL TARGET"
                : cpuPlusWindow.selectedModeIndex === 3
                ? "SYSTEM TARGET"
                : cpuPlusWindow.selectedModeIndex === 6
                ? (cpuPlusWindow.settingsInputPreviewSelected
                   ? cpuPlusWindow.settingsInputPreviewTitle + " // SELECT"
                   : cpuPlusWindow.settingsSubMode === "TIME"
                     ? "TIME // ACTIVE"
                   : cpuPlusWindow.settingsSubMode === "CONNECTIONS"
                     ? "CONNECTIONS // SOURCES" : "LOCATION // SAVED")
                : cpuPlusWindow.selectedModeIndex === 4
                ? "FAVORITES // SELECT"
                : cpuPlusWindow.selectedModeIndex === 5
                ? (cpuPlusWindow.idManagementSection === "IDS"
                   ? "ID MANAGEMENT // IDS"
                   : "LOCAL // " + cpuPlusWindow.idManagementSection)
                : "TARGET"

            font.pixelSize: 12
            color: Colors.magenta
        }

        Rectangle {
            id: targetHeaderLine

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetHeader.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 6

            height: 2
            color:
                cpuPlusWindow.selectedModeIndex === 2
                ? Colors.orange
                : Colors.cyan

            RectangularShadow {
                anchors.fill: parent
                spread: 3
                z: -1
                opacity: 0.38
                color: parent.color
            }
        }

        Item {
            id: targetSubModeStrip

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetHeaderLine.bottom

            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 7

            height:
                cpuPlusWindow.selectedModeIndex === 2
                ? 52
                : cpuPlusWindow.selectedModeIndex === 3
                ? systemTargetFlow.implicitHeight
                : cpuPlusWindow.selectedModeIndex === 6
                ? Math.max(88, settingsTargetFlow.implicitHeight) : 0

            visible:
                cpuPlusWindow.selectedModeIndex === 2
                || cpuPlusWindow.selectedModeIndex === 3
                || cpuPlusWindow.selectedModeIndex === 6

            CpuPlusSystemTargetStrip {
                id: systemTargetFlow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                visible: cpuPlusWindow.selectedModeIndex === 3
                choices: cpuPlusWindow.systemSubModes
                selectedKey: cpuPlusWindow.systemSubMode
                onTargetRequested: function(key) { cpuPlusWindow.selectSystemSubMode(key); }
            }

            Flow {
                id: settingsTargetFlow
                visible: cpuPlusWindow.selectedModeIndex !== 3
                anchors.fill: parent
                spacing: 4

                Repeater {
                    model:
                        cpuPlusWindow.selectedModeIndex === 2
                        ? cpuPlusWindow.thermalSubModes
                        : cpuPlusWindow.selectedModeIndex === 3
                        ? []
                        : cpuPlusWindow.settingsSubModes

                    Rectangle {
                        id: subModeButton

                        required property int index
                        required property var modelData

                        readonly property bool isSelected:
                            cpuPlusWindow.selectedModeIndex === 2
                            ? cpuPlusWindow.thermalSubMode === Number(modelData.key)
                            : cpuPlusWindow.selectedModeIndex === 3
                            ? cpuPlusWindow.systemSubMode === String(modelData.key)
                            : cpuPlusWindow.settingsSubMode === String(modelData.key)

                        readonly property bool isHovered:
                            subModeMouse.containsMouse

                        readonly property bool isPressed:
                            subModeMouse.pressed

                        readonly property bool isSpacer:
                            !!modelData.spacer

                        width:
                            cpuPlusWindow.selectedModeIndex === 2
                            ? (targetSubModeStrip.width - 4) / 2
                            : cpuPlusWindow.selectedModeIndex === 6
                             ? (targetSubModeStrip.width - 12) / 4
                            : (targetSubModeStrip.width - 8) / 3

                        height:
                            cpuPlusWindow.selectedModeIndex === 2
                            || cpuPlusWindow.selectedModeIndex === 6
                            ? 38 : 27

                        color:
                            isSpacer
                            ? "transparent"
                            : isPressed
                            ? Colors.magenta
                            : isHovered || isSelected
                            ? Colors.yellow
                            : Colors.dark

                        border.width:
                            isSpacer ? 0 : 1

                        border.color:
                            isSelected
                            ? Colors.magenta
                            : isHovered || isPressed
                            ? Colors.orange
                            : cpuPlusWindow.selectedModeIndex === 2
                              && Number(modelData.key) === 1
                            ? Colors.omnitrix
                            : Colors.orange

                        Row {
                            anchors.centerIn: parent
                            spacing: 4

                            Item {
                                anchors.verticalCenter: parent.verticalCenter

                                width:
                                    cpuPlusWindow.selectedModeIndex === 2
                                    && Number(subModeButton.modelData.key) === 0
                                    ? 48
                                    : cpuPlusWindow.selectedModeIndex === 6
                                      && (String(subModeButton.modelData.key) === "LOCATION"
                                          || String(subModeButton.modelData.key) === "KEYBOARD")
                                    ? 36
                                    : cpuPlusWindow.selectedModeIndex === 6
                                      && String(subModeButton.modelData.key) === "TIME"
                                    ? Math.max(0, Math.min(36, subModeButton.width - 4))
                                    : 28

                                height: subModeButton.height

                                Loader {
                                    anchors.centerIn: parent

                                    visible:
                                        cpuPlusWindow.selectedModeIndex === 2
                                        && Number(subModeButton.modelData.key) === 0

                                    sourceComponent:
                                        visible ? thermalIconComponent : undefined

                                    onLoaded: {
                                        item.iconScale = 0.76;
                                        item.iconColor = Qt.binding(function() {
                                            return subModeButton.isPressed
                                                   ? Colors.black
                                                   : subModeButton.isSelected
                                                   ? Colors.magenta
                                                   : Colors.orange;
                                        });
                                        item.pressed = Qt.binding(function() {
                                            return subModeButton.isPressed;
                                        });
                                        item.glowOpacity = 0.54;
                                    }
                                }

                                Loader {
                                    id: timeClockIcon
                                    objectName: "cpuPlusSettingsTimeClock"
                                    active: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
                                        && String(subModeButton.modelData.key) === "TIME"
                                        && !!cpuPlusWindow.dockClockAngles
                                    visible: active
                                    anchors.centerIn: parent
                                    width: Math.max(0, Math.min(36, parent.width, subModeButton.width - 4, subModeButton.height - 2))
                                    height: width
                                    sourceComponent: DockAnalogClockFace {
                                        angles: cpuPlusWindow.dockClockAngles
                                        open: subModeButton.isSelected
                                    }
                                }

                                CpuPlusSettingsCategoryIcon {
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width, subModeButton.width)
                                    height: subModeButton.height
                                    visible: cpuPlusWindow.selectedModeIndex === 6 && !timeClockIcon.active
                                    category: String(subModeButton.modelData.key)
                                    ink: subModeButton.isPressed ? Colors.black
                                         : subModeButton.isSelected ? Colors.magenta
                                         : subModeButton.isHovered ? Colors.orange : Colors.cyan
                                }

                                GohuText {
                                    anchors.centerIn: parent

                                    visible:
                                        cpuPlusWindow.selectedModeIndex !== 6
                                        && !(cpuPlusWindow.selectedModeIndex === 2
                                          && Number(subModeButton.modelData.key) === 0)

                                    text: String(subModeButton.modelData.symbol || "")

                                    font.pixelSize:
                                        cpuPlusWindow.selectedModeIndex === 6
                                        && (String(subModeButton.modelData.key) === "LOCATION"
                                            || String(subModeButton.modelData.key) === "KEYBOARD")
                                        ? 30
                                        : cpuPlusWindow.selectedModeIndex === 3
                                        ? (
                                              String(subModeButton.modelData.key)
                                              === "ALL" ? 15
                                              : String(subModeButton.modelData.key)
                                                === "NETWORK" ? 16
                                              : 17
                                          )
                                        : 20

                                    color:
                                        subModeButton.isPressed
                                        ? Colors.black
                                        : subModeButton.isSelected
                                        ? Colors.magenta
                                        : subModeButton.isHovered
                                        ? Colors.orange
                                        : cpuPlusWindow.selectedModeIndex === 2
                                          && Number(subModeButton.modelData.key) === 1
                                        ? Colors.omnitrix
                                        : Colors.cyan

                                    layer.enabled: !subModeButton.isPressed
                                    layer.effect: DropShadow {
                                        radius: 7
                                        samples: 7
                                        opacity: 0.60
                                        color:
                                            subModeButton.isHovered
                                            ? Colors.orange
                                            : subModeButton.isSelected
                                            ? Colors.magenta
                                            : cpuPlusWindow.selectedModeIndex === 2
                                              && Number(subModeButton.modelData.key) === 1
                                            ? Colors.omnitrix
                                            : Colors.cyan
                                        transparentBorder: true
                                    }
                                }
                            }

                            GohuText {
                                anchors.verticalCenter: parent.verticalCenter
                                // Icon-only Settings selector. Keep the name in
                                // the model for headings, navigation and audits.
                                visible: cpuPlusWindow.selectedModeIndex !== 6
                                text: String(modelData.name || "")
                                font.pixelSize: 8

                                color:
                                    subModeButton.isPressed
                                    ? Colors.black
                                    : subModeButton.isSelected
                                    ? Colors.magenta
                                    : subModeButton.isHovered
                                    ? Colors.orange
                                    : Colors.white
                            }
                        }

                        MouseArea {
                            id: subModeMouse

                            anchors.fill: parent
                            enabled: !subModeButton.isSpacer
                            hoverEnabled: enabled

                            onClicked: {
                                if (cpuPlusWindow.selectedModeIndex === 2)
                                    cpuPlusWindow.selectThermalSubMode(modelData.key);
                                else if (cpuPlusWindow.selectedModeIndex === 3)
                                    cpuPlusWindow.selectSystemSubMode(modelData.key);
                                else if (cpuPlusWindow.selectedModeIndex === 6)
                                    cpuPlusWindow.selectSettingsSubMode(modelData.key);
                            }
                        }

                        RectangularShadow {
                            anchors.fill: parent
                            spread: isHovered || isSelected ? 4 : 2
                            z: -1
                            opacity:
                                subModeButton.isSpacer
                                ? 0.0
                                : subModeButton.isHovered
                                  || subModeButton.isSelected
                                ? 0.42 : 0.12
                            color:
                                isSelected
                                ? Colors.magenta
                                : isHovered
                                ? Colors.orange
                                : Colors.cyan
                        }
                    }
                }
            }
        }

        // Unimplemented input categories only. KEYBOARD and MOUSE own live
        // three-bay control panes; ACCESSIBILITY and LIGHTING stay reserved.
        GohuText {
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsInputPreviewSelected
                     && cpuPlusWindow.settingsSubMode !== "KEYBOARD"
                     && cpuPlusWindow.settingsSubMode !== "MOUSE"
                     && cpuPlusWindow.settingsSubMode !== "TABLET"
                     && cpuPlusWindow.settingsSubMode !== "AUDIO"
                     && cpuPlusWindow.settingsSubMode !== "SCREENS"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: targetSubModeStrip.bottom
            anchors.topMargin: 27
            font.pixelSize: 11
            color: Colors.cyan
            text: "SECTION RESERVED"
        }

        GohuText {
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsInputPreviewSelected
                     && cpuPlusWindow.settingsSubMode !== "KEYBOARD"
                     && cpuPlusWindow.settingsSubMode !== "MOUSE"
                     && cpuPlusWindow.settingsSubMode !== "TABLET"
                     && cpuPlusWindow.settingsSubMode !== "AUDIO"
                     && cpuPlusWindow.settingsSubMode !== "SCREENS"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: targetSubModeStrip.bottom
            anchors.topMargin: 50
            font.pixelSize: 9
            color: Colors.white
            text: "NO DEVICE CHANGES"
        }

        CpuPlusSettingsScreensPane {
            area: "selection"
            displaySettings: cpuPlusWindow.shellDisplaySettings
            swayDisplayControl: cpuPlusWindow.swayDisplayControl
            subjectName: cpuPlusWindow.screenSettingsSubject
            onSubjectRequested: name => { cpuPlusWindow.screenSettingsSubject = name; }
            visible: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "SCREENS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 9
            anchors.bottomMargin: 10
        }

        CpuPlusTabletSettingsPane {
            area: "devices";owner:tabletMappingSettings
            padAvailable:!!cpuPlusWindow.tabletPadOwner
            visible:!cpuPlusWindow.tabletPadMode&&cpuPlusWindow.menuOpen&&cpuPlusWindow.selectedModeIndex===6&&cpuPlusWindow.settingsSubMode==="TABLET"
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.top:targetSubModeStrip.bottom;anchors.margins:10
            onCalibrationRequested:tabletCalibrationWindow.open()
            onPadRequested:cpuPlusWindow.tabletPadMode=true
        }

        CpuPlusTabletPadPane {
            area:"devices";owner:cpuPlusWindow.tabletPadOwner
            visible:!!owner&&cpuPlusWindow.tabletPadMode&&cpuPlusWindow.menuOpen&&cpuPlusWindow.selectedModeIndex===6&&cpuPlusWindow.settingsSubMode==="TABLET"
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.top:targetSubModeStrip.bottom;anchors.margins:10
            onBackRequested:cpuPlusWindow.tabletPadMode=false
        }

        // Device list and live observed scroll factor use middle/select bay.
        CpuPlusSettingsSoundPane {
            area: "subjects"
            owner: cpuPlusWindow.soundEndpointState
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "AUDIO"
            panelVisible: cpuPlusWindow.menuOpen && visible
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom
            anchors.margins: 10
            anchors.topMargin: 10
        }

        CpuPlusSettingsMouseScrollPane {
            id: settingsMouseScrollDevicePane
            panelVisible: cpuPlusWindow.menuOpen && visible
            buttonsControlHost: settingsMouseScrollFactorPane.buttonControlsHost
            buttonsProfileHost: settingsMouseScrollApplyPane.buttonControlsHost
            buttonsProfileActionsHost: settingsMouseScrollApplyPane.buttonActionsHost
            area: "devices"
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "MOUSE"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 10
            anchors.bottomMargin: 9
        }

        CpuPlusSettingsKeyboardPane {
            id: settingsKeyboardSelectionPane
            area: "status"
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "KEYBOARD"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 10
            anchors.bottomMargin: 9
        }

        CpuPlusSettingsLocationSelectionPane {
            id: settingsLocationSelectionPane
            registry: PlaceRegistry
            durationKey: settingsLocationOverviewPane.durationKey
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "LOCATION"
            onHomeCandidateRequested: function(candidate) {
                settingsLocationPane.fillHomeCandidate(candidate);
            }
            onExploreCandidateRequested: function(candidate) {
                settingsLocationOverviewPane.fillExploreCandidate(candidate);
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            anchors.topMargin: 8
            anchors.bottomMargin: 9
        }

        CpuPlusSettingsConnectionsListPane {
            id: settingsConnectionsList
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "CONNECTIONS"
            selectedId: cpuPlusWindow.selectedConnectionId
            onProviderSelected: function(providerId) {
                cpuPlusWindow.selectedConnectionId = providerId;
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            anchors.topMargin: 8
            anchors.bottomMargin: 9
        }

        CpuPlusSettingsTimeActivePane {
            id: settingsTimeActivePane
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "TIME"
            panelVisible: visible && cpuPlusWindow.menuOpen
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 10
            anchors.bottomMargin: 9
        }

        // As with CPU++'s other modes, section filters belong to the
        // middle target/selector bay, never the left overview.
        CpuPlusLocalManagementNav {
            id: idManagementLocalNavigation
            visible: cpuPlusWindow.selectedModeIndex === 5
            section: cpuPlusWindow.idManagementSection
            task: cpuPlusWindow.idManagementTask
            onSectionRequested: function(section) {
                cpuPlusWindow.selectLocalManagementSection(section);
            }
            onTaskRequested: function(task) {
                cpuPlusWindow.selectLocalManagementTask(task);
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetHeaderLine.bottom
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            anchors.topMargin: 8
            height: implicitHeight
        }
        CpuPlusFavoritesHubPane {
            id: favoritesSelectorPane
            area: "selector"
            visible: cpuPlusWindow.selectedModeIndex === 4
            catalogSnapshot: cpuFavoritesCatalog.snapshot
            candidates: cpuPlusWindow.favoriteCandidates
            selectedResource: cpuPlusWindow.selectedFavoriteResource
            timeOwner: TimeSettings
            placesOwner: PlaceRegistry
            defaultOwner: FavoritesDefaultStore
            collectionsOwner: FavoritesCollectionsStore
            selectedCollectionId: cpuPlusWindow.selectedFavoriteCollectionId
            onSelectionRequested: function(key) {
                cpuPlusWindow.selectedFavoriteKey = key;
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetHeaderLine.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 10
            anchors.bottomMargin: 9
        }
        CpuPlusIdManagementPane {
            id: idManagementSelectorPane
            area: "selector"
            selectedId: cpuPlusWindow.effectiveLocalIdForManagement
            visible: cpuPlusWindow.selectedModeIndex === 5
                     && cpuPlusWindow.idManagementSection === "IDS"
            onIdRequested: function(localId) {
                cpuPlusWindow.selectedLocalIdForManagement = localId;
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: idManagementLocalNavigation.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 9
            anchors.bottomMargin: 9
        }
        CpuPlusLocalManagementPane {
            id: localManagementSelectorPane
            area: "selector"
            section: cpuPlusWindow.idManagementSection
            task: cpuPlusWindow.idManagementTask
            selectedOrganizationId: cpuPlusWindow.effectiveLocalManagementOrganizationId
            selectedPortfolioId: cpuPlusWindow.effectiveLocalManagementPortfolioId
            visible: cpuPlusWindow.selectedModeIndex === 5
                     && cpuPlusWindow.idManagementSection !== "IDS"
            onOrganizationRequested: function(orgId) {
                cpuPlusWindow.selectedLocalOrganizationForManagement = orgId;
            }
            onPortfolioRequested: function(portfolioId) {
                cpuPlusWindow.selectedLocalPortfolioForManagement = portfolioId;
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: idManagementLocalNavigation.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 9
            anchors.bottomMargin: 9
        }

        Flickable {
            id: monitorSelectorScroll

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: targetSubModeStrip.bottom
            anchors.bottom: parent.bottom

            anchors.leftMargin: 6
            anchors.rightMargin: 19
            anchors.bottomMargin: 8
            anchors.topMargin: 8

            visible:
                cpuPlusWindow.selectedModeIndex === 2
                || cpuPlusWindow.selectedModeIndex === 3

            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: monitorSelectorColumn.implicitHeight

            function clampContentY() {
                const maxY =
                    Math.max(0, contentHeight - height);

                contentY =
                    Math.max(
                        0,
                        Math.min(maxY, contentY)
                    );
            }

            onContentHeightChanged: {
                clampContentY();
            }

            onHeightChanged: {
                clampContentY();
            }

            Column {
                id: monitorSelectorColumn

                width: monitorSelectorScroll.width
                spacing: 1

                Repeater {
                    model: cpuPlusWindow.selectedMonitorRows()

                    // Live readings replace this model without changing pages.
                    // Explicit mode/submode navigation alone resets to the top.

                    Rectangle {
                        id: monitorRowButton

                        required property int index
                        required property var modelData

                        readonly property bool isSelected:
                            index === cpuPlusWindow.selectedMonitorIndex()
                        readonly property bool isHovered:
                            monitorRowMouse.containsMouse
                        readonly property bool isPressed:
                            monitorRowMouse.pressed

                        readonly property color foreground:
                            isPressed
                            ? Colors.black
                            : isSelected
                            ? Colors.magenta
                            : isHovered
                            ? Colors.orange
                            : Colors.cyan

                        readonly property bool semanticSystemReadout:
                            !!modelData && !!modelData._systemRecord
                        readonly property color dataAccent:
                            cpuPlusWindow.monitorEntryAccent(modelData)


                        readonly property color captionInk:
                            semanticSystemReadout && !isPressed && !isSelected && !isHovered
                            ? dataAccent : foreground

                        readonly property string separatorInk:
                            semanticSystemReadout && !isPressed && (isHovered || isSelected)
                            ? String(captionInk) : ""

                        readonly property bool dataInViewport:
                            y + height > monitorSelectorScroll.contentY
                            && y < monitorSelectorScroll.contentY + monitorSelectorScroll.height

                        width: monitorSelectorColumn.width
                        height: 50

                        color:
                            isPressed
                            ? Colors.magenta
                            : isSelected || isHovered
                            ? Colors.yellow
                            : Colors.dark

                        border.width:
                            isHovered || isPressed
                            ? 1 : 0

                        border.color: Colors.orange

                        scale:
                            isPressed
                            ? 0.99
                            : isHovered
                            ? 1.015
                            : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: 90
                                easing.type: Easing.OutQuad
                            }
                        }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            anchors.topMargin: 3
                            anchors.bottomMargin: 3
                            spacing: 6

                            Item {
                                id: monitorRowIconBox

                                readonly property bool showingSystemIcon:
                                    !!monitorRowButton.modelData
                                    && !!monitorRowButton.modelData._systemRecord

                                readonly property bool showingTemperatureIcon:
                                    !showingSystemIcon
                                    && !!monitorRowButton.modelData
                                    && !!monitorRowButton.modelData._thermalRecord
                                    && monitorRowButton.modelData.sensorKind !== "fan"

                                width:
                                    showingSystemIcon
                                    ? 54
                                    : showingTemperatureIcon
                                    ? 56
                                    : 42

                                height: parent.height

                                Loader {
                                    id: targetTemperatureIconLoader

                                    anchors.centerIn: parent

                                    active:
                                        monitorRowIconBox.showingTemperatureIcon

                                    visible: active

                                    sourceComponent:
                                        active ? thermalIconComponent : undefined

                                    onLoaded: {
                                        item.iconScale = 0.86;
                                        item.iconColor = Qt.binding(function() {
                                            return monitorRowButton.isPressed
                                                   ? Colors.black
                                                   : monitorRowButton.isHovered
                                                     || monitorRowButton.isSelected
                                                   ? Colors.orange
                                                   : cpuPlusWindow.monitorEntryAccent(
                                                         monitorRowButton.modelData
                                                     );
                                        });
                                        item.pressed = Qt.binding(function() {
                                            return monitorRowButton.isPressed;
                                        });
                                        item.glowOpacity = 0.52;
                                    }
                                }

                                GohuText {
                                    id: monitorRowGlyph
                                    anchors.centerIn: parent
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter

                                    visible:
                                        !monitorRowIconBox.showingTemperatureIcon

                                    text:
                                        cpuPlusWindow.monitorEntryIcon(
                                            monitorRowButton.modelData
                                        )

                                    font.pixelSize:
                                        monitorRowButton.modelData
                                        && monitorRowButton.modelData._thermalRecord
                                        ? 17
                                        : String(
                                              monitorRowButton.modelData
                                              && monitorRowButton.modelData.category
                                              || ""
                                          ).toUpperCase() === "NETWORK"
                                        ? 25
                                        : 31

                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 8

                                    color:
                                        monitorRowButton.semanticSystemReadout
                                        ? monitorRowButton.captionInk
                                        : monitorRowButton.isPressed
                                        ? Colors.black
                                        : monitorRowButton.isHovered
                                          || monitorRowButton.isSelected
                                        ? Colors.orange
                                        : cpuPlusWindow.monitorEntryAccent(
                                              monitorRowButton.modelData
                                          )

                                    layer.enabled: !monitorRowButton.isPressed
                                    layer.effect: DropShadow {
                                        radius: 6
                                        samples: 5
                                        opacity:
                                            monitorRowButton.isHovered
                                            || monitorRowButton.isSelected
                                            ? 0.62
                                            : 0.44

                                        color:
                                            monitorRowButton.semanticSystemReadout
                                            ? monitorRowGlyph.color
                                            : monitorRowButton.isHovered
                                            || monitorRowButton.isSelected
                                            ? Colors.orange
                                            : cpuPlusWindow.monitorEntryAccent(
                                                  monitorRowButton.modelData
                                              )

                                        transparentBorder: true
                                    }
                                }
                            }

                            Column {
                                width:
                                    Math.max(
                                        0,
                                        parent.width
                                        - monitorRowIconBox.width
                                        - parent.spacing
                                    )
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                SystemSlashText {
                                    width: parent.width
                                    useSlashInk: false
                                    useDataInk: monitorRowButton.semanticSystemReadout && !monitorRowButton.isPressed
                                    dataSeparatorInk: monitorRowButton.separatorInk
                                    halo: monitorRowButton.dataInViewport
                                    haloColor: monitorRowButton.captionInk
                                    plainValue: cpuPlusWindow.monitorEntryTitle(monitorRowButton.modelData)

                                    font.pixelSize: 10
                                    color: monitorRowButton.captionInk
                                    elide: Text.ElideRight
                                }

                                SystemSlashText {
                                    width: parent.width
                                    useSlashInk: false
                                    useDataInk: !monitorRowButton.isPressed
                                    dataSeparatorInk: ""
                                    halo: monitorRowButton.dataInViewport
                                    haloColor: monitorRowButton.dataAccent
                                    plainValue: cpuPlusWindow.monitorEntryMetric(monitorRowButton.modelData)

                                    font.pixelSize: 8
                                    color: useDataInk ? monitorRowButton.dataAccent : monitorRowButton.foreground
                                    opacity: 0.88
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: monitorRowMouse

                            anchors.fill: parent
                            hoverEnabled: true

                            onClicked: {
                                cpuPlusWindow.selectMonitorRow(index);
                            }
                        }

                        RectangularShadow {
                            anchors.fill: parent

                            spread:
                                monitorRowButton.isHovered
                                ? 6
                                : monitorRowButton.isSelected
                                ? 4
                                : 2

                            z: -1

                            opacity:
                                monitorRowButton.isPressed
                                ? 0.58
                                : monitorRowButton.isHovered
                                ? 0.48
                                : monitorRowButton.isSelected
                                ? 0.38
                                : 0.08

                            color: Colors.orange
                        }
                    }
                }
            }
        }
        // AppControl selector scrollbar geometry.
        NeonScrollBar {
            id: targetScrollTrack

            flickable: monitorSelectorScroll

            gutterContent: monitorSelectorColumn
            gutterHost: targetPane
            y: monitorSelectorScroll.y + 2
            height: Math.max(0, monitorSelectorScroll.height - 2)
            z: 300

            barAreaWidth: 10
            railWidth: 10
            barHandleWidth: 6
            minimumHandleHeight: 30
            scrollThreshold: 0

            railColor:
                cpuPlusWindow.selectedModeIndex === 2
                ? Colors.orange
                : Colors.cyan
            railOpacity: 0.90
            railRadius: 0
            railGlowSpread: 2
            railGlowOpacity: 0.24

            handleColor: Colors.magenta
            handleOpacity: 0.90
            barHandleRadius: 0
            handleBorderWidth: 0
            barGlowIdleSpread: 2
            barGlowHoverSpread: 2
            barGlowIdleOpacity: 0.28
            barGlowHoverOpacity: 0.28

            preserveDragOffset: true
            wheelEnabled: false
            pointerCursorShape: Qt.ArrowCursor

            visible:
                (cpuPlusWindow.selectedModeIndex === 2
                 || cpuPlusWindow.selectedModeIndex === 3)
                && scrollable
        }

    }

    // ============================================================
    // CPU++ ACTUATOR BAY
    //
    // SETTINGS/TIME owns this slot for advanced host diagnostics only during
    // milestone 1. No new machine policy or RTC mutations are introduced.
    // ============================================================

    Rectangle {
        id: actuatorPane

        anchors.left: targetPane.right
        anchors.right: parent.right
        anchors.top: modeRail.bottom
        anchors.bottom: parent.bottom

        anchors.rightMargin: 12
        anchors.bottomMargin: cpuPlusWindow.chassisBottomInset

        color: Colors.dark

        border.width: 1
        border.color: Colors.orange

        RectangularShadow {
            anchors.fill: parent
            spread: 4
            z: -1
            opacity: 0.18
            color: Colors.orange
        }

        GohuText {
            id: actuatorHeader

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 16

            text: cpuPlusWindow.selectedModeIndex === 6
                  ? (cpuPlusWindow.settingsInputPreviewSelected
                     ? cpuPlusWindow.settingsInputPreviewTitle + " // CONTROL"
                     : cpuPlusWindow.settingsSubMode === "TIME"
                       ? "TIME // ADVANCED"
                     : cpuPlusWindow.settingsSubMode === "CONNECTIONS"
                       ? "CONNECTIONS // ACCESS" : "LOCATION // EDIT HOME")
                  : cpuPlusWindow.selectedModeIndex === 4
                  ? "FAVORITES // MANAGE"
                  : cpuPlusWindow.selectedModeIndex === 5
                  ? (cpuPlusWindow.idManagementSection === "IDS"
                     ? "ID MANAGEMENT // DETAILS" : "LOCAL // EDIT")
                  : psuActuatorLoader.active ? "PSU // CALIBRATION"
                  : cpuResourceDiagnosticsLoader.active ? cpuResourceDiagnosticsLoader.resourceSubject
                      + ((cpuResourceDiagnosticsLoader.item?.storageMode && cpuResourceDiagnosticsLoader.item.storageCapacityOpen)
                          ||(cpuResourceDiagnosticsLoader.item?.cpuMode && cpuResourceDiagnosticsLoader.item.cpuCapacityOpen)
                              ? " // CAPACITY" : " // DIAGNOSTICS")
                  : cpuPlusWindow.displayName + " ACTUATORS"

            font.pixelSize: 12
            color: psuActuatorLoader.active ? Colors.yellow : Colors.magenta
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 6

            height: 2
            color: psuActuatorLoader.active ? Colors.yellow : Colors.cyan

            RectangularShadow {
                anchors.fill: parent
                spread: 3
                z: -1
                opacity: 0.38
                color: parent.color
            }
        }
        Loader {
            id: memoryActuatorLoader
            objectName: "cpuplusMemoryActuatorLoader"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
            active: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 3
                    && ["MEMORY","SWAP"].includes(cpuPlusWindow.systemSubMode)
            // Let the selected surface appear before incubating its heavy local pane.
            // Keeping active view-scoped destroys or cancels it on departure.
            asynchronous: true
            visible: status === Loader.Ready
            sourceComponent: CpuPlusMemoryActuatorPane {
                recoverySession: cpuPlusWindow.memoryRecoverySession
                hardwareIdentityComponent: Component {
                    SystemHardwareNameplate {
                        subjectKey: "system:memory"
                        identity: cpuPlusWindow.hardwareNameplates
                            ? cpuPlusWindow.hardwareNameplates.recordFor(subjectKey) : null
                        exposed: true
                    }
                }
                diagnosticSubject: cpuPlusWindow.systemSubMode === "SWAP" ? "SWAP" : "MEMORY"
                headerRefreshAvailable: true
            }
        }

        Loader {
            id: psuActuatorLoader
            anchors.fill: memoryActuatorLoader
            active: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 3
                && String((cpuPlusWindow.selectedMonitorEntry() || {}).category || "") === "PSU"
            visible: active
            sourceComponent: Item {
                readonly property bool editingText: psuAdvanced.editingText

                Row {
                    id: psuMenuRail
                    objectName: "cpuplusPsuMenuRail"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 28
                    spacing: 4
                    readonly property int columns: width >= 240 ? 6 : 3
                    ActionButton {
                        objectName: "cpuplusPsuMode-CAL"
                        width: Math.max(0, Math.floor((psuMenuRail.width
                            - (psuMenuRail.columns - 1) * psuMenuRail.spacing) / psuMenuRail.columns))
                        height: 28
                        label: "CAL"
                        contentPadding: 2
                        selected: true
                        accentColor: Colors.yellow
                        selectedForegroundColor: Colors.yellow
                        selectedBorderColor: Colors.yellow
                        normalFace: true
                        Accessible.name: "Power supply calibration"
                    }
                }
                NeonScrollPaneV2 {
                    objectName: "cpuplusPsuCalibrationScroll"
                    anchors.top: psuMenuRail.bottom
                    anchors.topMargin: 4
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    availableExtent: height
                    contentExtent: psuAdvanced.implicitHeight + 4
                    PsuMonitorPane {
                        id: psuAdvanced
                        width: Math.max(0, parent.width - 22)
                        telemetry: cpuPlusWindow.systemTelemetry
                        advanced: true
                    }
                }
            }
        }

        Loader {
            id: cpuResourceDiagnosticsLoader
            objectName: "cpuplusResourceDiagnosticsLoader"
            anchors.fill: memoryActuatorLoader
            readonly property string resourceSubject: cpuPlusWindow.systemSubMode === "ALL"
                ? "SYSTEM" : cpuPlusWindow.systemSubMode
            active: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 3 && !psuActuatorLoader.active
                    && ["SYSTEM","CPU","GPU","STORAGE","NETWORK"].includes(resourceSubject)
            // Let the selected surface appear before incubating its heavy local pane.
            // Keeping active view-scoped destroys or cancels it on departure.
            asynchronous: true
            visible: status === Loader.Ready
            sourceComponent: Item {
                id: resourceBay
                readonly property var selectedEntry: cpuPlusWindow.selectedMonitorEntry()
                readonly property string subjectKey: String(selectedEntry && selectedEntry.id || "")
                readonly property var identity: cpuPlusWindow.hardwareNameplates
                    ? cpuPlusWindow.hardwareNameplates.recordFor(subjectKey) : null
                readonly property bool supported: /^system:(cpu$|gpu:|disk:|net:)/.test(subjectKey)
                readonly property bool storageMode: cpuResourceDiagnosticsLoader.resourceSubject === "STORAGE"
                readonly property bool cpuMode: cpuResourceDiagnosticsLoader.resourceSubject === "CPU"
                property bool cpuCapacityOpen: true
                onCpuModeChanged: cpuCapacityOpen=true

                property bool storageCapacityOpen: true
                property bool identityOpen: false
                onSubjectKeyChanged: identityOpen = false
                onStorageModeChanged: { storageCapacityOpen = true; StorageReclaim.disarm(); }

                ActionButton {
                    id: identityTab
                    objectName: "cpuPlusSystemIdentityTab"
                    visible: resourceBay.supported
                    anchors.top: parent.top
                    anchors.right: parent.right
                    width: 135
                    height: 28
                    label: resourceBay.identityOpen ? ((resourceBay.storageMode && resourceBay.storageCapacityOpen || resourceBay.cpuMode && resourceBay.cpuCapacityOpen) ? "BACK TO CAP" : "BACK TO DIAG") : "HARDWARE ID"
                    onTriggered: resourceBay.identityOpen = !resourceBay.identityOpen
                }
                Row {
                    id: storageRail
                    objectName: "cpuplusStorageMenuRail"
                    visible: resourceBay.storageMode && !resourceBay.identityOpen
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.topMargin: identityTab.visible && resourceBay.width < 240 ? identityTab.height + 4 : 0
                    height: 28
                    spacing: 4
                    readonly property int columns: resourceBay.width >= 240 ? 6 : 3
                    readonly property int buttonWidth: Math.max(1, Math.floor((resourceBay.width-(columns-1)*spacing)/columns))
                    Repeater {
                        model: ["CAP","DIAG"]
                        delegate: ActionButton {
                            required property string modelData
                            objectName: "cpuplusStorageMode-"+modelData
                            width: storageRail.buttonWidth
                            height: 28
                            label: modelData
                            contentPadding: 2
                            selected: resourceBay.storageCapacityOpen === (modelData==="CAP")
                            acceptedButtons: Qt.LeftButton
                            keyboardActivationSignal: "leftClicked"
                            accentColor: Colors.cyan
                            selectedForegroundColor: Colors.magenta
                            selectedBorderColor: Colors.magenta
                            contentGlowEnabled: true
                            normalFace: true
                            onLeftClicked: {
                                StorageReclaim.disarm()
                                resourceBay.storageCapacityOpen = modelData==="CAP"
                            }
                        }
                    }
                }
                Row {
                    id:cpuRail
                    objectName:"cpuplusCpuMenuRail"
                    visible:resourceBay.cpuMode&&!resourceBay.identityOpen
                    anchors.left:parent.left;anchors.top:parent.top
                    anchors.topMargin:identityTab.visible&&resourceBay.width<240?identityTab.height+4:0
                    height:28;spacing:4
                    readonly property int columns:resourceBay.width>=240?6:3
                    readonly property int buttonWidth:Math.max(1,Math.floor((resourceBay.width-(columns-1)*spacing)/columns))
                    Repeater {
                        model:["CAP","DIAG"]
                        delegate:ActionButton {
                            required property string modelData
                            objectName:"cpuplusCpuMode-"+modelData
                            width:cpuRail.buttonWidth;height:28;label:modelData;contentPadding:2
                            selected:resourceBay.cpuCapacityOpen===(modelData==="CAP")
                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                            accentColor:Colors.cyan;selectedForegroundColor:Colors.magenta;selectedBorderColor:Colors.magenta
                            contentGlowEnabled:true;normalFace:true
                            onLeftClicked:resourceBay.cpuCapacityOpen=modelData==="CAP"
                        }
                    }
                }
                Loader {
                    objectName:"cpuplusCpuCapacityLoader"
                    anchors.top:cpuRail.bottom;anchors.topMargin:4
                    anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                    active:resourceBay.cpuMode&&resourceBay.cpuCapacityOpen&&!resourceBay.identityOpen&&cpuResourceDiagnosticsLoader.active
                    sourceComponent:CpuPlusCpuActuatorPane {
                        telemetry:cpuPlusWindow.systemTelemetry
                        target:cpuPlusWindow.cpuThreadTarget
                        onClearTargetRequested:cpuPlusWindow.cpuThreadTarget=null
                    }
                }
                CpuPlusStorageReclaimPane {
                    anchors.top: storageRail.bottom
                    anchors.topMargin: 4
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    selectedEntry: resourceBay.selectedEntry
                    visible: resourceBay.storageMode && resourceBay.storageCapacityOpen && !resourceBay.identityOpen
                }
                CpuPlusResourceDiagnosticsPane {
                    showModeRail: !resourceBay.storageMode && !resourceBay.cpuMode
                    subject: cpuResourceDiagnosticsLoader.resourceSubject
                    forestCapacityReport: cpuPlusWindow.forestCapacityReport
                    anchors.top: parent.top
                    anchors.topMargin: resourceBay.storageMode ? storageRail.y + storageRail.height + 4
                        : resourceBay.cpuMode ? cpuRail.y + cpuRail.height + 4
                        : identityTab.visible && resourceBay.width < 220 ? identityTab.height + 4 : 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    visible: !resourceBay.identityOpen && (!resourceBay.storageMode || !resourceBay.storageCapacityOpen)
                        && (!resourceBay.cpuMode || !resourceBay.cpuCapacityOpen)
                }
                Loader {
                    active: resourceBay.identityOpen && resourceBay.supported
                    anchors.top: identityTab.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    sourceComponent: NeonScrollPaneV2 {
                        availableExtent: height
                        contentExtent: nameplate.implicitHeight + 4
                        SystemHardwareNameplate {
                            id: nameplate
                            width: Math.max(0, parent.width - 22)
                            subjectKey: resourceBay.subjectKey
                            identity: resourceBay.identity
                            exposed: true
                        }
                    }
                }
            }
        }

        CpuPlusTabletSettingsPane {
            area: "details";owner:tabletMappingSettings
            padAvailable:!!cpuPlusWindow.tabletPadOwner
            visible:!cpuPlusWindow.tabletPadMode&&cpuPlusWindow.menuOpen&&cpuPlusWindow.selectedModeIndex===6&&cpuPlusWindow.settingsSubMode==="TABLET"
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.top:actuatorHeader.bottom;anchors.margins:10
            onCalibrationRequested:tabletCalibrationWindow.open()
            onPadRequested:cpuPlusWindow.tabletPadMode=true
        }

        CpuPlusTabletPadPane {
            area:"profile";owner:cpuPlusWindow.tabletPadOwner
            visible:!!owner&&cpuPlusWindow.tabletPadMode&&cpuPlusWindow.menuOpen&&cpuPlusWindow.selectedModeIndex===6&&cpuPlusWindow.settingsSubMode==="TABLET"
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.top:actuatorHeader.bottom;anchors.margins:10
            onBackRequested:cpuPlusWindow.tabletPadMode=false
        }

        // All live Sway input mutations remain behind this exact-device
        // two-click confirmation in the right/control bay.
        CpuPlusSettingsSoundPane {
            area: "details"
            owner: cpuPlusWindow.soundEndpointState
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "AUDIO"
            panelVisible: cpuPlusWindow.menuOpen && visible
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.margins: 10
            anchors.topMargin: 20
        }

        CpuPlusSettingsMouseScrollPane {
            id: settingsMouseScrollApplyPane
            buttonControlsOpen: settingsMouseScrollDevicePane.buttonControlsOpen
            panelVisible: cpuPlusWindow.menuOpen && visible
            cursorControlsOpen: settingsMouseScrollDevicePane.cursorControlsOpen
            area: "apply"
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "MOUSE"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }

        CpuPlusSettingsKeyboardPane {
            id: settingsKeyboardApplyPane
            area: "apply"
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "KEYBOARD"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }

        CpuPlusSettingsLocationPane {
            id: settingsLocationPane
            registry: PlaceRegistry
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "LOCATION"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }

        CpuPlusSettingsConnectionsDetailsPane {
            id: settingsConnectionsDetails
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "CONNECTIONS"
            selectedId: cpuPlusWindow.selectedConnectionId
            telegramObservation: cpuPlusWindow.telegramConnectionObservation
            onTelegramOpenRequested: {
                if (cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
                        && cpuPlusWindow.settingsSubMode === "CONNECTIONS"
                        && cpuPlusWindow.selectedConnectionId === "telegram")
                    cpuPlusWindow.telegramAccessRequested();
            }
            onTelegramRecheckRequested: {
                if (cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
                        && cpuPlusWindow.settingsSubMode === "CONNECTIONS"
                        && cpuPlusWindow.selectedConnectionId === "telegram"
                        && settingsConnectionsDetails.telegramStatus.canRecheck)
                    cpuPlusWindow.telegramRecheckRequested();
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }

        CpuPlusSettingsScreensPane {
            area: "details"
            displaySettings: cpuPlusWindow.shellDisplaySettings
            swayDisplayControl: cpuPlusWindow.swayDisplayControl
            subjectName: cpuPlusWindow.screenSettingsSubject
            visible: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "SCREENS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }

        // Host diagnostics only. The left TimeSettingsPane owns actual
        // basic control interactions, while the middle owns live state.
        CpuPlusSettingsTimeAdvancedPane {
            id: settingsTimeAdvancedPane
            visible: cpuPlusWindow.selectedModeIndex === 6
                     && cpuPlusWindow.settingsSubMode === "TIME"
            panelVisible: visible && cpuPlusWindow.menuOpen
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }

        CpuPlusFavoritesHubPane {
            id: favoritesDetailsPane
            area: "details"
            visible: cpuPlusWindow.selectedModeIndex === 4
            catalogSnapshot: cpuFavoritesCatalog.snapshot
            candidates: cpuPlusWindow.favoriteCandidates
            selectedResource: cpuPlusWindow.selectedFavoriteResource
            timeOwner: TimeSettings
            placesOwner: PlaceRegistry
            defaultOwner: FavoritesDefaultStore
            collectionsOwner: FavoritesCollectionsStore
            selectedCollectionId: cpuPlusWindow.selectedFavoriteCollectionId
            onCollectionRequested: function(collectionId) {
                cpuPlusWindow.openFavoriteCollection(collectionId,"");
            }
            onOwnerNavigationRequested: function(owner,view) {
                cpuPlusWindow.favoriteOwnerNavigationRequested(owner,view);
            }
            onExactNavigationRequested: function(owner,route) {
                cpuPlusWindow.favoriteExactNavigationRequested(owner,route);
            }
            onClockItemRequested: function(kind,id) {
                cpuPlusWindow.favoriteClockItemRequested(kind,id);
            }
            onAppSelectionRequested: function(desktopId) {
                cpuPlusWindow.favoriteAppSelectionRequested(desktopId);
            }
            onSystemSelectionRequested: function(metric) {
                cpuPlusWindow.favoriteSystemSelectionRequested(metric);
            }
            onSystemWatchSelectionRequested: function(token) {
                cpuPlusWindow.favoriteSystemWatchSelectionRequested(token);
            }
            onThermalSelectionRequested: function(token) {
                cpuPlusWindow.favoriteThermalSelectionRequested(token);
            }
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 19
            anchors.bottomMargin: 9
        }
        CpuPlusIdManagementPane {
            id: idManagementDetailsPane
            area: "details"
            selectedId: cpuPlusWindow.effectiveLocalIdForManagement
            visible: cpuPlusWindow.selectedModeIndex === 5
                     && cpuPlusWindow.idManagementSection === "IDS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }
        CpuPlusLocalManagementPane {
            id: localManagementDetailsPane
            area: "details"
            section: cpuPlusWindow.idManagementSection
            task: cpuPlusWindow.idManagementTask
            selectedOrganizationId: cpuPlusWindow.effectiveLocalManagementOrganizationId
            selectedPortfolioId: cpuPlusWindow.effectiveLocalManagementPortfolioId
            visible: cpuPlusWindow.selectedModeIndex === 5
                     && cpuPlusWindow.idManagementSection !== "IDS"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: actuatorHeader.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 20
            anchors.bottomMargin: 10
        }
    }

    // PROCESS recipient: the extracted AppControl Kill detail, live task
    // selection, and the existing birth-time-verified action gate. All three
    // bays stay inside CPU++; the historical diagnostic census is not an
    // actuator source. Deactivated on mode exit to prevent hidden refreshes.
    Loader {
        id: sharedKillWorkspaceLoader
        objectName: "cpuPlusSharedKillLoader"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: modeRail.bottom
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        // Match the existing actuator bay boundary without a second geometry rule.
        anchors.bottomMargin: actuatorPane.anchors.bottomMargin
        z: 1200
        active: cpuPlusWindow.menuOpen
                && cpuPlusWindow.selectedModeIndex === 1
                && KillBackend.KillStore.collectionEnabled
        visible: active
        sourceComponent: CpuPlusKillWorkspace {
            graphSource: KillBackend.KillStore.cpuGraphState
            graphController: KillBackend.KillStore.cpuGraphController
            graphSession: KillBackend.KillStore.cpuDetailSession
            collectionSource: KillBackend.KillStore
            instrumentWidth: sharedInstrumentPane.width
            targetWidth: targetPane.width
            active: cpuPlusWindow.menuOpen
                    && cpuPlusWindow.selectedModeIndex === 1
        }
    }
}
