.pragma library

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
        observedAtUtc: new Date(observedMs).toISOString(),
        aqiObservedAtUtc: aqi===null||!weather.aqiLastUpdated||!Number.isFinite(new Date(weather.aqiLastUpdated).getTime())?"":new Date(weather.aqiLastUpdated).toISOString()
    };
}
// The observation epoch is a provider-local civil clock encoded as UTC only
// for arithmetic, not a real UTC forecast timestamp.
function forecastRows(weather,observedMs,localEpoch) {
    const received=new Date(weather.forecastLastUpdated).getTime();
    const anchor=Number(weather.localObservationAnchorMs);
    if(!Array.isArray(weather.hourlyForecast)||!Number.isFinite(received)||Math.abs(received-observedMs)>45*60000
        ||!Number.isFinite(localEpoch)||!Number.isFinite(anchor)||anchor<=0||observedMs<anchor-300000||observedMs-anchor>3600000)return [];
    const after=localEpoch+Math.max(0,observedMs-anchor),rows=[],seen={};
    for (const item of weather.hourlyForecast.slice(0,24)) {
        if(!item||typeof item.date!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(item.date))continue;
        const clock=String(item.time??"").trim();if(!/^\d{1,4}$/.test(clock))continue;
        const hhmm=Number(clock),hour=Math.floor(hhmm/100),minute=hhmm%100;
        if(hour>23||minute>59)continue;
        const time=String(hour).padStart(2,"0")+":"+String(minute).padStart(2,"0");
        const epoch=Date.parse(item.date+"T"+time+":00Z");
        if(!Number.isFinite(epoch)||new Date(epoch).toISOString().slice(0,10)!==item.date||epoch<=after||epoch-after>48*3600000||seen[epoch])continue;
        const temp=numberInRange(item.tempF,-120,140),code=numberInRange(item.weatherCode,100,399);
        if(temp===null&&code===null)continue;
        seen[epoch]=true;rows.push({date:item.date,time:time,sourceTime:clock,temperatureF:temp,weatherCode:Number.isInteger(code)?code:null,cloudCover:numberInRange(item.cloudCover,0,100),uvIndex:numberInRange(item.uvIndex,0,20)});
    }
    rows.sort((a,b)=>(a.date+a.time).localeCompare(b.date+b.time));
    return rows.slice(0,4);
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
