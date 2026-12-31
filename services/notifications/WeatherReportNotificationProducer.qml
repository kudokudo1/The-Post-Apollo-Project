import QtQuick
import Quickshell
import qs.services.notifications
import "WeatherReportPolicy.js" as WeatherReportPolicy
import "../weather/WeatherCyclePolicy.js" as WeatherCyclePolicy

// Current-conditions report observed from the existing WeatherService.
// No new network calls, external commands, forecast acquisition, or system mutations.
Scope {
    id: producer
    required property var weatherService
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
    property bool publishQueued:false
    function queuePublish(){if(publishQueued)return;publishQueued=true;Qt.callLater(()=>{producer.publishQueued=false;producer.maybePublish();});}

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

        // Preserve the last actual AQI reading within the same automatic
        // daily topic if the independent AQI source is temporarily offline.
        const previousIndex=NotificationsService.indexOfNotification(NotificationsService.notifications,id);
        if(previousIndex>=0&&record.aqi===null){
            const previous=NotificationsService.notifications.get(previousIndex),old=previous.metrics||{},ctx=previous.context||{};
            if(old.aqi!==null&&old.aqi!==undefined&&ctx.aqiObservedAtUtc){
                record.aqi=old.aqi;record.aqiLabel=old.aqiLabel;record.pm25=old.pm25;record.pm10=old.pm10;record.ozone=old.ozone??null;record.nitrogenDioxide=old.nitrogenDioxide??null;record.carbonMonoxide=old.carbonMonoxide??null;record.dust=old.dust??null;record.aqiObservedAtUtc=ctx.aqiObservedAtUtc;
            }
        }
        publishRecord(record,id,day,"automatic");
    }

    function publishRecord(record,id,day,trigger){
        // Pin the shared Weather observation cycle, not the later render time.
        const cycle = WeatherCyclePolicy.atObservation(
            Date.parse(record.observedAtUtc), weatherService.localObservationDateTime,
            weatherService.localObservationAnchorMs, weatherService.dailyForecast);
        const now=Date.now();
        const forecastAir=WeatherReportPolicy.matchAirQualityForecast(weatherService,now,WeatherReportPolicy.forecastRows(weatherService,now));
        const forecasts=forecastAir.rows.map(row=>{
            const state=WeatherCyclePolicy.forecast(row.date,row.sourceTime,weatherService.dailyForecast);
            return {date:row.date,time:row.time,condition:row.condition,temperatureF:row.temperatureF,weatherCode:row.weatherCode,humidity:row.humidity,rainChance:row.rainChance,cloudCover:row.cloudCover,uvIndex:row.uvIndex,solar:state.solar,moonPhase:state.moonPhase,aqi:row.aqi??null};
        });
        const payload={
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
                "pm10": record.pm10,
                "ozone":record.ozone,"nitrogenDioxide":record.nitrogenDioxide,"carbonMonoxide":record.carbonMonoxide,"dust":record.dust,
                "forecastJson": JSON.stringify(forecasts)
            },
            "context": {
                "eventType": "weather-daily-report",
                "localDay": day,
                "trigger": trigger,
                "observedAtUtc": record.observedAtUtc,
                "aqiObservedAtUtc":record.aqiObservedAtUtc,
                "weatherSource": WeatherReportPolicy.providerLabel(weatherService),
                "forecastObservedAtUtc":forecasts.length?new Date(weatherService.forecastLastUpdated).toISOString():"",
                "forecastAqiObservedAtUtc":forecastAir.observedAtUtc,
                "airQualitySource": record.aqi === null
                                   ? "" : "Open-Meteo",
                "airQualityTiming": "last available AQI; separate observation"
            }
        };
        if(trigger==="automatic")return NotificationsService.upsertWeatherReport(payload);
        // Manual Send Now remains a distinct immutable report, independent of AUTO.
        NotificationsService.pushRich(payload);
        return historyContains(id);
    }

    Connections {
        target: producer.weatherService
        ignoreUnknownSignals:true
        function onReadyChanged() { producer.queuePublish(); }
        function onLastUpdatedChanged() { producer.queuePublish(); }
        function onForecastLastUpdatedChanged() { producer.queuePublish(); }
        function onHourlyForecastChanged() { producer.queuePublish(); }
        function onForecastReadyChanged() { producer.queuePublish(); }
        function onAqiReadyChanged() { producer.queuePublish(); }
        function onAqiChanged() { producer.queuePublish(); }
        function onAqiLastUpdatedChanged() { producer.queuePublish(); }
        function onAirQualityHourlyForecastChanged() { producer.queuePublish(); }
        function onAirQualityForecastChanged() { producer.queuePublish(); }
    }

    Connections {
        target: NotificationsService
        function onHistoryReadyChanged() { producer.queuePublish(); }
        function onPolicyReadyChanged() { producer.queuePublish(); }
        function onWeatherReportAutoChanged() { producer.queuePublish(); }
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
