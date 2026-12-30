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
    property double firstWeatherReadyMs: 0
    property bool publishQueued:false
    function queuePublish(){if(publishQueued)return;publishQueued=true;Qt.callLater(()=>{producer.publishQueued=false;producer.maybePublish();});}


    function maybePublish() {
        if (!NotificationsService.historyReady || !weatherService)
            return;

        const now = new Date();
        const day = WeatherReportPolicy.localDayKey(now);
        const id = "apollo-weather-report-" + day;

        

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

        // If AQI is temporarily unavailable retain last actual same-topic observation.
        const previousIndex=NotificationsService.indexOfNotification(NotificationsService.notifications,id);
        if(previousIndex>=0&&record.aqi===null){
            const previous=NotificationsService.notifications.get(previousIndex),old=previous.metrics||{},ctx=previous.context||{};
            if(old.aqi!==null&&old.aqi!==undefined&&ctx.aqiObservedAtUtc){
                record.aqi=old.aqi;record.aqiLabel=old.aqiLabel;record.pm25=old.pm25;record.pm10=old.pm10;record.aqiObservedAtUtc=ctx.aqiObservedAtUtc;
            }
        }
        // Pin the actual observation cycle, not later renderer time.
        const cycle=WeatherCyclePolicy.atObservation(Date.parse(record.observedAtUtc),weatherService.localObservationDateTime,weatherService.localObservationAnchorMs,weatherService.dailyForecast);
        NotificationsService.upsertWeatherReport({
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
                "weatherCode":record.weatherCode,
                "cloudCover":record.cloudCover,
                "uvIndex":record.uvIndex,
                "solar":cycle.solar,
                "moonPhase":cycle.moonPhase,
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
                "observedAtUtc": record.observedAtUtc,
                "aqiObservedAtUtc":record.aqiObservedAtUtc,
                "weatherSource": "wttr.in",
                "airQualitySource": record.aqi === null
                                   ? "" : "Open-Meteo",
                "airQualityTiming": "last available AQI; separate observation"
            }
        });
    }

    Connections {
        target: producer.weatherService
        function onReadyChanged() { producer.queuePublish(); }
        function onLastUpdatedChanged() { producer.queuePublish(); }
        function onAqiReadyChanged() { producer.queuePublish(); }
        function onAqiChanged() { producer.queuePublish(); }
        function onAqiLastUpdatedChanged() { producer.queuePublish(); }
    }

    Connections {
        target: NotificationsService
        function onHistoryReadyChanged() { producer.queuePublish(); }
    }

    // Used only for the new day and the bounded wait for optional AQI.
    Timer {
        interval: 30000
        repeat: true
        running: true
        onTriggered: producer.maybePublish()
    }
    Component.onCompleted: maybePublish()
}
