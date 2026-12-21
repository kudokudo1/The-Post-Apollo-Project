/* Exercise the production adapter and typed registry against synthetic points.
 * This deliberately does not simulate a Qt pointer event or own a real output. */
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.resolve(__dirname, "../..");
const file = name => fs.readFileSync(path.join(root, "widgets", name), "utf8");
function block(source, name) {
    const start = source.indexOf(name);
    assert.notEqual(start, -1, name);
    const open = source.indexOf("{", start);
    for (let i = open+1, depth = 1; i < source.length; i++) {
        if (source[i] === "{") ++depth;
        if (source[i] === "}" && !--depth) return source.slice(start, i+1);
    }
    throw Error("unclosed block: " + name);
}
const typed = vm.createContext({});
vm.runInContext(file("MediaDeckTypedCordPolicy.js").replace(/^\.pragma library\n/, ""), typed);
const registrySource = file("MediaDeckTypedCordRegistry.qml");
const registry = {rows: [], claims: {}, activeHead: ""};
for (const method of ["reserveStock", "seated", "nearest", "commit", "release"])
    registry[method] = vm.runInNewContext("(" + block(registrySource, "function " + method + "(") + ")",
        {Policy:typed, get rows(){return registry.rows;}, get claims(){return registry.claims;},
            set claims(v){registry.claims=v;}});
const deck = file("MediaDeckW.qml");
const mount = vm.runInNewContext("(" + block(deck, "function trayHdmiPort(") + ")", {
    get contextTrayHdmiBottom(){return image;},
    outputSocketPoint: (_, x, y) => ({x:x+origin.x,y:y+origin.y}),
    deck:{}, screen:{width:520,height:420}, Qt:{point:(x,y)=>({x,y})}, Image:{Ready:1},
});
const image = {visible:true,status:1,width:28,height:8.5,paintedHeight:8};
const origin = {x:311,y:311};
const hdmiSource = file("MediaDeckHdmiLead.qml");
assert.match(hdmiSource, /^MediaDeckApolloSongCord\s*\{/m);
assert.match(hdmiSource, /layoutConnector: connectorKind\s+layoutCatalogued: false/);
assert.match(hdmiSource, /MediaDeckHdmiPlugArt\s*\{\s*seated: parent\.pinSeated/);
assert.match(file("MediaDeckHdmiPlugArt.qml"), /objectName: "hdmiMetalContact"\s+visible: !art\.seated/);
assert.match(file("MediaDeckHdmiPlugArt.qml"), /showMetalNose: false\s+waistedGrip: true/);
assert.doesNotMatch(hdmiSource, /publishDataPair|spawn|runTransport/);
assert.match(deck, /initialSocket: "tray:hdmi"/);
assert.match(deck, /concat\(\[deck\.trayUsbPort\(\), deck\.trayUsbBottomPort\(\), deck\.trayHdmiPort\(\)\]\)/);
const hdmi = {registry, connectorKind:"hdmi",
    get policyRows(){return this.registry.rows.filter(row=>row.kind===this.connectorKind);},
    layoutCanFit:(key,head)=>!!typed.admitted(registry.rows,registry.claims,key,"hdmi",head),
    contact:vm.runInNewContext("(function "+ block(hdmiSource,"function contact(").slice(9)+")")
};
const policy = vm.runInNewContext("(" + block(hdmiSource,"portPolicy:").slice(13) + ")", {hdmi});
const refresh = () => { registry.rows = [mount(), {
    key:"test:left-usb",kind:"usb-c", visible:true,seat:{x:285,y:310}},{
    key:"test:analog",kind:"analog",visible:true,seat:{x:260,y:310}}]; };
refresh();
const key = "tray:hdmi", first = "stock-tray-hdmi:a", second = "stock-tray-hdmi:b";
const point = registry.rows[0].seat;
assert.equal(point.x,325);
assert.ok(Math.abs(point.y-(311+.25+8*10.25/11)) < 1e-9);
assert.equal(registry.rows[0].angle,0);
assert.equal(policy.nearest(registry.rows[1].seat,first,13),null);
assert.equal(policy.nearest(registry.rows[2].seat,first,13),null);
assert.equal(registry.commit(key,"usb-c","usb"),"");
assert.equal(registry.commit(key,"analog","analog"),"");
assert.equal(policy.nearest(point,first,13).insertionLip,point);
policy.reserve(key,first);
assert.equal(policy.seated(key,first).key,key);
assert.equal(policy.nearest(point,second,13),null);
assert.equal(policy.commit(key,second),"");
policy.setActive(first,true);
assert.equal(policy.retreated(first),null);
assert.equal(policy.busy(),true);
policy.setActive(first,false);
assert.equal(policy.busy(),false);
assert.equal(policy.commit("",first),"", "unplug withdraws the exact claim");
assert.equal(policy.seated(key,first),null);
assert.equal(policy.commit(key,second),key,"loose mate can instead fit the same true socket");
for (const phase of ["hidden","clipped","not loaded","open"]) {
    image.visible = phase !== "hidden";
    origin.y = phase === "clipped" ? 415 : 311;
    image.status = phase === "not loaded" ? 0 : 1;
    refresh();
    assert.equal(policy.owns(key,second),true);
    assert.equal(!!policy.seated(key,second),phase==="open");
    assert.equal(!!policy.nearest(point,second,13),phase==="open");
    if (phase !== "open") assert.equal(policy.row(key),undefined);
}
policy.release(second);
assert.equal(policy.owns(key,second),false);
console.log("PASS production HDMI mount, two shared-head claims, wrong-type/occupied/hidden/clipped/revealed/unplug, passive art");
