#!/usr/bin/env python3
"""Strict typed Weather card admission, independent of arbitrary message text."""
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[2]
shell=(root/"shell.qml").read_text()
assert "Notifications { weatherUse24Hour:clockDock.is24Hour }" in shell
assert shell.count("weatherUse24Hour:clockDock.is24Hour")==2
assert "use24Hour:notificationsWindow.weatherUse24Hour" in (root/"modules/Notifications.qml").read_text()
assert "use24Hour:root.weatherUse24Hour" in (root/"widgets/notifications/NotificationsHubW.qml").read_text()

script=r"""
const fs=require('fs'),vm=require('vm'),assert=require('assert/strict');
const c={Number,Math,String};vm.runInNewContext(fs.readFileSync(process.argv[1],'utf8').replace(/^\s*\.pragma library\s*$/m,''),c);
const e={eventType:'weather-daily-report',observedAtUtc:'2026-12-30T12:00:00.000Z'},m={temperatureF:71,feelsLikeF:69,condition:'Light rain',weatherCode:296,aqi:87,aqiLabel:'MODERATE',pm25:14.3,pm10:28.4,humidityPercent:66,windMph:12,windDirection:'NW',cloudCover:70,uvIndex:2,solar:'day'};
const d=c.describe('weather-brief','internal',e,m);assert.equal(d.weatherCode,296);assert.equal(d.temperatureF,71);assert.equal(d.aqi,87);assert.equal(d.pm25,14.3);assert.equal(d.solar,'day');assert.equal(d.condition,'Light rain');
assert.equal(d.forecastChanceLabel,'RAIN / PRECIP CHANCE');
assert.equal(c.describe('weather-brief','internal',{...e,weatherSource:'wttr.in'},m).forecastChanceLabel,'RAIN CHANCE');
assert.equal(c.describe('weather-brief','internal',{...e,weatherSource:'Open-Meteo'},m).forecastChanceLabel,'PRECIP CHANCE');
const future=[{date:'2026-12-30',time:'15:00',temperatureF:74,weatherCode:116,condition:'Partly cloudy',humidity:65,rainChance:40,solar:'day'}];
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify(future)}).forecasts[0].temperatureF,74);
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify(future)}).forecasts[0].condition,'Partly cloudy');
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify(future)}).forecasts[0].humidity,65);
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify(future)}).forecasts[0].rainChance,40);
for(const v of [undefined,null,-1,101,"0"])assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify([{...future[0],rainChance:v}])}).forecasts[0].rainChance,null);
for(const v of [0,100])assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify([{...future[0],rainChance:v}])}).forecasts[0].rainChance,v);
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify([{...future[0],humidity:-1}])}).forecasts[0].humidity,null);
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify([{...future[0],condition:undefined}])}).forecasts[0].condition,'');
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:'invalid'}).forecasts.length,0);
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify([{...future[0],time:'90:00'}])}).forecasts.length,0);
const six=Array.from({length:6},(_,i)=>({...future[0],time:String(i+10)+":00"}));
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify(six)}).forecasts.length,6);
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify([...six,{...six[0],time:"16:00"}])}).forecasts.length,0);
const withAqi=[{...future[0],aqi:87}];
assert.equal(c.describe('weather-brief','internal',e,{...m,forecastJson:JSON.stringify(withAqi)}).forecasts[0].aqi,null);
const airReceipt={...e,forecastAqiObservedAtUtc:"2026-12-30T12:00:00Z",aqiObservedAtUtc:"2026-12-30T12:00:00Z"};
const gas=c.describe('weather-brief','internal',airReceipt,{...m,ozone:42,nitrogenDioxide:6,carbonMonoxide:109,dust:3.5,forecastJson:JSON.stringify(withAqi)});
assert.equal(gas.forecasts[0].aqi,87);assert.equal(gas.ozone,42);assert.equal(gas.nitrogenDioxide,6);assert.equal(gas.carbonMonoxide,109);assert.equal(gas.dust,3.5);
assert.equal(c.describe('weather-brief','internal',e,{...m,ozone:42}).ozone,null);
const legacy=c.describe('weather-brief','internal',e,{...m,weatherCode:undefined,condition:'Sunny & thunderstorms'});assert.equal(legacy.weatherCode,null);assert.equal(legacy.temperatureF,71);
const noaqi=c.describe('weather-brief','internal',e,{...m,aqi:-1});assert.equal(noaqi.aqi,null);assert.equal(noaqi.pm25,null);
assert.equal(c.describe('weather-brief','generic',e,m),null);assert.equal(c.describe('other','internal',e,m),null);assert.equal(c.describe('weather-brief','internal',{eventType:'other'},m),null);
assert.equal(c.describe('weather-brief','internal',e,{...m,temperatureF:'71'}),null);assert.equal(c.describe('weather-brief','internal',e,{...m,weatherCode:296.1}).weatherCode,null);
const a={eventType:'aqi-unhealthy-transition',aqi:170,band:1};assert.equal(c.describe('weather-station','internal',a,{}).aqiLabel,'UNHEALTHY');assert.equal(c.describe('weather-station','internal',{...a,band:2},{}),null);
console.log('WEATHER_NOTIFICATION_TYPED_POLICY_PASS');
"""
subprocess.run(["node","-e",script,str(root/"services/notifications/WeatherNotificationPresentation.js")],check=True)
