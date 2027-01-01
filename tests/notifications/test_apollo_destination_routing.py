#!/usr/bin/env python3
"""Apollo event -> already mounted widget view, with explicit safe routes."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[2]
POLICY=ROOT/"services/notifications/ApolloNotificationRoute.js"
SERVICE=ROOT/"services/notifications/NotificationsService.qml"
HUB=ROOT/"widgets/notifications/NotificationsHubW.qml"
POPUP=ROOT/"modules/Notifications.qml"
SHELL=ROOT/"shell.qml"

s=SERVICE.read_text()
h=HUB.read_text()
p=POPUP.read_text()
sh=SHELL.read_text()
assert 'signal apolloNavigationRequested(var destination)' in s
assert 'function apolloDestinationFor(eventId)' in s
assert 'const entry=notifications.get(index);' in s
assert 'ZoomIdentity.notificationSurface(entry,BrowserSiteIdentity)' in s
assert 'return ApolloNotificationRoute.routeFor(entry);' in s
assert 'function hasApolloDestination(eventId)' in s
assert 'function requestApolloDestination(eventId)' in s
assert 'apolloNavigationRequested(destination);' in s
assert 'NotificationsService.requestApolloDestination(notificationId)' in h
assert 'NotificationsService.invokeExternalDefaultAction(notificationId)' in h
assert h.index('NotificationsService.invokeExternalDefaultAction(notificationId)') \
    < h.index('NotificationsService.requestApolloDestination(notificationId)')
assert 'NotificationsService.hasApolloDestination(notificationCard.notificationId)' in p
assert 'NotificationsService.requestApolloDestination(' in p
assert 'function onApolloNavigationRequested(destination)' in sh
assert 'shellRoot.openApolloNotificationRoute(destination);' in sh
assert 'function openApolloNotificationRoute(destination)' in sh
assert 'hospitalWindow.openReports(String(route.team || ""));' in sh
assert 'gitWindow.openGithubPullRequest(' in sh
assert 'cpuPlusWindow.selectThermalSubMode(route.subMode === "fan" ? 1 : 0);' in sh
assert 'weatherStationWindow.openNotificationView(view)' in sh
assert 'notificationsHubWindow.activeFilter = "system";' in sh
assert 'root.bringAppHere(notificationEntry.sourceId, notificationEntry.source)' in h, (
    "Bring Here stays a separate workspace operation"
)

NODE=r"""
const fs=require('fs'),vm=require('vm'),assert=require('assert');
const policy=fs.readFileSync(process.argv[1],'utf8').replace(/^\s*\.pragma library\s*$/m,'');
const service=fs.readFileSync(process.argv[2],'utf8');
const shell=fs.readFileSync(process.argv[3],'utf8');
const weatherSource=fs.readFileSync(process.argv[4],'utf8');
const load=(path)=>{const c={};vm.runInNewContext(fs.readFileSync(path,"utf8").replace(/^\s*\.pragma library\s*/,""),c);return c;};
const ZoomIdentity=load(process.argv[5]), BrowserSiteIdentity=load(process.argv[6]);
function extract(src,name) {
 const i=src.indexOf('function '+name+'(');assert(i>=0,'missing '+name);
 const begin=src.indexOf('{',i);let level=0;
 for(let n=begin;n<src.length;n++) {
  if(src[n]==='{')level++;
  else if(src[n]==='}'&&--level===0)return src.slice(i,n+1);
 }
 throw Error('unclosed '+name);
}
const P={String,Number,Array,Object};
vm.runInNewContext(policy,P);
const notify=(sourceId,eventType,other)=>({
 sourceId, context:{eventType,...other}
});
const route=(...args)=>JSON.parse(JSON.stringify(P.routeFor(notify(...args))));
assert.deepStrictEqual(route('cpu-plus','hardware-thermal-limit'),
 {widget:'cpu',mode:'thermal',subMode:'temp'});
assert.deepStrictEqual(route('cpu-plus-fan-health','fan-rpm-recovered'),
 {widget:'cpu',mode:'thermal',subMode:'fan'});
assert.deepStrictEqual(route('cpu-plus-system','system-observation-report'),
 {widget:'cpu',mode:'system',subMode:'ALL'});
assert.deepStrictEqual(route('cpu-plus-resource-pressure','resource-pressure-warning',{metric:'memory'}),
 {widget:'cpu',mode:'system',subMode:'MEMORY'});
assert.deepStrictEqual(route('cpu-plus-resource-pressure','resource-pressure-warning',{metric:'storage'}),
 {widget:'cpu',mode:'system',subMode:'STORAGE'});
assert.deepStrictEqual(route('weather-brief','weather-daily-report'),
 {widget:'weather',view:'ground'});
assert.deepStrictEqual(route('weather-space-storm','geomagnetic-storm-escalated'),
 {widget:'weather',view:'space'});
assert.deepStrictEqual(route('hospital','room-reports-newly-listed',{roomId:'Team 3'}),
 {widget:'hospital',view:'reports',team:'Team 3'});
assert.deepStrictEqual(route('git-local-journal','git-journal-failed'),
 {widget:'git',view:'operations'});
assert.deepStrictEqual(route('github','github-review-replied-verified',
 {repository:'kudokudo1/The-Post-Apollo-Project',pullRequestNumber:456}),
 {widget:'git',view:'pull',repository:'kudokudo1/The-Post-Apollo-Project',number:456});
assert.deepStrictEqual(route('github','github-issue-closed-verified',{issueNumber:12}),
 {widget:'git',view:'issues'});
assert.deepStrictEqual(route('notifications-storage-health','notification-history-storage-error'),
 {widget:'notifications',view:'system'});
assert.strictEqual(P.routeFor(notify('Brave','hardware-thermal-limit')),null,
 'external browser must not get Apollo routing');
assert.strictEqual(P.routeFor(notify('cpu-plus','open-danger',{mode:'delete'})),null);
assert.strictEqual(P.routeFor(notify('cpu-plus',null)),null);
assert.strictEqual(P.routeFor(notify('apollo-update-monitor','software-update-offer')),null,
 'review/authorization-required update offer remains outside auto-routing');
assert.strictEqual(P.routeFor(notify('audio-default-output-health','audio-default-output-unavailable')),null,
 'no audio health menu adapter is registered yet');

const history=[{id:'event-1',sourceId:'cpu-plus',context:{eventType:'hardware-thermal-limit'}},
 {id:'event-2',sourceId:'Brave',context:{eventType:'hardware-thermal-limit'}},
 {id:'event-3',sourceId:'us.zoom.Zoom.desktop'},
 {id:'event-4',source:'Brave',sourceId:'brave-browser',websiteHost:'app.zoom.us'},
 {id:'event-5',source:'Brave',sourceId:'brave-browser',websiteHost:'zoom.us.evil.example'},
 {id:'phone',source:'BlueFerry',sourceId:'',appIcon:'phone-symbolic'},
 {id:'discord',sourceId:'dev.vencord.Vesktop.desktop'},
 {id:'spoof',source:'BlueFerry',sourceId:'unrelated',appIcon:'phone-symbolic'},
 {id:'browser-discord',sourceId:'brave-browser',websiteHost:'discord.com'}];
const signals=[];
const Service={
 String, notifications:{count:history.length,get:i=>history[i]},
 indexOfNotification:(model,id)=>history.findIndex(x=>x.id===id),
 ApolloNotificationRoute:{routeFor:P.routeFor,socialRouteFor:P.socialRouteFor}, ZoomIdentity, BrowserSiteIdentity,
 githubFeedDestination:()=>"",
 apolloNavigationRequested:route=>signals.push(JSON.parse(JSON.stringify(route)))
};
vm.runInNewContext(['apolloDestinationFor','hasApolloDestination','requestApolloDestination']
 .map(n=>extract(service,n)).join('\n'),Service);
assert.strictEqual(Service.requestApolloDestination('missing'),false);
assert.strictEqual(Service.requestApolloDestination('event-2'),false);
assert.strictEqual(Service.requestApolloDestination('event-1'),true);
assert.strictEqual(Service.requestApolloDestination('event-3'),true);
assert.strictEqual(Service.requestApolloDestination('event-4'),true);
assert.strictEqual(Service.requestApolloDestination('event-5'),false);
assert.strictEqual(Service.requestApolloDestination('phone'),true);
assert.strictEqual(Service.requestApolloDestination('discord'),true);
assert.strictEqual(Service.requestApolloDestination('spoof'),false);
assert.strictEqual(Service.requestApolloDestination('browser-discord'),false);
assert.deepStrictEqual(signals,[{widget:'cpu',mode:'thermal',subMode:'temp'},
 {widget:'camera',view:'zoom',surface:'native'},{widget:'camera',view:'zoom',surface:'web'},{widget:'social',view:'phone'},
 {widget:'social',view:'discord'}],
 'only a real stored and allowlisted exact source or origin may emit a route');

const calls=[];
const recorder=name=> (...v)=>{calls.push([name,...v]);return true;};
const cpu={menuOpen:false,open:recorder('cpu.open'),selectMode:recorder('cpu.mode'),
 selectThermalSubMode:recorder('cpu.thermal'),selectSystemSubMode:recorder('cpu.system')};
const weather={mainModes:[{id:'ground'},{id:'space'}],open:recorder('weather.open'),
 openNotificationView:recorder('weather.view')};
const hospital={menuOpen:false,open:recorder('hospital.open'),
 openReports:recorder('hospital.reports'),openReception:recorder('hospital.reception')};
const git={menuOpen:false,open:recorder('git.open'),
 openGithubPullRequest:recorder('git.pr'),showGitPage:recorder('git.page'),
 showGitOperations:recorder('git.operations'),showGithubPage:recorder('github.page'),
 showGithubIssues:recorder('github.issues'),showGithubControl:recorder('github.control')};
const notifications={open:recorder('notifications.open'),
 set activeFilter(v){calls.push(['notifications.filter',v])}};
const Shell={String,Number,console,cpuPlusWindow:cpu,weatherStationWindow:weather,
 cameraWindow:{openZoomFromNavigation:recorder('camera.zoom')},
 messagingWindow:{openPhoneFromNotification:recorder('social.phone'),openDiscordFromTray:recorder('social.discord')},
 // Git is built on first open: routes build it through its resident host.
 hospitalWindow:hospital,gitHost:{build:()=>Shell.gitBuilt?git:null},gitBuilt:true,
 notificationsHubWindow:notifications,
 shellRoot:{requestControlKeyboard:recorder('focus')}};
vm.runInNewContext(extract(shell,'openApolloNotificationRoute'),Shell);
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'cpu',mode:'thermal',subMode:'fan'}),true);
assert.deepStrictEqual(calls,[['cpu.open'],['cpu.mode',2],['cpu.thermal',1],
 ['focus','cpu','notification-route']]);calls.length=0;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'weather',view:'space'}),true);
assert.deepStrictEqual(calls,[['weather.view','space'],['focus','weather','notification-route']]);calls.length=0;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'camera',view:'zoom',surface:'web'}),true);
assert.deepStrictEqual(calls,[['camera.zoom','web']]);calls.length=0;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'camera',view:'zoom',surface:'unverified'}),false);
assert.deepStrictEqual(calls,[]);
const Weather={menuOpen:false,contextTerminalRequested:false,
 open:()=>{Weather.menuOpen=true; calls.push(['weather-owner.open']);},
 subjectNavigator:{chooseRoute:recorder('weather-owner.route')}};
vm.runInNewContext(extract(weatherSource,'openNotificationView'),Weather);
assert.strictEqual(Weather.openNotificationView('ground'),true);
assert.deepStrictEqual(calls,[['weather-owner.open'],['weather-owner.route','weather/ground/full']]);calls.length=0;
assert.strictEqual(Weather.openNotificationView('space'),true);
assert.deepStrictEqual(calls,[['weather-owner.route','cosmos/space-weather/full']]);calls.length=0;
Weather.menuOpen=false;
assert.strictEqual(Weather.openNotificationView('unverified'),false);
assert.deepStrictEqual(calls,[]);
Weather.menuOpen=true;Weather.contextTerminalRequested=true;
assert.strictEqual(Weather.openNotificationView('ground'),false);
assert.deepStrictEqual(calls,[]);
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'hospital',view:'reports',team:'Team 3'}),true);
assert(calls.some(x=>x[0]==='hospital.reports'&&x[1]==='Team 3'));calls.length=0;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'git',view:'pull',repository:'owner/repo',number:12}),true);
assert(calls.some(x=>x[0]==='git.pr'&&x[1]==='owner/repo'&&x[2]===12));calls.length=0;
Shell.gitBuilt=false;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'git',view:'issues'}),false,
 'an unbuildable Git window refuses the route');
assert.deepStrictEqual(calls,[]);Shell.gitBuilt=true;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'notifications',view:'system'}),true);
assert(calls.some(x=>x[0]==='notifications.filter'&&x[1]==='system'));calls.length=0;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'social',view:'phone'}),true);
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'social',view:'discord'}),true);
assert.deepStrictEqual(calls,[['social.phone'],['social.discord']]);calls.length=0;
assert.strictEqual(Shell.openApolloNotificationRoute({widget:'finance',view:'safety'}),false);
assert.deepStrictEqual(calls,[],'unsupported routes may not open arbitrary menus');
console.log('Apollo event identity, shell dispatch and fallback contracts: PASS');
"""
subprocess.run(["node","-e",NODE,str(POLICY),str(SERVICE),str(SHELL),
 str(ROOT/"widgets/weather/WeatherStationW.qml"),
 str(ROOT/"services/camera/ZoomIdentityPolicy.js"),
 str(ROOT/"services/notifications/BrowserSiteIdentity.js")],check=True)
print("Apollo notification destination routing: PASS")
