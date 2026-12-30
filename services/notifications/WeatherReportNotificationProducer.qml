import QtQuick
import Quickshell
import qs.services.notifications
import "WeatherReportPolicy.js" as WeatherReportPolicy
import "../weather/WeatherCyclePolicy.js" as WeatherCyclePolicy

// Current-conditions report observed from the existing WeatherService.
// No new network calls, external commands, forecasts, or system mutations.
Scope {
    id: producer
    required property var weatherService
    property string deliveredDay: ""
    readonly property bool automaticEnabled:NotificationsService.weatherReportAuto
    property double observationClockMs:Date.now()
    readonly property bool policyAvailable:NotificationsService.historyReady&&NotificationsService.policyReady&&!["parse-error","load-error"].includes(NotificationsService.policyStatus)
    readonly property bool manualAvailable:policyAvailable&&!!WeatherReportPolicy.snapshot(weatherService,observationClockMs)
    property string manualStatus:""
    property double lastManualRequestMs:0
    function manualReport(){
        const now=new Date();observationClockMs=now.getTime();
        if(!policyAvailable){manualStatus="POLICY UNAVAILABLE";return false;}
        const observation=WeatherReportPolicy.snapshot(weatherService,observationClockMs);
        if(!observation){manualStatus="DATA UNAVAILABLE";return false;}
        if(observationClockMs-lastManualRequestMs<1000){manualStatus="WAIT";return false;}
        lastManualRequestMs=observationClockMs;
        const id=NotificationsService.makeNotificationId();
        const stored=publishRecord(observation,id,WeatherReportPolicy.localDayKey(now),"manual");
        manualStatus=stored?"STORED":"REFUSED BY POLICY";
        return stored;
    }
    property double firstWeatherReadyMs: 0

    function historyContains(id) {
        const history = NotificationsService.notifications;
        for (let i = 0; i < history.count; ++i) {
            if (String(history.get(i).id || "") === id)
                return true;
        }
        return false;
    }

    function maybePublish() {
        observationClockMs=Date.now();
        if (!NotificationsService.historyReady || !weatherService || !policyAvailable || !automaticEnabled)
            return;

        const now = new Date();
        const day = WeatherReportPolicy.localDayKey(now);
        const id = "apollo-weather-report-" + day;

        if (deliveredDay === day)
            return;
        if (historyContains(id)) {
            deliveredDay = day;
            return;
        }

        const record = WeatherReportPolicy.snapshot(
            weatherService, now.getTime());
        if (!record)
            return;

        // Give the existing follow-up AQI request time to finish, but do not
        // suppress a weather report indefinitely when that API is unavailable.
        if (!weatherService.aqiReady) {
            if (firstWeatherReadyMs <= 0)
                firstWeatherReadyMs = now.getTime();
            if (now.getTime() - firstWeatherReadyMs < 90000)
                return;
        }

        publishRecord(record,id,day,"automatic");
        deliveredDay = day;
    }

    function publishRecord(record,id,day,trigger){
        // Pin the shared Weather observation cycle, not the later render time.
        const cycle = WeatherCyclePolicy.atObservation(
            Date.parse(record.observedAtUtc), weatherService.localObservationDateTime,
            weatherService.localObservationAnchorMs, weatherService.dailyForecast);
        NotificationsService.pushRich({
            "id": id,
            "source": "WEATHER REPORT",
            "sourceId": "weather-brief",
            "category": "internal",
            "severity": "normal",
            "title": "WEATHER REPORT // CURRENT CONDITIONS",
            "message": WeatherReportPolicy.summary(record),
            "tags": ["weather", "current-conditions", "daily-report"],
            "metrics": {
                "temperatureF": record.temperatureF,
                "feelsLikeF": record.feelsLikeF,
                "condition": record.condition,
                "weatherCode": record.weatherCode,
                "cloudCover": record.cloudCover,
                "uvIndex": record.uvIndex,
                "solar": cycle.solar,
                "moonPhase": cycle.moonPhase,
                "humidityPercent": record.humidityPercent,
                "windMph": record.windMph,
                "windDirection": record.windDirection,
                "aqi": record.aqi,
                "aqiLabel": record.aqiLabel,
                "pm25": record.pm25,
                "pm10": record.pm10
            },
            "context": {
                "eventType": "weather-daily-report",
                "localDay": day,
                "trigger": trigger,
                "observedAtUtc": record.observedAtUtc,
                "weatherSource": "wttr.in",
                "airQualitySource": record.aqi === null
                                   ? "" : "Open-Meteo",
                "airQualityTiming": "last available AQI; separate observation"
            }
        });
        return historyContains(id);
    }

    Connections {
        target: producer.weatherService
        function onReadyChanged() { producer.maybePublish(); }
        function onLastUpdatedChanged() { producer.maybePublish(); }
        function onAqiReadyChanged() { producer.maybePublish(); }
        function onAqiChanged() { producer.maybePublish(); }
    }

    Connections {
        target: NotificationsService
        function onHistoryReadyChanged() { producer.maybePublish(); }
        function onPolicyReadyChanged() { producer.maybePublish(); }
        function onWeatherReportAutoChanged() { producer.maybePublish(); }
    }

    // Used only for the new day and the bounded wait for optional AQI.
    Timer {
        interval: 30000
        repeat: true
        running: producer.automaticEnabled
        onTriggered: producer.maybePublish()
    }
    Component.onCompleted: maybePublish()
}
