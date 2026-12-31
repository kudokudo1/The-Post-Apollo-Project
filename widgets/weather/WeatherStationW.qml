import QtQuick
import ".." as Widgets
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import "../../components"
import ".." as DeckHardware
import "../MediaDeckJackDimensions.js" as JackDimensions
import "../MediaDeckCordGeometry.js" as CordGeometry
import "../MediaDeckHdmiGeometry.js" as HdmiGeometry
import "../../services/weather" as WeatherServices
import "../../services/media" as MediaServices
import "../../services/tesseract/ResizeCurve.js" as ResizeCurve
import "StationOfficialAlertPolicy.js" as OfficialAlertPolicy
import "StationWeatherSubjectPanelPolicy.js" as SubjectPanelPolicy
import "StationSubjectSourceBadgePolicy.js" as SubjectSourceBadge
import "StationSubjectDefaultPolicy.js" as SubjectDefaultPolicy
import "StationMediaViewportPolicy.js" as ViewportPolicy
import "StationChassisSizePolicy.js" as ChassisSize
import "StationProviderDiagnosticsPolicy.js" as ProviderDiagnostics
import "StationMagickSubjectPanelPolicy.js" as MagickPanelPolicy
import "StationEarthSubjectPanelPolicy.js" as EarthPanelPolicy
import "../../services/weather/WeatherRuntimePolicy.js" as RuntimePolicy
import "../../services/favorites/FavoritesExactNavigationPolicy.js" as ExactNavigation

PanelWindow {
    id: weatherStation
    property var opticalCompositeReceiver: null

    MediaServices.WeatherRadioOwner { id: ownedWeatherRadio }
    property real usbCPatchTopReservation: 0
    readonly property var usbCPatchPort: {
        const pose = weatherUsbC.poseIn(weatherStation.contentItem,Qt.point(viewportWidth-width-margins.right,margins.top+usbCPatchTopReservation));
        return {
            id:"weather:usb-c", connector:"usb-c", screen:weatherStation.screen,
            point: pose?.point ?? Qt.point(-1,-1),
            outward: pose?.outward ?? Qt.point(0,-1), visible: !!pose && weatherUsbC.visible && weatherUsbC.status===Image.Ready
        };
    }
    readonly property var weatherRadioStatus: ownedWeatherRadio.deckObservation
    // Passive observation of the already-owned radio; no station or peer identifiers.
    readonly property string tomographRadioPhase: ownedWeatherRadio.phase
    readonly property bool tomographRadioBusy: ownedWeatherRadio.busy
    readonly property string tomographRadioPlayback: ownedWeatherRadio.deckObservation.state
    readonly property QtObject weatherRadioTransport: ownedWeatherRadio.deckControlPort
    function attachVerifiedWeatherWx() { return ownedWeatherRadio.attachWxPatch(); }
    function detachVerifiedWeatherWx() { return ownedWeatherRadio.detachWxPatch(); }

    // Verify the Weather-owned playback node against its controller peer.
    // Watching the graph does not open an audio capture or make a new route.
    readonly property var weatherPatchCandidate: {
        if (!weatherRadioPatchSocket.visible || !Pipewire.ready || weatherRadioStatus.state !== "play"
                || !weatherRadioTransport.playbackPeer)
            return null;
        const nodes = Pipewire.nodes.values.filter(node => node.isStream
            && node.type === PwNodeType.AudioOutStream
            && (node.properties?.["node.name"] || node.name) === "mpd.post-apollo-weather-radio-owned");
        return nodes.length === 1 ? nodes[0] : null;
    }
    PwObjectTracker { objects: weatherStation.weatherPatchCandidate ? [weatherStation.weatherPatchCandidate] : [] }
    readonly property string weatherPatchProofRequest: {
        const candidate = weatherPatchCandidate;
        const serial = String(candidate?.properties?.["object.serial"] ?? "");
        return /^[1-9][0-9]{0,19}$/.test(serial)
            ? JSON.stringify([weatherRadioTransport.playbackPeer, candidate.id, serial]) : "";
    }
    property string weatherPatchActiveRequest: ""
    property string weatherPatchProvenRequest: ""
    onWeatherPatchProofRequestChanged: {
        weatherPatchProvenRequest = "";
        if (weatherPatchProbe.running)
            weatherPatchProbe.running = false;
        else
            Qt.callLater(refreshWeatherPatchProof);
    }
    function refreshWeatherPatchProof() {
        if (!weatherPatchProofRequest || weatherPatchProbe.running)
            return;
        weatherPatchActiveRequest = weatherPatchProofRequest;
        weatherPatchProbe.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/px6_native_meter_bindings.py"),
            "", "", weatherRadioTransport.playbackPeer]);
    }
    Process {
        id: weatherPatchProbe
        stdout: StdioCollector { id: weatherPatchReply }
        onExited: (exitCode, exitStatus) => {
            const request = weatherStation.weatherPatchProofRequest;
            if (weatherStation.weatherPatchActiveRequest !== request) {
                Qt.callLater(weatherStation.refreshWeatherPatchProof);
                return;
            }
            if (!request || exitCode !== 0 || exitStatus !== 0 || weatherPatchReply.text.length > 256)
                return;
            try {
                if (JSON.parse(weatherPatchReply.text).weather === JSON.parse(request)[2])
                    weatherStation.weatherPatchProvenRequest = request;
            } catch (_) {}
        }
    }
    PwNodeLinkTracker {
        id: weatherPatchLinks
        node: weatherStation.weatherPatchProvenRequest
            && weatherStation.weatherPatchProvenRequest === weatherStation.weatherPatchProofRequest
            ? weatherStation.weatherPatchCandidate : null
    }
    readonly property string weatherPatchLevelLight: {
        const source = weatherPatchLinks.node;
        if (source?.ready !== true || typeof source.audio?.muted !== "boolean")
            return "idle";
        const active = weatherPatchLinks.linkGroups.some(link => link.source === source
            && link.state === PwLinkState.Active && link.target?.type === PwNodeType.AudioSink);
        if (!active)
            return "idle";
        if (source.audio.muted)
            return "muted";
        return weatherRadioStatus.level > 0 && source.audio.volume > 0 ? "live" : "idle";
    }

    property var weatherService: null
    property var spaceService: null
    property var nwsAlertSource: null
    property var persistentCacheStore: null
    property var liveHistoryStore: null
    property var eventArchiveStore: null
    property var dossierArchiveStore: null

    // M30-B // One owner for M4 celestial graphs, also available on MAGICK
    // overview for its explicit CALCULATE control. No automatic execution.
    // No polling, automatic download, local write, or extra provider.
    WeatherServices.CelestialVisualService {
        id: celestialVisualService
        active: weatherStation.menuOpen
                && weatherStation.subjectNavigationOpen
                && !weatherStation.contextTerminalRequested
                && (MagickPanelPolicy.visualForRoute(subjectNavigator.currentPath)
                    || subjectNavigator.currentPath === "magick/overview")
        route: subjectNavigator.currentPath
        anchorNowMs: weatherStation.runtimeNowMs
    }

    // W2b single Weather-owned bookmark writer; never touches AppControl.
    // The FileView reads at startup but only explicit pin clicks write.
    WeatherServices.WeatherHomeFavoritesStore {
        id: homeFavoritesStore
    }

    // U5a: copy the original Weather HOME owner's stable saved identities.
    // Neither its QObject/writer nor raw measurements leave this component.
    readonly property var homeFavoritesReadOnlySnapshot: ({
        storageState:homeFavoritesStore.storageState,
        panelRoutes:Array.isArray(homeFavoritesStore.panelRoutes)
                    ? homeFavoritesStore.panelRoutes.slice() : [],
        cardKeys:Array.isArray(homeFavoritesStore.cardKeys)
                 ? homeFavoritesStore.cardKeys.slice() : []
    })

    // U5c: only the loaded MEDIA/RADIO owner can publish this snapshot.
    // Null when the route is inactive/unloaded; never build a second reader.
    readonly property var radioFavoritesReadOnlySnapshot:
        subjectNavigator.radioFavoritesSnapshot

    WeatherServices.WeatherHistoryService {
        id: weatherHistoryService
        active: weatherStation.menuOpen && weatherStation.subjectNavigationOpen
                && (subjectNavigator.liveHomeKind !== ""
                    || SubjectPanelPolicy.needsSource(
                        subjectNavigator.currentPath, "history"))
        latitude: weatherStation.weatherService
                  ? weatherStation.weatherService.latitude : ""
        longitude: weatherStation.weatherService
                   ? weatherStation.weatherService.longitude : ""
        anchorDateTime: weatherStation.weatherService
                        ? weatherStation.weatherService.localObservationDateTime
                        : ""
    }

    WeatherServices.SeismicService {
        id: seismicService
        cacheStore: weatherStation.persistentCacheStore
        active: weatherStation.menuOpen && weatherStation.subjectNavigationOpen
                && (EarthPanelPolicy.needsSource(
                               subjectNavigator.currentPath, "seismic")
                            || SubjectPanelPolicy.needsSource(
                               subjectNavigator.currentPath, "seismic"))

    }

    WeatherServices.NowcoastLightningService {
        id: lightningService
        active: weatherStation.menuOpen && weatherStation.subjectNavigationOpen
                && (SubjectPanelPolicy.needsSource(
                               subjectNavigator.currentPath, "lightning")
                            || EarthPanelPolicy.needsSource(
                               subjectNavigator.currentPath, "lightning"))
        latitude: weatherStation.weatherService
                  ? weatherStation.weatherService.latitude : ""
        longitude: weatherStation.weatherService
                   ? weatherStation.weatherService.longitude : ""
    }

    WeatherServices.NwpsRiverService {
        id: riverService
        cacheStore: weatherStation.persistentCacheStore
        active: weatherStation.menuOpen && weatherStation.subjectNavigationOpen
                && (SubjectPanelPolicy.needsSource(
                               subjectNavigator.currentPath, "river")
                            || EarthPanelPolicy.needsSource(
                               subjectNavigator.currentPath, "river"))
        latitude: weatherStation.weatherService
                  ? weatherStation.weatherService.latitude : ""
        longitude: weatherStation.weatherService
                   ? weatherStation.weatherService.longitude : ""
    }

    // Shared keyboard-ownership contract. Weather stays usable with the
    // existing shell even before shell-level ownership wiring lands because
    // keyboardActive defaults true and OnDemand never traps desktop typing.
    property bool keyboardActive: true
    property bool keyboardLock: false
    signal keyboardOwnershipRequested()

    property bool menuOpen: false
    property var geometryStore:null
    property var launcherOutput:null
    property rect launcherFace:Qt.rect(0,0,0,0)
    readonly property real respectedDockTop:screen&&launcherOutput&&screen.name===launcherOutput.name?Math.max(0,usbCPatchTopReservation):0
    readonly property alias placementOwner:placement
    // Resize the existing layer only. Full alone releases the right reserve
    // and suppresses the shell dock; regular percentages use regular limits.
    property string chassisLevel: "compact"
    property int customSizeTick: -1
    readonly property var sizeTicks: [0, 33, 67, 100]
    readonly property int sizeTick: customSizeTick >= 0 ? customSizeTick
        : sizeTicks[Math.max(0, ChassisSize.levels.indexOf(chassisLevel))]
    readonly property int viewportWidth: weatherStation.screen && weatherStation.screen.width > 0
        ? weatherStation.screen.width : 2560
    readonly property int viewportHeight: weatherStation.screen && weatherStation.screen.height > 0
        ? weatherStation.screen.height : 1440
    readonly property int regularRightMargin: 20
    readonly property int chassisTopInset: 9
    readonly property int chassisBottomGap: 8
    readonly property int chassisRightMargin:
        chassisLevel === "fullscreen" ? 0 : regularRightMargin
    readonly property var sizeStops: ChassisSize.levels.map((level, index) => {
        const size = ChassisSize.frame(level, viewportWidth, viewportHeight,
            chassisTopInset, chassisBottomGap, regularRightMargin);
        return {tick: sizeTicks[index], label: index === 3 ? "FULL" : level.toUpperCase(),
                width: size.width, height: size.height};
    })
    readonly property var chassisFrame:
        (customSizeTick >= 0 ? ResizeCurve.sample(customSizeTick, sizeStops) : null)
        || ChassisSize.frame(chassisLevel, viewportWidth, viewportHeight,
                             chassisTopInset, chassisBottomGap, chassisRightMargin)
    // Reserve a sliver of surface for the port without moving the ordinary
    // chassis or adding anything to its Wayland input region.
    readonly property var rcaLeftRails: ChassisSize.leftRcaRails(frameHeight,header.height,footer.height,weatherRcaIn.height)
    readonly property bool hdmiLeftFits: frameHeight >= 70
    readonly property int socketLeftGutter: rcaLeftRails || hdmiLeftFits ? 48 : 8
    readonly property int frameWidth: Math.max(1,
        Math.min(chassisFrame.width, viewportWidth - chassisRightMargin - socketLeftGutter - rcaRightGutter))
    readonly property int frameHeight: chassisLevel==="fullscreen"?chassisFrame.height:Math.max(1,Math.min(chassisFrame.height,viewportHeight-respectedDockTop-chassisTopInset-chassisBottomGap))
    property bool patchPlugUnseated: false
    property real jackVisualScale: JackDimensions.normalScale
    function projectAnalogPort(socket,x,y) {
        const p=CordGeometry.mountedPoint(socket,stationBackground.parent,x,y);
        return p ? Qt.point(viewportWidth - width - margins.right + p.x,margins.top + p.y) : null;
    }
    readonly property var weatherRadioPatchJackPointFrame: weatherRadioPatchSocket.visible
        ? CordGeometry.mountedSocketFrame(weatherRadioPatchSocket,weatherRadioPatchSocket.contactCenter,
            (socket,x,y) => weatherStation.projectAnalogPort(socket,x,y)) : null
    readonly property real weatherRadioPatchJackPointAngle: weatherRadioPatchJackPointFrame?.angle ?? 90
    readonly property point weatherRadioPatchJackPoint: weatherRadioPatchSocket.visible
        ? projectAnalogPort(weatherRadioPatchSocket,weatherRadioPatchSocket.acquisitionPoint.x,weatherRadioPatchSocket.acquisitionPoint.y) ?? Qt.point(-1,-1)
        : Qt.point(-1,-1)
    readonly property point weatherRadioPatchJackLipPoint: weatherRadioPatchJackPointFrame?.point ?? Qt.point(-1,-1)

    function requestChassisSize(level) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || ChassisSize.levels.indexOf(level) < 0
                || (level === chassisLevel && customSizeTick < 0)) return false;
        chassisLevel = level;
        customSizeTick = -1;
        return true;
    }
    function requestSizeTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !ResizeCurve.validTick(tick) || tick === sizeTick)
            return false;
        const index = sizeTicks.indexOf(tick);
        if (index >= 0)
            return requestChassisSize(ChassisSize.levels[index]);
        // Preserve exact Full sentinel used by the owning shell.
        chassisLevel = tick > 67 ? "large" : tick > 33 ? "medium" : "compact";
        customSizeTick = tick;
        return true;
    }
    function expandChassis() {
        return requestSizeTick(sizeTicks.find(tick => tick > sizeTick));
    }
    function collapseChassis() {
        return requestSizeTick(sizeTicks.slice().reverse().find(tick => tick < sizeTick));
    }

    // SUBJECTS is the only presentation; the collapsed host unloads it.
    property bool providerDiagnosticsOpen: false
    onMenuOpenChanged: {
        if (!menuOpen)
            providerDiagnosticsOpen = false;
    }
    property bool relationshipFocusModeActive: false
    property bool relationshipFocused: false

    // Collapsed 0x0 PanelWindow must NEVER keep SUBJECTS workspace loaded.
    // The M28-N pilot selects SUBJECTS only on explicit open(), not at init.
    property bool subjectNavigationOpen: false
    property bool contextTerminalRequested: false
    // M32 // Operator/deployer-only opt-in for the separately installed
    // SwayPX QML client. Default OFF keeps ordinary Quickshell independent.
    property bool stageDirectorWatchOptIn: false
    readonly property string stageDirectorWatchStatus:
        stationWatchBridgeGate.bridgeStatus
    // M28-C: subject-native TOOLS launches reuse the ONE root StationTerminal.
    // This is a fixed mode, never a user-supplied shell command.
    property string subjectTerminalMode: "terminal"

    // M31 // Sole SUBJECTS/MEDIA player rectangle for the native Stage
    // Director WATCH v2 client. Coordinates are relative to the original
    // current Weather chassis, not to a screen or native wl_surface.
    // This is READ-ONLY and grants no browser, scene, input or popup rights.
    readonly property rect activeSubjectPlayerViewportRect: {
        const owner = ViewportPolicy.owner(
            menuOpen, subjectNavigationOpen, contextTerminalRequested,
            subjectNavigator.visible, subjectNavigator.liveMediaKind !== "",
            subjectNavigator.indexOpen);
        if (owner === "none")
            return Qt.rect(0, 0, 0, 0);
        const bay = subjectNavigator.activePlayerViewportRect;
        if (!ViewportPolicy.within(
                    bay, subjectNavigator.width, subjectNavigator.height))
            return Qt.rect(0, 0, 0, 0);
        const origin = subjectNavigator.mapToItem(
                           stationBackground, bay.x, bay.y);
        const mapped = Qt.rect(origin.x, origin.y, bay.width, bay.height);
        return ViewportPolicy.within(
                   mapped, stationBackground.width, stationBackground.height)
               ? mapped : Qt.rect(0, 0, 0, 0);
    }
    readonly property bool activeSubjectPlayerViewportValid:
        activeSubjectPlayerViewportRect.width > 0
        && activeSubjectPlayerViewportRect.height > 0
    // Source tokens are tied to the SAME visible viewer as the bounded
    // viewport. Unknown catalog entries can still be inspected in safe mode.
    readonly property string activeSubjectWatchSourceId: {
        if (!activeSubjectPlayerViewportValid)
            return "";
        const id = subjectNavigator.activeWatchSourceId;
        return id === "bbc" || id === "cspan" ? id : "";
    }

    // The gate has NO native protocol import. Its optional source file is
    // evaluated only after an explicit opt-in while SUBJECTS is open.
    // A viewer CLOSE, route change, INDEX change, or terminal takeover
    // propagates the empty rectangle/token to the live native adapter.
    StationWatchBridgeGate {
        id: stationWatchBridgeGate
        optIn: weatherStation.stageDirectorWatchOptIn
        hostOpen: weatherStation.menuOpen
                  && weatherStation.subjectNavigationOpen
                  && !weatherStation.contextTerminalRequested
        viewport: weatherStation.activeSubjectPlayerViewportRect
        sourceId: weatherStation.activeSubjectWatchSourceId
    }

    // The SAME geometry drives the layer-shell input mask and the actual
    // transparent visual opening. Sway owns Kitty's global positioning.
    readonly property real terminalHoleX: modeRail.width + terminalView.visibleBayX
    readonly property real terminalHoleY: header.height + terminalView.visibleBayY
    readonly property real terminalHoleWidth: terminalView.visibleBayWidth
    readonly property real terminalHoleHeight: terminalView.visibleBayHeight
    readonly property bool terminalHoleValid:
        terminalHoleX >= 0 && terminalHoleY >= 0
        && terminalHoleWidth > 0 && terminalHoleHeight > 0
        && terminalHoleX + terminalHoleWidth <= stationBackground.width
        && terminalHoleY + terminalHoleHeight <= stationBackground.height
    readonly property bool terminalHoleActive:
        menuOpen && contextTerminalRequested
        && terminalView.sessionMode === subjectTerminalMode
        && terminalView.terminalState === "VISIBLE"
        && terminalHoleValid

    readonly property bool standardKeysAvailable:
        menuOpen && keyboardActive
        && (!relationshipFocusModeActive || relationshipFocused)

    readonly property string currentContext:
        subjectNavigator.liveHomeKind !== "" ? "HOME"
        : subjectNavigator.liveWeatherKind !== "" ? "WEATHER"
        : subjectNavigator.liveCosmosKind !== "" ? "COSMOS"
        : subjectNavigator.liveEarthKind !== "" ? "EARTH"
        : subjectNavigator.liveMediaKind !== "" ? "MEDIA"
        : subjectNavigator.liveMagickKind !== "" ? "MAGICK"
        : subjectNavigator.liveToolsKind !== "" ? "TOOLS"
        : "SUBJECT INDEX"

    readonly property var officialAlertSummary:
        OfficialAlertPolicy.summary(
            nwsAlertSource && Array.isArray(nwsAlertSource.alertList)
            ? nwsAlertSource.alertList : []
        )
    readonly property bool officialAlertUsingPersistentCache:
        nwsAlertSource && nwsAlertSource.usingPersistentCache === true

    function officialAlertColor(token) {
        switch (String(token || "")) {
        case "red": return Colors.red;
        case "orange": return Colors.orange;
        case "yellow": return Colors.yellow;
        case "cyan": return Colors.cyan;
        default: return Colors.white;
        }
    }

    // Header source indicator follows the selected Main Mode's provider.
    // HOME is an aggregate surface now, so its badge represents both the
    // weather/air-quality stack and the independent NOAA space-weather stack.
    property int sourceStatusClock: 0
    readonly property real runtimeNowMs: {
        sourceStatusClock;
        return Date.now();
    }

    // Read-only view over one shared WeatherService. No diagnostics poller.
    readonly property var weatherDiagnostics:
        ProviderDiagnostics.snapshot({
            ready: weatherService ? weatherService.ready : false,
            loading: weatherService ? weatherService.loading : false,
            activeProvider: weatherService
                            ? weatherService.activeWeatherProvider : "NONE",
            cachedProvider: weatherService
                            ? weatherService.cachedWeatherProvider : "",
            usingCache: weatherService
                        ? weatherService.usingPersistentCurrentCache : false,
            lastUpdated: weatherService ? weatherService.lastUpdated : null,
            selectedPlace: weatherService ? weatherService.selectedPlace : null,
            primaryStatus: weatherService
                           ? weatherService.primaryWeatherStatus : "IDLE",
            fallbackStatus: weatherService
                            ? weatherService.fallbackWeatherStatus : "IDLE",
            fallbackError: weatherService
                           ? weatherService.fallbackWeatherError : "",
            primaryLastSuccessAt: weatherService
                                  ? weatherService.primaryLastSuccessAt : null,
            fallbackLastSuccessAt: weatherService
                                   ? weatherService.fallbackLastSuccessAt : null,
            aqiReady: weatherService ? weatherService.aqiReady : false,
            aqiLoading: weatherService ? weatherService.aqiLoading : false,
            aqiUsingCache: weatherService
                           ? weatherService.usingPersistentAqiCache : false,
            aqiLastUpdated: weatherService
                            ? weatherService.aqiLastUpdated : null,
            aqiError: weatherService
                      ? weatherService.aqiErrorText : "",
            error: weatherService ? weatherService.errorText : ""
        }, runtimeNowMs)

    // The one active SUBJECTS map owns the runtime rows.
    readonly property var currentPageRuntimeRows:
        subjectNavigator.liveMapRuntimeRows
    readonly property var currentPageRuntimeSummary:
        RuntimePolicy.summarizeRows(currentPageRuntimeRows)
    readonly property var subjectSourceBadge:
        SubjectSourceBadge.badgeFor(
            subjectNavigator.currentPath,subjectNavigator.indexOpen,
            weatherRuntimeState,spaceRuntimeState,currentPageRuntimeSummary)

    readonly property var weatherRuntimeSpec:
        RuntimePolicy.sourceSpec("weather-current")
    readonly property var spaceRuntimeSpec:
        RuntimePolicy.sourceSpec("space-core")

    readonly property var weatherRuntimeState: {
        sourceStatusClock;
        return RuntimePolicy.runtimeState(
            weatherRuntimeSpec,
            {
                "active": true,
                "ready": !!weatherService && weatherService.ready,
                "loading": !!weatherService && weatherService.loading,
                "errorText": weatherService
                             ? weatherService.errorText : "",
                "receivedAt": weatherService
                              ? weatherService.lastUpdated : null,
                "usingCache": weatherService
                              ? weatherService.usingPersistentCurrentCache
                              : false
            },
            Date.now()
        );
    }

    readonly property var spaceRuntimeState: {
        sourceStatusClock;
        return RuntimePolicy.runtimeState(
            spaceRuntimeSpec,
            {
                "active": true,
                "ready": !!spaceService && spaceService.ready,
                "loading": !!spaceService && spaceService.loading,
                "errorText": spaceService
                             ? spaceService.errorText : "",
                "receivedAt": spaceService
                              ? spaceService.lastUpdated : null,
                "usingCache": spaceService
                              ? spaceService.usingPersistentCache : false
            },
            Date.now()
        );
    }

    readonly property int weatherAgeMinutes:
        weatherRuntimeState.receivedAgeMs < 0
        ? -1
        : Math.floor(weatherRuntimeState.receivedAgeMs / 60000)

    readonly property int weatherObservationAgeMinutes:
        weatherRuntimeState.observationAgeMs < 0
        ? -1
        : Math.floor(weatherRuntimeState.observationAgeMs / 60000)

    readonly property int spaceAgeMinutes:
        spaceRuntimeState.receivedAgeMs < 0
        ? -1
        : Math.floor(spaceRuntimeState.receivedAgeMs / 60000)

    function compactAge(ageMinutes) {
        return RuntimePolicy.compactAgeMinutes(ageMinutes);
    }

    readonly property string footerSourceStatus:
        "WEATHER " + compactAge(weatherAgeMinutes)
        + " // SPACE " + compactAge(spaceAgeMinutes)

    readonly property bool weatherStale:
        weatherService
        && weatherService.ready
        && (
            String(weatherService.errorText || "").length > 0
            || weatherRuntimeState.freshness === "AGING"
            || weatherRuntimeState.freshness === "STALE"
            || weatherRuntimeState.freshness === "EXPIRED"
        )

    function runtimeExpired(state) {
        if (!state)
            return true;
        const value = String(state.availability || "");
        return value === "OFFLINE"
            || value === "EXPIRED"
            || value === "CACHE_EXPIRED";
    }

    function runtimeCached(state) {
        return state
            && String(state.availability || "").indexOf("CACHE_") === 0;
    }

    function runtimeHeaderText(state, liveLabel) {
        if (!state)
            return "OFFLINE";
        switch (String(state.availability || "")) {
        case "LIVE": return liveLabel;
        case "LIVE_AGING": return "AGING";
        case "LIVE_STALE": return "STALE";
        case "EXPIRED": return "EXPIRED";
        case "CACHE_FRESH": return "CACHE FRESH";
        case "CACHE_AGING": return "CACHE AGING";
        case "CACHE_STALE": return "CACHE STALE";
        case "CACHE_EXPIRED": return "CACHE EXPIRED";
        case "READING": return "READING";
        case "OFFLINE": return "OFFLINE";
        case "WAITING": return "CONNECTING";
        case "INACTIVE": return "INACTIVE";
        default: return liveLabel;
        }
    }

    function runtimeHeaderColor(state, liveColor) {
        switch (RuntimePolicy.statusToken(state)) {
        case "red": return Colors.red;
        case "yellow": return Colors.yellow;
        case "orange": return Colors.orange;
        case "blue": return Colors.blue;
        case "green": return Colors.green;
        case "cyan": return Colors.cyan;
        case "magenta": return Colors.magenta;
        default: return liveColor;
        }
    }

    readonly property bool homeWeatherUsable:
        weatherService && weatherService.ready
        && !runtimeExpired(weatherRuntimeState)
    readonly property bool homeSpaceUsable:
        spaceService && spaceService.ready
        && !runtimeExpired(spaceRuntimeState)
    readonly property bool homeSourceLoading:
        (weatherService && weatherService.loading)
        || (spaceService && spaceService.loading)
    readonly property bool homeSourceError:
        (weatherService
         && String(weatherService.errorText || "").length > 0)
        || (spaceService
            && String(spaceService.errorText || "").length > 0)

    readonly property string sourceStatusText: {
        if (officialAlertSummary.available)
            return officialAlertSummary.headerText
                   + (officialAlertUsingPersistentCache ? " // CACHE" : "");
        if (!subjectNavigator.indexOpen
                && subjectNavigator.liveWeatherKind !== "")
            return weatherDiagnostics.header;
        return subjectSourceBadge.text;
    }
    readonly property string sourceStatusDisplay: sourceStatusText
    readonly property color sourceStatusColor: {
        if (officialAlertSummary.available)
            return officialAlertColor(officialAlertSummary.colorToken);
        if (!subjectNavigator.indexOpen
                && subjectNavigator.liveWeatherKind !== "") {
            if (weatherDiagnostics.currentState === "CACHE"
                    || weatherDiagnostics.currentState === "FALLBACK")
                return Colors.yellow;
            if (weatherDiagnostics.currentState === "OFFLINE")
                return Colors.red;
            if (weatherDiagnostics.currentState === "READING")
                return Colors.orange;
            return Colors.cyan;
        }
        switch (subjectSourceBadge.tone) {
        case "red": return Colors.red;
        case "yellow": return Colors.yellow;
        case "orange": return Colors.orange;
        case "blue": return Colors.blue;
        case "green": return Colors.green;
        case "magenta": return Colors.magenta;
        default: return Colors.cyan;
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: weatherStation.menuOpen
        onTriggered: weatherStation.sourceStatusClock++
    }

    readonly property int rcaRightGutter: Math.max(8,50 - chassisRightMargin)
    readonly property var rcaPatchPorts: weatherRcaIn.patchPorts.concat(weatherRcaOut.patchPorts.map(port=>{
        if (port.connector!=="rca:left" && port.connector!=="rca:right") return port;
        // Video remains a distinct product. Only an already playing,
        // proven Weather-owned radio stream may feed the RCA audio pair.
        const proof=weatherPatchProvenRequest;
        if (!proof || proof!==weatherPatchProofRequest) return port;
        const [peer,,serial]=JSON.parse(proof);
        return Object.assign({},port,{audioSourceSerial:serial,audioSourcePeer:peer});
    }))
    DeckHardware.MediaDeckExternalRcaBank {
        id: weatherRcaIn
        hostId: "weather:in"
        portRole: "in"
        outputScreen: weatherStation.screen
        leftMounted: true
        exposed: weatherStation.menuOpen && stationBackground.visible && !!weatherStation.rcaLeftRails
        wall: stationBackground.x
        railTop: stationBackground.y + (weatherStation.rcaLeftRails?.input ?? 0)
        windowOrigin: Qt.point(weatherStation.viewportWidth - weatherStation.width - weatherStation.margins.right,
            weatherStation.margins.top + weatherStation.usbCPatchTopReservation)
        z: 3
    }

    DeckHardware.MediaDeckExternalRcaBank {
        id: weatherRcaOut
        hostId: "weather:out"
        portRole: "out"
        outputScreen: weatherStation.screen
        leftMounted: true
        exposed: weatherRcaIn.exposed
        wall: weatherRcaIn.wall
        railTop: stationBackground.y + (weatherStation.rcaLeftRails?.output ?? 0)
        windowOrigin: weatherRcaIn.windowOrigin
        z: 3
    }

    readonly property var hdmiPatchPort: {
        // Same 38x11 artwork and exact painted lip as the Control Tray.
        const mouth = CordGeometry.mountedSocketFrame(weatherHdmiOut,weatherHdmiOut.contactCenter,
            (item,x,y) => CordGeometry.mountedPoint(item,weatherHdmiOut.parent,x,y));
        const point = mouth ? Qt.point(weatherRcaIn.windowOrigin.x + mouth.point.x,
            weatherRcaIn.windowOrigin.y + mouth.point.y) : Qt.point(-1,-1);
        const fitted = weatherHdmiOut.visible && weatherHdmiOut.status === Image.Ready && !!screen
            && point.x >= 0 && point.y >= 0 && point.x < screen.width && point.y < screen.height;
        return {id:"weather:hdmi-out",connector:"hdmi",role:"out",screen,point,
            visible:fitted,angle:mouth?.angle ?? 0,seatedMouthDepth:HdmiGeometry.mouthDepth(weatherHdmiOut.paintedHeight)};
    }
    Image {
        id: weatherHdmiOut
        readonly property point contactCenter: Qt.point(width/2,
            HdmiGeometry.outerLip(height,paintedHeight))
        objectName: "weatherStationHdmiOut"
        width: 30.36
        height: 7.776
        x: stationBackground.x - width / 2 - height / 2 + .65
        y: stationBackground.y + 32 - height / 2
        rotation: 90
        visible: weatherStation.menuOpen && stationBackground.visible
            && weatherStation.hdmiLeftFits
        z: 3
        fillMode: Image.PreserveAspectFit
        source: "../../assets/icons/hifi-hdmi-receptacle.svg"
        sourceSize: Qt.size(Math.ceil(width * 2),Math.ceil(height * 2))
        Accessible.role: Accessible.Graphic
        Accessible.name: "Weather Station HDMI output (physical fit only, no signal)"
    }

    implicitWidth: menuOpen ? frameWidth + socketLeftGutter + rcaRightGutter : 0

    implicitHeight: menuOpen ? frameHeight : 0

    visible: true
    color: "transparent"

    exclusiveZone: 0
    // Static before layer-shell connection. Stage Director recognizes this
    // exact host candidate; a namespace alone never authenticates ownership.
    WlrLayershell.namespace: "post-apollo-weather-station"
    WlrLayershell.layer: WlrLayer.Overlay

    // Ordinary Weather use is OnDemand so an open widget never monopolizes
    // keyboard input from normal apps. Preserve Weather's existing Koinoikos
    // selected-menu behavior until the concurrent shell ownership seam is
    // available for the same bounded keyboard-lock wiring as Git/Finance.
    WlrLayershell.keyboardFocus:
        !weatherStation.menuOpen || !weatherStation.keyboardActive
        ? WlrKeyboardFocus.None
        : weatherStation.relationshipFocusModeActive
        ? (weatherStation.relationshipFocused
           ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None)
        : weatherStation.keyboardLock
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.OnDemand
    focusable:
        weatherStation.menuOpen
        && weatherStation.keyboardActive
        && (!weatherStation.relationshipFocusModeActive
            || weatherStation.relationshipFocused)
    surfaceFormat.opaque: false

    anchors {
        top: true
        bottom: false
        right: true
        left: false
    }

    // Match the 9px visible top line of FinanceW, TasksW and TimeW.
    // Only the operator's Tesseract changes size; geometry follows the output.
    Widgets.ManagedTopLeftPlacement {
        id:placement
        widgetId:"weather";geometryStore:weatherStation.geometryStore;outputScreen:weatherStation.screen;open:weatherStation.menuOpen
        // Preserve the authenticated external terminal while it is admitted.
        // Close the terminal before a new widget move; retained pose is stable.
        movable:weatherStation.chassisLevel!=="fullscreen"&&!weatherStation.contextTerminalRequested&&terminalView.terminalState==="IDLE"
        retainPlacement:weatherStation.chassisLevel!=="fullscreen"
        footprint:({width:weatherStation.implicitWidth,height:weatherStation.implicitHeight})
        usableArea:weatherStation.screen?({x:0,y:0,width:weatherStation.viewportWidth,height:Math.max(1,weatherStation.viewportHeight-(weatherStation.chassisLevel==="fullscreen"?0:weatherStation.respectedDockTop))}):null
        useDockAnchor:weatherStation.chassisLevel!=="fullscreen";launcherOutput:weatherStation.launcherOutput;launcherFace:weatherStation.launcherFace
        defaultOrigin:Qt.point(weatherStation.viewportWidth-weatherStation.implicitWidth-weatherStation.chassisRightMargin,weatherStation.chassisTopInset)
        allowedLevels:ChassisSize.levels;storedLevel:weatherStation.customSizeTick<0?weatherStation.chassisLevel:""
        restoreLevel:level=>{weatherStation.chassisLevel=level;weatherStation.customSizeTick=-1;return true;}
    }
    margins {
        top: placement.top
        bottom: 0
        right: Math.max(0,viewportWidth-implicitWidth-placement.left)
        left: 0
    }

    // Mouse can still pass through the Star Map
    // display area while Kitty is visible.
    mask: Region {
        x: stationBackground.x
        width: weatherStation.menuOpen ? weatherStation.frameWidth : 0

        height: weatherStation.menuOpen ? weatherStation.frameHeight : 0

        Region {
            x: stationBackground.x + weatherStation.terminalHoleX

            y: weatherStation.terminalHoleY

            width: weatherStation.terminalHoleActive
                   ? weatherStation.terminalHoleWidth : 0

            height: weatherStation.terminalHoleActive
                    ? weatherStation.terminalHoleHeight : 0

            intersection: Intersection.Subtract
        }
    }

    // The main rail is Tab-only. Plain arrows/HJKL target controls in the
    // CURRENT workspace, never SUBJECTS or the bottom tab rail.
    readonly property alias contentKeyboardSelectorItem: weatherContentKeys

    // Stable keyboard home. Qt can consume Tab as focus-chain navigation
    // before a WindowShortcut, so the anchor handles the shared navigation
    // keys locally while the guarded Shortcut entries remain as fallback.
    Item {
        id: weatherKeyboardAnchor

        anchors.fill: parent
        enabled: weatherStation.standardKeysAvailable
        focus: weatherStation.standardKeysAvailable
        z: -1000

        Keys.priority: Keys.BeforeItem

        Keys.onShortcutOverride: function(event) {
            if (!weatherStation.standardKeysAvailable)
                return;

            if (event.key === Qt.Key_Tab
                    || event.key === Qt.Key_Backtab
                    || event.key === Qt.Key_Escape
                    || ((event.modifiers & Qt.ControlModifier) !== 0
                        && (event.modifiers & (Qt.ShiftModifier | Qt.AltModifier)) === 0
                        && (event.key === Qt.Key_Left
                            || event.key === Qt.Key_Right))
                    || (weatherKeyboardAnchor.activeFocus
                        && event.modifiers === Qt.NoModifier
                        && (event.key === Qt.Key_Left
                            || event.key === Qt.Key_Right
                            || event.key === Qt.Key_Up
                            || event.key === Qt.Key_Down
                            || event.key === Qt.Key_H
                            || event.key === Qt.Key_J
                            || event.key === Qt.Key_K
                            || event.key === Qt.Key_L))) {
                event.accepted = true;
            }
        }

        Keys.onPressed: function(event) {
            if (!weatherStation.standardKeysAvailable)
                return;

            if (event.key === Qt.Key_Escape) {
                weatherStation.handleEscape();
            } else if (event.key === Qt.Key_Tab
                       || event.key === Qt.Key_Backtab) {
                const reverse =
                    event.key === Qt.Key_Backtab
                    || (event.modifiers & Qt.ShiftModifier) !== 0;
                weatherStation.cycleMainMode(reverse ? -1 : 1);
            } else if ((event.modifiers & Qt.ControlModifier) !== 0
                       && (event.modifiers & (Qt.ShiftModifier | Qt.AltModifier)) === 0
                       && (event.key === Qt.Key_Left
                           || event.key === Qt.Key_Right)) {
                weatherStation.cycleBottomSubMode(
                    event.key === Qt.Key_Right ? 1 : -1);
            } else if (event.modifiers === Qt.NoModifier
                    && (event.key === Qt.Key_Left
                        || event.key === Qt.Key_Right
                        || event.key === Qt.Key_Up
                        || event.key === Qt.Key_Down
                        || event.key === Qt.Key_H
                        || event.key === Qt.Key_J
                        || event.key === Qt.Key_K
                        || event.key === Qt.Key_L)) {
                if(!weatherStation.moveContentKey(event.key,event.modifiers))
                    return;
            } else if (event.key === Qt.Key_Return
                       || event.key === Qt.Key_Enter) {
                if(!weatherStation.activateNavigationCursor())
                    return;
            } else {
                return;
            }

            event.accepted = true;
        }
    }

    function handleEscape() {
        // Diagnostics closes first; INDEX returns to its workspace;
        // Escape from the workspace closes the station.
        if (providerDiagnosticsOpen) {
            providerDiagnosticsOpen = false;
            return;
        }
        if (stationChrome.dismissMenus())
            return;
        const action = SubjectDefaultPolicy.escapeAction(subjectNavigator.indexOpen);
        if (action === "workspace")
            subjectNavigator.returnToWorkspace();
        else
            close();
    }

    function restoreWeatherKeyboardFocus() {
        if (weatherStation.standardKeysAvailable) {
            weatherKeyboardAnchor.forceActiveFocus();
            Qt.callLater(function() {
                if(weatherContentKeys.navigationActive)
                    weatherContentKeys.selectInitial();
            });
        }
    }

    onKeyboardActiveChanged: {
        if (weatherStation.menuOpen && weatherStation.keyboardActive)
            Qt.callLater(weatherStation.restoreWeatherKeyboardFocus);
    }

    onRelationshipFocusedChanged: {
        if (weatherStation.menuOpen
                && (!weatherStation.relationshipFocusModeActive
                    || weatherStation.relationshipFocused)) {
            Qt.callLater(weatherStation.restoreWeatherKeyboardFocus);
        }
    }


    // Tab / Shift+Tab alone owns the SUBJECTS main-mode rail.
    function cycleMainMode(direction) {
        subjectNavigator.cycleSubjects(direction);
    }
    function cycleBottomSubMode(direction) {
        // These keys are used by text editors for word navigation. Only
        // the station's actual Qt navigation anchor may consume them.
        if (!standardKeysAvailable || !weatherKeyboardAnchor.activeFocus
                || subjectNavigator.indexOpen)
            return false;
        return subjectNavigator.cycleWorkspaceTab(direction);
    }
    // In INDEX the existing tree retains its own contextual navigation.
    // In normal workspaces arrows/HJKL target the actual visible CONTENT.
    function moveContentKey(key,modifiers) {
        if(!standardKeysAvailable || !weatherKeyboardAnchor.activeFocus)
            return false;
        if(subjectNavigator.indexOpen) {
            if(key===Qt.Key_Up || key===Qt.Key_K)
                {subjectNavigator.moveCursor(-1);return true;}
            if(key===Qt.Key_Down || key===Qt.Key_J)
                {subjectNavigator.moveCursor(1);return true;}
            return false;
        }
        return weatherContentKeys.handleDirectionKey(key,modifiers);
    }
    function moveNavigationCursor(direction) {
        return moveContentKey(direction < 0 ? Qt.Key_Up : Qt.Key_Down,
                              Qt.NoModifier);
    }
    function activateNavigationCursor() {
        if(!standardKeysAvailable || !weatherKeyboardAnchor.activeFocus)
            return false;
        if(subjectNavigator.indexOpen) {
            subjectNavigator.activateCursor();
            return true;
        }
        return weatherContentKeys.activate();
    }

    Connections {
        target: subjectNavigator
        function onCurrentPathChanged() {
            weatherContentKeys.reset();
            Qt.callLater(function() {
                if(weatherContentKeys.navigationActive)
                    weatherContentKeys.selectInitial();
            });
        }
        function onIndexOpenChanged() {
            weatherContentKeys.reset();
            Qt.callLater(function() {
                if(weatherContentKeys.navigationActive)
                    weatherContentKeys.selectInitial();
            });
        }
    }

    Shortcut {
        sequence: "Tab"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.cycleMainMode(1)
    }
    Shortcut {
        sequence: "Shift+Tab"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.cycleMainMode(-1)
    }
    Shortcut {
        sequence: "Ctrl+Left"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.cycleBottomSubMode(-1)
    }
    Shortcut {
        sequence: "Ctrl+Right"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.cycleBottomSubMode(1)
    }
    Shortcut {
        sequence: "Up"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.moveNavigationCursor(-1)
    }
    Shortcut {
        sequence: "Down"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.moveNavigationCursor(1)
    }
    Shortcut {
        sequence: "Return"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.activateNavigationCursor()
    }
    Shortcut {
        sequence: "Enter"
        context: Qt.WindowShortcut
        enabled: weatherStation.standardKeysAvailable
                 && weatherKeyboardAnchor.activeFocus
        onActivated: weatherStation.activateNavigationCursor()
    }

    // U7b-K: a saved HOME panel is an in-widget read-only navigation
    // shortcut, NOT authority to edit bookmarks or operate a provider.
    // Open the original SUBJECTS workspace before considering store state.
    // A late, stale or unreadable favorites snapshot never blocks a safe
    // local view. Preserve the existing Kitty/terminal ownership guards.
    function openSavedHomePanel(route) {
        if (!ExactNavigation.localRouteAllows(route))
            return false;
        if (!menuOpen) open();
        if (!menuOpen || !subjectNavigationOpen || contextTerminalRequested)
            return false;
        return subjectNavigator.chooseRoute(route);
    }

    // Notifications retain historical view tokens but now open native routes.
    function openNotificationView(view) {
        const targets = {
            "home":"home/overview",
            "ground":"weather/ground/full",
            "sky":"weather/conditions/current",
            "space":"cosmos/space-weather/full",
            "map":"earth/maps/full",
            "news":"media/news/full",
            "radio":"media/radio/full",
            "terminal":"tools/terminal/star-map"
        };
        const target = targets[String(view || "")];
        if (!target)
            return false;
        if (!menuOpen)
            open();
        if (!menuOpen || contextTerminalRequested)
            return false;
        return subjectNavigator.chooseRoute(target);
    }

    function open() {
        // A live compositor-backed Kitty actor must not be masked by opening.
        if (terminalView.terminalState !== "IDLE")
            return;
        weatherStation.keyboardOwnershipRequested();
        if (subjectNavigator.indexOpen)
            subjectNavigator.returnToWorkspace();
        subjectNavigationOpen = true;
        menuOpen = true;
        Qt.callLater(weatherStation.restoreWeatherKeyboardFocus);
    }

    function launchSubjectTerminal(mode) {
        // TOOLS owns this routed launch; reuse the single root Kitty actor.
        if (!menuOpen || !subjectNavigationOpen || subjectNavigator.indexOpen
                || contextTerminalRequested
                || terminalView.terminalState !== "IDLE")
            return false;
        const route = subjectNavigator.currentPath;
        const consoleModes = ["home","ground","sky","space","map",
                              "news","radio"];
        const allowed = route === "tools/terminal/star-map"
            ? mode === "terminal"
            : route === "tools/terminal/consoles"
              && consoleModes.indexOf(mode) >= 0;
        if (!allowed || !terminalView.outputName)
            return false;
        subjectTerminalMode = mode;
        contextTerminalRequested = true;
        // The root Terminal is now visible; launch only after geometry
        // binding and terminalMode have adopted the requested identity.
        Qt.callLater(function() {
            if (menuOpen && subjectNavigationOpen && contextTerminalRequested
                    && subjectNavigator.currentPath === route
                    && terminalView.terminalMode === mode) {
                if (!terminalView.openTerminal())
                    contextTerminalRequested = false;
            } else if (terminalView.terminalState === "IDLE") {
                // The route/host changed before the deferred launch.
                // Never strand SUBJECTS behind a blank terminal overlay.
                contextTerminalRequested = false;
            }
        });
        return true;
    }

    // Header SHORTCUT to the existing SUBJECTS STAR MAP route. Navigation
    // must happen first because launchSubjectTerminal guards the owning TOOLS
    // route; neither a second Kitty actor nor a Classic mode may be created.
    function launchHeaderTerminal() {
        if (!menuOpen || !subjectNavigationOpen || contextTerminalRequested
                || terminalView.terminalState !== "IDLE"
                || !terminalView.outputName)
            return false;
        if (!subjectNavigator.chooseRoute("tools/terminal/star-map"))
            return false;
        return launchSubjectTerminal("terminal");
    }

    function closeContextTerminal() {
        terminalView.closeTerminal();
        contextTerminalRequested = false;
    }

    function close() {
        closeContextTerminal();
        // Unload SUBJECTS in the collapsed 0x0 layer-shell host.
        subjectNavigationOpen = false;
        menuOpen = false;
    }

    function toggle() {
        if (menuOpen)
            close();
        else
            open();
    }

    WindowPanelFrame {
        id: stationBackground

        width: weatherStation.frameWidth
        height: weatherStation.frameHeight

        anchors.right: parent.right
        anchors.rightMargin: weatherStation.rcaRightGutter
        anchors.bottom: parent.bottom

        visible: weatherStation.menuOpen

        // Full chassis fill would obscure Kitty through the overlay layer.
        // When the terminal is positioned, four strips paint everywhere
        // EXCEPT the terminal viewport. No cutout while launch is pending.
        fillVisible: !weatherStation.terminalHoleActive
        fillColor: Colors.black
        fillOpacity: 0.96
        borderVisible: true
        borderColor: Colors.cyan
        borderWidth: 1
        radius: 0

        glowVisible: weatherStation.menuOpen
        glowColor: Colors.cyan
        closeGlowSpread: 4
        closeGlowOpacity: relationshipFocusModeActive
                          ? (relationshipFocused ? 0.58 : 0.09) : 0.30
        wideGlowSpread: 14
        wideGlowOpacity: relationshipFocusModeActive
                         ? (relationshipFocused ? 0.20 : 0.02) : 0.10

        DeckHardware.MediaDeckUsbCSocket {
            id: weatherUsbC

            objectName: "weatherStationUsbCSocket"
            width: 33
            height: width * 8 / 34
            x: parent.width - width - 63
            y: -height + .15
            z: 1
            visible: weatherStation.menuOpen && parent.width >= 135
            enabled: false
            source: visible ? "../../assets/icons/hifi-usbc-receptacle.svg" : ""
            Accessible.role: Accessible.Graphic
            Accessible.name: "Weather USB-C receptacle, visual only"
        }

        // A fixed socket over the outside lip, not inside the border or rail.
        DeckHardware.MediaDeckJackSocket {
            id: weatherRadioPatchSocket
            objectName: "weatherStationRadioPatchSocket"
            levelLight: weatherStation.patchPlugUnseated ? "idle" : weatherStation.weatherPatchLevelLight
            readonly property real toolsBottom: subjectNavigator.indexOpen
                ? subjectRailColumn.toolsBottom : workspaceFamilyRailColumn.toolsBottom
            x: leftMountX
            y: modeRail.y + toolsBottom + 8
            portScale: weatherStation.jackVisualScale
                acquisitionPoint: Qt.point(seatGuideOffset,height/2)
            z: 101
            visible: weatherStation.menuOpen && toolsBottom >= 0 && y + height <= stationBackground.height
            enabled: false
            Accessible.name: "Weather Radio patch socket"
        }

        StationChassisCutout {
            id: terminalChassisCutout
            anchors.fill: parent
            visible: weatherStation.terminalHoleActive
            holeX: weatherStation.terminalHoleX
            holeY: weatherStation.terminalHoleY
            holeWidth: weatherStation.terminalHoleWidth
            holeHeight: weatherStation.terminalHoleHeight
            panelColor: Colors.black
            panelOpacity: 0.96
        }

        // ─────────────────────────────────────────
        // HEADER
        // ─────────────────────────────────────────

        // Keep the original 62px boundary for the external Kitty actor.
        Item {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 62
        }

        // Transparent overlay: never paint over the terminal cutout.
        WindowPanelFrame {
            id: stationChrome
            objectName: "weatherStationChrome"
            anchors.fill: parent
            z: 100
            fillVisible: false
            borderVisible: false
            glowVisible: false
            managed: true
            widgetName: "Weather Station"
            widgetHeading: "WEATHER STATION // " + weatherStation.currentContext
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            managedCloseAccessibleName: "Close Weather Station"
            soulExplanation: "Weather subjects, live sources, diagnostics and an explicitly launched terminal. Resize preserves the mapped station."
            prismExplanation: "Cyan identifies the station; magenta identifies its current context. The source badge reports live provider status."
            currentSize: weatherStation.chassisLevel
            sizeOptions: ChassisSize.levels.map(level => ({ id: level, label: level.toUpperCase() }))
            tesseractResizeParent: true
            tesseractResizeProgress: weatherStation.sizeTick
            tesseractResizeStops: weatherStation.sizeStops
            onManagedResizeProgressRequested: tick => weatherStation.requestSizeTick(tick)
            onManagedSizeRequested: level => weatherStation.requestChassisSize(level)
            geometryReady:placement.ready
            positionSupported:placement.movable
            geometryOutputName:weatherStation.screen?weatherStation.screen.name:""
            geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
            managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"weatherPositionDrag"
            managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
            positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
            lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
            onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
            onManagedPositionResetRequested:placement.reset()
            onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
            persistenceSupported:!!weatherStation.geometryStore;persistenceAvailable:placement.saveAvailable
            persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
            onManagedGeometrySaveRequested:replace=>placement.save(replace)
            onManagedCloseRequested: weatherStation.close()
            managedHeaderExtrasItem: headerActions
        }

        Row {
            id: headerActions
            parent: stationChrome.managedHeaderExtrasHost
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            spacing: 8
            width: implicitWidth
            height: 32
            // One context-sensitive launch control replaces the
            // Observatory placeholder. STAR MAP is the existing real
            // TUI; other pages initially get an honest plain console.
            ActionButton {
                id: contextTerminalLaunch
                width: 106
                height: 32
                label: "INDEX"
                labelPixelSize: 11
                contentPadding: 4
                available: weatherStation.menuOpen
                           && terminalView.terminalState === "IDLE"
                           && !weatherStation.contextTerminalRequested
                accentColor: Colors.cyan
                onLeftClicked: {
                    if (subjectNavigator.indexOpen)
                        subjectNavigator.returnToWorkspace();
                    else
                        subjectNavigator.openIndex();
                }
            }

            // The former inactive CLOSE slot is the persistent
            // terminal control: launch STAR MAP while idle and CLOSE
            // the same verified Kitty actor while active. Its right edge
            // stays in the original header position next to the divider.
            ActionButton {
                id: contextTerminalClose
                readonly property bool terminalSessionActive:
                    weatherStation.contextTerminalRequested
                    || terminalView.terminalState !== "IDLE"
                width: 88
                height: 32
                label: terminalSessionActive ? "CLOSE" : "TERMINAL"
                labelPixelSize: 11
                contentPadding: 4
                accentColor: terminalSessionActive ? Colors.red : Colors.cyan
                destructive: terminalSessionActive
                idleForegroundColor: terminalSessionActive ? Colors.red : Colors.cyan
                idleBorderColor: terminalSessionActive ? Colors.red : Colors.cyan
                hoverForegroundColor: terminalSessionActive ? Colors.red : Colors.orange
                hoverBorderColor: terminalSessionActive ? Colors.red : Colors.orange
                idleContentGlowColor: terminalSessionActive ? Colors.red : Colors.cyan
                hoverContentGlowColor: terminalSessionActive ? Colors.red : Colors.orange
                idleSoftGlowColor: terminalSessionActive ? Colors.red : Colors.cyan
                hoverSoftGlowColor: terminalSessionActive ? Colors.red : Colors.orange
                available: weatherStation.menuOpen
                           && (terminalSessionActive
                               || (weatherStation.subjectNavigationOpen
                                   && terminalView.outputName))
                onLeftClicked: {
                    if (terminalSessionActive)
                        weatherStation.closeContextTerminal();
                    else
                        weatherStation.launchHeaderTerminal();
                }
            }

            // Separate the terminal session controls from the live
            // source indicator without stealing the whole header row.
            Rectangle {
                id: terminalHeaderDivider
                width: 2
                height: 25
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.cyan
                opacity: 0.85
            }

            // Inspect the live provider owners without adding another
            // source or hijacking the existing header status indicator.
            DiagnosticsDockButton {
                id: providerDiagnosticsButton
                diagnosticsOpen: weatherStation.providerDiagnosticsOpen
                available: weatherStation.menuOpen
                           && !weatherStation.contextTerminalRequested
                onToggleRequested:
                    weatherStation.providerDiagnosticsOpen =
                        !weatherStation.providerDiagnosticsOpen
            }

            // Live source badge, matching the Git/Finance header grammar.
            // It remains an indicator, not an input control.
            Rectangle {
                id: sourceStatusIndicator

                width: 150
                height: 32
                anchors.verticalCenter: parent.verticalCenter

                color: Colors.dark
                border.width: 1
                border.color: weatherStation.sourceStatusColor

                RectangularShadow {
                    anchors.fill: parent
                    z: -1
                    spread: 4
                    opacity: weatherStation.menuOpen ? 0.54 : 0
                    color: weatherStation.sourceStatusColor
                }

                GohuText {
                    anchors.centerIn: parent
                    text: weatherStation.sourceStatusDisplay
                    font.pixelSize: 11
                    color: weatherStation.sourceStatusColor
                    textFormat: Text.PlainText
                }
            }
        }

        // ─────────────────────────────────────────
        // NAVIGATION
        // ─────────────────────────────────────────

        Rectangle {
            id: modeRail

            anchors.top: header.bottom
            anchors.bottom: footer.top
            anchors.left: parent.left

            // Seven-family workspace and deep INDEX share this rail.
            // Terminal placement stays on this original geometry.
            width: 160

            color: Colors.black

            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right

                width: 2

                color: Colors.cyan
            }

            // Native family rail reuses original 160px geometry.
            // INDEX retains the separate detailed rail.
            StationWorkspaceFamilyRail {
                id: workspaceFamilyRailColumn
                visible: weatherStation.subjectNavigationOpen
                         && !subjectNavigator.indexOpen
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: 14
                navigator: subjectNavigator
            }

            // The existing detailed subject INDEX still uses its rail.
            StationSubjectRail {
                id: subjectRailColumn
                visible: weatherStation.subjectNavigationOpen
                         && subjectNavigator.indexOpen
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: 14
                navigator: subjectNavigator
            }

        }

        // ─────────────────────────────────────────
        // MAIN VIEW
        // ─────────────────────────────────────────

        Rectangle {
            id: mainView

            anchors.top: header.bottom
            anchors.bottom: footer.top
            anchors.left: modeRail.right
            anchors.right: parent.right

            color: weatherStation.contextTerminalRequested
                   ? "transparent" : Colors.black

            clip: true

            StationSubjectNavigator {
                id: subjectNavigator
                opticalCompositeReceiver: weatherStation.opticalCompositeReceiver
                weatherRadioOwner: ownedWeatherRadio
                celestialSource: celestialVisualService
                anchors.fill: parent
                visible: weatherStation.subjectNavigationOpen
                         && weatherStation.menuOpen
                         && !weatherStation.contextTerminalRequested
                enabled: visible
                weatherService: weatherStation.weatherService
                spaceService: weatherStation.spaceService
                nwsAlertSource: weatherStation.nwsAlertSource
                historyService: weatherHistoryService
                seismicSource: seismicService
                lightningSource: lightningService
                riverSource: riverService
                persistentCacheStore: weatherStation.persistentCacheStore
                liveHistoryStore: weatherStation.liveHistoryStore
                eventArchiveStore: weatherStation.eventArchiveStore
                dossierArchiveStore: weatherStation.dossierArchiveStore
                homeFavoritesStore: homeFavoritesStore
                runtimeNowMs: weatherStation.runtimeNowMs
                onTerminalLaunchRequested: function(mode) {
                    weatherStation.launchSubjectTerminal(mode);
                }
            }

            // Visible focus marker belongs strictly to the workspace area.
            // No selection overlay is ever placed on the main mode rail.
            WidgetContentKeyboardNavigator {
                id: weatherContentKeys
                anchors.fill: subjectNavigator
                contentRoot: subjectNavigator
                navigationActive: weatherStation.standardKeysAvailable
                    && weatherKeyboardAnchor.activeFocus
                    && subjectNavigator.visible
                    && !subjectNavigator.indexOpen
                    && !weatherStation.providerDiagnosticsOpen
                    && !weatherStation.contextTerminalRequested
            }

            StationTerminal {
                id: terminalView
                objectName:"weatherStationTerminal"

                anchors.fill: parent
                visible: weatherStation.contextTerminalRequested
                stationOpen: weatherStation.menuOpen
                terminalMode: weatherStation.subjectTerminalMode
                targetScreen: weatherStation.screen
                stationWidth: stationBackground.width
                stationHeight: stationBackground.height
                stationRightMargin: weatherStation.chassisRightMargin
                stationMovedX:weatherStation.chassisRightMargin-weatherStation.margins.right
                stationMovedY:weatherStation.margins.top-weatherStation.chassisTopInset
                stationBottomMargin: 90
                stationHeaderHeight: header.height
                stationRailWidth: modeRail.width
            }

            // Diagnostics is modal inside the Weather content section.
            // Background controls never receive pointer or wheel events
            // when the shared service inspector is open.
            Rectangle {
                id: providerDiagnosticsBackdrop
                anchors.fill: parent
                z: 49
                visible: weatherStation.providerDiagnosticsOpen
                         && !terminalView.visible
                color: Qt.rgba(Colors.black.r, Colors.black.g,
                               Colors.black.b, 0.90)
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    preventStealing: true
                    onPressed: function(mouse) { mouse.accepted = true; }
                    onWheel: function(wheel) { wheel.accepted = true; }
                }
            }

            StationWeatherProviderDiagnostics {
                id: providerDiagnosticsPane
                z: 50
                visible: weatherStation.providerDiagnosticsOpen
                         && !terminalView.visible
                enabled: visible
                width: Math.min(478, parent.width - 24)
                height: Math.min(460, parent.height - 24)
                // Follow the actual diagnostic header button and clamp the
                // popup within Weather's live content viewport.
                readonly property point dropFromButton:
                    providerDiagnosticsButton.mapToItem(parent,
                        providerDiagnosticsButton.width - width,
                        providerDiagnosticsButton.height + 8)
                x: Math.max(12, Math.min(
                       Math.max(12, parent.width - width - 12),
                       dropFromButton.x))
                y: Math.max(12, Math.min(
                       Math.max(12, parent.height - height - 12),
                       dropFromButton.y))
                snapshot: weatherStation.weatherDiagnostics
                onCloseRequested: weatherStation.providerDiagnosticsOpen = false
            }
        }

        // ─────────────────────────────────────────
        // FOOTER
        // ─────────────────────────────────────────

        Rectangle {
            id: footer

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            height: 62

            color: Colors.black

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top

                anchors.leftMargin: 15
                anchors.rightMargin: 15

                height: 2

                color: Colors.cyan
            }

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                anchors.leftMargin: 20

                spacing: 8

                Text {
                    text: "◉"

                    font.family: "GohuFont 11 Nerd Font Mono"

                    font.pixelSize: 16

                    color: Colors.red
                }

                Text {
                    text: weatherStation.footerSourceStatus

                    font.family: "GohuFont 11 Nerd Font Mono"

                    font.pixelSize: 16

                    color: Colors.cyan
                }
            }

            Text {
                anchors.centerIn: parent

                text: "MEDIA BAY // IDLE"

                font.family: "GohuFont 11 Nerd Font Mono"

                font.pixelSize: 16

                color: Colors.white
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter

                anchors.rightMargin: 20

                text: "SUBJECTS"

                font.family: "GohuFont 11 Nerd Font Mono"

                font.pixelSize: 16

                color: Colors.cyan
            }
        }
    }

    Shortcut {
        sequence: "Escape"

        enabled: weatherStation.menuOpen
        onActivated: weatherStation.handleEscape()
    }

    Shortcut {
        sequence: "Meta+Shift+Q"

        enabled: weatherStation.menuOpen

        onActivated: {
            weatherStation.close();
        }
    }
}
