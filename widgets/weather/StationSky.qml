import QtQuick
import "../../components"
import "StationWeatherSubjectPanelPolicy.js" as SubjectPanelPolicy
import "StationCosmosSubjectPanelPolicy.js" as CosmosPanelPolicy
import "../../services/weather" as WeatherServices
import "../../services/weather/WeatherDockPolicy.js" as WeatherDockPolicy
import "../../services/weather/WeatherCyclePolicy.js" as WeatherCyclePolicy
import "StationSkyHourlyPolicy.js" as HourlyDetails
import "StationSkyTwilightPolicy.js" as TwilightPolicy
import "StationCosmosCivilCalendarPolicy.js" as CosmosCalendar
import "../../services/weather/WeatherRuntimePolicy.js" as RuntimePolicy

Rectangle {
    id: sky
    // Scale only forecast artwork bays with the available viewport.
    readonly property real forecastArtworkScale: Math.max(1, Math.min(1.8,
        Math.min(width/520,height/300)))

    // Optional WEATHER subject route. Empty keeps the exact CLASSIC page.
    property string subjectRoute: ""
    // W9 // Only the main WEATHER screen uses these fixed instrument pages.
    // Original forecast artwork, current metrics and deep links stay intact.
    property string weatherFocus: ""
    readonly property real focusedContentHeight:
        skyContent.y + skyContent.implicitHeight + 12
    readonly property alias visualScroll: skyScroll
    // M30-A overview consumes the existing SKY observation service without
    // rendering a second complete scroll surface. CLASSIC defaults unchanged.
    property bool sourceOnly: false
    readonly property var moonObservation: moonService
    // Read-only references for focused COSMOS instruments. StationSky keeps
    // sole ownership and route-controlled activation of these services.
    readonly property var planetObservation: planetRiseSetService
    readonly property var celestialObservation: celnavService
    readonly property var meteorObservation: meteorService
    readonly property var eclipseObservation: eclipseService
    readonly property var issObservation: issPassService
    function sectionVisible(section) {
        if (subjectRoute === "weather/conditions/current"
                && weatherFocus !== "") {
            if (section === "header") return true;
            if (weatherFocus === "now")
                return section === "current" || section === "atmosphere";
            return section === weatherFocus;
        }
        return SubjectPanelPolicy.visibleFor("sky",subjectRoute,section)
            || CosmosPanelPolicy.visibleFor("sky",subjectRoute,section);
    }
    // Changing live submodes must not inherit the previous panel's scroll offset.
    onSubjectRouteChanged: {
        if (skyScroll)
            skyScroll.contentY = 0;
    }
    onWeatherFocusChanged: {
        if (skyScroll) skyScroll.contentY = 0;
    }

    property var weatherService: null
    // The shared root SPACE service is read only; SUN uses its solar flux.
    property var spaceService: null
    property real runtimeNowMs: Date.now()
    signal routeRequested(string path)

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
                "detail": weatherService
                          && String(weatherService.observationTime || "") !== ""
                          ? "PROVIDER OBS CLOCK "
                            + weatherService.observationTime
                          : "CURRENT CONDITIONS"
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
                "detail": weatherService
                          && String(weatherService.airQualitySourceTime || "") !== ""
                          ? "SOURCE CLOCK "
                            + weatherService.airQualitySourceTime
                          : "AQI + POLLEN"
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "moon",
            {
                "active": moonService.active,
                "ready": moonService.ready,
                "loading": moonService.loading,
                "errorText": moonService.errorText,
                "receivedAt": moonService.lastUpdated
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "eclipses",
            {
                "active": eclipseService.active,
                "ready": eclipseService.ready,
                "loading": eclipseService.loading,
                "errorText": eclipseService.errorText,
                "receivedAt": eclipseService.lastUpdated
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "celnav",
            {
                "active": celnavService.active,
                "ready": celnavService.ready,
                "loading": celnavService.loading,
                "errorText": celnavService.errorText,
                "receivedAt": celnavService.lastUpdated
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "iss-passes",
            {
                "active": issPassService.active,
                "ready": issPassService.ready,
                "loading": issPassService.loading,
                "errorText": issPassService.errorText,
                "receivedAt": issPassService.lastUpdated
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "planet-rise-set",
            {
                "active": planetRiseSetService.active,
                "ready": planetRiseSetService.ready,
                "loading": planetRiseSetService.loading,
                "errorText": planetRiseSetService.errorText,
                "receivedAt": planetRiseSetService.lastUpdated
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "meteor-showers",
            {
                "active": meteorService.active,
                "ready": meteorService.ready,
                "loading": meteorService.loading,
                "errorText": meteorService.errorText,
                "receivedAt": meteorService.lastUpdated
            },
            runtimeNowMs
        ),
        RuntimePolicy.displayRow(
            "sky-local",
            {
                "active": true,
                "ready": astronomySummary.available,
                "loading": false,
                "errorText": "",
                "observedAt": runtimeNowMs,
                "detail": "SOLAR POSITION + TWILIGHT"
            },
            runtimeNowMs
        )
    ]

    readonly property bool weatherReady: weatherService && weatherService.ready
    readonly property bool weatherLoading: weatherService && weatherService.loading
    // The SKY keeps showing the last ready reading; dim its W1 artwork once
    // that reading is past the dock's freshness window.
    readonly property bool currentArtworkStale: Boolean(weatherService)
        && WeatherDockPolicy.staleArtwork(weatherService.ready,
            weatherService.errorText,
            weatherService.lastUpdated ? weatherService.lastUpdated.getTime() : 0,
            cycleClockMs)
    readonly property bool aqiReady: weatherService && weatherService.aqiReady

    readonly property real temperatureValue:
        weatherReady ? Number(weatherService.tempF) : 0
    readonly property real humidityValue:
        weatherReady ? Number(weatherService.humidity) : 0
    readonly property real windValue:
        weatherReady ? Number(weatherService.windMph) : 0
    readonly property real aqiValue:
        aqiReady ? Number(weatherService.aqi) : 0

    readonly property real pressureValue:
        weatherReady ? Number(weatherService.pressureHpa) : -1
    readonly property real visibilityValue:
        weatherReady ? Number(weatherService.visibilityMiles) : -1
    readonly property real cloudCoverValue:
        weatherReady ? Number(weatherService.cloudCover) : -1
    readonly property real precipValue:
        weatherReady ? Number(weatherService.precipMm) : -1
    readonly property real uvValue:
        weatherReady ? Number(weatherService.uvIndex) : -1

    readonly property var hourlyForecast:
        weatherService ? weatherService.hourlyForecast : []
    // Selection only affects the UI. The same six parsed forecast samples
    // back both the icons and the detail readout; no second collector.
    // Default to the familiar icon forecast. The detail view appears
    // only after a deliberate hour selection and can be dismissed.
    property int inspectedHourIndex: -1
    onHourlyForecastChanged: inspectedHourIndex = -1
    readonly property var inspectedHour: inspectedHourIndex >= 0
        ? HourlyDetails.selectedHour(hourlyForecast, inspectedHourIndex) : null
    readonly property var inspectedHourMetrics:
        HourlyDetails.hourlyMetrics(inspectedHour)
    readonly property var dailyForecast:
        weatherService ? weatherService.dailyForecast : []
    property real cycleClockMs: Date.now()
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: sky.cycleClockMs = Date.now()
    }
    readonly property var skyCycle: WeatherCyclePolicy.atObservation(
        cycleClockMs,
        weatherService ? weatherService.localObservationDateTime : "",
        weatherService ? weatherService.localObservationAnchorMs : 0,
        dailyForecast
    )
    readonly property var astronomySummary:
        WeatherCyclePolicy.astronomySummary(skyCycle.date, dailyForecast)
    readonly property var twilightSummary:
        TwilightPolicy.summary(
            astronomySummary.date,
            weatherService ? weatherService.latitude : "",
            weatherService ? weatherService.longitude : "",
            astronomySummary.sunrise
        )
    readonly property int providerLocalMinute:
        TwilightPolicy.providerObservationMinute(
            cycleClockMs,
            weatherService ? weatherService.localObservationDateTime : "",
            weatherService ? weatherService.localObservationAnchorMs : 0
        )
    readonly property real focusedLocalMinute:
        sourceOnly && openMeteoCivilOffsetAvailable
        ? CosmosCalendar.localCivilMinute(
            runtimeNowMs > 0 ? runtimeNowMs : cycleClockMs,
            weatherService.airQualityUtcOffsetMinutes)
        : providerLocalMinute
    readonly property var currentSolarPosition:
        TwilightPolicy.solarPosition(
            sourceOnly ? focusedCivilDate : skyCycle.date,
            focusedLocalMinute,
            weatherService ? weatherService.latitude : "",
            weatherService ? weatherService.longitude : "",
            sourceOnly ? moonCivilOffsetMinutes
                       : twilightSummary.calibrationOffsetMinutes
        )
    readonly property bool openMeteoCivilOffsetAvailable: {
        if (!weatherService
                || weatherService.airQualityUtcOffsetMinutes === undefined
                || weatherService.airQualityUtcOffsetMinutes === null)
            return false;
        const value = Number(weatherService.airQualityUtcOffsetMinutes);
        return isFinite(value) && value >= -720 && value <= 840;
    }
    readonly property var moonCivilOffsetMinutes:
        openMeteoCivilOffsetAvailable
        ? Number(weatherService.airQualityUtcOffsetMinutes)
        : twilightSummary.calibrationOffsetMinutes
    readonly property string moonCivilOffsetSource:
        openMeteoCivilOffsetAvailable
        ? "OPEN-METEO TIMEZONE"
        : "SUNRISE CALIBRATION"
    // C5 repair: a missing daily weather astronomy payload must not block
    // independent USNO planetary data when the existing Open-Meteo timezone
    // and station coordinates are available. Never guess a local UTC offset.
    // Source-only focused COSMOS uses this; legacy SKY behavior is unchanged.
    readonly property string focusedCivilDate:
        CosmosCalendar.focusedDate(
            astronomySummary.date,
            runtimeNowMs > 0 ? runtimeNowMs : Date.now(),
            openMeteoCivilOffsetAvailable
                ? weatherService.airQualityUtcOffsetMinutes : null,
            sourceOnly
        )
    readonly property string focusedCivilDateSource:
        sourceOnly && openMeteoCivilOffsetAvailable
        ? "OPEN-METEO LOCAL CALENDAR" : "WEATHER DAILY ASTRONOMY"
    WeatherServices.UsnoMoonService {
        id: moonService
        // The source-only SKY is deliberately visually hidden by the
        // focused COSMOS Loader. Its fetchers must follow the Loader's
        // route lifecycle, not the hidden renderer's effective visibility.
        active: (sky.sourceOnly || sky.visible)
                && (SubjectPanelPolicy.needsSource(sky.subjectRoute,"astronomy")
                    || CosmosPanelPolicy.needsSource(sky.subjectRoute,"moon"))
        // Use the same provider forecast date shown by ASTRONOMY.
        // skyCycle.date intentionally clears when the observation anchor is
        // stale, while astronomySummary safely falls back to dailyForecast[0].
        date: sky.sourceOnly ? sky.focusedCivilDate : sky.astronomySummary.date
        latitude: sky.weatherService ? sky.weatherService.latitude : ""
        longitude: sky.weatherService ? sky.weatherService.longitude : ""
        offsetMinutes: sky.moonCivilOffsetMinutes
    }

    WeatherServices.NasaEclipseService {
        id: eclipseService
        // The source-only SKY is deliberately visually hidden by the
        // focused COSMOS Loader. Its fetchers must follow the Loader's
        // route lifecycle, not the hidden renderer's effective visibility.
        active: (sky.sourceOnly || sky.visible)
                && (SubjectPanelPolicy.needsSource(sky.subjectRoute,"astronomy")
                    || CosmosPanelPolicy.needsSource(sky.subjectRoute,"eclipses"))
    }

    WeatherServices.UsnoCelnavService {
        id: celnavService
        // The source-only SKY is deliberately visually hidden by the
        // focused COSMOS Loader. Its fetchers must follow the Loader's
        // route lifecycle, not the hidden renderer's effective visibility.
        active: (sky.sourceOnly || sky.visible)
                && (SubjectPanelPolicy.needsSource(sky.subjectRoute,"astronomy")
                    || CosmosPanelPolicy.needsSource(sky.subjectRoute,"celnav"))
        latitude: sky.weatherService ? sky.weatherService.latitude : ""
        longitude: sky.weatherService ? sky.weatherService.longitude : ""
    }

    WeatherServices.IssPassService {
        id: issPassService
        // The source-only SKY is deliberately visually hidden by the
        // focused COSMOS Loader. Its fetchers must follow the Loader's
        // route lifecycle, not the hidden renderer's effective visibility.
        active: (sky.sourceOnly || sky.visible)
                && (SubjectPanelPolicy.needsSource(sky.subjectRoute,"astronomy")
                    || CosmosPanelPolicy.needsSource(sky.subjectRoute,"iss"))
        latitude: sky.weatherService ? sky.weatherService.latitude : ""
        longitude: sky.weatherService ? sky.weatherService.longitude : ""
    }

    WeatherServices.UsnoPlanetRiseSetService {
        id: planetRiseSetService
        // The source-only SKY is deliberately visually hidden by the
        // focused COSMOS Loader. Its fetchers must follow the Loader's
        // route lifecycle, not the hidden renderer's effective visibility.
        active: (sky.sourceOnly || sky.visible)
                && (SubjectPanelPolicy.needsSource(sky.subjectRoute,"astronomy")
                    || CosmosPanelPolicy.needsSource(sky.subjectRoute,"planets"))
        date: sky.sourceOnly ? sky.focusedCivilDate : sky.astronomySummary.date
        latitude: sky.weatherService ? sky.weatherService.latitude : ""
        longitude: sky.weatherService ? sky.weatherService.longitude : ""
        offsetMinutes: sky.moonCivilOffsetMinutes
    }

    WeatherServices.IauMeteorShowerService {
        id: meteorService
        // The source-only SKY is deliberately visually hidden by the
        // focused COSMOS Loader. Its fetchers must follow the Loader's
        // route lifecycle, not the hidden renderer's effective visibility.
        active: (sky.sourceOnly || sky.visible)
                && (SubjectPanelPolicy.needsSource(sky.subjectRoute,"astronomy")
                    || CosmosPanelPolicy.needsSource(sky.subjectRoute,"meteor"))
        latitude: sky.weatherService ? sky.weatherService.latitude : ""
        longitude: sky.weatherService ? sky.weatherService.longitude : ""
    }

    readonly property string currentCelestialMode:
        weatherReady
        ? WeatherCyclePolicy.artworkFor(conditionState, skyCycle) : "weather"

    function numericText(value, digits, suffix) {
        return isFinite(value) && value >= 0
               ? Number(value).toFixed(digits) + suffix
               : "--";
    }

    function utcOffsetLabel(value) {
        const text = String(value === undefined || value === null ? "" : value);
        if (text === "")
            return "UTC --";
        const number = Number(text);
        return "UTC" + (isFinite(number) && number >= 0 ? "+" : "") + text;
    }

    function skyAngleText(value) {
        const number = Number(value);
        return isFinite(number) ? number.toFixed(1) + "°" : "--";
    }

    function issUtcLabel(value) {
        const text = String(value || "");
        return /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}/.test(text)
            ? text.slice(5, 10) + " " + text.slice(11, 16) + "Z"
            : "--";
    }

    function issCountdownLabel(value) {
        const minutes = Number(value);
        if (!isFinite(minutes) || minutes < 0)
            return "--";
        if (minutes < 1)
            return "<1m";
        if (minutes < 60)
            return Math.round(minutes) + "m";
        const hours = Math.floor(minutes / 60);
        const remainder = Math.round(minutes % 60);
        return hours + "h " + remainder + "m";
    }

    function issElevationColor(value) {
        const degrees = Number(value);
        if (!isFinite(degrees))
            return Colors.white;
        if (degrees >= 60)
            return Colors.magenta;
        if (degrees >= 30)
            return Colors.orange;
        if (degrees >= 10)
            return Colors.cyan;
        return Colors.blue;
    }

    function moonInputIssue() {
        const request = moonService.request || {};
        const missing = [];
        if (!request.dateValid)
            missing.push("DATE");
        if (!request.coordinatesValid)
            missing.push("COORDINATES");
        if (!request.offsetValid)
            missing.push("CIVIL OFFSET");
        return missing.length > 0
            ? "INVALID/MISSING " + missing.join(" + ")
            : "INPUTS WAITING";
    }

    function eclipseDateLabel(value) {
        const text = String(value || "");
        return /^\d{4}-\d{2}-\d{2}$/.test(text)
            ? text.slice(0, 4) + " "
              + text.slice(5, 7) + "/" + text.slice(8, 10)
            : "--";
    }

    function eclipseDaysLabel(value) {
        const days = Number(value);
        if (!isFinite(days) || days < 0)
            return "--";
        if (days === 0)
            return "TODAY";
        return days === 1 ? "1 DAY" : Math.round(days) + " DAYS";
    }

    function eclipseColor(row) {
        if (!row)
            return Colors.white;
        if (String(row.body || "") === "SOLAR")
            return String(row.phase || "") === "TOTAL"
                ? Colors.orange : Colors.yellow;
        return String(row.phase || "") === "TOTAL"
            ? Colors.magenta : Colors.cyan;
    }

    function planetStatusColor(status) {
        switch (String(status || "")) {
        case "NORMAL": return Colors.cyan;
        case "CONTINUOUSLY ABOVE HORIZON": return Colors.green;
        case "CONTINUOUSLY BELOW HORIZON": return Colors.blue;
        case "INDETERMINATE": return Colors.yellow;
        default: return Colors.orange;
        }
    }

    function planetAngleLabel(value, suffix) {
        const number = Number(value);
        return isFinite(number)
            ? Math.round(number) + String(suffix || "°")
            : "--";
    }

    function meteorUtcLabel(value) {
        const text = String(value || "");
        return /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}/.test(text)
            ? text.slice(5, 10) + " " + text.slice(11, 16) + "Z"
            : "--";
    }

    function meteorDaysLabel(value) {
        const days = Number(value);
        if (!isFinite(days))
            return "--";
        if (days < 0.05)
            return "<0.1d";
        return days < 10 ? days.toFixed(1) + "d"
                         : Math.round(days) + "d";
    }

    function meteorAltitudeLabel(value) {
        const altitude = Number(value);
        return isFinite(altitude)
            ? altitude.toFixed(0) + "°"
            : "--";
    }

    // Normalized live telemetry scales preserved from the original page.
    readonly property real temperatureMeter:
        Math.max(0, Math.min(1, temperatureValue / 120))
    readonly property real aqiMeter:
        Math.max(0, Math.min(1, aqiValue / 500))
    readonly property real humidityMeter:
        Math.max(0, Math.min(1, humidityValue / 100))
    readonly property real windMeter:
        Math.max(0, Math.min(1, windValue / 50))
    readonly property real cloudCoverMeter:
        Math.max(0, Math.min(1, cloudCoverValue / 100))
    // UV 11+ is the standard "extreme" top category, so cap the compact
    // instrument there instead of inventing a weather-specific ceiling.
    readonly property real uvMeter:
        Math.max(0, Math.min(1, uvValue / 11))

    function chanceMeter(value) {
        const number = Number(value);
        if (!isFinite(number) || number < 0)
            return 0;
        return Math.max(0, Math.min(1, number / 100));
    }

    readonly property string conditionText:
        weatherReady && weatherService.condition
        ? weatherService.condition.toUpperCase()
        : weatherLoading ? "RECEIVING..." : "DATA OFFLINE"
    // SKY shares the dock's condition glyphs and semantic colors.
    function iconState(condition, weatherCode, current) {
        const now = sky.cycleClockMs;
        return WeatherDockPolicy.classify({
            ready: true, errorText: "", weatherTimeMs: now, nowMs: now,
            weatherCode: weatherCode || "", condition: condition || "",
            windMph: current && weatherReady ? weatherService.windMph : 0,
            uvIndex: current && weatherReady ? weatherService.uvIndex : -1,
            aqiReady: Boolean(current && aqiReady), aqiErrorText: "",
            aqiTimeMs: now, aqi: current && aqiReady ? weatherService.aqi : -1
        });
    }

    function iconColor(name) {
        switch (name) {
        case "red": return Colors.red;
        case "orange": return Colors.orange;
        case "yellow": return Colors.yellow;
        case "green": return Colors.green;
        case "omnitrix": return Colors.omnitrix;
        case "cyan": return Colors.cyan;
        case "blue": return Colors.blue;
        case "magenta": return Colors.magenta;
        default: return Colors.white;
        }
    }

    readonly property var conditionState: weatherReady
        ? iconState(weatherService.condition, weatherService.weatherCode, true)
        : { icon: "?", color: "white" }

    function windAngle(direction) {
        const directions = [
            "N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
            "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"
        ];
        const at = directions.indexOf(String(direction || "").toUpperCase());
        return at < 0 ? 0 : at * 22.5;
    }

    readonly property color meterBorderColor: Colors.cyan
    readonly property color meterFillColor: Colors.orange

    color: Colors.black

    // SKY extends beyond the fixed-height station when forecast artwork is
    // enlarged. Measure its real content and scroll rather than clipping rows.
    Flickable {
        id: skyScroll
        visible: !sky.sourceOnly
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // W9 // Fixed main WEATHER screens do not expose vertical scrolling.
        interactive: sky.weatherFocus === ""
        contentWidth: width
        contentHeight: Math.max(height, skyContent.y + skyContent.implicitHeight + 12)

        Column {
            id: skyContent
            x: 20
            y: 12
            width: Math.max(0, skyScroll.width - 40)
            spacing: 6

            Row {
            visible: sky.sectionVisible("header")
            width: parent.width

            GohuText {
                visible: sky.subjectRoute === ""
                text: "☁  SKY"
                font.pixelSize: 24
                color: Colors.cyan
            }

            GohuText {
                visible: sky.subjectRoute !== ""
                         && sky.subjectRoute.indexOf("cosmos/") !== 0
                text: "☁  WEATHER"
                font.pixelSize: 24
                color: Colors.cyan
            }

            GohuText {
                visible: sky.subjectRoute.indexOf("cosmos/") === 0
                text: "✦  COSMOS"
                font.pixelSize: 24
                color: Colors.cyan
            }

            Item {
                width: parent.width - 240
                height: 1
            }

            GohuText {
                // COSMOS needs the weather service for local coordinates
                // and solar time, not for presenting an Earth-weather feed.
                text: sky.subjectRoute.indexOf("cosmos/") === 0
                      ? (sky.weatherReady ? "LOCAL REFERENCE READY"
                                          : "LOCAL REFERENCE WAITING")
                      : sky.weatherReady
                        ? "WEATHER ONLINE"
                        : sky.weatherLoading
                          ? "RECEIVING"
                          : "OFFLINE"
                font.pixelSize: 12
                color: sky.weatherReady ? Colors.cyan : Colors.orange
            }
        }

        // W8 // One compact instrument leads both the full WEATHER terminal
        // and the OVERVIEW. Detailed current/air and original forecast artwork
        // below are sourced by this same StationSky and shared weatherService.
        StationWeatherTerminalSummary {
            objectName: "weather-w8-full-terminal-summary"
            visible: sky.subjectRoute === "weather/conditions/current"
                     && sky.weatherFocus === ""
            width: skyContent.width
            height: visible ? 164 : 0
            compact: false
            weatherService: sky.weatherService
        }

        // SUN keeps local solar geometry, and offers the physical solar
        // activity and cycle instruments without mixing them with Kp/wind.
        Row {
            id: sunSubjectActions
            visible: sky.subjectRoute.indexOf("cosmos/sun/") === 0
            width: parent.width
            height: visible ? 42 : 0
            spacing: 8

            Rectangle {
                id: solarFluxBay
                width: Math.max(1,(sunSubjectActions.width
                        - 2*sunSubjectActions.spacing)/3)
                height: 37
                color: Colors.dark
                border.width: 1
                border.color: Colors.orange
                Column {
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 2
                    SecondaryText {
                        text: "SOLAR RADIO FLUX // F10.7"
                        font.pixelSize: 9
                    }
                    GohuText {
                        text: sky.spaceService && sky.spaceService.solarFluxReady
                              ? sky.spaceService.solarFluxText : "-- SFU"
                        font.pixelSize: 14
                        color: Colors.white
                    }
                }
            }

            ActionButton {
                width: solarFluxBay.width
                height: 37
                label: "SUVI / X-RAY / FLARES"
                labelPixelSize: 9
                accentColor: Colors.orange
                onClicked: sky.routeRequested("cosmos/sun/activity")
            }

            ActionButton {
                width: solarFluxBay.width
                height: 37
                label: "SOLAR CYCLE"
                labelPixelSize: 10
                accentColor: Colors.yellow
                onClicked: sky.routeRequested("cosmos/sun/cycle")
            }
        }

        // The EVENTS landing holds all three real source sections. Jump to
        // the desired section without adding a second event-data renderer.
        Row {
            id: eventsJumpRow
            width: parent.width
            height: visible ? 30 : 0
            spacing: 7
            visible: sky.subjectRoute === "cosmos/events/overview"

            Repeater {
                model: [
                    {label:"METEOR SHOWERS",target:"meteor"},
                    {label:"ECLIPSES",target:"eclipses"},
                    {label:"ISS PASSES",target:"iss"}
                ]
                delegate: ActionButton {
                    required property var modelData
                    width: Math.max(1,(eventsJumpRow.width
                        - 2*eventsJumpRow.spacing)/3)
                    height: 27
                    label: modelData.label
                    labelPixelSize: 10
                    accentColor: modelData.target === "meteor"
                                 ? Colors.magenta : Colors.cyan
                    onClicked: {
                        const targetY = modelData.target === "meteor"
                            ? meteorEventSection.y
                            : modelData.target === "eclipses"
                              ? eclipseEventSection.y : issEventSection.y;
                        skyScroll.contentY = Math.max(0, Math.min(
                            skyScroll.contentHeight - skyScroll.height,
                            skyContent.y + targetY - 12));
                    }
                }
            }
        }

        // V2 COSMOS visual astronomy. Reads the same existing Moon
        // response and calibrated Sun calculation as the text instruments.
        // CLASSIC and WEATHER pages keep their original layout unchanged.
        StationCosmosVisualInstruments {
            width: parent.width
            visible: sky.subjectRoute.indexOf("cosmos/") === 0
                     && (CosmosPanelPolicy.visibleFor("sky",sky.subjectRoute,"moon")
                         || CosmosPanelPolicy.visibleFor("sky",sky.subjectRoute,"astronomy")
                         || CosmosPanelPolicy.visibleFor("sky",sky.subjectRoute,"twilight"))
            height: visible ? 304 : 0
            showMoon: CosmosPanelPolicy.visibleFor("sky",sky.subjectRoute,"moon")
            showSun: CosmosPanelPolicy.visibleFor("sky",sky.subjectRoute,"astronomy")
                     || CosmosPanelPolicy.visibleFor("sky",sky.subjectRoute,"twilight")
            moonReady: moonService.ready
            moonEphemeris: moonService.ephemeris
            astronomySummary: sky.astronomySummary
            twilightSummary: sky.twilightSummary
            currentSolarPosition: sky.currentSolarPosition
            providerLocalMinute: sky.providerLocalMinute
            solarDate: sky.astronomySummary.date
            // Existing provider civil offset is preferred; calibrated
            // sunrise offset remains the established fallback.
            solarCivilOffsetMinutes: sky.moonCivilOffsetMinutes
            solarOffsetSource: sky.moonCivilOffsetSource
            latitude: sky.weatherService ? sky.weatherService.latitude : ""
            longitude: sky.weatherService ? sky.weatherService.longitude : ""
        }

        StationRuntimeRack {
            visible: sky.sectionVisible("runtime")
            width: parent.width
            rows: sky.runtimeRows
        }

        StationSectionDivider {
            visible: sky.sectionVisible("current")
            width: parent.width
            title: "CURRENT // CONDITIONS"
        }

        Row {
            visible: sky.sectionVisible("current")
            spacing: 13

            Column {
                width: 135
                spacing: 6

                SecondaryText {
                    text: "TEMPERATURE"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.weatherReady
                          ? weatherService.tempF + "°F" : "--°F"
                    font.pixelSize: 30
                    color: Colors.orange
                }

                GohuText {
                    text: sky.weatherReady
                          ? "FEELS " + weatherService.feelsLikeF + "°F"
                          : "FEELS --°F"
                    font.pixelSize: 11
                    color: Colors.white
                }

                Rectangle {
                    width: 115
                    height: 8
                    color: Colors.black
                    border.width: 1
                    border.color: sky.meterBorderColor

                    Rectangle {
                        x: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 4) * sky.temperatureMeter
                        height: parent.height - 4
                        color: sky.meterFillColor
                    }
                }
            }

            // Center the enlarged sun in the fixed-height condition bay.
            // Neither the bay height nor the divider below it moves.
            Column {
                width: 190 * sky.forecastArtworkScale
                spacing: 2

                SecondaryText {
                    text: "CONDITION"
                    font.pixelSize: 11
                }

                Item {
                    width: parent.width
                    height: 116 * sky.forecastArtworkScale

                    GohuText {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        width: 98
                        text: sky.conditionText
                        font.pixelSize: 14
                        wrapMode: Text.WordWrap
                        color: Colors.orange
                    }

                    Item {
                        width: 140 * sky.forecastArtworkScale
                        height: parent.height
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.horizontalCenterOffset: -24

                        SafeDropShadow {
                            anchors.fill: conditionIconGlyph
                            safeSource: conditionIconGlyph
                            requestedVisible: !skyCurrentArtwork.available && sky.currentCelestialMode === "weather"
                            radius: 12
                            samples: 25
                            horizontalOffset: 0
                            verticalOffset: 0
                            transparentBorder: true
                            opacity: 0.95
                            color: sky.iconColor(sky.conditionState.color)
                        }

                        Text {
                            id: conditionIconGlyph
                            anchors.centerIn: parent
                            text: sky.conditionState.icon
                            font.pixelSize: 104
                            color: sky.iconColor(sky.conditionState.color)
                            visible: !skyCurrentArtwork.available && sky.currentCelestialMode === "weather"
                        }

                        WeatherCelestialGlyph {
                            id: currentCelestialIcon
                            anchors.centerIn: parent
                            width: 86
                            height: 86
                            mode: sky.currentCelestialMode
                            weatherKind: WeatherCyclePolicy.nightKind(sky.conditionState)
                            solar: sky.skyCycle.solar
                            moonPhase: sky.skyCycle.moonPhase
                            ink: sky.iconColor(sky.conditionState.color)
                            visible: !skyCurrentArtwork.available && sky.currentCelestialMode !== "weather"
                        }
                        WeatherCandidateArtwork {
                            id: skyCurrentArtwork
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 0
                            width: Math.min(parent.width,parent.height)
                            height: width
                            conditionState: sky.weatherReady ? sky.conditionState : null
                            reading: sky.weatherService
                            cycle: sky.skyCycle
                            legacyMode: sky.currentCelestialMode
                            stale: sky.currentArtworkStale
                        }

                        SafeDropShadow {
                            anchors.fill: currentCelestialIcon
                            safeSource: currentCelestialIcon
                            requestedVisible: currentCelestialIcon.visible
                                             && sky.skyCycle.solar !== "night"
                            radius: 12
                            samples: 25
                            horizontalOffset: 0
                            verticalOffset: 0
                            transparentBorder: true
                            opacity: 0.95
                            color: sky.iconColor(sky.conditionState.color)
                            z: -1
                        }

                    }
                }
            }

            Column {
                width: 125
                spacing: 6

                SecondaryText {
                    text: "AIR QUALITY"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.aqiReady ? String(weatherService.aqi) : "--"
                    font.pixelSize: 20
                    color: Colors.white
                }

                GohuText {
                    text: sky.aqiReady ? weatherService.aqiLabel : "OFFLINE"
                    font.pixelSize: 10
                    color: Colors.white
                }

                Rectangle {
                    width: 88
                    height: 8
                    color: Colors.black
                    border.width: 1
                    border.color: sky.meterBorderColor

                    Rectangle {
                        x: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 4) * sky.aqiMeter
                        height: parent.height - 4
                        color: sky.meterFillColor
                    }
                }
            }

            Column {
                width: 110
                spacing: 6

                SecondaryText {
                    text: "HUMIDITY"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.weatherReady
                          ? weatherService.humidity + "%" : "--%"
                    font.pixelSize: 20
                    color: Colors.white
                }

                Rectangle {
                    width: 86
                    height: 8
                    color: Colors.black
                    border.width: 1
                    border.color: sky.meterBorderColor

                    Rectangle {
                        x: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 4) * sky.humidityMeter
                        height: parent.height - 4
                        color: sky.meterFillColor
                    }
                }
            }

            Row {
                width: 175
                spacing: 8

                GohuText {
                    text: "↑"
                    font.pixelSize: 28
                    color: Colors.orange
                    rotation: sky.windAngle(
                        sky.weatherReady ? weatherService.windDirection : ""
                    )
                }

                Column {
                    spacing: 6

                    SecondaryText {
                        text: "WIND"
                        font.pixelSize: 11
                    }

                    GohuText {
                        text: sky.weatherReady
                              ? weatherService.windDirection
                                + "  " + weatherService.windMph + " MPH"
                              : "--  -- MPH"
                        font.pixelSize: 14
                        color: Colors.white
                    }

                    Rectangle {
                        width: 110
                        height: 8
                        color: Colors.black
                        border.width: 1
                        border.color: sky.meterBorderColor

                        Rectangle {
                            x: 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: (parent.width - 4) * sky.windMeter
                            height: parent.height - 4
                            color: sky.meterFillColor
                        }
                    }
                }
            }
        }

        StationSectionDivider {
            visible: sky.sectionVisible("atmosphere")
            width: parent.width
            title: "ATMOSPHERE // OBSERVATION"
        }

        Row {
            visible: sky.sectionVisible("atmosphere")
            spacing: 18

            Column {
                width: 135
                spacing: 5

                SecondaryText {
                    text: "PRESSURE"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.numericText(
                        sky.pressureValue, 0, " hPa"
                    )
                    font.pixelSize: 16
                    color: Colors.white
                }
            }

            Column {
                width: 135
                spacing: 5

                SecondaryText {
                    text: "VISIBILITY"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.numericText(
                        sky.visibilityValue, 1, " mi"
                    )
                    font.pixelSize: 16
                    color: Colors.white
                }
            }

            Column {
                width: 135
                spacing: 5

                SecondaryText {
                    text: "CLOUD COVER"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.numericText(
                        sky.cloudCoverValue, 0, "%"
                    )
                    font.pixelSize: 16
                    color: Colors.white
                }

                Rectangle {
                    width: 115
                    height: 8
                    color: Colors.black
                    border.width: 1
                    border.color: sky.meterBorderColor

                    Rectangle {
                        x: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 4) * sky.cloudCoverMeter
                        height: parent.height - 4
                        color: sky.meterFillColor
                    }
                }
            }

            Column {
                width: 135
                spacing: 5

                SecondaryText {
                    text: "PRECIP"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.numericText(
                        sky.precipValue, 1, " mm"
                    )
                    font.pixelSize: 16
                    color: Colors.white
                }
            }

            Column {
                width: 125
                spacing: 5

                SecondaryText {
                    text: "UV INDEX"
                    font.pixelSize: 11
                }

                GohuText {
                    text: sky.numericText(
                        sky.uvValue, 0, ""
                    )
                    font.pixelSize: 16
                    color: sky.uvValue >= 8
                           ? Colors.red
                           : sky.uvValue >= 6
                             ? Colors.orange
                             : sky.uvValue >= 3
                               ? Colors.yellow : Colors.cyan
                }

                Rectangle {
                    width: 105
                    height: 8
                    color: Colors.black
                    border.width: 1
                    border.color: sky.meterBorderColor

                    Rectangle {
                        x: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 4) * sky.uvMeter
                        height: parent.height - 4
                        color: sky.meterFillColor
                    }
                }
            }
        }

        StationSectionDivider {
            visible: sky.sectionVisible("astronomy")
            width: parent.width
            title: "ASTRONOMY // SUN + MOON"
        }

        Row {
            spacing: 12
            visible: sky.sectionVisible("astronomy") && (sky.astronomySummary.available)

            Column {
                width: 118
                spacing: 4

                SecondaryText {
                    text: "DATE"
                    font.pixelSize: 10
                }

                GohuText {
                    text: sky.astronomySummary.date
                    font.pixelSize: 13
                    color: Colors.white
                }
            }

            Column {
                width: 126
                spacing: 4

                SecondaryText {
                    text: "SUNRISE"
                    font.pixelSize: 10
                }

                GohuText {
                    text: sky.astronomySummary.sunrise
                    font.pixelSize: 14
                    color: Colors.white
                }
            }

            Column {
                width: 126
                spacing: 4

                SecondaryText {
                    text: "SUNSET"
                    font.pixelSize: 10
                }

                GohuText {
                    text: sky.astronomySummary.sunset
                    font.pixelSize: 14
                    color: Colors.white
                }
            }

            Column {
                width: 126
                spacing: 4

                SecondaryText {
                    text: "DAYLIGHT"
                    font.pixelSize: 10
                }

                GohuText {
                    text: sky.astronomySummary.daylightLabel
                    font.pixelSize: 14
                    color: Colors.white
                }
            }

            Column {
                width: 238
                spacing: 4
                // SUN landing keeps only solar metrics; the original full
                // astronomy report still includes both celestial bodies.
                visible: sky.subjectRoute !== "cosmos/sun/position"

                SecondaryText {
                    text: "MOON"
                    font.pixelSize: 10
                }

                GohuText {
                    text: sky.astronomySummary.moonPhaseLabel
                    font.pixelSize: 12
                    color: Colors.white
                }

                QuietText {
                    text: sky.astronomySummary.moonIllumination >= 0
                          ? "ILLUMINATION "
                            + Math.round(sky.astronomySummary.moonIllumination)
                            + "%"
                          : "ILLUMINATION --"
                    font.pixelSize: 9
                }
            }
        }

        QuietText {
            visible: sky.sectionVisible("astronomy") && (!sky.astronomySummary.available)
            text: "ASTRONOMY DATA UNAVAILABLE IN CURRENT DAILY PROVIDER PAYLOAD"
            font.pixelSize: 9
        }

        QuietText {
            visible: sky.sectionVisible("astronomy") && (sky.astronomySummary.available)
            text: "WTTR.IN DAILY ASTRONOMY // DAYLIGHT DERIVED FROM PROVIDER SUNRISE + SUNSET"
            font.pixelSize: 9
        }


        StationSectionDivider {
            visible: sky.sectionVisible("iss")
            width: parent.width
            title: "ISS PASSES // SKYFIELD + SGP4"
        }

        Column {
            id: issEventSection
            visible: sky.sectionVisible("iss")
            width: parent.width
            spacing: 7

            Row {
                width: parent.width
                spacing: 12

                GohuText {
                    text: !issPassService.configured
                          ? "LOCATION UNAVAILABLE"
                          : issPassService.loading
                            ? "PREDICTING"
                            : issPassService.failed
                              ? (issPassService.ready
                                 ? "DEGRADED" : "OFFLINE")
                              : issPassService.ready
                                ? "RECEIVED" : "WAITING"
                    font.pixelSize: 10
                    color: issPassService.failed
                           ? Colors.yellow
                           : issPassService.ready
                             ? Colors.cyan : Colors.orange
                }

                QuietText {
                    width: Math.max(0, parent.width - 150)
                    text: issPassService.ready
                          ? issPassService.sourceName
                            + " // ORBIT "
                            + issPassService.orbitalSource
                            + " // "
                            + issPassService.passCount
                            + " UPCOMING GEOMETRIC PASSES"
                          : "ISS NORAD 25544 // LOCATION-SCOPED PASS PREDICTION"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            QuietText {
                visible: issPassService.failed
                width: parent.width
                text: issPassService.errorText
                font.pixelSize: 9
                color: Colors.yellow
            }

            Row {
                width: parent.width
                spacing: 12
                visible: issPassService.ready && !!issPassService.orbit

                QuietText {
                    width: 260
                    text: issPassService.orbit
                          ? "OBJECT // "
                            + String(issPassService.orbit.objectName || "ISS")
                            + " // NORAD "
                            + String(issPassService.orbit.noradId || "25544")
                          : "OBJECT // ISS"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }

                QuietText {
                    width: 300
                    text: issPassService.orbit
                          ? "ELEMENT EPOCH // "
                            + String(
                                  issPassService.orbit.elementEpochUtc || "--"
                              )
                          : "ELEMENT EPOCH // --"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }

                QuietText {
                    width: Math.max(0, parent.width - 584)
                    text: issPassService.predictionModel
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            Row {
                id: issPassRow
                width: parent.width
                spacing: 7
                visible: issPassService.ready

                Repeater {
                    model: issPassService.passes.slice(0, 4)

                    delegate: Rectangle {
                        required property var modelData
                        width: Math.max(
                            0,
                            (issPassRow.width - 3 * issPassRow.spacing) / 4
                        )
                        height: 132
                        color: Colors.dark
                        border.width: 1
                        border.color: sky.issElevationColor(
                            modelData.culminate.degrees
                        )

                        Column {
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 4

                            GohuText {
                                width: parent.width
                                text: "IN "
                                      + sky.issCountdownLabel(
                                            modelData.minutesUntilRise
                                        )
                                font.pixelSize: 11
                                color: sky.issElevationColor(
                                    modelData.culminate.degrees
                                )
                            }

                            QuietText {
                                width: parent.width
                                text: "RISE // "
                                      + sky.issUtcLabel(
                                            modelData.rise.time
                                        )
                                      + " // "
                                      + modelData.rise.direction
                                elide: Text.ElideRight
                                font.pixelSize: 8
                            }

                            QuietText {
                                width: parent.width
                                text: "PEAK // "
                                      + sky.issUtcLabel(
                                            modelData.culminate.time
                                        )
                                elide: Text.ElideRight
                                font.pixelSize: 8
                            }

                            GohuText {
                                width: parent.width
                                text: Number(
                                          modelData.culminate.degrees
                                      ).toFixed(0)
                                      + "° // "
                                      + modelData.culminate.direction
                                font.pixelSize: 10
                                color: sky.issElevationColor(
                                    modelData.culminate.degrees
                                )
                            }

                            QuietText {
                                width: parent.width
                                text: "SET // "
                                      + sky.issUtcLabel(
                                            modelData.set.time
                                        )
                                      + " // "
                                      + modelData.set.direction
                                elide: Text.ElideRight
                                font.pixelSize: 8
                            }

                            QuietText {
                                width: parent.width
                                text: "DURATION // "
                                      + modelData.durationLabel
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }

            QuietText {
                width: parent.width
                text: "GEOMETRIC HORIZON PASSES ONLY // PEAK ELEVATION + AZIMUTH COME FROM THE PASS PREDICTOR // CELESTRAK ELEMENT EPOCH SHOWN FOR PROVENANCE"
                font.pixelSize: 9
            }

            QuietText {
                width: parent.width
                text: "OPTICAL VISIBILITY NOT EVALUATED // SUNLIGHT, EARTH SHADOW, CLOUDS, SKY BRIGHTNESS + LOCAL OBSTRUCTIONS CAN MAKE A GEOMETRIC PASS INVISIBLE"
                font.pixelSize: 9
                color: Colors.orange
            }
        }

        StationSectionDivider {
            visible: sky.sectionVisible("moon")
            width: parent.width
            title: "MOON // USNO EPHEMERIS"
        }

        Column {
            visible: sky.sectionVisible("moon")
            width: parent.width
            spacing: 7

            Row {
                width: parent.width
                spacing: 12

                GohuText {
                    text: !moonService.configured
                          ? "UNAVAILABLE"
                          : moonService.loading
                            ? "RECEIVING"
                            : moonService.failed
                              ? "OFFLINE"
                              : moonService.ready
                                ? "RECEIVED"
                                : "WAITING"
                    font.pixelSize: 10
                    color: moonService.failed
                           ? Colors.orange
                           : moonService.ready
                             ? Colors.cyan : Colors.white
                }

                QuietText {
                    width: Math.max(0, parent.width - 110)
                    text: moonService.configured
                          ? "U.S. NAVAL OBSERVATORY // "
                            + sky.utcOffsetLabel(
                                  moonService.request.tzHours
                              )
                            + " // " + sky.moonCivilOffsetSource
                            + " // " + moonService.request.date
                          : sky.moonInputIssue()
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            Row {
                width: parent.width
                spacing: 12
                visible: moonService.ready

                Column {
                    width: 126
                    spacing: 4
                    SecondaryText {
                        text: "MOONRISE"
                        font.pixelSize: 9
                    }
                    GohuText {
                        text: moonService.ephemeris.rise
                        font.pixelSize: 14
                        color: Colors.cyan
                    }
                }

                Column {
                    width: 126
                    spacing: 4
                    SecondaryText {
                        text: "UPPER TRANSIT"
                        font.pixelSize: 9
                    }
                    GohuText {
                        text: moonService.ephemeris.transit
                        font.pixelSize: 14
                        color: Colors.white
                    }
                }

                Column {
                    width: 126
                    spacing: 4
                    SecondaryText {
                        text: "MOONSET"
                        font.pixelSize: 9
                    }
                    GohuText {
                        text: moonService.ephemeris.set
                        font.pixelSize: 14
                        color: Colors.magenta
                    }
                }

                Column {
                    width: 220
                    spacing: 4
                    SecondaryText {
                        text: "USNO PHASE"
                        font.pixelSize: 9
                    }
                    GohuText {
                        width: parent.width
                        text: moonService.ephemeris.phase
                        elide: Text.ElideRight
                        font.pixelSize: 12
                        color: Colors.white
                    }
                }

                Column {
                    width: 126
                    spacing: 4
                    SecondaryText {
                        text: "ILLUMINATION"
                        font.pixelSize: 9
                    }
                    GohuText {
                        text: moonService.ephemeris.illumination >= 0
                              ? Math.round(
                                    moonService.ephemeris.illumination
                                ) + "%"
                              : "--"
                        font.pixelSize: 14
                        color: Colors.yellow
                    }
                }
            }

            QuietText {
                visible: moonService.ready
                         && moonService.ephemeris.noRiseSet
                width: parent.width
                text: "USNO RETURNED NO MOONRISE OR MOONSET FOR THIS LOCAL DATE // NO EVENT IS INVENTED"
                font.pixelSize: 9
                color: Colors.orange
            }

            QuietText {
                visible: moonService.failed
                width: parent.width
                text: moonService.errorText
                font.pixelSize: 9
                color: Colors.orange
            }

            QuietText {
                width: parent.width
                text: "USNO ONE-DAY RISE/SET/TRANSIT // OPEN-METEO RESOLVED CIVIL OFFSET // SUNRISE CALIBRATION FALLBACK // DATE-SCOPED REQUEST"
                font.pixelSize: 9
            }
        }


        // Subject-owned lunar current-position instrument. It reads the
        // existing USNO celestial-navigation service without also showing the
        // planetary and constellation sections from the complete sky report.
        StationSectionDivider {
            visible: sky.subjectRoute !== ""
                     && sky.sectionVisible("moon-position")
            width: parent.width
            title: "MOON // CURRENT POSITION"
        }

        Column {
            visible: sky.subjectRoute !== ""
                     && sky.sectionVisible("moon-position")
            width: parent.width
            spacing: 8

            Row {
                width: parent.width
                spacing: 12
                GohuText {
                    text: !celnavService.configured
                          ? "LOCATION UNAVAILABLE"
                          : celnavService.loading
                            ? "RECEIVING"
                            : celnavService.failed
                              ? (celnavService.ready ? "DEGRADED" : "OFFLINE")
                            : celnavService.ready ? "RECEIVED" : "WAITING"
                    font.pixelSize: 10
                    color: celnavService.failed
                           ? Colors.yellow
                           : celnavService.ready ? Colors.cyan : Colors.orange
                }
                QuietText {
                    width: Math.max(0,parent.width - 170)
                    text: celnavService.ready && celnavService.snapshot
                          ? "USNO CELESTIAL FIX // "
                            + celnavService.snapshot.date + " "
                            + celnavService.snapshot.time + " UTC"
                          : "USNO // CURRENT SKY POSITION"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }
            Row {
                visible: celnavService.ready && !!celnavService.snapshot
                width: parent.width
                spacing: 8
                Repeater {
                    model: [
                        {title:"VISIBILITY",value: celnavService.snapshot
                            && celnavService.snapshot.moon
                            ? "ABOVE DISPLAY LIMIT" : "NOT IN USNO LIST"},
                        {title:"ALTITUDE // HC",value: celnavService.snapshot
                            && celnavService.snapshot.moon
                            ? sky.skyAngleText(celnavService.snapshot.moon.altitude)
                            : "--"},
                        {title:"AZIMUTH // ZN",value: celnavService.snapshot
                            && celnavService.snapshot.moon
                            ? sky.skyAngleText(celnavService.snapshot.moon.azimuth)
                              + " // " + celnavService.snapshot.moon.direction
                            : "--"}
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: Math.max(1,(parent.width - 2*parent.spacing)/3)
                        height: 66
                        color: Colors.dark
                        border.width: 1
                        border.color: Colors.magenta
                        Column {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 5
                            SecondaryText {
                                text: modelData.title
                                font.pixelSize: 9
                            }
                            GohuText {
                                width: parent.width
                                text: modelData.value
                                color: Colors.white
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
            QuietText {
                width: parent.width
                text: "USNO CELESTIAL POSITION // MOON MAY BE ABSENT BELOW THE PROVIDER DISPLAY LIMIT"
                font.pixelSize: 9
                color: Colors.yellow
            }
        }

        StationSectionDivider {
            visible: sky.sectionVisible("eclipses")
            width: parent.width
            title: "ECLIPSES // NASA GSFC"
        }

        Column {
            id: eclipseEventSection
            visible: sky.sectionVisible("eclipses")
            width: parent.width
            spacing: 7

            Row {
                width: parent.width
                spacing: 12

                GohuText {
                    text: eclipseService.loading
                          ? "READING CATALOG"
                          : eclipseService.failed
                            ? (eclipseService.ready
                               ? "DEGRADED" : "OFFLINE")
                            : eclipseService.ready
                              ? "RECEIVED" : "WAITING"
                    font.pixelSize: 10
                    color: eclipseService.failed
                           ? Colors.yellow
                           : eclipseService.ready
                             ? Colors.cyan : Colors.orange
                }

                QuietText {
                    width: Math.max(0, parent.width - 150)
                    text: eclipseService.ready
                          ? eclipseService.sourceName
                            + " // "
                            + eclipseService.eventCount
                            + " UPCOMING EVENTS IN FETCH WINDOW"
                          : "NASA GODDARD ECLIPSE WEB SITE // GLOBAL UTC CALENDAR"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            QuietText {
                visible: eclipseService.failed
                width: parent.width
                text: eclipseService.errorText
                font.pixelSize: 9
                color: Colors.yellow
            }

            Row {
                width: parent.width
                spacing: 12
                visible: eclipseService.ready

                Rectangle {
                    width: Math.max(0, (parent.width - 12) / 2)
                    height: 108
                    color: Colors.dark
                    border.width: 1
                    border.color: sky.eclipseColor(
                        eclipseService.nextSolar
                    )

                    Column {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 5

                        SecondaryText {
                            text: "NEXT SOLAR"
                            font.pixelSize: 9
                        }

                        GohuText {
                            width: parent.width
                            text: eclipseService.nextSolar
                                  ? eclipseService.nextSolar.event
                                  : "NO EVENT IN WINDOW"
                            elide: Text.ElideRight
                            font.pixelSize: 12
                            color: sky.eclipseColor(
                                eclipseService.nextSolar
                            )
                        }

                        QuietText {
                            width: parent.width
                            text: eclipseService.nextSolar
                                  ? sky.eclipseDateLabel(
                                        eclipseService.nextSolar.date
                                    )
                                    + " // "
                                    + sky.eclipseDaysLabel(
                                          eclipseService.nextSolar.daysUntil
                                      )
                                  : "DATE --"
                            font.pixelSize: 9
                        }

                        QuietText {
                            width: parent.width
                            text: "GLOBAL EVENT DATE // LOCAL VISIBILITY NOT YET CALCULATED"
                            font.pixelSize: 8
                            color: Colors.orange
                        }
                    }
                }

                Rectangle {
                    width: Math.max(0, (parent.width - 12) / 2)
                    height: 108
                    color: Colors.dark
                    border.width: 1
                    border.color: sky.eclipseColor(
                        eclipseService.nextLunar
                    )

                    Column {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 5

                        SecondaryText {
                            text: "NEXT LUNAR"
                            font.pixelSize: 9
                        }

                        GohuText {
                            width: parent.width
                            text: eclipseService.nextLunar
                                  ? eclipseService.nextLunar.event
                                  : "NO EVENT IN WINDOW"
                            elide: Text.ElideRight
                            font.pixelSize: 12
                            color: sky.eclipseColor(
                                eclipseService.nextLunar
                            )
                        }

                        QuietText {
                            width: parent.width
                            text: eclipseService.nextLunar
                                  ? sky.eclipseDateLabel(
                                        eclipseService.nextLunar.date
                                    )
                                    + " // "
                                    + sky.eclipseDaysLabel(
                                          eclipseService.nextLunar.daysUntil
                                      )
                                  : "DATE --"
                            font.pixelSize: 9
                        }

                        QuietText {
                            width: parent.width
                            text: "GLOBAL EVENT DATE // LOCAL VISIBILITY NOT YET CALCULATED"
                            font.pixelSize: 8
                            color: Colors.orange
                        }
                    }
                }
            }

            Row {
                id: eclipseEventRow
                width: parent.width
                spacing: 7
                visible: eclipseService.ready

                Repeater {
                    model: eclipseService.events.slice(0, 5)

                    delegate: Rectangle {
                        required property var modelData
                        width: Math.max(
                            0,
                            (eclipseEventRow.width
                             - 4 * eclipseEventRow.spacing) / 5
                        )
                        height: 82
                        color: Colors.dark
                        border.width: 1
                        border.color: sky.eclipseColor(modelData)

                        Column {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4

                            GohuText {
                                width: parent.width
                                text: modelData.phase
                                      + " " + modelData.body
                                elide: Text.ElideRight
                                font.pixelSize: 9
                                color: sky.eclipseColor(modelData)
                            }

                            QuietText {
                                width: parent.width
                                text: sky.eclipseDateLabel(
                                    modelData.date
                                )
                                font.pixelSize: 8
                            }

                            QuietText {
                                width: parent.width
                                text: sky.eclipseDaysLabel(
                                    modelData.daysUntil
                                )
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }

            QuietText {
                width: parent.width
                text: "NASA GSFC YEAR CATALOG // EVENT DATE + TYPE ONLY IN THIS SLICE // EXACT MAXIMUM TIME, CONTACTS, MAGNITUDE + OBSCURATION ARE NOT NORMALIZED HERE"
                font.pixelSize: 9
                color: Colors.orange
            }

            QuietText {
                width: parent.width
                text: "GLOBAL ECLIPSE ≠ VISIBLE FROM WEATHER FIX // LOCAL VISIBILITY + CONTACT CIRCUMSTANCES REMAIN A SEPARATE FUTURE LAYER"
                font.pixelSize: 9
                color: Colors.orange
            }
        }

        StationSectionDivider {
            visible: sky.sectionVisible("celestial-fix")
            width: parent.width
            title: "SKY NOW // USNO CELESTIAL FIX"
        }

        Column {
            visible: sky.sectionVisible("celestial-fix")
            width: parent.width
            spacing: 7

            Row {
                width: parent.width
                spacing: 12

                GohuText {
                    text: !celnavService.configured
                          ? "LOCATION UNAVAILABLE"
                          : celnavService.loading
                            ? "RECEIVING"
                            : celnavService.failed
                              ? (celnavService.ready
                                 ? "DEGRADED" : "OFFLINE")
                              : celnavService.ready
                                ? "RECEIVED"
                                : "WAITING"
                    font.pixelSize: 10
                    color: celnavService.failed
                           ? Colors.yellow
                           : celnavService.ready
                             ? Colors.cyan : Colors.orange
                }

                QuietText {
                    width: Math.max(0, parent.width - 150)
                    text: celnavService.ready
                          ? "U.S. NAVAL OBSERVATORY // "
                            + celnavService.snapshot.date
                            + " " + celnavService.snapshot.time
                            + " UTC"
                          : "USNO CELESTIAL NAVIGATION // CURRENT POSITION"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            QuietText {
                visible: celnavService.failed
                width: parent.width
                text: celnavService.errorText
                      + (celnavService.ready
                         ? " // LAST-GOOD SKY FIX RETAINED" : "")
                font.pixelSize: 9
                color: Colors.yellow
            }

            Rectangle {
                visible: celnavService.ready
                         && sky.subjectRoute.indexOf("cosmos/planets-stars/") !== 0
                width: parent.width
                height: 66
                color: Colors.dark
                border.width: 1
                border.color: celnavService.snapshot.moon
                              ? Colors.magenta : Colors.white

                Row {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 14

                    Column {
                        width: 210
                        spacing: 4

                        SecondaryText {
                            text: "MOON // CURRENT POSITION"
                            font.pixelSize: 9
                        }

                        GohuText {
                            text: celnavService.snapshot.moon
                                  ? "ABOVE USNO DISPLAY LIMIT"
                                  : "NOT IN CURRENT USNO LIST"
                            font.pixelSize: 11
                            color: celnavService.snapshot.moon
                                   ? Colors.magenta : Colors.white
                        }
                    }

                    Column {
                        width: 150
                        spacing: 4

                        SecondaryText {
                            text: "ALTITUDE // HC"
                            font.pixelSize: 9
                        }

                        GohuText {
                            text: celnavService.snapshot.moon
                                  ? sky.skyAngleText(
                                        celnavService.snapshot.moon.altitude
                                    )
                                  : "--"
                            font.pixelSize: 16
                            color: Colors.white
                        }
                    }

                    Column {
                        width: 190
                        spacing: 4

                        SecondaryText {
                            text: "AZIMUTH // ZN"
                            font.pixelSize: 9
                        }

                        GohuText {
                            text: celnavService.snapshot.moon
                                  ? sky.skyAngleText(
                                        celnavService.snapshot.moon.azimuth
                                    )
                                    + " // "
                                    + celnavService.snapshot.moon.direction
                                  : "--"
                            font.pixelSize: 16
                            color: Colors.cyan
                        }
                    }

                    QuietText {
                        width: Math.max(0, parent.width - 590)
                        text: celnavService.snapshot.moon
                              ? "GEOCENTRIC ALTITUDE + COMPUTED AZIMUTH"
                              : "USNO ONLY LISTS MOON WHEN HC > -3°"
                        wrapMode: Text.WordWrap
                        font.pixelSize: 9
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 5
                visible: celnavService.ready

                Row {
                    width: parent.width
                    spacing: 12

                    GohuText {
                        width: 220
                        text: "PLANETS ABOVE HORIZON // "
                              + celnavService.snapshot.planets.length
                        font.pixelSize: 10
                        color: Colors.orange
                    }

                    QuietText {
                        width: Math.max(0, parent.width - 232)
                        text: "USNO CATALOG DISPLAY THRESHOLD // PRACTICAL VISIBILITY NOT GUARANTEED"
                        font.pixelSize: 9
                    }
                }

                Repeater {
                    model: celnavService.snapshot.planets

                    delegate: Row {
                        required property var modelData
                        width: parent.width
                        spacing: 12

                        GohuText {
                            width: 160
                            text: modelData.name
                            font.pixelSize: 11
                            color: Colors.orange
                        }

                        QuietText {
                            width: 170
                            text: "ALT "
                                  + sky.skyAngleText(modelData.altitude)
                            font.pixelSize: 9
                        }

                        QuietText {
                            width: 210
                            text: "AZ "
                                  + sky.skyAngleText(modelData.azimuth)
                                  + " // " + modelData.direction
                            font.pixelSize: 9
                        }
                    }
                }

                QuietText {
                    visible: celnavService.snapshot.planets.length === 0
                    text: "NO NAVIGATIONAL PLANETS RETURNED ABOVE THE USNO DISPLAY THRESHOLD"
                    font.pixelSize: 9
                }
            }

            Column {
                width: parent.width
                spacing: 5
                visible: celnavService.ready

                GohuText {
                    text: "NAVIGATION STARS // CONSTELLATION CONTEXT // "
                          + celnavService.snapshot.stars.length
                    font.pixelSize: 10
                    color: Colors.cyan
                }

                Repeater {
                    model: celnavService.snapshot.stars.slice(0, 6)

                    delegate: Row {
                        required property var modelData
                        width: parent.width
                        spacing: 12

                        GohuText {
                            width: 160
                            text: modelData.name
                            font.pixelSize: 10
                            color: Colors.white
                        }

                        QuietText {
                            width: 190
                            text: modelData.constellation !== ""
                                  ? modelData.constellation
                                  : "CONSTELLATION --"
                            elide: Text.ElideRight
                            font.pixelSize: 9
                        }

                        QuietText {
                            width: 170
                            text: "ALT "
                                  + sky.skyAngleText(modelData.altitude)
                            font.pixelSize: 9
                        }

                        QuietText {
                            width: 180
                            text: "AZ "
                                  + sky.skyAngleText(modelData.azimuth)
                                  + " // " + modelData.direction
                            font.pixelSize: 9
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 12
                    visible: celnavService.snapshot.constellations
                             && celnavService.snapshot.constellations.length > 0

                    GohuText {
                        width: 240
                        text: "CONSTELLATION ANCHORS // "
                              + celnavService.snapshot.constellations.length
                        font.pixelSize: 10
                        color: Colors.magenta
                    }

                    QuietText {
                        width: Math.max(0, parent.width - 252)
                        text: "GROUPED FROM THE SAME CURRENT USNO NAVIGATION-STAR SNAPSHOT"
                        font.pixelSize: 9
                    }
                }

                Row {
                    id: constellationAnchorRow
                    width: parent.width
                    spacing: 7
                    visible: celnavService.snapshot.constellations
                             && celnavService.snapshot.constellations.length > 0

                    Repeater {
                        model: celnavService.snapshot.constellations
                               ? celnavService.snapshot.constellations.slice(0, 4)
                               : []

                        delegate: Rectangle {
                            required property var modelData
                            width: Math.max(
                                0,
                                (constellationAnchorRow.width
                                 - 3 * constellationAnchorRow.spacing) / 4
                            )
                            height: 98
                            color: Colors.dark
                            border.width: 1
                            border.color: Colors.magenta

                            Column {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 4

                                GohuText {
                                    width: parent.width
                                    text: modelData.name
                                    elide: Text.ElideRight
                                    font.pixelSize: 10
                                    color: Colors.magenta
                                }

                                QuietText {
                                    width: parent.width
                                    text: modelData.count
                                          + (modelData.count === 1
                                             ? " NAV STAR" : " NAV STARS")
                                    font.pixelSize: 8
                                }

                                QuietText {
                                    width: parent.width
                                    text: "ANCHOR // "
                                          + modelData.anchorStar
                                    elide: Text.ElideRight
                                    font.pixelSize: 8
                                    color: Colors.white
                                }

                                QuietText {
                                    width: parent.width
                                    text: "ALT "
                                          + sky.skyAngleText(
                                                modelData.anchorAltitude
                                            )
                                          + " // "
                                          + modelData.anchorDirection
                                    font.pixelSize: 8
                                    color: Colors.cyan
                                }

                                QuietText {
                                    width: parent.width
                                    text: modelData.starNames.join(" / ")
                                    elide: Text.ElideRight
                                    font.pixelSize: 8
                                }
                            }
                        }
                    }
                }

                QuietText {
                    width: parent.width
                    text: "CONSTELLATION ANCHORS GROUP RETURNED NAVIGATION STARS ONLY // NOT FULL IAU CONSTELLATION BOUNDARIES OR ALL VISIBLE STARS"
                    font.pixelSize: 9
                    color: Colors.orange
                }
            }

            QuietText {
                width: parent.width
                text: "ABOVE-HORIZON CATALOG ≠ NAKED-EYE VISIBILITY // DAYLIGHT, SUN GLARE, CLOUDS + TERRAIN ARE NOT MODELED // UTC MINUTE USED FOR USNO UT1 INPUT"
                font.pixelSize: 9
                color: Colors.orange
            }
        }


        // V2b interactive USNO event clock. The existing planet service
        // remains the sole data owner and original five cards stay below.
        // This route-scoped visualization never activates in CLASSIC or WEATHER.
        StationCosmosPlanetEventClock {
            width: parent.width
            visible: sky.subjectRoute.indexOf("cosmos/") === 0
                     && CosmosPanelPolicy.visibleFor("sky",
                                                    sky.subjectRoute,
                                                    "planet-clock")
            height: visible ? 414 : 0
            sourceConfigured: planetRiseSetService.configured
            sourceReady: planetRiseSetService.ready
            sourceLoading: planetRiseSetService.loading
            sourcePartial: planetRiseSetService.partial
            sourceError: planetRiseSetService.errorText
            sourcePrecision: planetRiseSetService.precision
            azimuthReference: planetRiseSetService.azimuthReference
            civilDate: sky.astronomySummary.date
            providerRows: planetRiseSetService.rows
        }

        StationSectionDivider {
            visible: sky.sectionVisible("planet-clock")
            width: parent.width
            title: "PLANET CLOCK // USNO RISE + TRANSIT + SET"
        }

        Column {
            visible: sky.sectionVisible("planet-clock")
            width: parent.width
            spacing: 7

            Row {
                width: parent.width
                spacing: 12

                GohuText {
                    text: !planetRiseSetService.configured
                          ? "INPUTS UNAVAILABLE"
                          : planetRiseSetService.loading
                            ? "CALCULATING"
                            : planetRiseSetService.failed
                              ? (planetRiseSetService.ready
                                 ? "DEGRADED" : "OFFLINE")
                              : planetRiseSetService.ready
                                ? "RECEIVED" : "WAITING"
                    font.pixelSize: 10
                    color: planetRiseSetService.failed
                           ? Colors.yellow
                           : planetRiseSetService.ready
                             ? Colors.cyan : Colors.orange
                }

                QuietText {
                    width: Math.max(0, parent.width - 150)
                    text: planetRiseSetService.ready
                          ? "LOCAL CIVIL DATE "
                            + sky.astronomySummary.date
                            + " // "
                            + planetRiseSetService.rows.length
                            + " PLANETS // "
                            + planetRiseSetService.precision
                          : "USNO MAJOR SOLAR SYSTEM BODIES // DATE-SCOPED CALCULATOR"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            QuietText {
                visible: planetRiseSetService.failed
                width: parent.width
                text: planetRiseSetService.errorText
                font.pixelSize: 9
                color: Colors.yellow
            }

            Row {
                id: planetClockRow
                width: parent.width
                spacing: 7
                visible: planetRiseSetService.ready

                Repeater {
                    model: planetRiseSetService.rows

                    delegate: Rectangle {
                        required property var modelData
                        width: Math.max(
                            0,
                            (planetClockRow.width
                             - 4 * planetClockRow.spacing) / 5
                        )
                        height: 126
                        color: Colors.dark
                        border.width: 1
                        border.color:
                            sky.planetStatusColor(modelData.status)

                        Column {
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 4

                            GohuText {
                                width: parent.width
                                text: modelData.name
                                elide: Text.ElideRight
                                font.pixelSize: 11
                                color:
                                    sky.planetStatusColor(modelData.status)
                            }

                            QuietText {
                                visible: modelData.status === "NORMAL"
                                width: parent.width
                                text: "RISE // "
                                      + modelData.riseLabel
                                elide: Text.ElideRight
                                font.pixelSize: 8
                            }

                            QuietText {
                                visible: modelData.status === "NORMAL"
                                width: parent.width
                                text: "AZ // "
                                      + sky.planetAngleLabel(
                                            modelData.riseAzimuth, "°T"
                                        )
                                font.pixelSize: 8
                                color: Colors.cyan
                            }

                            QuietText {
                                visible: modelData.status === "NORMAL"
                                width: parent.width
                                text: "TRANSIT // "
                                      + modelData.transitLabel
                                elide: Text.ElideRight
                                font.pixelSize: 8
                            }

                            QuietText {
                                visible: modelData.status === "NORMAL"
                                width: parent.width
                                text: "ALT // "
                                      + sky.planetAngleLabel(
                                            modelData.transitAltitude, "°"
                                        )
                                      + String(
                                            modelData.transitHemisphere || ""
                                        )
                                font.pixelSize: 8
                                color: Colors.orange
                            }

                            QuietText {
                                visible: modelData.status === "NORMAL"
                                width: parent.width
                                text: "SET // "
                                      + modelData.setLabel
                                      + " // "
                                      + sky.planetAngleLabel(
                                            modelData.setAzimuth, "°T"
                                        )
                                elide: Text.ElideRight
                                font.pixelSize: 8
                            }

                            GohuText {
                                visible: modelData.status !== "NORMAL"
                                width: parent.width
                                text: modelData.status
                                wrapMode: Text.WordWrap
                                font.pixelSize: 9
                                color:
                                    sky.planetStatusColor(modelData.status)
                            }
                        }
                    }
                }
            }

            QuietText {
                width: parent.width
                text: "MERCURY + VENUS + MARS + JUPITER + SATURN // RISE/SET TO ONE-MINUTE PROVIDER PRECISION // AZIMUTH TRUE NORTH"
                font.pixelSize: 9
            }

            QuietText {
                width: parent.width
                text: "USNO MODELS ATMOSPHERIC REFRACTION WITH A FLAT UNOBSTRUCTED HORIZON // TERRAIN, BUILDINGS, CLOUDS + DAYLIGHT ARE NOT VISIBILITY CLAIMS"
                font.pixelSize: 9
                color: Colors.orange
            }

            QuietText {
                width: parent.width
                text: "CURRENT POSITION ABOVE USES CELNAV // THIS TABLE IS THE LOCAL-DATE EVENT CLOCK // BOTH USE THE SAME WEATHER COORDINATE FIX"
                font.pixelSize: 9
                color: Colors.orange
            }
        }


        StationSectionDivider {
            visible: sky.sectionVisible("meteor")
            width: parent.width
            title: "METEOR SHOWERS // IAU MDC"
        }

        Column {
            id: meteorEventSection
            visible: sky.sectionVisible("meteor")
            width: parent.width
            spacing: 7

            Row {
                width: parent.width
                spacing: 12

                GohuText {
                    text: !meteorService.configured
                          ? "LOCATION UNAVAILABLE"
                          : meteorService.loading
                            ? "READING CATALOG"
                            : meteorService.failed
                              ? (meteorService.ready
                                 ? "DEGRADED" : "OFFLINE")
                              : meteorService.ready
                                ? "RECEIVED" : "WAITING"
                    font.pixelSize: 10
                    color: meteorService.failed
                           ? Colors.yellow
                           : meteorService.ready
                             ? Colors.cyan : Colors.orange
                }

                QuietText {
                    width: Math.max(0, parent.width - 160)
                    text: meteorService.ready
                          ? meteorService.sourceName
                            + " // VERSION "
                            + (meteorService.sourceVersion !== ""
                               ? meteorService.sourceVersion : "--")
                            + " // "
                            + meteorService.catalogCount
                            + " ESTABLISHED ANNUAL SHOWERS"
                          : "IAU ESTABLISHED-SHOWER CATALOG // SOLAR-LONGITUDE MODEL"
                    elide: Text.ElideRight
                    font.pixelSize: 9
                }
            }

            QuietText {
                visible: meteorService.failed
                width: parent.width
                text: meteorService.errorText
                font.pixelSize: 9
                color: Colors.yellow
            }

            Row {
                width: parent.width
                spacing: 12
                visible: meteorService.ready

                GohuText {
                    width: 260
                    text: "ACTIVE NOW // "
                          + meteorService.activeCount
                    font.pixelSize: 11
                    color: meteorService.activeCount > 0
                           ? Colors.magenta : Colors.cyan
                }

                QuietText {
                    width: 220
                    text: meteorService.solarLongitude >= 0
                          ? "SUN λ☉ // "
                            + meteorService.solarLongitude.toFixed(2)
                            + "°"
                          : "SUN λ☉ // --"
                    font.pixelSize: 9
                }

                QuietText {
                    width: Math.max(0, parent.width - 504)
                    text: "RADIANT ALTITUDE USES CURRENT WEATHER FIX + UTC"
                    horizontalAlignment: Text.AlignRight
                    font.pixelSize: 9
                }
            }

            Column {
                width: parent.width
                spacing: 5
                visible: meteorService.ready
                         && meteorService.activeShowers.length > 0

                Repeater {
                    model: meteorService.activeShowers.slice(0, 6)

                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 64
                        color: Colors.dark
                        border.width: 1
                        border.color: modelData.radiantAboveHorizon
                                      ? Colors.magenta : Colors.blue

                        Row {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 12

                            Column {
                                width: 210
                                spacing: 4

                                GohuText {
                                    width: parent.width
                                    text: modelData.name
                                    elide: Text.ElideRight
                                    font.pixelSize: 11
                                    color: modelData.radiantAboveHorizon
                                           ? Colors.magenta : Colors.white
                                }

                                QuietText {
                                    width: parent.width
                                    text: String(modelData.code || "")
                                          + (modelData.parentBody
                                             ? " // " + modelData.parentBody
                                             : "")
                                    elide: Text.ElideRight
                                    font.pixelSize: 8
                                }
                            }

                            Column {
                                width: 170
                                spacing: 4

                                SecondaryText {
                                    text: "RADIANT NOW"
                                    font.pixelSize: 8
                                }

                                GohuText {
                                    text: sky.meteorAltitudeLabel(
                                              modelData.radiantAltitude
                                          )
                                          + (modelData.radiantAboveHorizon
                                             ? " // ABOVE"
                                             : " // BELOW")
                                    font.pixelSize: 10
                                    color: modelData.radiantAboveHorizon
                                           ? Colors.cyan : Colors.blue
                                }
                            }

                            Column {
                                width: 180
                                spacing: 4

                                SecondaryText {
                                    text: "PEAK"
                                    font.pixelSize: 8
                                }

                                GohuText {
                                    text: sky.meteorUtcLabel(
                                        modelData.peakUtc
                                    )
                                    font.pixelSize: 10
                                    color: Colors.orange
                                }
                            }

                            QuietText {
                                width: Math.max(0, parent.width - 596)
                                text: "λ☉ "
                                      + Number(modelData.solarPeak).toFixed(1)
                                      + "° // "
                                      + (modelData.speedKmS !== null
                                         && modelData.speedKmS !== undefined
                                         ? Number(modelData.speedKmS).toFixed(0)
                                           + " km/s"
                                         : "SPEED --")
                                elide: Text.ElideRight
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }

            QuietText {
                visible: meteorService.ready
                         && meteorService.activeShowers.length === 0
                width: parent.width
                text: "NO ESTABLISHED ANNUAL SHOWER WITH PUBLISHED ACTIVITY BOUNDS IS ACTIVE AT THE CURRENT SOLAR LONGITUDE"
                font.pixelSize: 9
            }

            GohuText {
                visible: meteorService.ready
                text: "NEXT PEAKS"
                font.pixelSize: 10
                color: Colors.orange
            }

            Row {
                id: meteorUpcomingRow
                width: parent.width
                spacing: 7
                visible: meteorService.ready

                Repeater {
                    model: meteorService.upcomingShowers.slice(0, 5)

                    delegate: Rectangle {
                        required property var modelData
                        width: Math.max(
                            0,
                            (meteorUpcomingRow.width
                             - 4 * meteorUpcomingRow.spacing) / 5
                        )
                        height: 94
                        color: Colors.dark
                        border.width: 1
                        border.color: modelData.active
                                      ? Colors.magenta : Colors.cyan

                        Column {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4

                            GohuText {
                                width: parent.width
                                text: modelData.name
                                elide: Text.ElideRight
                                font.pixelSize: 9
                                color: modelData.active
                                       ? Colors.magenta : Colors.white
                            }

                            QuietText {
                                width: parent.width
                                text: sky.meteorUtcLabel(
                                    modelData.peakUtc
                                )
                                font.pixelSize: 8
                                color: Colors.orange
                            }

                            QuietText {
                                width: parent.width
                                text: "IN "
                                      + sky.meteorDaysLabel(
                                            modelData.daysToPeak
                                        )
                                font.pixelSize: 8
                            }

                            QuietText {
                                width: parent.width
                                text: "RA "
                                      + Number(modelData.ra).toFixed(0)
                                      + "° // DEC "
                                      + Number(modelData.dec).toFixed(0)
                                      + "°"
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }

            QuietText {
                width: parent.width
                text: "IAU MDC ACTIVITY IS CATALOG/STREAM CONTEXT // NOT A LOCAL OBSERVED RATE OR ZHR CLAIM // PEAK UTC IS DERIVED LOCALLY FROM PROVIDER SOLAR LONGITUDE"
                font.pixelSize: 9
                color: Colors.orange
            }

            QuietText {
                width: parent.width
                text: "RADIANT ABOVE HORIZON ≠ GOOD VIEWING // CLOUDS, SKY BRIGHTNESS, MOONLIGHT + ACTUAL SHOWER STRENGTH ARE SEPARATE CONDITIONS"
                font.pixelSize: 9
                color: Colors.orange
            }
        }

        StationSectionDivider {
            visible: sky.sectionVisible("twilight")
            width: parent.width
            title: "TWILIGHT // SOLAR WINDOWS"
        }

        Column {
            width: parent.width
            spacing: 7
            visible: sky.sectionVisible("twilight") && (sky.twilightSummary.available)

            Row {
                width: parent.width
                spacing: 12

                SecondaryText {
                    width: 92
                    text: "MORNING"
                    font.pixelSize: 10
                    color: Colors.cyan
                }

                Column {
                    width: 136
                    spacing: 3
                    SecondaryText { text: "ASTRONOMICAL"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.astronomicalDawn
                        font.pixelSize: 13
                        color: Colors.white
                    }
                }

                Column {
                    width: 126
                    spacing: 3
                    SecondaryText { text: "NAUTICAL"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.nauticalDawn
                        font.pixelSize: 13
                        color: Colors.white
                    }
                }

                Column {
                    width: 116
                    spacing: 3
                    SecondaryText { text: "CIVIL"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.civilDawn
                        font.pixelSize: 13
                        color: Colors.white
                    }
                }

                Column {
                    width: 122
                    spacing: 3
                    SecondaryText { text: "SUNRISE"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.astronomySummary.sunrise
                        font.pixelSize: 13
                        color: Colors.orange
                    }
                }

                Column {
                    width: 126
                    spacing: 3
                    SecondaryText { text: "SOLAR NOON"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.solarNoon
                        font.pixelSize: 13
                        color: Colors.yellow
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 12

                SecondaryText {
                    width: 92
                    text: "EVENING"
                    font.pixelSize: 10
                    color: Colors.magenta
                }

                Column {
                    width: 136
                    spacing: 3
                    SecondaryText { text: "SUNSET"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.astronomySummary.sunset
                        font.pixelSize: 13
                        color: Colors.orange
                    }
                }

                Column {
                    width: 126
                    spacing: 3
                    SecondaryText { text: "CIVIL"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.civilDusk
                        font.pixelSize: 13
                        color: Colors.white
                    }
                }

                Column {
                    width: 116
                    spacing: 3
                    SecondaryText { text: "NAUTICAL"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.nauticalDusk
                        font.pixelSize: 13
                        color: Colors.white
                    }
                }

                Column {
                    width: 176
                    spacing: 3
                    SecondaryText { text: "ASTRONOMICAL"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.astronomicalDusk
                        font.pixelSize: 13
                        color: Colors.white
                    }
                }
            }

            StationSectionDivider {
                width: parent.width
                title: "PHOTO LIGHT // STATION CONVENTION"
            }

            Row {
                width: parent.width
                spacing: 12

                SecondaryText {
                    width: 92
                    text: "MORNING"
                    font.pixelSize: 10
                    color: Colors.cyan
                }

                Column {
                    width: 220
                    spacing: 3
                    SecondaryText { text: "BLUE // -6° → -4°"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.blueMorningStart
                              + " → "
                              + sky.twilightSummary.blueMorningEnd
                        font.pixelSize: 12
                        color: Colors.blue
                    }
                }

                Column {
                    width: 250
                    spacing: 3
                    SecondaryText { text: "GOLDEN // -4° → +6°"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.goldenMorningStart
                              + " → "
                              + sky.twilightSummary.goldenMorningEnd
                        font.pixelSize: 12
                        color: Colors.orange
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 12

                SecondaryText {
                    width: 92
                    text: "EVENING"
                    font.pixelSize: 10
                    color: Colors.magenta
                }

                Column {
                    width: 220
                    spacing: 3
                    SecondaryText { text: "GOLDEN // +6° → -4°"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.goldenEveningStart
                              + " → "
                              + sky.twilightSummary.goldenEveningEnd
                        font.pixelSize: 12
                        color: Colors.orange
                    }
                }

                Column {
                    width: 250
                    spacing: 3
                    SecondaryText { text: "BLUE // -4° → -6°"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.twilightSummary.blueEveningStart
                              + " → "
                              + sky.twilightSummary.blueEveningEnd
                        font.pixelSize: 12
                        color: Colors.blue
                    }
                }
            }

            QuietText {
                width: parent.width
                text: "POST-APOLLO PHOTO CONVENTION // SOLAR CENTER ALTITUDE // BLUE -6°..-4° // GOLDEN -4°..+6° // CALCULATED, NOT OBSERVED"
                font.pixelSize: 9
                color: Colors.orange
            }

            Row {
                width: parent.width
                spacing: 12
                visible: sky.currentSolarPosition.available

                SecondaryText {
                    width: 92
                    text: "SUN NOW"
                    font.pixelSize: 10
                    color: Colors.yellow
                }

                Column {
                    width: 150
                    spacing: 3
                    SecondaryText { text: "ALTITUDE"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.currentSolarPosition.available
                              ? sky.currentSolarPosition.altitudeDegrees.toFixed(1)
                                + "°"
                              : "--"
                        font.pixelSize: 14
                        color: Colors.white
                    }
                }

                Column {
                    width: 190
                    spacing: 3
                    SecondaryText { text: "AZIMUTH"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.currentSolarPosition.available
                              ? sky.currentSolarPosition.azimuthDegrees.toFixed(1)
                                + "° "
                                + sky.currentSolarPosition.azimuthLabel
                              : "--"
                        font.pixelSize: 14
                        color: Colors.white
                    }
                }

                Column {
                    width: 190
                    spacing: 3
                    SecondaryText { text: "HORIZON"; font.pixelSize: 9 }
                    GohuText {
                        text: sky.currentSolarPosition.available
                              ? (sky.currentSolarPosition.aboveHorizon
                                 ? "ABOVE HORIZON" : "BELOW HORIZON")
                              : "--"
                        font.pixelSize: 12
                        color: sky.currentSolarPosition.aboveHorizon
                               ? Colors.yellow : Colors.magenta
                    }
                }
            }

            QuietText {
                visible: sky.twilightSummary.available
                         && !sky.currentSolarPosition.available
                width: parent.width
                text: "CURRENT SUN POSITION UNAVAILABLE // PROVIDER OBSERVATION CLOCK IS MISSING OR STALE"
                font.pixelSize: 9
                color: Colors.orange
            }

            QuietText {
                width: parent.width
                text: "CALCULATED SOLAR GEOMETRY // DATE + WEATHER COORDINATES // CLOCK CALIBRATED TO PROVIDER SUNRISE // NOT OBSERVED"
                font.pixelSize: 9
            }

            QuietText {
                visible: sky.currentSolarPosition.available
                width: parent.width
                text: "GEOMETRIC SUN POSITION // ALTITUDE ABOVE HORIZON // AZIMUTH CLOCKWISE FROM NORTH"
                font.pixelSize: 9
            }
        }

        QuietText {
            visible: sky.sectionVisible("twilight") && (sky.astronomySummary.available)
                     && !sky.twilightSummary.available
            width: parent.width
            text: "TWILIGHT WINDOWS UNAVAILABLE // REQUIRES VALID DATE, COORDINATES, PROVIDER SUNRISE, AND A DAILY SUNRISE SOLUTION"
            font.pixelSize: 9
            color: Colors.orange
        }

        Column {
            visible: sky.sectionVisible("hourly")
            spacing: 4

            StationSectionDivider {
                width: skyContent.width
                title: "FORECAST // NEXT HOURS"
            }

            QuietText {
                text: "SELECT A FORECAST HOUR TO INSPECT"
                font.pixelSize: 9
                visible: sky.hourlyForecast.length > 0
            }

            Row {
                spacing: 10

                Repeater {
                    model: sky.hourlyForecast

                    delegate: Column {
                        required property var modelData
                        required property int index

                        width: 112 * sky.forecastArtworkScale
                        spacing: 2

                        Row {
                            spacing: 6

                            GohuText {
                                text: modelData.timeLabel
                                font.pixelSize: 12
                                color: sky.inspectedHourIndex === index
                                       ? Colors.magenta : Colors.cyan
                            }

                            GohuText {
                                text: modelData.tempF > -900
                                      ? Math.round(modelData.tempF) + "°F"
                                      : "--°F"
                                font.pixelSize: 17
                                color: Colors.orange
                            }
                        }

                        Item {
                            width: parent.width
                            // Keep the slot and its rain meter stationary.
                            // Raise only the icon toward its time/temperature.
                            height: 104 * sky.forecastArtworkScale

                            readonly property var forecastState:
                                sky.iconState(modelData.condition, modelData.weatherCode, false)
                            readonly property var forecastCycle:
                                WeatherCyclePolicy.forecast(
                                    modelData.date, modelData.time, sky.dailyForecast)
                            readonly property string forecastArt:
                                WeatherCyclePolicy.artworkFor(forecastState, forecastCycle)

                            SafeDropShadow {
                                anchors.fill: hourlyIconGlyph
                                safeSource: hourlyIconGlyph
                                requestedVisible: !skyHourArtwork.available && parent.forecastArt === "weather"
                                radius: 12
                                samples: 25
                                horizontalOffset: 0
                                verticalOffset: 0
                                transparentBorder: true
                                opacity: 0.95
                                color: sky.iconColor(parent.forecastState.color)
                            }

                            Text {
                                id: hourlyIconGlyph
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -8
                                text: parent.forecastState.icon
                                font.pixelSize: 80
                                color: sky.iconColor(parent.forecastState.color)
                                visible: !skyHourArtwork.available && parent.forecastArt === "weather"
                            }

                            WeatherCelestialGlyph {
                                id: hourlyCelestial
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -8
                                width: 70
                                height: 70
                                mode: parent.forecastArt
                                weatherKind: WeatherCyclePolicy.nightKind(parent.forecastState)
                                solar: parent.forecastCycle.solar
                                moonPhase: parent.forecastCycle.moonPhase
                                ink: sky.iconColor(parent.forecastState.color)
                                visible: !skyHourArtwork.available && parent.forecastArt !== "weather"
                            }
                            WeatherCandidateArtwork {
                                id: skyHourArtwork
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -4
                                width: Math.min(parent.width,parent.height-8)
                                height: width
                                conditionState: parent.forecastState
                                reading: modelData
                                cycle: parent.forecastCycle
                                legacyMode: parent.forecastArt
                            }

                            SafeDropShadow {
                                anchors.fill: hourlyCelestial
                                safeSource: hourlyCelestial
                                requestedVisible: hourlyCelestial.visible
                                                 && parent.forecastCycle.solar !== "night"
                                radius: 12
                                samples: 25
                                horizontalOffset: 0
                                verticalOffset: 0
                                transparentBorder: true
                                opacity: 0.95
                                color: sky.iconColor(parent.forecastState.color)
                                z: -1
                            }

                        }

                        Row {
                            width: parent.width
                            spacing: 5

                            QuietText {
                                id: hourlyRainLabel
                                text: modelData.chanceRain >= 0
                                      ? "RAIN " + Math.round(
                                            modelData.chanceRain
                                        ) + "%"
                                      : "RAIN --"
                                font.pixelSize: 9
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(20, parent.width
                                               - hourlyRainLabel.implicitWidth
                                               - parent.spacing)
                                height: 6
                                color: Colors.black
                                border.width: 1
                                border.color: sky.meterBorderColor

                                Rectangle {
                                    x: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: (parent.width - 4)
                                           * sky.chanceMeter(
                                               modelData.chanceRain
                                           )
                                    height: parent.height - 4
                                    color: sky.meterFillColor
                                }
                            }
                        }

                        // Pointer handlers do NOT participate in Column
                        // positioner sizing. An anchors.fill MouseArea inside
                        // this implicit-height Column collapsed all 6 icons.
                        TapHandler {
                            onTapped: sky.inspectedHourIndex = index
                        }

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                }
            }

            StationSectionDivider {
                width: skyContent.width
                title: "HOURLY // INSPECT SELECTED FORECAST"
                visible: sky.inspectedHour !== null
            }

            Rectangle {
                width: skyContent.width
                height: inspectorContents.implicitHeight + 20
                visible: sky.inspectedHour !== null
                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan

                Column {
                    id: inspectorContents
                    x: 10
                    y: 10
                    width: parent.width - 20
                    spacing: 9

                    // Close returns to the original icon forecast. Keep
                    // the dismiss control inside this detail section, not
                    // in the global Weather Station header.
                    Item {
                        width: parent.width
                        height: 39

                        GohuText {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: inspectorClose.left
                            anchors.rightMargin: 8
                            text: HourlyDetails.hourCaption(sky.inspectedHour)
                            font.pixelSize: 11
                            color: Colors.magenta
                            elide: Text.ElideRight
                        }

                        QuietText {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            text: "WTTR.IN // FORECAST, NOT OBSERVED"
                            font.pixelSize: 9
                        }

                        ActionButton {
                            id: inspectorClose
                            anchors.top: parent.top
                            anchors.right: parent.right
                            width: 30
                            height: 27
                            label: "X"
                            accentColor: Colors.magenta
                            onClicked: sky.inspectedHourIndex = -1
                        }
                    }

                    Grid {
                        width: parent.width
                        columns: 4
                        columnSpacing: 12
                        rowSpacing: 9

                        Repeater {
                            model: sky.inspectedHourMetrics

                            delegate: Column {
                                required property var modelData
                                width: (inspectorContents.width - 36) / 4
                                spacing: 4

                                SecondaryText {
                                    text: modelData.title
                                    font.pixelSize: 10
                                }

                                GohuText {
                                    text: modelData.value
                                    font.pixelSize: 14
                                    color: Colors.white
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            visible: sky.sectionVisible("daily")
            spacing: 4

            StationSectionDivider {
                width: skyContent.width
                title: "FORECAST // DAILY"
            }

            Row {
                spacing: 18

                Repeater {
                    model: sky.dailyForecast

                    delegate: Column {
                        required property var modelData

                        width: 220 * sky.forecastArtworkScale
                        spacing: 3

                        // Date and temperature form one centered header row.
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 12

                            GohuText {
                                text: modelData.date
                                font.pixelSize: 12
                                color: Colors.cyan
                            }

                            GohuText {
                                text: (
                                    modelData.maxTempF > -900
                                    ? Math.round(modelData.maxTempF) : "--"
                                ) + "° / " + (
                                    modelData.minTempF > -900
                                    ? Math.round(modelData.minTempF) : "--"
                                ) + "°F"
                                font.pixelSize: 16
                                color: Colors.white
                            }
                        }

                        // Keep the original 116px slot and icon position.
                        // Sunrise stays under the date; the rain meter goes
                        // below the large weather icon without growing the row.
                        Item {
                            id: dailyForecastArtwork
                            width: parent.width
                            height: 156 * sky.forecastArtworkScale

                            readonly property var forecastState:
                                sky.iconState(modelData.condition, modelData.weatherCode, false)
                            readonly property var forecastCycle:
                                WeatherCyclePolicy.atLocal(
                                    modelData.date, 12 * 60, sky.dailyForecast)
                            readonly property string forecastArt:
                                WeatherCyclePolicy.artworkFor(forecastState, forecastCycle)

                            Column {
                                id: dailyWeatherDetails
                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width
                                z: 2

                                QuietText {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "SUN "
                                          + modelData.sunrise
                                          + " → "
                                          + modelData.sunset
                                    font.pixelSize: 9
                                }
                            }

                            Row {
                                id: dailyRainMeter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 8
                                z: 2

                                QuietText {
                                    text: modelData.chanceRain >= 0
                                          ? "RAIN "
                                            + Math.round(modelData.chanceRain)
                                            + "%"
                                          : "RAIN --"
                                    font.pixelSize: 10
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 120
                                    height: 6
                                    color: Colors.black
                                    border.width: 1
                                    border.color: sky.meterBorderColor

                                    Rectangle {
                                        x: 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: (parent.width - 4)
                                               * sky.chanceMeter(
                                                   modelData.chanceRain
                                               )
                                        height: parent.height - 4
                                        color: sky.meterFillColor
                                    }
                                }
                            }

                            SafeDropShadow {
                                anchors.fill: dailyIconGlyph
                                safeSource: dailyIconGlyph
                                requestedVisible: !skyDayArtwork.available && parent.forecastArt === "weather"
                                radius: 12
                                samples: 25
                                horizontalOffset: 0
                                verticalOffset: 0
                                transparentBorder: true
                                opacity: 0.95
                                color: sky.iconColor(parent.forecastState.color)
                            }

                            Text {
                                id: dailyIconGlyph
                                anchors.centerIn: parent
                                text: parent.forecastState.icon
                                font.pixelSize: 100
                                color: sky.iconColor(parent.forecastState.color)
                                visible: !skyDayArtwork.available && parent.forecastArt === "weather"
                            }

                            WeatherCelestialGlyph {
                                id: dailyCelestial
                                anchors.centerIn: parent
                                width: 94
                                height: 94
                                mode: parent.forecastArt
                                solar: parent.forecastCycle.solar
                                moonPhase: parent.forecastCycle.moonPhase
                                ink: sky.iconColor(parent.forecastState.color)
                                visible: !skyDayArtwork.available && parent.forecastArt !== "weather"
                            }
                            WeatherCandidateArtwork {
                                id: skyDayArtwork
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 0
                                width: Math.min(parent.width,parent.height-28)
                                height: width
                                conditionState: parent.forecastState
                                reading: modelData
                                cycle: parent.forecastCycle
                                legacyMode: parent.forecastArt
                            }

                            SafeDropShadow {
                                anchors.fill: dailyCelestial
                                safeSource: dailyCelestial
                                requestedVisible: dailyCelestial.visible
                                                 && parent.forecastCycle.solar !== "night"
                                radius: 12
                                samples: 25
                                horizontalOffset: 0
                                verticalOffset: 0
                                transparentBorder: true
                                opacity: 0.95
                                color: sky.iconColor(parent.forecastState.color)
                                z: -1
                            }
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4

                            Item {
                                width: 30 * sky.forecastArtworkScale
                                height: width
                                readonly property string phase: WeatherCyclePolicy.normalizedPhase(modelData.moonPhase)
                                WeatherCelestialGlyph {
                                    anchors.fill: parent
                                    mode: "moon"
                                    moonPhase: parent.phase
                                    ink: sky.iconColor(dailyForecastArtwork.forecastState.color)
                                    visible: !dailyMoonArtwork.available
                                }
                                WeatherCandidateArtwork {
                                    id: dailyMoonArtwork
                                    anchors.fill: parent
                                    cycle: ({moonPhase: parent.phase})
                                    legacyMode: "moon"
                                }
                            }

                            QuietText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "MOON " + (
                                    WeatherCyclePolicy.normalizedPhase(modelData.moonPhase) !== "unknown"
                                    ? modelData.moonPhase.toUpperCase() : "--")
                                    + (modelData.moonIllumination >= 0
                                        ? " // " + Math.round(modelData.moonIllumination) + "%"
                                        : "")
                                font.pixelSize: 9
                            }
                        }
                    }
                }
            }
        }

        }
    }

    // Use the established scroll control; the rail remains outside content.
    NeonScrollBar {
        flickable: skyScroll
        handleStyle: "star"
        geometryHost: sky
        visible: !sky.sourceOnly && scrollable
                 && sky.weatherFocus === ""
    }
}
