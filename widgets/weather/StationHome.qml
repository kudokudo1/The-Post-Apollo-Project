import QtQuick
import "../../components"
import "StationHomePolicy.js" as StationHomePolicy
import "StationHomeCardProvenancePolicy.js" as CardProvenance
import "StationWeatherSubjectPanelPolicy.js" as SubjectPanelPolicy
import "StationSourceHealthPolicy.js" as SourceHealth
import "StationOfficialAlertPolicy.js" as OfficialAlertPolicy
import "../../services/weather/WeatherHistoryPolicy.js" as HistoryPolicy
import "../../services/weather/WeatherRuntimePolicy.js" as RuntimePolicy
import "WeatherRelationshipPolicy.js" as RelationshipPolicy

Rectangle {
    id: home
    signal routeRequested(string path)

    // Empty route preserves original CLASSIC HOME.
    property string subjectRoute: ""
    property string workspaceSection: ""
    // HOME W3 // HISTORY retains both chart relationships and the seven-day
    // archive in a compact single viewport without wheel scrolling.
    readonly property bool compactHistory:
        subjectRoute === "" && workspaceSection === "history"
    // W23 // HOME workspace only. CLASSIC HOME and WEATHER Overview keep
    // their existing independent headers and layouts.
    readonly property bool homeOverviewWorkspace:
        subjectRoute === "" && workspaceSection === "overview"
    // W24 // Presentation state only. The original HOME instance, data and
    // bottom navigation stay mounted as the middle content changes.
    property string homeInlineMode: "live"
    readonly property bool homeInlineDefault:
        homeOverviewWorkspace && homeInlineMode === "live"
    readonly property string homeInlinePath: "home/"
        + (homeInlineMode === "live" ? "overview" : homeInlineMode)
    readonly property real homeInlineAlertHeight:
        homeInlineDefault && officialAlertSummary.available ? 15 : 0
    // W26 // No empty height sink. Distribute the usable HOME viewport
    // among the original graphs, LIVE readings and AUTO. At the 275px
    // floor, retain W25's legible 72/46/46 minimums. As the viewport
    // grows, prioritize useful plotted area; cap card growth so we do
    // not replace the giant gap with giant mostly empty metric boxes.
    readonly property real homeInlineMinimumGraphHeight: 72
    readonly property real homeInlineMinimumLiveHeight: 46
    readonly property real homeInlineMinimumAutoHeight: 46
    // Hide redundant section headings when a 275px viewport or a real
    // NWS alert needs the space; graph titles and card labels remain.
    readonly property bool homeInlineGraphHeading:
        homeInlineDefault && homeScroll.height >= 290
        && homeInlineAlertHeight === 0
    readonly property bool homeInlineLiveHeading:
        homeInlineDefault
        && (homeScroll.height >= 290 || homeInlineAlertHeight === 0)
    readonly property int homeInlineSectionCount: 5
        + (homeInlineGraphHeading ? 1 : 0)
        + (homeInlineLiveHeading ? 1 : 0)
        + (homeInlineAlertHeight > 0 ? 1 : 0)
    // The LIVE default has five always-visible items: rail, graph row,
    // LIVE row, AUTO heading and AUTO row. Optional titles and alerts
    // each contribute one item plus one column spacing interval.
    readonly property real homeInlineChromeHeight:
        homeContent.y + homeOverviewRail.height
        + autoOverviewTitle.implicitHeight
        + (homeInlineGraphHeading ? relationOverviewTitle.implicitHeight : 0)
        + (homeInlineLiveHeading ? liveOverviewTitle.implicitHeight : 0)
        + homeInlineAlertHeight
        + (homeInlineSectionCount-1)*homeContent.spacing + 1
    readonly property real homeInlineUsableHeight: Math.max(0,
        homeScroll.height - homeInlineChromeHeight)
    readonly property real homeInlineGrowth: Math.max(0,
        homeInlineUsableHeight - homeInlineMinimumGraphHeight
            - homeInlineMinimumLiveHeight - homeInlineMinimumAutoHeight)
    readonly property real homeInlineLiveHeight:
        homeInlineMinimumLiveHeight + Math.min(54,
            Math.floor(homeInlineGrowth * 0.30))
    readonly property real homeInlineAutoHeight:
        homeInlineMinimumAutoHeight + Math.min(24,
            Math.floor(homeInlineGrowth * 0.10))
    readonly property real homeInlineGraphHeight: Math.max(
        homeInlineMinimumGraphHeight,
        homeInlineUsableHeight - homeInlineLiveHeight - homeInlineAutoHeight)
    readonly property real homeInlineSingleHeight:
        Math.max(70,Math.min(128,homeScroll.height
            - homeOverviewRail.height - 36))
    readonly property real homeInlineFocusLead: Math.max(0,
        Math.floor((homeScroll.height - 12 - homeOverviewRail.height
            - 14 - homeInlineSingleHeight - 3*homeContent.spacing) / 2))
    readonly property alias homeQuickItem: homeQuickRow
    readonly property alias homeOverviewGraphItem: homeRelationsRow
    readonly property alias homeAutoTitleItem: autoOverviewTitle
    function chooseHomeInlinePane(path) {
        if(!homeOverviewWorkspace) return;
        const target=String(path||"");
        if(target === "home/overview") homeInlineMode="live";
        else if(target === "home/auto") homeInlineMode="auto";
        else if(target === "home/quick") homeInlineMode="quick";
        else if(target === "home/snapshot") homeInlineMode="snapshot";
    }
    // W16 // WEATHER OVERVIEW: summary and BOTH full-width card groups.
    // Only an actual NWS alert may need extra vertical room.
    readonly property bool fixedWeatherOverview:
        subjectRoute === "weather/overview"
    readonly property bool overviewRequiresScroll:
        fixedWeatherOverview && officialAlertSummary.available
    // W18 // Keep metric cards compact as the viewport grows. The saved
    // height belongs to the weather artwork, forecast and their real bars.
    // W20 // Shorten only the two supporting card rows; do not touch
    // their existing internals or meter heights. Freed space goes to
    // the six-period forecast in the upper WEATHER instrument.
    // W23 // Matching C44 5px divider gap adds 7px to the normal
    // header. Adjust only the two supporting row budgets; 440x275
    // still has its compact 31px rail and 46px cards without panning.
    readonly property real overviewCardRowHeight: Math.max(
        46, Math.min(48, Math.floor(homeScroll.height * 0.15),
        Math.floor(Math.max(0, homeScroll.height - 195) / 2)))
    readonly property real overviewInstrumentHeight: Math.max(
        0, homeScroll.height - weatherOverviewRail.height
           - 2 * overviewCardRowHeight)
    readonly property alias overviewViewportItem: homeScroll
    readonly property alias overviewContentItem: homeContent
    readonly property alias overviewRailItem: weatherOverviewRail
    readonly property alias homeOverviewRailItem: homeOverviewRail
    readonly property alias overviewSummaryItem: weatherOverviewSummary
    readonly property alias overviewSnapshotItem: weatherSnapshotRow
    readonly property alias overviewRelevantItem: weatherRelevantRow
    readonly property bool sourcesWorkspace:
        subjectRoute === "" && (workspaceSection === "sources"
            || workspaceSection === "runtime" || workspaceSection === "health")
    function sectionVisible(section) {
        if (homeOverviewWorkspace) {
            if(section === "header") return true;
            if(homeInlineMode === "live")
                return section === "relations" || section === "snapshot"
                    || section === "relevant";
            return section === (homeInlineMode === "auto"
                ? "relevant" : homeInlineMode);
        }
        if (subjectRoute === "" && workspaceSection !== "") {
            if (section === "header") return true;
            if (workspaceSection === "overview")
                return section !== "runtime" && section !== "health";
            if (sourcesWorkspace)
                return section === "runtime" || section === "health";
            if (workspaceSection === "auto")
                return section === "relevant" || section === "alerts";
            if (workspaceSection === "quick")
                return section === "quick" || section === "relations";
            if (workspaceSection === "snapshot")
                return section === "snapshot" || section === "alerts";
            if (workspaceSection === "history")
                return section === "history" || section === "relations";
            return false;
        }
        return SubjectPanelPolicy.visibleFor("home", subjectRoute, section);
    }
    onWorkspaceSectionChanged: {
        if(workspaceSection === "overview") homeInlineMode="live";
        if (homeScroll) homeScroll.contentY = 0;
    }
    onSubjectRouteChanged: {
        if (homeScroll)
            homeScroll.contentY = 0;
    }

    property var weatherService: null
    property var spaceService: null
    property var nwsAlertSource: null
    property var historyService: null
    property var liveHistoryStore: null
    // Inject only in SUBJECTS. CLASSIC continues without favorites controls.
    // One Weather-root FileView writer owns all durable bookmark updates.
    property var homeFavoritesStore: null
    property real runtimeNowMs: Date.now()

    readonly property int liveHistoryRevision:
        liveHistoryStore ? Number(liveHistoryStore.revision) || 0 : 0

    function liveHistoryScopeKey() {
        const lat = weatherService ? Number(weatherService.latitude) : NaN;
        const lon = weatherService ? Number(weatherService.longitude) : NaN;
        if (!isFinite(lat) || !isFinite(lon))
            return "";
        return lat.toFixed(3) + "|" + lon.toFixed(3);
    }

    function historySuffix(sourceId) {
        liveHistoryRevision;
        if (!liveHistoryStore)
            return " // HISTORY --";
        const scope = liveHistoryScopeKey();
        const count = scope === "" ? 0
            : liveHistoryStore.count(sourceId, scope, runtimeNowMs);
        return " // HISTORY " + count + "/48H";
    }

    readonly property var liveWeatherHistory: {
        liveHistoryRevision;
        const scope = liveHistoryScopeKey();
        return liveHistoryStore && scope !== ""
            ? liveHistoryStore.samples(
                "weather-current", scope, runtimeNowMs
              )
            : [];
    }

    readonly property var liveAqiHistory: {
        liveHistoryRevision;
        const scope = liveHistoryScopeKey();
        return liveHistoryStore && scope !== ""
            ? liveHistoryStore.samples(
                "air-quality", scope, runtimeNowMs
              )
            : [];
    }

    readonly property var aqiHumidityRelation:
        RelationshipPolicy.relationship(
            liveAqiHistory, "aqi",
            liveWeatherHistory, "humidity",
            20 * 60000,
            48
        )

    readonly property var aqiWindRelation:
        RelationshipPolicy.relationship(
            liveAqiHistory, "aqi",
            liveWeatherHistory, "windMph",
            20 * 60000,
            48
        )

    function relationSummary(relation) {
        return "R "
            + RelationshipPolicy.formatCorrelation(
                relation ? relation.correlation : null
              )
            + " // "
            + (relation ? relation.correlationLabel : "NEED ≥4 PAIRS");
    }

    function relationFooter(relation) {
        const count = relation ? Number(relation.count || 0) : 0;
        const span = relation
            ? RelationshipPolicy.spanLabel(relation.spanMs)
            : "0m";
        return "ALIGN ≤20m // " + count + " PAIRS // SPAN " + span
            + " // LINEAR ASSOCIATION ONLY, NOT CAUSATION";
    }

    readonly property var runtimeRows: [
        RuntimePolicy.displayRow(
            "weather-current",
            {
                "active": true,
                "ready": !!weatherService && weatherService.ready,
                "loading": !!weatherService && weatherService.loading,
                "errorText": weatherService ? weatherService.errorText : "",
                "receivedAt": weatherService ? weatherService.lastUpdated : null,
                "usingCache": weatherService
                              ? weatherService.usingPersistentCurrentCache
                              : false,
                "detail": (
                    weatherService
                    && String(weatherService.observationTime || "") !== ""
                    ? "PROVIDER OBS CLOCK "
                      + weatherService.observationTime
                    : "CURRENT CONDITIONS"
                ) + home.historySuffix("weather-current")
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "weather-forecast",
            {
                "active": true,
                "ready": !!weatherService && weatherService.forecastReady,
                "loading": !!weatherService && weatherService.loading,
                "errorText": weatherService ? weatherService.errorText : "",
                "receivedAt": weatherService
                              ? weatherService.forecastLastUpdated : null,
                "usingCache": weatherService
                              ? weatherService.usingPersistentForecastCache
                              : false,
                "detail": "FETCH TIME // PROVIDER ISSUE TIME NOT EXPOSED"
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "air-quality",
            {
                "active": true,
                "ready": !!weatherService && weatherService.aqiReady,
                "loading": !!weatherService && weatherService.aqiLoading,
                "errorText": weatherService
                             ? weatherService.aqiErrorText : "",
                "receivedAt": weatherService
                              ? weatherService.aqiLastUpdated : null,
                "usingCache": weatherService
                              ? weatherService.usingPersistentAqiCache
                              : false,
                "detail": (
                    weatherService
                    && String(weatherService.airQualitySourceTime || "") !== ""
                    ? "SOURCE CLOCK "
                      + weatherService.airQualitySourceTime
                    : "AQI + POLLEN"
                ) + home.historySuffix("air-quality")
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "space-core",
            {
                "active": true,
                "ready": !!spaceService && spaceService.ready,
                "loading": !!spaceService && spaceService.loading,
                "errorText": spaceService ? spaceService.errorText : "",
                "receivedAt": spaceService ? spaceService.lastUpdated : null,
                "usingCache": spaceService
                              ? spaceService.usingPersistentCache : false
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "nws-alerts",
            {
                "active": !!nwsAlertSource && nwsAlertSource.configured,
                "ready": !!nwsAlertSource && nwsAlertSource.ready,
                "loading": !!nwsAlertSource && nwsAlertSource.loading,
                "errorText": nwsAlertSource
                             ? nwsAlertSource.errorText : "",
                "receivedAt": nwsAlertSource
                              ? nwsAlertSource.lastUpdated : null,
                "usingCache": nwsAlertSource
                              ? nwsAlertSource.usingPersistentCache : false,
                "detail": nwsAlertSource && nwsAlertSource.configured
                          ? "PINNED POINT" : "NOT CONFIGURED"
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "home-history",
            {
                "active": !!historyService && historyService.active,
                "ready": !!historyService && historyService.ready,
                "loading": !!historyService && historyService.loading,
                "errorText": historyService
                             ? historyService.errorText : "",
                "receivedAt": historyService
                              ? historyService.lastUpdated : null,
                "detail": "HISTORICAL FORECAST"
            },
            runtimeNowMs
        )
    ]

    readonly property bool historyReady:
        historyService && historyService.ready
    readonly property var historyDaily:
        historyReady ? historyService.daily : []
    readonly property var historySameHour:
        historyReady ? historyService.sameHour : null
    readonly property var historySummary:
        historyReady ? historyService.summary
                     : ({
                           days: 0, maxHighF: -999, minLowF: -999,
                           avgHighF: -999, avgLowF: -999,
                           precipitationIn: 0, wetDays: 0,
                           maxPrecipIn: -1, maxPrecipDate: ""
                       })


    readonly property var officialAlertSummary:
        OfficialAlertPolicy.summary(
            nwsAlertSource && Array.isArray(nwsAlertSource.alertList)
            ? nwsAlertSource.alertList : []
        )

    readonly property bool weatherReady:
        weatherService && weatherService.ready
    readonly property bool aqiReady:
        weatherService && weatherService.aqiReady
    readonly property bool spaceReady:
        spaceService && spaceService.ready
    readonly property bool spacePartial:
        spaceService
        && !spaceService.ready
        && (
            spaceService.kpReady
            || spaceService.solarWindReady
            || spaceService.magneticFieldReady
            || spaceService.solarFluxReady
        )

    readonly property real temperatureValue:
        weatherReady ? Number(weatherService.tempF) : 0
    readonly property real humidityValue:
        weatherReady ? Number(weatherService.humidity) : 0
    readonly property real windValue:
        weatherReady ? Number(weatherService.windMph) : 0
    readonly property real aqiValue:
        aqiReady ? Number(weatherService.aqi) : 0
    readonly property real uvValue:
        weatherReady ? Number(weatherService.uvIndex) : -1
    readonly property real kpValue:
        spaceService && spaceService.kpReady
        ? Number(spaceService.kp) : 0

    readonly property var nextForecast:
        weatherService
        && Array.isArray(weatherService.hourlyForecast)
        && weatherService.hourlyForecast.length > 0
        ? weatherService.hourlyForecast[0]
        : null

    readonly property real nextRainChance:
        nextForecast && Number(nextForecast.chanceRain) >= 0
        ? Number(nextForecast.chanceRain) : 0

    property double relevanceClockMs: Date.now()

    readonly property int weatherAgeMinutes: {
        relevanceClockMs;

        if (!weatherService || !weatherService.ready)
            return -1;

        const stamp = weatherService.lastUpdated;
        if (!stamp || typeof stamp.getTime !== "function")
            return -1;

        const millis = stamp.getTime();
        if (!isFinite(millis) || millis <= 0)
            return -1;

        return Math.max(
            0,
            Math.floor((relevanceClockMs - millis) / 60000)
        );
    }

    readonly property bool weatherStale:
        weatherReady
        && (
            String(weatherService.errorText || "").length > 0
            || weatherAgeMinutes >= 20
        )

    // Space feeds have different natural cadences. Kp is reported in
    // three-hour bins, solar-wind/IMF summaries are near-real-time, and
    // F10.7 is a daily observation. Use source-specific age windows with
    // slack instead of falsely applying one freshness threshold to all four.
    readonly property int kpStaleAfterMinutes: 360
    readonly property int solarWindStaleAfterMinutes: 45
    readonly property int magneticFieldStaleAfterMinutes: 45
    readonly property int solarFluxStaleAfterMinutes: 2160

    function sourceAgeMinutes(value) {
        relevanceClockMs;

        let raw = String(value || "").trim();
        if (!raw)
            return -1;

        raw = raw.replace(" ", "T");

        if (!/(Z|[+\-]\d{2}:?\d{2})$/i.test(raw))
            raw += "Z";

        const millis = Date.parse(raw);
        if (!isFinite(millis) || millis <= 0)
            return -1;

        return Math.max(
            0,
            Math.floor((relevanceClockMs - millis) / 60000)
        );
    }

    function dateMillis(value) {
        if (!value || typeof value.getTime !== "function")
            return -1;
        const millis = value.getTime();
        return isFinite(millis) && millis > 0 ? millis : -1;
    }

    readonly property int kpAgeMinutes:
        spaceService && spaceService.kpReady
        ? sourceAgeMinutes(spaceService.kpTime) : -1
    readonly property int solarWindAgeMinutes:
        spaceService && spaceService.solarWindReady
        ? sourceAgeMinutes(spaceService.solarWindTime) : -1
    readonly property int magneticFieldAgeMinutes:
        spaceService && spaceService.magneticFieldReady
        ? sourceAgeMinutes(spaceService.magneticFieldTime) : -1
    readonly property int solarFluxAgeMinutes:
        spaceService && spaceService.solarFluxReady
        ? sourceAgeMinutes(spaceService.solarFluxTime) : -1

    readonly property bool spaceStale:
        (kpAgeMinutes >= kpStaleAfterMinutes)
        || (solarWindAgeMinutes >= solarWindStaleAfterMinutes)
        || (magneticFieldAgeMinutes >= magneticFieldStaleAfterMinutes)
        || (solarFluxAgeMinutes >= solarFluxStaleAfterMinutes)

    readonly property string spaceStaleDetail: {
        const parts = [];

        if (kpAgeMinutes >= kpStaleAfterMinutes)
            parts.push("KP " + kpAgeMinutes + "m");
        if (solarWindAgeMinutes >= solarWindStaleAfterMinutes)
            parts.push("WIND " + solarWindAgeMinutes + "m");
        if (magneticFieldAgeMinutes >= magneticFieldStaleAfterMinutes)
            parts.push("IMF " + magneticFieldAgeMinutes + "m");
        if (solarFluxAgeMinutes >= solarFluxStaleAfterMinutes)
            parts.push("F10.7 " + solarFluxAgeMinutes + "m");

        return parts.length > 0
               ? "STALE // " + parts.join(" // ")
               : "";
    }

    // One read-only view over the services already mounted by Weather.
    // It never starts a provider itself. Space freshness uses provider sample
    // age; Weather/AQI use their receive-success clocks.
    readonly property var sourceHealthRows:
        SourceHealth.buildCoreSources({
            "nowMs": relevanceClockMs,
            "weather": {
                "id": "weather",
                "title": "WEATHER",
                "provider": weatherService
                    ? weatherService.usingPersistentCurrentCache
                      ? "CACHE // " + (
                          weatherService.cachedWeatherProvider === "OPEN_METEO"
                          ? "OPEN-METEO" : "WTTR.IN")
                      : weatherService.activeWeatherProvider === "OPEN_METEO"
                      ? "OPEN-METEO" : "WTTR.IN"
                    : "NO SERVICE",
                "cached": weatherService
                          ? weatherService.usingPersistentCurrentCache : false,
                "fallback": weatherService
                            ? weatherService.activeWeatherProvider === "OPEN_METEO"
                              && !weatherService.usingPersistentCurrentCache
                            : false,
                "ready": weatherReady,
                "loading": weatherService ? weatherService.loading : false,
                "error": weatherService ? weatherService.errorText : "NO SERVICE",
                "lastSuccessMs":
                    dateMillis(weatherService ? weatherService.lastUpdated : null),
                "sampleAgeMinutes": -1,
                "staleAfterMinutes": 20
            },
            "aqi": {
                "id": "aqi",
                "title": "AIR QUALITY",
                "provider": "OPEN-METEO",
                "cached": weatherService
                          ? weatherService.usingPersistentAqiCache : false,
                "ready": aqiReady,
                "loading": weatherService ? weatherService.aqiLoading : false,
                "error": weatherService ? weatherService.aqiErrorText : "NO SERVICE",
                "lastSuccessMs":
                    dateMillis(weatherService ? weatherService.aqiLastUpdated : null),
                "sampleAgeMinutes": -1,
                "staleAfterMinutes": 20
            },
            "kp": {
                "id": "kp",
                "title": "KP INDEX",
                "provider": "NOAA SWPC",
                "ready": spaceService ? spaceService.kpReady : false,
                "loading": spaceService ? spaceService.kpLoading : false,
                "error": spaceService ? spaceService.kpErrorText : "NO SERVICE",
                "lastSuccessMs":
                    dateMillis(spaceService ? spaceService.kpLastUpdated : null),
                "sampleAgeMinutes": kpAgeMinutes,
                "staleAfterMinutes": kpStaleAfterMinutes
            },
            "solarWind": {
                "id": "solar-wind",
                "title": "SOLAR WIND",
                "provider": "NOAA SWPC",
                "ready": spaceService ? spaceService.solarWindReady : false,
                "loading": spaceService ? spaceService.solarWindLoading : false,
                "error": spaceService ? spaceService.solarWindErrorText : "NO SERVICE",
                "lastSuccessMs":
                    dateMillis(spaceService ? spaceService.solarWindLastUpdated : null),
                "sampleAgeMinutes": solarWindAgeMinutes,
                "staleAfterMinutes": solarWindStaleAfterMinutes
            },
            "magneticField": {
                "id": "imf",
                "title": "IMF",
                "provider": "NOAA SWPC",
                "ready": spaceService ? spaceService.magneticFieldReady : false,
                "loading": spaceService ? spaceService.magneticFieldLoading : false,
                "error": spaceService ? spaceService.magneticFieldErrorText : "NO SERVICE",
                "lastSuccessMs":
                    dateMillis(spaceService ? spaceService.magneticFieldLastUpdated : null),
                "sampleAgeMinutes": magneticFieldAgeMinutes,
                "staleAfterMinutes": magneticFieldStaleAfterMinutes
            },
            "solarFlux": {
                "id": "solar-flux",
                "title": "F10.7 FLUX",
                "provider": "NOAA SWPC",
                "ready": spaceService ? spaceService.solarFluxReady : false,
                "loading": spaceService ? spaceService.solarFluxLoading : false,
                "error": spaceService ? spaceService.solarFluxErrorText : "NO SERVICE",
                "lastSuccessMs":
                    dateMillis(spaceService ? spaceService.solarFluxLastUpdated : null),
                "sampleAgeMinutes": solarFluxAgeMinutes,
                "staleAfterMinutes": solarFluxStaleAfterMinutes
            }
        })

    // HOME tracks only session-local deltas between completed provider
    // observations. The services remain the single owners of fetching.
    property bool weatherTrendSeeded: false
    property real previousTemperatureF: 0
    property real previousPressureHpa: 0
    property real previousRainChance: 0
    property real temperatureDelta: 0
    property real pressureDelta: 0
    property real rainChanceDelta: 0

    property bool aqiTrendSeeded: false
    property real previousAqi: 0
    property real aqiDelta: 0

    property bool kpTrendSeeded: false
    property real previousKp: 0
    property real kpDelta: 0

    property bool solarWindTrendSeeded: false
    property real previousSolarWind: 0
    property real solarWindDelta: 0

    property bool bzTrendSeeded: false
    property real previousBz: 0
    property real bzDelta: 0

    property var watchItems: []
    property var activeWatchIds: []
    readonly property var pinnedCardRows: CardProvenance.pinnedRows(
        homeFavoritesStore ? homeFavoritesStore.cardKeys : [], watchItems
    )

    function finiteNumber(value, fallback) {
        const number = Number(value);
        return isFinite(number) ? number : fallback;
    }

    function historyTemp(value) {
        const number = Number(value);
        return isFinite(number) && number > -900
               ? Math.round(number) + "°F" : "--°F";
    }

    function historyPrecip(value) {
        const number = Number(value);
        return isFinite(number) && number >= 0
               ? number.toFixed(2) + " in" : "-- in";
    }

    function historyDateLabel(value) {
        const text = String(value || "");
        const match = text.match(/^(\d{4})-(\d{2})-(\d{2})$/);
        return match ? match[2] + "/" + match[3] : "--/--";
    }

    function historyDelta(current, past, suffix, digits) {
        const value = HistoryPolicy.signedDelta(current, past, digits);
        return value === "--" ? "--" : value + suffix;
    }

    function clamp01(value) {
        const number = Number(value);
        if (!isFinite(number))
            return 0;
        return Math.max(0, Math.min(1, number));
    }

    function currentNowMinutes() {
        const now = new Date(relevanceClockMs);
        return now.getHours() * 60 + now.getMinutes();
    }

    function buildRelevanceInput() {
        return {
            "weatherReady": weatherReady,
            "weatherStale": weatherStale,
            "weatherAgeMinutes": weatherAgeMinutes,
            "weatherError":
                weatherService ? weatherService.errorText : "",
            "aqiReady": aqiReady,
            "aqiError":
                weatherService ? weatherService.aqiErrorText : "",
            "spaceReady": spaceReady,
            "spacePartial": spacePartial,
            "spaceStale": spaceStale,
            "spaceStaleDetail": spaceStaleDetail,
            "spaceError": spaceService ? spaceService.errorText : "",

            "temperatureF":
                weatherService ? weatherService.tempF : -999,
            "humidity":
                weatherService ? weatherService.humidity : -1,
            "windMph":
                weatherService ? weatherService.windMph : -1,
            "windDirection":
                weatherService ? weatherService.windDirection : "",
            "condition":
                weatherService ? weatherService.condition : "",
            "pressureHpa":
                weatherService ? weatherService.pressureHpa : -1,
            "visibilityMiles":
                weatherService ? weatherService.visibilityMiles : -1,
            "cloudCover":
                weatherService ? weatherService.cloudCover : -1,
            "uvIndex":
                weatherService ? weatherService.uvIndex : -1,

            "aqi": weatherService ? weatherService.aqi : -1,
            "aqiLabel":
                weatherService ? weatherService.aqiLabel : "",
            "pm25":
                weatherService ? weatherService.pm25 : -1,

            "hourlyForecast":
                weatherService ? weatherService.hourlyForecast : [],
            "dailyForecast":
                weatherService ? weatherService.dailyForecast : [],

            "kp": spaceService ? spaceService.kp : -1,
            "kpLabel":
                spaceService ? spaceService.kpLabel : "",
            "solarWindSpeed":
                spaceService ? spaceService.solarWindSpeed : -1,
            "bz":
                spaceService && spaceService.magneticFieldReady
                ? spaceService.magneticFieldBz : 999,
            "bt":
                spaceService && spaceService.magneticFieldReady
                ? spaceService.magneticFieldBt : -1,
            "solarFlux":
                spaceService && spaceService.solarFluxReady
                ? spaceService.solarFlux : -1,

            "temperatureDelta":
                weatherTrendSeeded ? temperatureDelta : 0,
            "pressureDelta":
                weatherTrendSeeded ? pressureDelta : 0,
            "rainChanceDelta":
                weatherTrendSeeded ? rainChanceDelta : 0,
            "aqiDelta":
                aqiTrendSeeded ? aqiDelta : 0,
            "kpDelta":
                kpTrendSeeded ? kpDelta : 0,
            "solarWindDelta":
                solarWindTrendSeeded ? solarWindDelta : 0,
            "bzDelta":
                bzTrendSeeded ? bzDelta : 0,

            "nowMinutes": currentNowMinutes()
        };
    }

    function refreshWatch() {
        const next = StationHomePolicy.rankRelevant(
            buildRelevanceInput(),
            activeWatchIds,
            3
        );

        watchItems = next;

        const ids = [];
        for (let i = 0; i < next.length; i++) {
            if (Number(next[i].rank) > 0)
                ids.push(String(next[i].id || ""));
        }
        activeWatchIds = ids;
    }

    function captureWeatherSnapshot() {
        if (!weatherReady) {
            weatherTrendSeeded = false;
            refreshWatch();
            return;
        }

        const temp = finiteNumber(weatherService.tempF, -999);
        const pressure = finiteNumber(weatherService.pressureHpa, -1);
        const rain = nextForecast
                     ? finiteNumber(nextForecast.chanceRain, -1)
                     : -1;

        if (weatherTrendSeeded) {
            temperatureDelta =
                temp > -900 && previousTemperatureF > -900
                ? temp - previousTemperatureF : 0;
            pressureDelta =
                pressure >= 0 && previousPressureHpa >= 0
                ? pressure - previousPressureHpa : 0;
            rainChanceDelta =
                rain >= 0 && previousRainChance >= 0
                ? rain - previousRainChance : 0;
        }

        previousTemperatureF = temp;
        previousPressureHpa = pressure;
        previousRainChance = rain;
        weatherTrendSeeded = true;
        refreshWatch();
    }

    function captureAqiSnapshot() {
        if (!aqiReady) {
            aqiTrendSeeded = false;
            refreshWatch();
            return;
        }

        const current = finiteNumber(weatherService.aqi, -1);
        if (aqiTrendSeeded && current >= 0 && previousAqi >= 0)
            aqiDelta = current - previousAqi;

        previousAqi = current;
        aqiTrendSeeded = true;
        refreshWatch();
    }

    function captureKpSnapshot() {
        if (!spaceService || !spaceService.kpReady) {
            kpTrendSeeded = false;
            refreshWatch();
            return;
        }

        const current = finiteNumber(spaceService.kp, -1);
        if (kpTrendSeeded && current >= 0 && previousKp >= 0)
            kpDelta = current - previousKp;

        previousKp = current;
        kpTrendSeeded = true;
        refreshWatch();
    }

    function captureSolarWindSnapshot() {
        if (!spaceService || !spaceService.solarWindReady) {
            solarWindTrendSeeded = false;
            refreshWatch();
            return;
        }

        const current = finiteNumber(
            spaceService.solarWindSpeed,
            -1
        );
        if (solarWindTrendSeeded
                && current >= 0
                && previousSolarWind >= 0) {
            solarWindDelta = current - previousSolarWind;
        }

        previousSolarWind = current;
        solarWindTrendSeeded = true;
        refreshWatch();
    }

    function captureBzSnapshot() {
        if (!spaceService || !spaceService.magneticFieldReady) {
            bzTrendSeeded = false;
            refreshWatch();
            return;
        }

        const current = finiteNumber(
            spaceService.magneticFieldBz,
            999
        );
        if (bzTrendSeeded && current < 900 && previousBz < 900)
            bzDelta = current - previousBz;

        previousBz = current;
        bzTrendSeeded = true;
        refreshWatch();
    }

    function uvLabel(value) {
        const number = Number(value);
        if (!isFinite(number) || number < 0)
            return "UNKNOWN";
        if (number >= 8)
            return "VERY HIGH";
        if (number >= 6)
            return "HIGH";
        if (number >= 3)
            return "MODERATE";
        return "LOW";
    }

    function sourceAccent(source) {
        const key = String(source || "");
        if (key === "ground")
            return Colors.green;
        if (key === "space")
            return Colors.magenta;
        if (key === "sky")
            return Colors.cyan;
        return Colors.orange;
    }

    function sourceMeterFill(source) {
        const key = String(source || "");
        if (key === "ground")
            return Colors.green;
        if (key === "space")
            return Colors.magenta;
        return Colors.orange;
    }

    function healthAccent(token) {
        switch (String(token || "")) {
        case "red": return Colors.red;
        case "orange": return Colors.orange;
        case "yellow": return Colors.yellow;
        case "magenta": return Colors.magenta;
        case "cyan": return Colors.cyan;
        default: return Colors.white;
        }
    }

    function officialAlertColor(token) {
        switch (String(token || "")) {
        case "red": return Colors.red;
        case "orange": return Colors.orange;
        case "yellow": return Colors.yellow;
        case "cyan": return Colors.cyan;
        default: return Colors.white;
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: true

        onTriggered: {
            home.relevanceClockMs = Date.now();
            home.refreshWatch();
        }
    }

    Connections {
        target: home.weatherService

        function onReadyChanged() {
            if (home.weatherReady)
                home.captureWeatherSnapshot();
            else {
                home.weatherTrendSeeded = false;
                home.refreshWatch();
            }
        }

        function onLastUpdatedChanged() {
            home.captureWeatherSnapshot();
        }

        function onAqiReadyChanged() {
            if (home.aqiReady)
                home.captureAqiSnapshot();
            else {
                home.aqiTrendSeeded = false;
                home.refreshWatch();
            }
        }

        function onAqiLastUpdatedChanged() {
            home.captureAqiSnapshot();
        }

        function onErrorTextChanged() {
            home.refreshWatch();
        }

        function onAqiErrorTextChanged() {
            home.refreshWatch();
        }
    }

    Connections {
        target: home.spaceService

        function onKpTimeChanged() {
            home.captureKpSnapshot();
        }

        function onSolarWindTimeChanged() {
            home.captureSolarWindSnapshot();
        }

        function onMagneticFieldTimeChanged() {
            home.captureBzSnapshot();
        }

        function onReadyChanged() {
            home.refreshWatch();
        }

        function onErrorTextChanged() {
            home.refreshWatch();
        }
    }

    Component.onCompleted: {
        relevanceClockMs = Date.now();

        if (weatherReady)
            captureWeatherSnapshot();
        if (aqiReady)
            captureAqiSnapshot();
        if (spaceService && spaceService.kpReady)
            captureKpSnapshot();
        if (spaceService && spaceService.solarWindReady)
            captureSolarWindSnapshot();
        if (spaceService && spaceService.magneticFieldReady)
            captureBzSnapshot();

        refreshWatch();
    }

    color: Colors.black

    // W6 // Final HOME SERVICES uses the same fixed terminal dashboard.
    // The original HOME content stays intact for other workspaces and CLASSIC.
    // The six source-health cards retain their original title/state/details.
    StationServicesConsole {
        id: homeServices
        objectName: "home-w6-services-console"
        anchors.fill: parent
        visible: home.sourcesWorkspace
        familyLabel: "HOME"
        statusScope: "HOME // CORE SOURCES"
        runtimeRows: home.runtimeRows
        homeCards: true
        customCards: home.sourceHealthRows.map(function(row) {
            return {
                label: row.title,
                value: row.state,
                detail: row.detail,
                footer: row.footer,
                color: home.healthAccent(row.accent)
            };
        })
    }

    Flickable {
        id: homeScroll
        objectName: "home-w3-content-scroll"
        visible: !home.sourcesWorkspace
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: !home.compactHistory && !home.homeOverviewWorkspace
                     && (!home.fixedWeatherOverview
                         || home.overviewRequiresScroll)
        contentWidth: width
        contentHeight: (home.homeOverviewWorkspace ||
            (home.fixedWeatherOverview && !home.overviewRequiresScroll))
            ? height : Math.max(
            height,
            homeContent.y + homeContent.implicitHeight
                + (home.compactHistory ? 4 : 24)
        )

        Column {
            id: homeContent
            objectName: "home-w3-content-column"
            x: home.fixedWeatherOverview ? 3
               : home.homeOverviewWorkspace ? 6 : 24
            y: home.fixedWeatherOverview ? 0
               : home.homeOverviewWorkspace ? 6
               : (home.compactHistory ? 5 : 24)
            width: Math.max(0, homeScroll.width
                -(home.fixedWeatherOverview ? 6
                  : home.homeOverviewWorkspace ? 12 : 48))
            spacing: home.fixedWeatherOverview ? 0
                     : home.homeOverviewWorkspace ? 3
                     : (home.compactHistory ? 3 : 14)

        Row {
            visible: home.sectionVisible("header") && !home.fixedWeatherOverview
                     && !home.homeOverviewWorkspace
            width: parent.width
            height: home.compactHistory ? 22 : 28

            GohuText {
                anchors.verticalCenter: parent.verticalCenter
                visible: home.subjectRoute === ""
                text: "⌂  HOME"
                font.pixelSize: home.compactHistory ? 19 : 24
                color: Colors.magenta
            }

            GohuText {
                anchors.verticalCenter: parent.verticalCenter
                visible: home.subjectRoute !== ""
                text: "⌂  WEATHER"
                font.pixelSize: 24
                color: Colors.cyan
            }

            Item {
                width: parent.width - 255
                height: 1
            }

            GohuText {
                anchors.verticalCenter: parent.verticalCenter
                text: home.compactHistory
                      || home.subjectRoute.indexOf("weather/history/") === 0
                      ? "WEATHER HISTORY"
                      : home.sourcesWorkspace ? "SOURCE DIRECTORY" : "AUTO SNAPSHOT"
                font.pixelSize: 12
                color: Colors.orange
            }
        }

        // W24 // HOME top buttons switch the center presentation without
        // redirecting the workspace or replacing any source or control.
        StationSubjectOverviewRail {
            id: homeOverviewRail
            objectName: "home-w23-overview-top-rail"
            visible: home.homeOverviewWorkspace
            width: parent.width
            titleText: "HOME // OVERVIEW"
            selectedPath: home.homeInlinePath
            routes: [
                {label:"LIVE",path:"home/overview"},
                {label:"AUTO",path:"home/auto"},
                {label:"QUICK",path:"home/quick"},
                {label:"SNAPSHOT",path:"home/snapshot"}
            ]
            onRouteRequested: function(path) {
                home.chooseHomeInlinePane(path)
            }
        }

        // Focused HOME tabs use one existing row and center it vertically.
        Item {
            objectName: "home-w24-focus-centering"
            visible: home.homeOverviewWorkspace && !home.homeInlineDefault
            width: parent.width
            height: visible ? home.homeInlineFocusLead : 0
        }

        // Never let a real NWS alert disappear merely to prevent scrolling.
        // The default HOME first view shows its event/severity in one line.
        GohuText {
            objectName: "home-w24-live-alert-strip"
            visible: home.homeInlineAlertHeight > 0
            width: parent.width
            height: visible ? home.homeInlineAlertHeight : 0
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 9
            elide: Text.ElideRight
            color: Colors.orange
            text: "NWS ALERT // " + home.officialAlertSummary.event
                + " // " + home.officialAlertSummary.severity
        }

        // W21 // C44-style long, real route buttons with a cyan divider.
        // Its height participates in the fixed one-page layout budget.
        StationSubjectOverviewRail {
            id: weatherOverviewRail
            objectName: "weather-w21-overview-top-rail"
            visible: home.fixedWeatherOverview
            width: parent.width
            titleText: "WEATHER // OVERVIEW"
            condensed: homeScroll.height < 286
            routes: [
                {label:"CURRENT",path:"weather/conditions/current"},
                {label:"FORECAST",path:"weather/forecasts/hourly"},
                {label:"HAZARDS",path:"weather/hazards/alerts"}
            ]
            onRouteRequested: function(path) {
                home.routeRequested(path)
            }
        }

        // W8 // The WEATHER overview starts with a live read-only version of
        // the exact instrument leading its combined WEATHER terminal.
        // HOME/OVERVIEW and CLASSIC HOME never gain this extra weather bay.
        StationWeatherTerminalSummary {
            id: weatherOverviewSummary
            objectName: "weather-w8-overview-terminal-summary"
            visible: home.subjectRoute === "weather/overview"
            width: parent.width
            height: visible ? home.overviewInstrumentHeight : 0
            compact: true
            weatherService: home.weatherService
            runtimeNowMs: home.runtimeNowMs
        }

        StationSectionDivider {
            objectName: "home-w3-sources-title"
            visible: home.sourcesWorkspace
            width: parent.width
            title: "SOURCES // LIVE RUNTIME + PROVIDER HEALTH"
        }

        StationRuntimeRack {
            objectName: "home-w3-sources-runtime"
            visible: home.sectionVisible("runtime")
            width: parent.width
            rows: home.runtimeRows
        }

        Column {
            width: parent.width
            spacing: 8
            visible: home.officialAlertSummary.available
                     && home.sectionVisible("alerts")

            StationSectionDivider {
                width: parent.width
                title: "OFFICIAL ALERT // NWS"
                visible: !home.fixedWeatherOverview
            }

            Rectangle {
                width: parent.width
                height: 108
                color: Colors.dark
                border.width: 1
                border.color:
                    home.officialAlertColor(
                        home.officialAlertSummary.colorToken
                    )

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 5
                    color:
                        home.officialAlertColor(
                            home.officialAlertSummary.colorToken
                        )
                }

                Column {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 10
                    anchors.topMargin: 9
                    anchors.bottomMargin: 8
                    spacing: 4

                    Row {
                        width: parent.width
                        spacing: 10

                        GohuText {
                            width: Math.max(0, parent.width - 300)
                            text: home.officialAlertSummary.event
                            elide: Text.ElideRight
                            font.pixelSize: 15
                            color:
                                home.officialAlertColor(
                                    home.officialAlertSummary.colorToken
                                )
                        }

                        GohuText {
                            width: 290
                            horizontalAlignment: Text.AlignRight
                            text:
                                home.officialAlertSummary.listingState
                                + " // "
                                + home.officialAlertSummary.severity
                                + " // "
                                + home.officialAlertSummary.urgency
                            elide: Text.ElideRight
                            font.pixelSize: 10
                            color:
                                home.officialAlertColor(
                                    home.officialAlertSummary.colorToken
                                )
                        }
                    }

                    GohuText {
                        width: parent.width
                        text: home.officialAlertSummary.headline
                        elide: Text.ElideRight
                        font.pixelSize: 11
                        color: Colors.white
                    }

                    QuietText {
                        width: parent.width
                        text: "AREA // " + home.officialAlertSummary.area
                              + " // CERTAINTY "
                              + home.officialAlertSummary.certainty
                        elide: Text.ElideRight
                        font.pixelSize: 9
                    }

                    QuietText {
                        width: parent.width
                        text: "EXPIRES "
                              + home.officialAlertSummary.expiresLabel
                              + " // ISSUER // "
                              + home.officialAlertSummary.issuer
                        elide: Text.ElideRight
                        font.pixelSize: 9
                    }
                }
            }
        }

        StationSectionDivider {
            id: relationOverviewTitle
            visible: home.sectionVisible("relations") && !home.compactHistory
                && (!home.homeInlineDefault || home.homeInlineGraphHeading)
            width: parent.width
            title: "LIVE HISTORY // AQI RELATIONSHIPS"
        }

        Row {
            id: homeRelationsRow
            objectName: "home-w3-history-relations"
            visible: home.sectionVisible("relations")
            width: parent.width
            // Keep both original inspectors and the live history arrays.
            // The HOME default grows their actual plotted area with height.
            height: home.homeInlineDefault ? home.homeInlineGraphHeight
                : home.compactHistory
                ? Math.max(72, Math.min(108, home.height - 188))
                : 188
            spacing: home.homeInlineDefault ? 4 : 12

            WeatherTrendInspector {
                width: (parent.width - homeRelationsRow.spacing) / 2
                height: parent.height
                compact: home.compactHistory || home.homeInlineDefault
                fluidCompactPlot: home.homeInlineDefault
                title: "AQI ↔ HUMIDITY"
                leftLabel: "AQI"
                rightLabel: "HUMIDITY %"
                leftValues: home.aqiHumidityRelation.leftValues
                rightValues: home.aqiHumidityRelation.rightValues
                summaryText: home.relationSummary(
                    home.aqiHumidityRelation
                )
                footerText: home.relationFooter(
                    home.aqiHumidityRelation
                )
                leftColor: Colors.magenta
                rightColor: Colors.cyan
            }

            WeatherTrendInspector {
                width: (parent.width - homeRelationsRow.spacing) / 2
                height: parent.height
                compact: home.compactHistory || home.homeInlineDefault
                fluidCompactPlot: home.homeInlineDefault
                title: "AQI ↔ WIND"
                leftLabel: "AQI"
                rightLabel: "WIND MPH"
                leftValues: home.aqiWindRelation.leftValues
                rightValues: home.aqiWindRelation.rightValues
                summaryText: home.relationSummary(
                    home.aqiWindRelation
                )
                footerText: home.relationFooter(
                    home.aqiWindRelation
                )
                leftColor: Colors.magenta
                rightColor: Colors.orange
            }
        }

        StationSectionDivider {
            visible: home.sectionVisible("snapshot")
                     && !home.fixedWeatherOverview
                     && !home.homeInlineDefault
            width: parent.width
            title: "SNAPSHOT // NOW"
        }

        StationSectionDivider {
            id: liveOverviewTitle
            objectName: "home-w24-live-now-divider"
            visible: home.homeInlineDefault && home.homeInlineLiveHeading
            width: parent.width
            title: "LIVE // NOW"
        }

        Row {
            id: weatherSnapshotRow
            visible: home.sectionVisible("snapshot")
            width: parent.width
            height: home.fixedWeatherOverview
                    ? home.overviewCardRowHeight
                    : home.homeOverviewWorkspace
                      ? (home.homeInlineDefault ? home.homeInlineLiveHeight
                          : home.homeInlineSingleHeight) : 118
            spacing: home.fixedWeatherOverview
                || home.homeOverviewWorkspace ? 4 : 12

            StationHomeMetricCard {
                width: (parent.width - parent.spacing*2) / 3
                height: parent.height
                compact: home.fixedWeatherOverview || home.homeOverviewWorkspace
                overviewDense: home.fixedWeatherOverview || home.homeOverviewWorkspace
                weatherResponsive: home.fixedWeatherOverview

                title: "CURRENT WEATHER"
                valueText:
                    home.weatherReady
                    ? weatherService.tempF + "°F" : "--°F"
                detailText:
                    home.weatherReady
                    ? String(
                        weatherService.condition || "UNKNOWN"
                      ).toUpperCase()
                    : "WEATHER OFFLINE"
                footerText:
                    home.weatherReady
                    ? "FEELS " + weatherService.feelsLikeF + "°F"
                    : "WAITING FOR SOURCE"
                accentColor: Colors.cyan
                valueColor: Colors.orange
                meterVisible: home.weatherReady
                meterValue:
                    home.clamp01(home.temperatureValue / 120)
                meterFillColor: Colors.orange
            }

            StationHomeMetricCard {
                width: (parent.width - parent.spacing*2) / 3
                height: parent.height
                compact: home.fixedWeatherOverview || home.homeOverviewWorkspace
                overviewDense: home.fixedWeatherOverview || home.homeOverviewWorkspace
                weatherResponsive: home.fixedWeatherOverview

                title: "NEXT HOURS"
                valueText:
                    home.nextForecast
                    && Number(home.nextForecast.tempF) > -900
                    ? Math.round(
                        Number(home.nextForecast.tempF)
                      ) + "°F"
                    : "--°F"
                detailText:
                    home.nextForecast
                    ? String(
                        home.nextForecast.timeLabel || "--"
                      )
                      + " // "
                      + String(
                          home.nextForecast.condition || "FORECAST"
                        ).toUpperCase()
                    : "FORECAST UNAVAILABLE"
                footerText:
                    home.nextForecast
                    ? "RAIN "
                      + Math.round(home.nextRainChance)
                      + "%"
                    : "RAIN --"
                accentColor: Colors.cyan
                valueColor: Colors.orange
                meterVisible: home.nextForecast !== null
                meterValue:
                    home.clamp01(home.nextRainChance / 100)
                meterFillColor: Colors.orange
            }

            StationHomeMetricCard {
                width: (parent.width - parent.spacing*2) / 3
                height: parent.height
                compact: home.fixedWeatherOverview || home.homeOverviewWorkspace
                overviewDense: home.fixedWeatherOverview || home.homeOverviewWorkspace
                weatherResponsive: home.fixedWeatherOverview

                title: "AIR QUALITY"
                valueText:
                    home.aqiReady
                    ? "AQI " + weatherService.aqi
                    : "AQI --"
                detailText:
                    home.aqiReady
                    ? String(
                        weatherService.aqiLabel || "UNKNOWN"
                      ).toUpperCase()
                    : "AIR QUALITY OFFLINE"
                footerText:
                    home.aqiReady
                    && Number(weatherService.pm25) >= 0
                    ? "PM2.5 "
                      + Number(weatherService.pm25).toFixed(1)
                      + " µg/m³"
                    : "PM2.5 --"
                accentColor: Colors.green
                valueColor: Colors.white
                meterVisible: home.aqiReady
                meterValue:
                    home.clamp01(home.aqiValue / 500)
                meterFillColor: Colors.green
            }
        }

        StationSectionDivider {
            visible: home.sectionVisible("history")
            width: parent.width
            title: "RECENT HISTORY // ARCHIVED MODEL"
        }

        Column {
            objectName: "home-w3-history-archive"
            visible: home.sectionVisible("history")
            width: parent.width
            spacing: home.compactHistory ? 3 : 9

            Row {
                width: parent.width
                height: home.compactHistory ? 12 : implicitHeight
                spacing: 12

                SecondaryText {
                    text: "OPEN-METEO // HISTORICAL FORECAST"
                    font.pixelSize: 10
                    color: Colors.cyan
                }

                GohuText {
                    text: !home.historyService
                          ? "NO SERVICE"
                          : home.historyService.loading
                            ? "RECEIVING"
                            : home.historyService.failed
                              ? (home.historyReady ? "DEGRADED" : "OFFLINE")
                              : home.historyReady
                                ? "7 COMPLETED DAYS"
                                : "WAITING"
                    font.pixelSize: 10
                    color: home.historyReady ? Colors.cyan
                           : home.historyService
                             && home.historyService.failed
                             ? Colors.yellow : Colors.orange
                }

                QuietText {
                    width: Math.max(0, parent.width - 430)
                    text: home.historyReady
                          ? "ARCHIVED MODEL // "
                            + (home.historyService.timezoneAbbreviation || "LOCAL")
                            + " // NOT STATION OBSERVATIONS"
                          : "RECENT MODEL HISTORY // NO LOCAL DATABASE"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            Row {
                objectName: "home-w3-history-summary-cards"
                width: parent.width
                height: home.compactHistory ? 58 : 104
                spacing: 12

                StationHomeMetricCard {
                    width: (parent.width - 24) / 3
                    height: parent.height
                    compact: home.compactHistory
                    title: "YESTERDAY // SAME HOUR"
                    valueText: home.historySameHour
                               ? home.historyTemp(home.historySameHour.tempF)
                               : "--°F"
                    detailText: home.historySameHour && home.weatherReady
                                ? "NOW "
                                  + home.historyTemp(home.temperatureValue)
                                  + " // Δ "
                                  + home.historyDelta(
                                      home.temperatureValue,
                                      home.historySameHour.tempF,
                                      "°F", 0
                                    )
                                : "SAME-HOUR ARCHIVE UNAVAILABLE"
                    footerText: home.historySameHour
                                ? "HUM "
                                  + Math.round(home.historySameHour.humidity)
                                  + "% // WIND "
                                  + Math.round(home.historySameHour.windMph)
                                  + " MPH"
                                : "OPEN-METEO ARCHIVED MODEL"
                    accentColor: Colors.cyan
                    valueColor: Colors.white
                    meterVisible: false
                }

                StationHomeMetricCard {
                    width: (parent.width - 24) / 3
                    height: parent.height
                    compact: home.compactHistory
                    title: "7-DAY TEMP RANGE"
                    valueText: home.historyReady
                               ? home.historyTemp(home.historySummary.maxHighF)
                                 + " / "
                                 + home.historyTemp(home.historySummary.minLowF)
                               : "--°F / --°F"
                    detailText: home.historyReady
                                ? "AVG HIGH "
                                  + home.historyTemp(home.historySummary.avgHighF)
                                  + " // AVG LOW "
                                  + home.historyTemp(home.historySummary.avgLowF)
                                : "HISTORY UNAVAILABLE"
                    footerText: "MAX HIGH / MIN LOW"
                    accentColor: Colors.orange
                    valueColor: Colors.white
                    meterVisible: false
                }

                StationHomeMetricCard {
                    width: (parent.width - 24) / 3
                    height: parent.height
                    compact: home.compactHistory
                    title: "PRECIP // 7 DAYS"
                    valueText: home.historyReady
                               ? home.historyPrecip(
                                   home.historySummary.precipitationIn
                                 )
                               : "-- in"
                    detailText: home.historyReady
                                ? "WET DAYS "
                                  + home.historySummary.wetDays
                                  + " // MAX "
                                  + home.historyPrecip(
                                      home.historySummary.maxPrecipIn
                                    )
                                : "HISTORY UNAVAILABLE"
                    footerText: home.historyReady
                                && home.historySummary.maxPrecipDate
                                ? "WETTEST "
                                  + home.historyDateLabel(
                                      home.historySummary.maxPrecipDate
                                    )
                                : "COMPLETED LOCAL DAYS"
                    accentColor: Colors.cyan
                    valueColor: Colors.white
                    meterVisible: false
                }
            }

            Row {
                id: historyDailyRow
                objectName: "home-w3-history-daily-cards"
                width: parent.width
                height: home.compactHistory ? 35 : 66
                spacing: 6

                Repeater {
                    model: home.historyDaily

                    delegate: Rectangle {
                        required property var modelData
                        width: (historyDailyRow.width
                                - historyDailyRow.spacing
                                  * Math.max(0, home.historyDaily.length - 1))
                               / Math.max(1, home.historyDaily.length)
                        height: parent.height
                        color: Colors.dark
                        border.width: 1
                        border.color: Colors.cyan

                        Column {
                            anchors.fill: parent
                            anchors.margins: home.compactHistory ? 2 : 5
                            spacing: home.compactHistory ? 1 : 3

                            SecondaryText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: home.historyDateLabel(modelData.date)
                                font.pixelSize: home.compactHistory ? 8 : 9
                            }

                            GohuText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: home.historyTemp(modelData.maxTempF)
                                      + " / "
                                      + home.historyTemp(modelData.minTempF)
                                font.pixelSize: home.compactHistory ? 9 : 10
                                color: Colors.white
                            }

                            QuietText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: "P "
                                      + home.historyPrecip(
                                          modelData.precipitationIn
                                        )
                                font.pixelSize: home.compactHistory ? 7 : 8
                            }
                        }
                    }
                }
            }
        }

        StationSectionDivider {
            visible: home.sectionVisible("quick")
            width: parent.width
            title: "QUICK // CONDITIONS"
        }

        Row {
            id: homeQuickRow
            objectName: "home-w24-quick-row"
            visible: home.sectionVisible("quick")
            width: parent.width
            height: home.homeOverviewWorkspace
                ? home.homeInlineSingleHeight : 106
            spacing: home.homeOverviewWorkspace ? 4 : 12

            StationHomeMetricCard {
                width: (parent.width - parent.spacing*3) / 4
                height: parent.height
                compact: home.homeOverviewWorkspace
                overviewDense: home.homeOverviewWorkspace

                title: "HUMIDITY"
                valueText:
                    home.weatherReady
                    ? weatherService.humidity + "%"
                    : "--%"
                detailText: "SKY"
                accentColor: Colors.orange
                meterVisible: home.weatherReady
                meterValue:
                    home.clamp01(home.humidityValue / 100)
                meterFillColor: Colors.orange
            }

            StationHomeMetricCard {
                width: (parent.width - parent.spacing*3) / 4
                height: parent.height
                compact: home.homeOverviewWorkspace
                overviewDense: home.homeOverviewWorkspace

                title: "WIND"
                valueText:
                    home.weatherReady
                    ? weatherService.windMph + " MPH"
                    : "-- MPH"
                detailText:
                    home.weatherReady
                    ? String(
                        weatherService.windDirection || "--"
                      )
                    : "SKY"
                accentColor: Colors.green
                meterVisible: home.weatherReady
                meterValue:
                    home.clamp01(home.windValue / 50)
                meterFillColor: Colors.green
                meterGlowColor:Colors.omnitrix
            }

            StationHomeMetricCard {
                width: (parent.width - parent.spacing*3) / 4
                height: parent.height
                compact: home.homeOverviewWorkspace
                overviewDense: home.homeOverviewWorkspace

                title: "UV INDEX"
                valueText:
                    home.uvValue >= 0
                    ? String(Math.round(home.uvValue))
                    : "--"
                detailText: home.uvLabel(home.uvValue)
                accentColor: Colors.cyan
                meterVisible: home.uvValue >= 0
                meterValue:
                    home.clamp01(home.uvValue / 11)
                meterFillColor: Colors.orange
            }

            StationHomeMetricCard {
                width: (parent.width - parent.spacing*3) / 4
                height: parent.height
                compact: home.homeOverviewWorkspace
                overviewDense: home.homeOverviewWorkspace

                title: "SPACE WEATHER"
                valueText:
                    spaceService && spaceService.kpReady
                    ? "KP " + spaceService.kpText
                    : "KP --"
                detailText:
                    spaceService && spaceService.kpReady
                    ? spaceService.kpLabel
                    : "SPACE FEED PARTIAL"
                accentColor: Colors.magenta
                meterVisible:
                    spaceService && spaceService.kpReady
                meterValue:
                    home.clamp01(home.kpValue / 9)
                meterFillColor: Colors.magenta
            }
        }

        StationSectionDivider {
            visible: home.sectionVisible("health")
            width: parent.width
            title: "CORE SOURCE HEALTH // LAST SUCCESS + FRESHNESS"
        }

        Grid {
            visible: home.sectionVisible("health")
            id: sourceHealthGrid
            objectName: "home-w3-sources-health"
            width: parent.width
            columns: 3
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: home.sourceHealthRows

                delegate: StationHomeMetricCard {
                    required property var modelData

                    width: (sourceHealthGrid.width - 24) / 3
                    height: 92
                    title: modelData.title
                    valueText: modelData.state
                    detailText: modelData.detail
                    footerText: modelData.footer
                    accentColor: home.healthAccent(modelData.accent)
                    valueColor: home.healthAccent(modelData.accent)
                    meterVisible: false
                }
            }
        }

        // W26 // No artificial spacer. AUTO follows LIVE immediately;
        // dynamic graphs and compact cards use all available height.

        StationSectionDivider {
            id: autoOverviewTitle
            visible: home.sectionVisible("relevant")
                     && !home.fixedWeatherOverview
            width: parent.width
            title: "AUTO // RELEVANT"
        }

        Row {
            id: weatherRelevantRow
            visible: home.sectionVisible("relevant")
            width: parent.width
            height: home.fixedWeatherOverview
                    ? home.overviewCardRowHeight
                    : home.homeOverviewWorkspace
                      ? (home.homeInlineDefault ? home.homeInlineAutoHeight
                          : home.homeInlineSingleHeight) : 118
            spacing: home.fixedWeatherOverview
                || home.homeOverviewWorkspace ? 4 : 12

            Repeater {
                model: home.watchItems

                delegate: StationHomeMetricCard {
                    required property var modelData

                    width:
                        (
                            parent.width
                            - parent.spacing
                              * Math.max(
                                  0,
                                  home.watchItems.length - 1
                                )
                        )
                        / Math.max(
                            1,
                            home.watchItems.length
                        )
                    height: parent.height
                    compact: home.fixedWeatherOverview || home.homeOverviewWorkspace
                    overviewDense: home.fixedWeatherOverview || home.homeOverviewWorkspace
                weatherResponsive: home.fixedWeatherOverview

                    title: modelData.title
                    valueText: modelData.value
                    detailText: modelData.detail
                    footerText:
                        modelData.footer.length > 0
                        ? modelData.footer
                        : "AUTO // "
                          + String(
                              modelData.source
                            ).toUpperCase()
                    accentColor:
                        home.sourceAccent(modelData.source)
                    valueColor:
                        Number(modelData.rank) >= 85
                        ? Colors.red
                        : Number(modelData.rank) >= 65
                          ? Colors.orange
                          : Number(modelData.rank) >= 45
                            ? Colors.yellow
                            : Colors.white
                    meterVisible: modelData.meterVisible
                    meterValue: modelData.meterValue
                    meterFillColor:
                        home.sourceMeterFill(modelData.source)
                    provenanceText: home.fixedWeatherOverview
                        || home.homeOverviewWorkspace ? ""
                        : home.homeFavoritesStore
                          ? CardProvenance.provenance(
                                modelData, home.sourceHealthRows
                            ) : ""
                    pinEnabled: !!home.homeFavoritesStore
                    pinned: home.homeFavoritesStore
                        ? home.homeFavoritesStore.cardKeys.indexOf(
                            CardProvenance.cardKey(modelData)
                          ) >= 0 : false
                    pinAvailable: home.homeFavoritesStore
                        ? home.homeFavoritesStore.writable : false
                    onPinRequested: {
                        if (home.homeFavoritesStore)
                            home.homeFavoritesStore.toggleCardFavorite(
                                modelData.source, modelData.id
                            );
                    }
                }
            }
        }

        // Saved identities are NOT saved observations. When an item has
        // fallen out of the current top-three watch, show that explicitly
        // and keep its UNPIN action available without inventing old data.
        Column {
            width: parent.width
            spacing: 6
            visible: home.sectionVisible("relevant")
                     && !home.fixedWeatherOverview
                     && !home.homeOverviewWorkspace
                     && home.homeFavoritesStore
                     && home.pinnedCardRows.length > 0
            GohuText {
                text: "★  PINNED CARD IDS // CURRENT RANKING IS SEPARATE"
                font.pixelSize: 10
                color: Colors.yellow
            }
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: home.pinnedCardRows
                    delegate: ActionButton {
                        required property var modelData
                        width: Math.min(266, Math.max(165, modelData.id.length * 7 + 93))
                        height: 26
                        label: "★ " + modelData.id.toUpperCase()
                               + (modelData.active ? " // WATCH" : " // NOT IN WATCH")
                        labelPixelSize: 9
                        accentColor: modelData.active ? Colors.yellow : Colors.orange
                        available: home.homeFavoritesStore
                            && home.homeFavoritesStore.writable
                        onClicked: home.homeFavoritesStore.toggleCardFavorite(
                            modelData.source, modelData.id
                        )
                    }
                }
            }
            QuietText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "PINS REMEMBER SOURCE + CARD ID ONLY // NO STORED VALUES OR LIVE CLAIMS"
                font.pixelSize: 9
            }
        }

        QuietText {
            width: parent.width
            visible: home.sectionVisible("relevant")
                     && !home.fixedWeatherOverview
                     && !home.homeOverviewWorkspace
                     && home.homeFavoritesStore
                     && (home.homeFavoritesStore.storageState === "error"
                         || home.homeFavoritesStore.storageState === "unsupported")
            text: home.homeFavoritesStore
                  ? "HOME BOOKMARKS UNAVAILABLE // FILE PRESERVED // "
                    + home.homeFavoritesStore.errorCode
                  : ""
            wrapMode: Text.WordWrap
            font.pixelSize: 10
        }
        }
    }

    NeonScrollBar {
        flickable: homeScroll
        handleStyle: "star"
        geometryHost: home
        visible: scrollable && !home.compactHistory
                 && !home.homeOverviewWorkspace
                 && (!home.fixedWeatherOverview
                     || home.overviewRequiresScroll)
    }
}
