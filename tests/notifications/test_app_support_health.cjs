"use strict";
const assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../.."),read=p=>fs.readFileSync(path.join(root,p),"utf8");
function loadModule(p,names){
    return vm.runInNewContext(read(p).replace(/^\.pragma library\s*/m,"")+"\n({"+names.join(",")+"})");
}
const Policy=loadModule("services/notifications/AppSupportHealthPolicy.js",["initial","parse","transition","notification"]);
const Gate=loadModule("services/kill/AppSupportRecoveryPolicy.js",["matchingService","reviewReceipt"]);
const Route=loadModule("services/notifications/ApolloNotificationRoute.js",["routeFor"]);
const Observation=loadModule("services/tomograph/RuntimeObservation.js",["policyMediaObservation"]);
const History=loadModule("services/tomograph/ActivityHistory.js",["valid","serviceFor","channelIds"]);
const now=1800000000000;
function sample(at=now,extra={}){
    return JSON.stringify({schema:1,serviceId:"gtk-file-picker",state:"observed",active:true,servicePid:1247043,
        timeoutWindowSeconds:300,recentTimeouts:2,pendingRequests:1,verifiedOwnerRequests:1,
        apps:[{id:"chatgpt",label:"ChatGPT",requests:1}],observedAtMs:at,...extra});
}
const obs=Policy.parse(sample(now,{privateToken:"SECRET_TOKEN",rawExe:"/home/private/FILE"}),now);
assert.ok(obs);assert.equal(Policy.parse(sample(now-21000),now),null);
assert.equal(Policy.parse(sample(now+2000),now),null);
assert.equal(Policy.parse(sample(now,{apps:[{id:"chatgpt",label:"/home/private/FILE",requests:1}]}),now),null);
let state=Policy.initial(false);
let result=Policy.transition(state,obs);assert.equal(result.event,"warning");state=result.state;
assert.equal(Policy.transition(state,obs).event,"");
result=Policy.transition(state,Policy.parse(sample(now+30000),now+30000));assert.equal(result.event,"");state=result.state;
result=Policy.transition(state,Policy.parse(sample(now+60000,{recentTimeouts:0}),now+60000));
assert.equal(result.event,"");assert.equal(result.state.health,"STALE");assert.equal(result.state.incident,true);
result=Policy.transition(result.state,Policy.parse(JSON.stringify({schema:1,serviceId:"gtk-file-picker",state:"unavailable",reason:"portal-unavailable",observedAtMs:now+90000}),now+90000));
assert.equal(result.event,"");assert.equal(result.state.incident,true);
result=Policy.transition(result.state,Policy.parse(sample(now+120000,{pendingRequests:0,verifiedOwnerRequests:0,apps:[]}),now+120000));
assert.equal(result.event,"cleared");assert.equal(result.state.incident,false);
assert.equal(Policy.transition(result.state,Policy.parse(sample(now+150000),now+150000)).event,"warning");
assert.equal(Policy.transition(Policy.initial(false),Policy.parse(sample(now,{recentTimeouts:0}),now)).event,"");
const notice=Policy.notification("warning",obs),raw=JSON.stringify(notice);
assert.match(raw,/ChatGPT/);assert.match(raw,/xdg-desktop-portal-gtk\.service/);
assert.match(notice.message,/not proof of an app freeze/);assert.match(notice.message,/no app is restarted automatically/);
assert.ok(!raw.includes("SECRET_TOKEN")&&!raw.includes("/home/private"));
assert.deepEqual(JSON.parse(JSON.stringify(Route.routeFor(notice))),{widget:"cpu",mode:"kill",appSupportService:"gtk-file-picker"});
assert.equal(Route.routeFor({...notice,context:{...notice.context,serviceUnit:"arbitrary.service"}}),null);
assert.equal(Route.routeFor({...notice,context:{...notice.context,resourceId:"other"}}),null);
assert.equal(Observation.policyMediaObservation("app-support-health-producer",{appSupportHealth:"WARNING"}).health,"OWNER POLICY REPORTS WARNING ALERT");
assert.ok(History.valid("appSupportHealth","PENDING_CLEARED"));assert.ok(!History.valid("appSupportHealth","/private/path"));
assert.equal(History.serviceFor("appSupportHealth"),"APP_SUPPORT_HEALTH");
assert.ok(History.channelIds("APP_SUPPORT_HEALTH").includes("appSupportHealth"));

const qml=read("services/notifications/AppSupportHealthNotificationProducer.qml");
function method(name) {
    const i=qml.indexOf("    function "+name+"(");assert.ok(i>=0,name);
    const start=qml.indexOf("{",i);let depth=0;
    for(let j=start;j<qml.length;j++){
        if(qml[j]==="{")depth++;if(qml[j]==="}")depth--;
        if(!depth)return qml.slice(i,j+1);
    }
    throw Error("method "+name);
}
function harness(history=[]){
    const notices=[];let clock=now,dispatches=0;
    const probe={_running:false,get running(){return this._running},set running(v){this._running=v;if(v)dispatches++}};
    const wake={interval:0,active:false,restart(){this.active=true},stop(){this.active=false}};
    const scope={Policy,state:Policy.initial(false),started:false,watchLost:false,pendingProbe:false,
        reviewPending:false,probeInFlight:false,latestObservation:null,
        outputDone:false,exitDone:false,exitOk:false,output:"",lastProbeAt:0,clearanceChecks:0,
        NotificationsService:{historyReady:true,notifications:{count:history.length,get:i=>history[i]},pushRich:n=>notices.push(n)},
        Date:class extends Date{static now(){return clock}},watch:{running:false},probe,wake,Qt:{callLater:fn=>fn()}};
    const ctx=vm.createContext(scope);
    vm.runInContext(["start","requestProbe","requestReview","pump","finishProbe"].map(method).join("\n"),ctx);
    ctx.producer={pump:ctx.pump};
    return {ctx,notices,dispatches:()=>dispatches,advance:n=>{clock+=n},
        complete:(raw)=>{probe._running=false;ctx.output=raw;ctx.outputDone=true;ctx.exitDone=true;ctx.exitOk=true;ctx.finishProbe()}};
}
const h=harness();h.ctx.start();assert.equal(h.dispatches(),1);assert.equal(h.ctx.watch.running,true);
h.complete(sample(now));assert.equal(h.notices.length,1);assert.equal(h.ctx.wake.interval,60000);
h.advance(1000);h.ctx.requestProbe(true);h.ctx.requestProbe(true);
assert.equal(h.dispatches(),1);assert.equal(h.ctx.wake.interval,29000);
h.advance(29000);h.ctx.requestProbe(false);assert.equal(h.dispatches(),2);
h.complete(sample(now+30000));assert.equal(h.notices.length,1);
h.advance(60000);h.ctx.requestProbe(false);assert.equal(h.dispatches(),3);
h.complete(sample(now+90000,{pendingRequests:0,verifiedOwnerRequests:0,apps:[]}));
assert.equal(h.notices.length,2);assert.equal(h.notices[1].context.eventType,"app-support-pending-cleared");assert.equal(h.ctx.wake.active,false);
const reopened=harness([notice]);reopened.ctx.start();reopened.complete(sample(now));
assert.equal(reopened.notices.length,0,"rehydration does not duplicate outstanding saved alert");
assert.match(qml,/--follow/);assert.match(qml,/--lines=0/);assert.match(qml,/--output-fields=__REALTIME_TIMESTAMP,_PID,_SYSTEMD_INVOCATION_ID/);
assert.doesNotMatch(qml,/systemctl.*restart|identityRestartCommand|processActionGate|execDetached/);
assert.match(read("shell.qml"),/appSupportHealth: appSupportNotice.health/);

const exactIdentity={pid:1247043,startTicks:300,comm:"xdg-desktop-por"};
const exactRecovery={serviceId:"gtk-file-picker",...exactIdentity,digest:"a".repeat(64),
    serviceDigest:"b".repeat(64),pendingRequests:1,observedAtMs:now};
const exact=Policy.parse(sample(now,{serviceIdentity:exactIdentity,recovery:exactRecovery,
    apps:[{id:"brave",label:"Brave",requests:1}]}),now);
assert.ok(exact.recovery);assert.equal(Gate.reviewReceipt(exact,now,1247043,300,"xdg-desktop-por").digest,exactRecovery.digest);
assert.equal(Gate.reviewReceipt(exact,now,1247043,301,"xdg-desktop-por"),null);
assert.equal(Gate.reviewReceipt(exact,now+90001,1247043,300,"xdg-desktop-por"),null);
const exactNotice=Policy.notification("warning",exact);
assert.match(exactNotice.message,/Brave/);
assert.ok(!JSON.stringify(exactNotice).includes(exactRecovery.digest));
assert.ok(!JSON.stringify(exactNotice).includes(exactRecovery.serviceDigest));
assert.equal(Policy.parse(sample(now,{serviceIdentity:exactIdentity,recovery:exactRecovery,apps:[]}),now).recovery,undefined);
assert.deepEqual(JSON.parse(JSON.stringify(Route.routeFor(Policy.notification("cleared",exact)))),{widget:"cpu",mode:"kill"});
const newInvocation=Policy.transition(Policy.transition(Policy.initial(false),obs).state,
    Policy.parse(sample(now+30000,{servicePid:1247055}),now+30000));
assert.equal(newInvocation.event,"warning","new service instance is a distinct incident");
const recycled=Policy.transition(Policy.transition(Policy.initial(false),exact).state,
    Policy.parse(sample(now+30000,{serviceIdentity:{...exactIdentity,startTicks:301}}),now+30000));
assert.equal(recycled.event,"warning","recycled PID with a new birth is a distinct incident");
const review=harness();review.ctx.start();review.complete(sample(now));
review.advance(1000);assert.equal(review.ctx.requestReview(),true);
assert.equal(review.dispatches(),1);assert.equal(review.ctx.wake.interval,4000);
review.advance(4000);review.ctx.requestProbe(false);assert.equal(review.dispatches(),2);
review.complete(sample(now+5000,{serviceIdentity:exactIdentity,recovery:{...exactRecovery,observedAtMs:now+5000}}));
assert.ok(review.ctx.latestObservation.recovery);
assert.equal(review.notices.length,1,"review never duplicates outstanding warning");
const gateSource=read("services/kill/AppControlHubActionGate.qml"),control=read("services/system/ProcessControl.qml");
assert.match(gateSource,/Support.reviewReceipt\(appSupportObservation,Date.now\(\),pid,startTicks,name\)/);
assert.match(gateSource,/controlOwner.identityManagedServiceRestartCommand\(req.serviceRecovery\)/);
assert.match(control,/app_support_service_recovery\.py/);
assert.match(control,/managed service requires reviewed manager recovery/);
assert.match(read("shell.qml"),/beginAppSupportReview\(\)[\s\S]*?appSupportNotice.requestReview\(\)/);
assert.match(read("widgets/cpuplus/CpuPlusKillWorkspace.qml"),/GTK FILE PICKER \/\/ UNLOCK RESTART/);
console.log("APP_SUPPORT_HEALTH_PASS typed evidence, volatile exact review, new-instance dedup, clearance, bounded producer, guarded existing Restart route");

