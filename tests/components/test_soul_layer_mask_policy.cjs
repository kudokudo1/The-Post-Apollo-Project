const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
const src=fs.readFileSync("widgets/SoulBlendPolicy.js","utf8").replace(/^\.pragma library\s*/,""),ctx=vm.createContext({});vm.runInContext(src,ctx);
const a=[255,0,0,255,0,255,0,128,0,0,255,255],m=[128,128,128,255,128,128,128,255,0,0,0,255];
assert(ctx.applyMask(a,m));assert.deepEqual(a,[255,0,0,128,0,255,0,64,0,0,0,0]);
const invalid=[255,0,0,255];assert(!ctx.applyMask(invalid,[0,255,0,255]));assert.deepEqual(invalid,[255,0,0,255]);assert(!ctx.applyMask(invalid,[0,0,0,0]));console.log("SOUL_MASK_POLICY_PASS");
