const assert = require("node:assert/strict");
const {readFileSync} = require("node:fs");
const vm = require("node:vm");
const ctx = vm.createContext({});
vm.runInContext(readFileSync("services/input/MouseHardwareBuckets.js", "utf8"), ctx);
const group = (id, names, vendor="25a7", product="fa07") => ({
    id, name:id, transport:"usb", vendor, product,
    categories:["pointer-capable"], endpoints:names.map(name=>({name}))
});
const device = (name, identifier="9639:64007:"+name.replaceAll(" ","_")) => ({name,identifier});
const groups = [group("receiver", ["Receiver","Receiver Keyboard"]),group("microphone",["Mic Consumer"],"046d","0ab7")];
const devices = [device("Receiver"),device("Receiver Keyboard"),device("Mic Consumer","1133:2743:Mic_Consumer"),device("Unknown")];
let rows = ctx.buckets(groups, devices, "ok");
assert.equal(rows.length,3);
assert.equal(rows[0].devices.length,2);
assert.equal(rows[1].id,"microphone");
assert.equal(rows[2].id,"");
assert.equal(rows[2].devices.length,1);
rows = ctx.buckets([...groups,group("second receiver",["Receiver"])],devices,"ok");
assert.equal(rows.find(b=>b.id==="").devices.length,2);
rows = ctx.buckets(groups,devices,"partial");
assert.equal(rows.length,1);
assert.equal(rows[0].devices.length,4);
console.log("Mouse hardware correlation PASS");
