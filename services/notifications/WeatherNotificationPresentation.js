.pragma library

// Only immutable, typed observations from the two admitted internal events.
// Never infer weather from arbitrary message/title strings, use live weather
// at render time, or give externally supplied records a weather identity.
function number(v,min,max,integer=false) {
    return typeof v==="number"&&Number.isFinite(v)&&v>=min&&v<=max&&(!integer||Number.isInteger(v))?v:null;
}
function label(v,max=80) {
    return typeof v==="string"?v.replace(/[\x00-\x1f\x7f]/g," ").slice(0,max):"";
}
function choice(v,values) { return values.includes(v)?v:"unknown"; }
function forecastRows(text,allowAirQuality=false) {
    if(typeof text!=="string"||text.length>2500)return [];
    let rows;try{rows=JSON.parse(text);}catch(_){return [];}
    if(!Array.isArray(rows)||rows.length>6)return [];
    const out=[];let prior="";
    for(const row of rows){
        if(!row||typeof row.date!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(row.date)||typeof row.time!=="string"||!/^([01]\d|2[0-3]):[0-5]\d$/.test(row.time)||row.date+row.time<=prior)return [];
        const epoch=Date.parse(row.date+"T"+row.time+":00Z");
        if(!Number.isFinite(epoch)||new Date(epoch).toISOString().slice(0,10)!==row.date)return [];
        const temp=number(row.temperatureF,-120,140),code=number(row.weatherCode,100,399,true);
        if(temp===null&&code===null)return [];
        prior=row.date+row.time;
        out.push({date:row.date,time:row.time,condition:label(row.condition),temperatureF:temp,weatherCode:code,humidity:number(row.humidity,0,100),rainChance:number(row.rainChance,0,100),aqi:allowAirQuality?number(row.aqi,0,500):null,cloudCover:number(row.cloudCover,0,100),uvIndex:number(row.uvIndex,0,20),solar:choice(row.solar,["day","dawn","dusk","night"]),moonPhase:choice(row.moonPhase,["new","waxing-crescent","first-quarter","waxing-gibbous","full","waning-gibbous","last-quarter","waning-crescent"])});
    }
    return out;
}
function validUtc(value){
    return typeof value==="string"&&/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{3})?Z$/.test(value)&&Number.isFinite(Date.parse(value));
}
function describe(sourceId,category,context,metrics) {
    if(category!=="internal"||!context||!metrics)return null;
    const event=context.eventType;
    if(sourceId==="weather-brief"&&event==="weather-daily-report"){
        const temperature=number(metrics.temperatureF,-120,140);
        if(temperature===null)return null;
        const aqi=number(metrics.aqi,0,500);
        return {kind:"weather",temperatureF:temperature,feelsLikeF:number(metrics.feelsLikeF,-140,160),
            condition:label(metrics.condition)||"UNKNOWN",weatherCode:number(metrics.weatherCode,100,399,true),
            cloudCover:number(metrics.cloudCover,0,100),uvIndex:number(metrics.uvIndex,0,20),
            solar:choice(metrics.solar,["day","dawn","dusk","night"]),
            moonPhase:choice(metrics.moonPhase,["new","waxing-crescent","first-quarter","waxing-gibbous","full","waning-gibbous","last-quarter","waning-crescent"]),
            forecasts:forecastRows(metrics.forecastJson,validUtc(context.forecastAqiObservedAtUtc)),
            forecastChanceLabel:context.weatherSource==="wttr.in"?"RAIN CHANCE":context.weatherSource==="Open-Meteo"?"PRECIP CHANCE":"RAIN / PRECIP CHANCE",
            humidity:number(metrics.humidityPercent,0,100),wind:number(metrics.windMph,0,300),
            direction:label(metrics.windDirection,12),aqi:aqi,aqiLabel:aqi===null?"":label(metrics.aqiLabel,40),
            pm25:aqi===null?null:number(metrics.pm25,0,2000),pm10:aqi===null?null:number(metrics.pm10,0,3000),
            ozone:aqi===null||!validUtc(context.aqiObservedAtUtc)?null:number(metrics.ozone,0,1000000),
            nitrogenDioxide:aqi===null||!validUtc(context.aqiObservedAtUtc)?null:number(metrics.nitrogenDioxide,0,1000000),
            carbonMonoxide:aqi===null||!validUtc(context.aqiObservedAtUtc)?null:number(metrics.carbonMonoxide,0,1000000),
            dust:aqi===null||!validUtc(context.aqiObservedAtUtc)?null:number(metrics.dust,0,1000000),
            observedAt:typeof context.observedAtUtc==="string"&&/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{3})?Z$/.test(context.observedAtUtc)?context.observedAtUtc:""};
    }
    if(sourceId==="weather-station"&&event==="aqi-unhealthy-transition"){
        const aqi=number(context.aqi,151,500,true);
        if(aqi===null)return null;
        const band=aqi<=200?1:aqi<=300?2:3;
        if(context.band!==band)return null;
        return {kind:"aqi",aqi:aqi,aqiLabel:["","UNHEALTHY","VERY UNHEALTHY","HAZARDOUS"][band],pm25:null,pm10:null};
    }
    return null;
}
