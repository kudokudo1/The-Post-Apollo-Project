const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const RetentionPolicy={};vm.runInNewContext(fs.readFileSync('services/notifications/NotificationRetentionPolicy.js','utf8').replace('.pragma library',''),RetentionPolicy);
const day=86400000, now=1800000000000;
const off=RetentionPolicy.policy(null),on=RetentionPolicy.policy({days:1,enabled:true,since:1});
assert(!RetentionPolicy.active(off));
assert(!RetentionPolicy.active(RetentionPolicy.policy({days:0,enabled:true,since:1})));
assert(!RetentionPolicy.active(RetentionPolicy.policy({days:5,enabled:false,since:1})));
assert.equal(RetentionPolicy.days(366),0);
const row=(id,age,extra={})=>({id,createdAt:now-age*day,updatedAt:now-age*day,eventRevision:1,...extra});
assert(RetentionPolicy.eligible(row('old',2),on,now,false,false));
for(const [entry,blocked,favorite] of [[row('active',2),true,false],[row('favorite',2),false,true],[row('fresh',.25),false,false],[row('updated',5,{updatedAt:now}),false,false],[row('future',-1),false,false]])
    assert(!RetentionPolicy.eligible(entry,on,now,blocked,favorite));
assert(!RetentionPolicy.eligible(row('old',2),{...on,since:now},now,false,false));
assert(RetentionPolicy.eligible(row('old',2),{...on,since:now},now,false,false,true));
assert(RetentionPolicy.clockDiscontinuity(now,now-1));
assert(RetentionPolicy.clockDiscontinuity(now,now+180001));
assert(!RetentionPolicy.clockDiscontinuity(now,now+60000));
const source=fs.readFileSync('services/notifications/NotificationsService.qml','utf8');
const part=source.slice(source.indexOf('    function setHistoryRetention('),source.indexOf('    Timer {',source.indexOf('    function finishHistoryRetention(')));
const records=[row('expired',3),row('held',4),row('native',3),row('favorite',3),row('new',.1)];
function model(rows){return {get count(){return rows.length},get:i=>rows[i],remove:i=>rows.splice(i,1)}}
let saved=null,marked=0,saveRequests=0,policyRequests=0;
const ctx={
    RetentionPolicy,Date:{now:()=>now},historyRetention:off,historyRetentionLastCheck:now,historyRetentionClockHold:false,
    historyRetentionReady:true,historyRetentionReview:null,historyRetentionWrite:null,historyRetentionSaveDeferred:false,historyRetentionClearDeferred:false,
    policyReady:true,policyStatus:'saved',historyStatus:'saved',favoritesReady:true,favoritesStatus:'saved',
    notifications:model(records),activeNotifications:model([records[1]]),liveExternalNotifications:{native:{}},
    historySaveTimer:{running:false},rollingDismissedIds:[],RollingPolicy:{weatherTopic:()=>false,tombstones:x=>x},
    maxHistoryEntries:300,historyCapacityWriting:300,policyRevision:0,
    schedulePolicySave:()=>policyRequests++,scheduleHistorySave:()=>saveRequests++,
    historyDocument:()=>({notifications:records.slice(),rollingDismissedIds:[]}),
    historyFile:{setText:text=>{saved=JSON.parse(text)}},
    isFavoriteForNotification:e=>e.id==='favorite',rememberRollingDismissal:()=>{},
    markNotificationsChanged:()=>marked++,clearHistory:()=>{throw new Error('unexpected clear')}
};
Object.defineProperty(ctx,'historyRetentionActive',{get(){return RetentionPolicy.active(ctx.historyRetention)}});
vm.runInNewContext(part,ctx);
assert(ctx.setHistoryRetention(1,false,true));assert.equal(ctx.historyRetention.days,1);
assert(!ctx.checkHistoryRetention(now));
assert(ctx.setHistoryRetention(1,true,true));assert(!ctx.checkHistoryRetention(now));
assert.equal(records.length,5);
assert(ctx.previewExistingRetention());
assert.equal(ctx.historyRetentionReview.rows.length,1);
assert(ctx.applyExistingRetention());assert.equal(ctx.historyRetention.since,1);
assert(ctx.checkHistoryRetention(now));assert.deepEqual(saved.notifications.map(x=>x.id),['held','native','favorite','new']);
assert.equal(records.length,5);ctx.finishHistoryRetention(false);assert.equal(records.length,5);assert.equal(marked,0);
assert(ctx.checkHistoryRetention(now));ctx.finishHistoryRetention(true);
assert.deepEqual(records.map(x=>x.id),['held','native','favorite','new']);assert.equal(marked,1);
assert(ctx.setHistoryRetention(1,false,true));assert.equal(ctx.historyRetention.days,1);assert(!ctx.checkHistoryRetention(now));
assert(ctx.setHistoryRetention(0,true,true));assert(!ctx.checkHistoryRetention(now));
assert(ctx.setHistoryRetention(1,true,true));assert(!ctx.checkHistoryRetention(now+180001));assert(ctx.historyRetentionClockHold);
assert(policyRequests>=5);
console.log('NOTIFICATION_TIME_RETENTION_PASS Never/off, favorite scopes, active/native, freshness, exact review/apply, failed atomic write, successful removal and clock hold');
