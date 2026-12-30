#!/usr/bin/env python3
"""Stable-source event revision, independent identities, dismissal scope."""
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[2]
js=r'''
const a=require('assert'),fs=require('fs'),vm=require('vm'),P={};vm.runInNewContext(fs.readFileSync(process.argv[1],'utf8').replace(/^\s*\.pragma library\s*$/m,''),P);
const prior={id:'event1',notificationId:'event1',source:'Fixture',sourceId:'fixture',title:'old',message:'old',createdAt:12,expiresAt:999,state:'active',inlineReplyReceipt:'handed-to-source',eventRevision:1,rollingKind:'native-live',logicalSource:'fixture',logicalKey:'event1',image:'foo',imagePreview:'old',context:{notificationScope:{conversationId:'A'}}};
const updated=P.nativeRevision(prior,{...prior,title:'new',message:'new',image:'bar',id:'wrong',createdAt:99,expiresAt:88,inlineReplyReceipt:'',context:{notificationScope:{conversationId:'A'}}},100);a.equal(updated.id,'event1');a.equal(updated.eventRevision,2);a.equal(updated.createdAt,12);a.equal(updated.expiresAt,999);a.equal(updated.inlineReplyReceipt,'handed-to-source');a.equal(updated.imagePreview,'');a.equal(updated.message,'new');a.equal(P.nativeRevision(prior,{...prior,sourceId:'other'},100),null);a.equal(P.nativeRevision(prior,{...prior,context:{notificationScope:{conversationId:'B'}}},100),null);
const day='2026-12-30',weather={id:'apollo-weather-report-'+day,sourceId:'weather-brief',source:'WEATHER REPORT',message:'60F',metrics:{temperatureF:60},context:{eventType:'weather-daily-report',localDay:day,observedAtUtc:'2026-12-30T12:00:00Z',aqiObservedAtUtc:''}};let w=P.weatherRevision(null,weather,1);a.equal(w.eventRevision,1);a.equal(w.logicalSource,'internal:weather-brief');a.equal(P.weatherRevision(w,weather,2),null);let w2=P.weatherRevision(w,{...weather,message:'60F AQI 20',metrics:{temperatureF:60,aqi:20},context:{...weather.context,aqiObservedAtUtc:'2026-12-30T12:01:00Z'}},2);a.equal(w2.eventRevision,2);a.equal(P.weatherRevision(w2,weather,3),null);a.equal(P.weatherRevision(w2,{...weather,sourceId:'imposter'},3),null);a.deepStrictEqual(Array.from(P.tombstones([weather.id,'arbitrary',weather.id])),[weather.id]);console.log('Exact stable revision, lifecycle pin, source scope and weather topic: PASS');
'''
subprocess.run(['node','-e',js,str(root/'services/notifications/NotificationRollingPolicy.js')],check=True)
