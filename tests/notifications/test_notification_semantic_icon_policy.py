#!/usr/bin/env python3
"""Legacy trusted internal role recovery, never provider-image guessing."""
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[2]
js=r'''
const fs=require('fs'),vm=require('vm'),a=require('assert'),Startup={},Weather={},P={Startup,Weather};const strip=s=>s.replace(/^\s*\.pragma library\s*$/m,'').replace(/^\s*\.import[^\n]*$/gm,'');vm.runInNewContext(strip(fs.readFileSync(process.argv[1],'utf8')),Startup);vm.runInNewContext(strip(fs.readFileSync(process.argv[2],'utf8')),Weather);vm.runInNewContext(strip(fs.readFileSync(process.argv[3],'utf8')),P);
const g='a'.repeat(32),startup={id:'apollo-startup-'+g,sourceId:'apollo-startup',context:{origin:'apollo',domain:'system',eventType:'startup-report',generation:g},appIcon:'/obsolete/reload.svg',imagePreview:'OLD'};
a.equal(P.roleFor(startup),'apollo-reload');a.equal(P.roleFor({...startup,id:'wrong'}),'');a.equal(P.roleFor({title:'Apollo reload',iconRole:'apollo-reload'}),'');
const weather={id:'apollo-weather-report-2026-12-30',sourceId:'weather-brief',category:'internal',context:{eventType:'weather-daily-report',localDay:'2026-12-30'},metrics:{temperatureF:60,weatherCode:296,condition:'Rain'}};
a.equal(P.roleFor(weather),'weather-condition');a.equal(P.roleFor({...weather,metrics:{temperatureF:60,condition:'Rain'}}),'weather-condition');a.equal(P.roleFor({...weather,category:'generic'}),'');
const manual={...weather,id:'apollo-1798632000000-17',source:'WEATHER REPORT',context:{...weather.context,trigger:'manual',observedAtUtc:'2026-12-30T12:00:00Z'}};
a.equal(P.roleFor(manual),'weather-condition');
for(const r of [{...manual,id:'fake'},{...manual,source:'Calendar'},{...manual,context:{...manual.context,trigger:'automatic'}},{...manual,context:{...manual.context,observedAtUtc:'bad'}},{...manual,category:'generic'},{...manual,metrics:{temperatureF:null}}])a.equal(P.roleFor(r),'');
a.equal(P.roleFor({category:'im.received',imagePreview:'provider photo'}),'message-signal');a(!P.internalRole('message-signal'));a(P.internalRole('apollo-reload'));a(P.internalRole('weather-condition'));
console.log('Canonical semantic roles recovered only from exact internal typed event; provider media remains separate: PASS');
'''
subprocess.run(['node','-e',js,*[str(root/'services/notifications'/f) for f in ('StartupNotificationPolicy.js','WeatherNotificationPresentation.js','NotificationSemanticIconPolicy.js')]],check=True)
