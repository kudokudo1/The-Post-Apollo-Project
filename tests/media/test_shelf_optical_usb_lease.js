// Use the exact QML registry readiness body and typed-socket admission logic,
// with fictional endpoints; no device, cable, file I/O or shell is started.
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const root = path.resolve(__dirname,"../..");
const policy = fs.readFileSync(path.join(root,"widgets/MediaDeckTypedCordPolicy.js"),"utf8").replace(/^\.pragma library\s*/,"");
const registry = fs.readFileSync(path.join(root,"widgets/MediaDeckTypedCordRegistry.qml"),"utf8");
const body = registry.match(/readonly property var shelfOpticalPairs: (\{[\s\S]*?\n    \})\n    readonly property string shelfOpticalLink/)[1];
const context = vm.createContext({});
vm.runInContext(policy,context);
function lease(change) {
    const a = {key:"shelf:usb-c",kind:"usb-c",visible:true,seat:{x:100,y:100},dataRole:"tx",dataEpoch:4};
    const b = {key:"optical:usb-c",kind:"usb-c",visible:true,seat:{x:400,y:100},dataRole:"rx",dataEpoch:7};
    const accept = {wire0:{a:a.key,b:b.key,headA:"one",headB:"two",generation:5}};
    const claims = {[a.key]:"one",[b.key]:"two"};
    Object.assign(context,{rows:[a,b],a,b,dataCables:accept,claims,activeHead:""});
    context.seated = (key,kind,head) => context.claims[key] === head
        ? context.admitted(context.rows,context.claims,key,kind,head) : null;
    change?.(context);
    return JSON.parse(JSON.stringify(vm.runInContext("(function()"+body+")()",context)));
}
const requested = JSON.stringify(["wire0",5,4,7]);
assert.deepEqual(lease(),[requested]);
assert.deepEqual(lease(c=>{c.dataCables.wire0={a:c.b.key,b:c.a.key,headA:"two",headB:"one",generation:5}}),[requested]);
assert.deepEqual(lease(c=>c.activeHead="one"),[]);
assert.deepEqual(lease(c=>c.b.visible=false),[]);
assert.deepEqual(lease(c=>delete c.claims[c.b.key]),[]);
assert.deepEqual(lease(c=>c.claims[c.b.key]="stock-other-head"),[]);
assert.deepEqual(lease(c=>c.a.dataRole="rx"),[]);
assert.deepEqual(lease(c=>c.dataCables.wire0.a="other:usb-c"),[]);
assert.deepEqual(lease(c=>c.b.kind="analog"),[]);
assert.deepEqual(lease(c=>c.a.dataEpoch=5),[JSON.stringify(["wire0",5,5,7])]);
assert.deepEqual(lease(c=>c.a.dataEpoch=0),[]);
assert.deepEqual(lease(c=>c.dataCables.wire0.generation=6),[JSON.stringify(["wire0",6,4,7])]);
assert.deepEqual(lease(c=>c.rows=[c.a,c.b,c.b]),[]);
assert.deepEqual(lease(c=>c.dataCables.wire1={...c.dataCables.wire0}).length,2);
assert.match(registry,/shelfOpticalPairs\.length === 1/);
console.log("SHELF_OPTICAL_USB_LEASE_PASS");
