#!/usr/bin/env python3
"""Offline current-conditions report contract and observation policy."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
POLICY = ROOT / "services/notifications/WeatherReportPolicy.js"
PRODUCER = ROOT / "services/notifications/WeatherReportNotificationProducer.qml"
SHELL = ROOT / "shell.qml"
QM = ROOT / "services/notifications/qmldir"
WEATHER = ROOT / "services/weather/WeatherService.qml"
NOTIFY = ROOT / "services/notifications/NotificationsService.qml"

src = PRODUCER.read_text(encoding="utf-8")
shell = SHELL.read_text(encoding="utf-8")
assert "WeatherReportNotificationProducer {" in shell
assert 'weatherService: weatherService' in shell
assert 'WeatherReportNotificationProducer 1.0 WeatherReportNotificationProducer.qml' in QM.read_text()
assert '"source": "WEATHER REPORT"' in src
assert '"sourceId": "weather-brief"' in src
assert '"category": "internal"' in src
assert '"severity": "normal"' in src
assert '"id": id' in src
assert 'function historyContains(id)' in src # manual receipt remains distinct
assert "NotificationsService.historyReady" in src
assert '"eventType": "weather-daily-report"' in src
assert '"weatherSource": WeatherReportPolicy.providerLabel(weatherService)' in src
assert 'onForecastLastUpdatedChanged' in src and 'onHourlyForecastChanged' in src
assert '"airQualitySource": record.aqi === null' in src
assert 'if(trigger==="automatic")return NotificationsService.upsertWeatherReport(payload)' in src
assert 'NotificationsService.pushRich(payload)' in src
assert 'firstWeatherReadyMs < 90000' in src
assert 'function onAqiReadyChanged()' in src
assert 'function onLastUpdatedChanged()' in src
assert "function pushRich(notification)" in NOTIFY.read_text()
weather_src=WEATHER.read_text()
assert "interval: 900000" in weather_src
assert weather_src.count("&forecast_hours=12")==1
assert "WeatherDataPolicy.parseAirQualityHourlyForecast(root.hourly,12)" in weather_src
assert "WeatherDataPolicy.parseAirQualityForecast(root.hourly, 12)" in weather_src
assert weather_src.count("p.airQualityHourlyForecast.slice()") == 2
assert "airQualityHourlyForecast = [];" in weather_src
assert "aqiRequestContextKey = requestContextKey" in weather_src

for forbidden in ['Process {', 'Quickshell.execDetached', 'weatherService.refresh(',
                  'weatherService.parseWeather(', 'weatherService.refreshAirQuality(']:
    assert forbidden not in src, forbidden

NODE = r"""
const fs=require('fs'), vm=require('vm'), assert=require('assert');
const content=fs.readFileSync(process.argv[1],'utf8')
    .replace(/^\s*\.pragma library\s*$/m,'').replace(/^\.import .*$/gm,'');
const dep=(name)=>{const p=require('path').join(require('path').dirname(process.argv[1]),'../weather',name+'.js');const c={};vm.runInNewContext(fs.readFileSync(p,'utf8').replace(/^\s*\.pragma library\s*$/m,''),c);return c;};
const ctx={Date, Number, String, isFinite, Math,WeatherDataPolicy:dep('WeatherDataPolicy'),WeatherRuntimePolicy:dep('WeatherRuntimePolicy')};
vm.runInNewContext(content,ctx,{filename:'WeatherReportPolicy.js'});
const now=Date.parse('2026-10-16T12:00:00Z');
const weather={
    ready:true, tempF:'71', feelsLikeF:'69', condition:'Partly cloudy',
    humidity:'66', windMph:'12', windDirection:'NW',
    aqiReady:true, aqi:87, aqiLabel:'MODERATE', pm25:14.3, pm10:28.4,
    lastUpdated:new Date('2026-10-16T11:48:00Z'),aqiLastUpdated:new Date('2026-10-16T11:50:00Z'),ozone:40.1,nitrogenDioxide:8.2,carbonMonoxide:120.3,dust:3.5
};
assert.strictEqual(ctx.localDayKey(new Date(2026,9,16,9)),'2026-10-16');
const record=ctx.snapshot(weather,now);
assert(record !== null);
assert.strictEqual(record.temperatureF,71);
assert.strictEqual(record.feelsLikeF,69);
assert.strictEqual(record.humidityPercent,66);
assert.strictEqual(record.windMph,12);
assert.strictEqual(record.aqi,87);
assert.strictEqual(record.pm25,14.3);
assert.strictEqual(record.ozone,40.1);assert.strictEqual(record.nitrogenDioxide,8.2);assert.strictEqual(record.carbonMonoxide,120.3);assert.strictEqual(record.dust,3.5);
const summary=ctx.summary(record);
for(const token of ['71°F','FEELS 69°F','Partly cloudy',
    'WIND NW 12 MPH','HUMIDITY 66%','AIR QUALITY 87 MODERATE'])
    assert(summary.includes(token),token);
assert.strictEqual(ctx.snapshot({...weather,ready:false},now),null);
assert.strictEqual(ctx.snapshot({...weather,tempF:'--'},now),null);
assert.strictEqual(ctx.snapshot({...weather,lastUpdated:
    new Date('2026-10-16T09:00:00Z')},now),null);
assert.strictEqual(ctx.snapshot({...weather,lastUpdated:
    new Date('2026-10-16T13:00:00Z')},now),null);
const forecast={...weather,forecastReady:true,forecastLastUpdated:new Date(now),localObservationDateTime:"",hourlyForecast:[
 {date:'2026-10-16',time:'0900',tempF:60,weatherCode:'113',humidity:'0',chanceRain:'0'},
 {date:'2026-10-16',time:'1200',tempF:69,weatherCode:'113',humidity:100,chanceRain:100},
 {date:'2026-10-16',time:'1500',tempF:74,weatherCode:'116',humidity:-1,chanceRain:101},
 {date:'2026-10-16',time:'1800',tempF:-999,weatherCode:'230',condition:'Heavy snow'},
 {date:'2026-10-16',time:'2100',tempF:65,weatherCode:'113'},
 {date:'2026-10-17',time:'0000',tempF:60,weatherCode:'227'},
 {date:'2026-10-17',time:'0300',tempF:59,weatherCode:'113'}]};
const forecasts=ctx.forecastRows(forecast,now);
assert.equal(forecasts.length,6);assert.equal(forecasts[0].humidity,0);assert.equal(forecasts[0].rainChance,0);assert.equal(forecasts[1].rainChance,100);assert.equal(forecasts[2].rainChance,null);assert.equal(forecasts[3].rainChance,null);assert.equal(forecasts[1].humidity,100);assert.equal(forecasts[2].humidity,null);assert.equal(forecasts[0].time,'09:00');assert.equal(forecasts[3].temperatureF,null);assert.equal(forecasts[3].condition,'Heavy snow');assert.equal(forecasts[5].date,'2026-10-17');
assert.equal(ctx.forecastRows({...forecast,forecastLastUpdated:new Date(now-4*3600000)},now).length,0);
assert.equal(ctx.forecastRows({...forecast,forecastReady:false},now).length,0);
assert.equal(ctx.forecastRows({...forecast,forecastLastUpdated:new Date(NaN)},now).length,0);
assert.equal(ctx.providerLabel({activeWeatherProvider:'OPEN_METEO'}),'Open-Meteo');
assert.equal(ctx.providerLabel({activeWeatherProvider:'CACHE',cachedWeatherProvider:'WTTR'}),'wttr.in');
const air={...forecast,aqiLastUpdated:new Date(now),airQualityTimezone:"Fixture/Zone",
 airQualityForecast:[{time:"2026-10-16T12:00",aqi:45},{time:"2026-10-16T18:00",aqi:120}],
 airQualityHourlyForecast:[{time:"2026-10-16T12:00",aqi:45},{time:"2026-10-16T18:00",aqi:120},{time:"2026-10-16T21:00",aqi:171}]};
const matched=ctx.matchAirQualityForecast(air,now,forecasts);
assert.equal(matched.rows[1].aqi,45);assert.equal(matched.rows[3].aqi,120);assert.equal(matched.rows[4].aqi,171);
assert.equal(matched.rows[2].aqi,undefined);assert(matched.observedAtUtc);
const old=ctx.matchAirQualityForecast({...air,airQualityHourlyForecast:[]},now,forecasts);assert.equal(old.rows[4].aqi,undefined);
const duplicate=ctx.matchAirQualityForecast({...air,airQualityHourlyForecast:[...air.airQualityHourlyForecast,{time:"2026-10-16T12:00",aqi:99}]},now,forecasts);assert.equal(duplicate.rows[1].aqi,undefined);
assert.equal(ctx.matchAirQualityForecast({...air,airQualityTimezone:""},now,forecasts).observedAtUtc,"");
assert.equal(ctx.matchAirQualityForecast({...air,aqiLastUpdated:new Date(now-2*3600000)},now,forecasts).observedAtUtc,"");
const noAqi=ctx.snapshot({...weather,aqiReady:false},now);
assert(noAqi !== null && noAqi.aqi === null && noAqi.pm25 === null);
assert(ctx.summary(noAqi).includes('AIR QUALITY UNAVAILABLE'));
const badHumidity=ctx.snapshot({...weather,humidity:'400'},now);
assert.strictEqual(badHumidity.humidityPercent,null);
assert.strictEqual(ctx.snapshot({...weather,aqi:-1},now).aqi,null);
console.log('Daily Weather Report observation policy: PASS');
"""
subprocess.run(["node", "-e", NODE, str(POLICY)], check=True)
print("Daily Weather Report producer contracts: PASS")
