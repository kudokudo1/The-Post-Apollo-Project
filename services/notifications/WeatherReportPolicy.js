.pragma library
.import "../weather/WeatherDataPolicy.js" as WeatherDataPolicy
.import "../weather/WeatherRuntimePolicy.js" as WeatherRuntimePolicy

// Report current observed conditions and a bounded snapshot of the existing
// location-local hourly forecast. Never invent missing values.
function localDayKey(date) {
    const pad = function(n) { return String(n).padStart(2, "0"); };
    return date.getFullYear() + "-" + pad(date.getMonth() + 1)
           + "-" + pad(date.getDate());
}
function numberInRange(value, min, max) {
    if (value === undefined || value === null || String(value).trim() === "")
        return null;
    const n = Number(value);
    return isFinite(n) && n >= min && n <= max ? n : null;
}
function snapshot(weather, nowMs) {
    if (!weather || !weather.ready || !weather.lastUpdated)
        return null;
    const observedMs = new Date(weather.lastUpdated).getTime();
    if (!isFinite(observedMs) || nowMs < observedMs - 10 * 60 * 1000
            || nowMs - observedMs > 45 * 60 * 1000)
        return null;

    const temperatureF = numberInRange(weather.tempF, -120, 140);
    if (temperatureF === null)
        return null;

    const aqi = weather.aqiReady
                ? numberInRange(weather.aqi, 0, 500) : null;
    const aqiAt=aqi===null||!weather.aqiLastUpdated||!Number.isFinite(new Date(weather.aqiLastUpdated).getTime())?"":new Date(weather.aqiLastUpdated).toISOString();
    return {
        temperatureF: temperatureF,
        feelsLikeF: numberInRange(weather.feelsLikeF, -140, 160),
        condition: String(weather.condition || "UNKNOWN").slice(0, 80),
        weatherCode: numberInRange(weather.weatherCode, 100, 399),
        cloudCover: numberInRange(weather.cloudCover, 0, 100),
        uvIndex: numberInRange(weather.uvIndex, 0, 20),
        humidityPercent: numberInRange(weather.humidity, 0, 100),
        windMph: numberInRange(weather.windMph, 0, 300),
        windDirection: String(weather.windDirection || "").slice(0, 12),
        aqi: aqi,
        aqiLabel: aqi === null ? "UNAVAILABLE"
                             : String(weather.aqiLabel || "UNKNOWN"),
        pm25: aqi === null ? null : numberInRange(weather.pm25, 0, 2000),
        pm10: aqi === null ? null : numberInRange(weather.pm10, 0, 3000),
        ozone: !aqiAt?null:numberInRange(weather.ozone,0,1000000),
        nitrogenDioxide:!aqiAt?null:numberInRange(weather.nitrogenDioxide,0,1000000),
        carbonMonoxide:!aqiAt?null:numberInRange(weather.carbonMonoxide,0,1000000),
        dust:!aqiAt?null:numberInRange(weather.dust,0,1000000),
        observedAtUtc: new Date(observedMs).toISOString(),
        aqiObservedAtUtc:aqiAt
    };
}
// Current WeatherService already owns location and source selection. The
// Station's actual six provider periods are valid without a local observation
// clock (e.g. a fallback/cache payload). Take only recent admitted source data;
// never infer dates/times or attach arbitrary live values to archived cards.
function forecastRows(weather,nowMs) {
    const received=new Date(weather?.forecastLastUpdated).getTime();
    const fresh=WeatherRuntimePolicy.sourceSpec("weather-forecast").freshMs;
    if(!Number.isFinite(received)||received<=0||!Number.isFinite(nowMs)||received>nowMs+10*60000||nowMs-received>fresh)return [];
    const rows=[];let prior="";
    for (const item of WeatherDataPolicy.stationHourlyRows(weather?.hourlyForecast,weather?.forecastReady===true)) {
        if(!item||typeof item.date!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(item.date))continue;
        const clock=String(item.time??"").trim();if(!/^\d{1,4}$/.test(clock))continue;
        const hhmm=Number(clock),hour=Math.floor(hhmm/100),minute=hhmm%100;
        if(hour>23||minute>59)continue;
        const time=String(hour).padStart(2,"0")+":"+String(minute).padStart(2,"0");
        const epoch=Date.parse(item.date+"T"+time+":00Z");
        if(!Number.isFinite(epoch)||new Date(epoch).toISOString().slice(0,10)!==item.date||item.date+time<=prior)continue;
        const temp=numberInRange(item.tempF,-120,140),code=numberInRange(item.weatherCode,100,399);
        if(temp===null&&!Number.isInteger(code))continue;
        prior=item.date+time;rows.push({date:item.date,time:time,sourceTime:clock,condition:typeof item.condition==="string"?item.condition.replace(/[\x00-\x1f\x7f]/g," ").slice(0,80):"",temperatureF:temp,weatherCode:Number.isInteger(code)?code:null,humidity:numberInRange(item.humidity,0,100),rainChance:numberInRange(item.chanceRain,0,100),cloudCover:numberInRange(item.cloudCover,0,100),uvIndex:numberInRange(item.uvIndex,0,20)});
    }
    return rows;
}
function matchAirQualityForecast(weather,nowMs,weatherRows) {
    const empty={rows:weatherRows,observedAtUtc:""};
    const received=new Date(weather?.aqiLastUpdated).getTime();
    const fresh=WeatherRuntimePolicy.sourceSpec("air-quality").freshMs;
    if(weather?.aqiReady!==true
       ||typeof weather.airQualityTimezone!=="string"||!weather.airQualityTimezone.trim()
       ||!Number.isFinite(received)||received<=0||!Number.isFinite(nowMs)||received>nowMs+5*60000||nowMs-received>fresh)return empty;
    // Actual full hours when available, old cached six-point receipt otherwise.
    // Do not use the PC timezone, nearest sample, interpolation, or current AQI.
    const full=weather.airQualityHourlyForecast;
    const samples=Array.isArray(full)&&full.length?full:weather.airQualityForecast;
    if(!Array.isArray(samples))return empty;
    const byTime={},ambiguous={};
    for(const sample of samples.slice(0,12)){
        if(!sample||typeof sample.time!=="string"||!/^\d{4}-\d{2}-\d{2}T(?:[01]\d|2[0-3]):[0-5]\d(?::00)?$/.test(sample.time))continue;
        const key=sample.time.slice(0,16);
        if(Object.prototype.hasOwnProperty.call(byTime,key)){ambiguous[key]=true;continue;}
        byTime[key]=numberInRange(sample.aqi,0,500);
    }
    let matched=false;
    const rows=weatherRows.map(row=>{
        const key=row.date+"T"+row.time;
        const value=!ambiguous[key]&&Object.prototype.hasOwnProperty.call(byTime,key)?byTime[key]:null;
        if(value===null)return row;
        matched=true;return Object.assign({},row,{aqi:value});
    });
    return {rows:rows,observedAtUtc:matched?new Date(received).toISOString():""};
}
function providerLabel(weather) {
    const p=weather?.activeWeatherProvider==="CACHE"?weather.cachedWeatherProvider:weather?.activeWeatherProvider;
    return p==="WTTR"?"wttr.in":p==="OPEN_METEO"?"Open-Meteo":"Weather Station";
}
function summary(record) {
    let msg = Math.round(record.temperatureF) + "°F";
    if (record.feelsLikeF !== null)
        msg += " // FEELS " + Math.round(record.feelsLikeF) + "°F";
    msg += " // " + record.condition;
    if (record.windMph !== null)
        msg += "\nWIND " + record.windDirection + " "
            + Math.round(record.windMph) + " MPH";
    if (record.humidityPercent !== null)
        msg += " // HUMIDITY " + Math.round(record.humidityPercent) + "%";
    msg += "\nAIR QUALITY " + (record.aqi === null
         ? "UNAVAILABLE" : record.aqi + " " + record.aqiLabel);
    return msg;
}
