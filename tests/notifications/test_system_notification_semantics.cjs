const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
function policy(path){const c={};vm.runInNewContext(fs.readFileSync(path,"utf8").replace(/^\s*\.pragma library\s*$/m,""),c);return c;}
const recipe=policy("components/SystemResourceRecipe.js"),presentation=policy("services/notifications/SystemNotificationPresentation.js");
const app=fs.readFileSync("widgets/AppControlW.qml","utf8");
const icon=vm.runInNewContext("("+app.match(/    function systemIconFor\(entry\) \{[\s\S]*?\n    \}/)[0].trim()+")");
assert.equal(JSON.stringify(recipe.categories().map(c=>c.key)),JSON.stringify(["ALL","CPU","MEMORY","GPU","STORAGE","NETWORK","SWAP","PSU"]));
for(const c of recipe.categories())assert.equal(c.symbol,icon({category:c.key}));
assert.equal(recipe.glyph("GPU","connector"),icon({category:"GPU",drmKind:"connector"}));
const ctx={eventType:"system-observation-report",observedAtUtc:"2026-12-31T00:00:00Z"};
const metrics={cpuPercent:1,memoryPercent:2,swapPercent:0,gpuPercent:null,rootStoragePercent:100,networkUp:0,networkDown:0,networkUnknown:0};
let v=presentation.describe("cpu-plus-system","internal",ctx,metrics);
assert.equal(JSON.stringify(v.rows.map(r=>r.value)),JSON.stringify([1,2,0,null,100]));
assert.equal(v.network,null);metrics.networkDown=1;
v=presentation.describe("cpu-plus-system","internal",ctx,metrics);assert.equal(JSON.stringify(v.network),"[0,1,0]");
assert.equal(presentation.describe("external","internal",ctx,metrics),null);
assert.equal(presentation.describe("cpu-plus-system","internal",{},metrics),null);
assert.equal(presentation.describe("cpu-plus-system","internal",ctx,{}),null);
metrics.cpuPercent="12";assert.equal(presentation.describe("cpu-plus-system","internal",ctx,metrics).rows[0].value,null);
console.log("SYSTEM_NOTIFICATION_SEMANTICS_PASS");
