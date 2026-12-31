const fs=require("fs"),vm=require("vm"),assert=require("assert/strict");
const c={};vm.createContext(c);
vm.runInContext(fs.readFileSync(require("path").join(__dirname,"../../services/input/ControlMenuActionPolicy.js"),"utf8").replace(".pragma library",""),c);
let n=0;
assert(c.dispatch("notifications",{notifications:()=>n++}));assert.equal(n,1);
for(const a of ["exec","sendMessage","__proto__","constructor","openUrl","NONE"])assert.equal(c.dispatch(a,{[a]:()=>n++}),false);
assert.equal(c.dispatch("clock",{}),false);assert.equal(n,1);
console.log("TABLET_REGISTERED_MENU_ACTION_POLICY_PASS");
