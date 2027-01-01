const fs=require("fs"),vm=require("vm"),assert=require("node:assert/strict");
const s={};vm.runInNewContext(fs.readFileSync("services/notifications/StartupNotificationPolicy.js","utf8").replace(".pragma library",""),s);
const r={version:1,generation:"a".repeat(32),completedAt:1000,elapsedMs:3000,outcome:"ready",status:"Top Bar + Bottom Dock ready",popupSuppressed:false,rows:["spawn","config","top","dock"].map(key=>({key,status:"ready",percent:100,elapsedMs:750}))};
const e=s.payload(r);assert(e&&s.isStartup(e)&&e.context.origin==="apollo"&&e.context.elapsedMs===3000);
assert(s.timeout(undefined)===60&&s.timeout(15)===15&&s.timeout(-1)===60&&s.timeout(301)===301&&s.timeout(1000)===1000&&s.timeout(1001)===60&&s.timeout(5)===5&&s.timeout(4)===60);
assert(!s.isStartup({...e,id:"external"}));assert(!s.payload({...r,rows:r.rows.slice(1)}));assert(!s.payload({...r,outcome:"ready",rows:r.rows.map(x=>({...x,status:"failed"}))}));
console.log("STARTUP_NOTIFICATION_POLICY_PASS exact internal finite source, report data, defaults and malformed refusal");

const m=[{id:"camera",elapsedMs:0},{id:"dock-frame",elapsedMs:1200}];
const v2=s.payload({...r,version:2,milestones:m});assert(v2&&v2.message.includes("Camera: +0.00 s")&&v2.message.includes("not build durations"));
assert.equal(JSON.stringify(v2.context.milestones),JSON.stringify(m));
assert(!s.payload({...r,version:2,milestones:[{id:"private",elapsedMs:0}]}));
assert(!s.payload({...r,version:2,milestones:[{id:"camera",elapsedMs:0},{id:"camera",elapsedMs:1}]}));
