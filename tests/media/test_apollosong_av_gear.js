// Evaluate the actual shell factory/catalog rather than simulate a route.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const dir = path.resolve(__dirname, "../../widgets");
const read = name => fs.readFileSync(path.join(dir, name), "utf8");
const catalog = vm.createContext({});
vm.runInContext(read("ApolloSongGearCatalog.js").replace(/^\.pragma library\n/, ""), catalog);
const workspace = read("ApolloSongGearWorkspace.qml");
const spawnSource = workspace.slice(workspace.indexOf("    function spawn("), workspace.indexOf("    Variants {"));
const studio = {units:[],nextSerial:1,layoutRosterBusy:false,loadedDesktopGear:false};
const scope = {Catalog:catalog};
for (const property of Object.keys(studio))
    Object.defineProperty(scope, property, {get:()=>studio[property], set:value=>{studio[property]=value;}});
const spawn = vm.runInNewContext("(" + spawnSource.trim() + ")", scope);
const screen = {width:1366,height:980,name:"isolated"};
const newKinds = ["hdmi","rca:right","rca:video","rca:left","ethernet","usb-c-rs232"];
const oldTypes = ["usb-c","speaker","microphone","analog","analog-mode","usb-c-storage"];
assert.equal(spawn("hdmi",screen,null),false,"factory waits for gear store load");
studio.loadedDesktopGear=true;
for (const [index, type] of [...oldTypes, ...newKinds].entries()) {
    assert.ok(spawn(type, screen, null), type);
    const unit = studio.units[index];
    assert.equal(unit.id,"apollosong-gear-"+(index+1));
    assert.equal(unit.type,type);
    assert.equal(unit.screen,screen);
    assert.equal(unit.layoutEnds,undefined,"spawn never restores or claims a seat");
}
assert.equal(catalog.get("hdmi").connector,"hdmi");
assert.equal(catalog.get("ethernet").connector,"ethernet");
assert.equal(catalog.get("ethernet").length,2);
assert.match(workspace,/unit\.type === "ethernet"\)\s*MediaDeckEthernetLead\s*\{/);
for (const type of newKinds.filter(type => type.startsWith("rca:"))) {
    assert.equal(catalog.get(type).connector,type);
    assert.equal(catalog.get(type).channel,type.split(":")[1]);
}
assert.match(workspace,/unit\.head === "rca"\)\s*MediaDeckRcaLead\s*\{/);
assert.match(workspace,/unit\.type === "hdmi"\)\s*MediaDeckHdmiLead\s*\{/);
assert.match(workspace,/registry: !modelData\.desktopRow && workspace\.onDeckOutput\(sourceScreen\)/);
assert.doesNotMatch(workspace.slice(workspace.indexOf('unit.type === "hdmi"')),/initialSocket|commit\(/);
assert.match(read("MediaDeckHdmiLead.qml"),/layoutCatalogued: false/);
const menu = read("ApolloMixerW.qml");
assert.match(menu,/model: gearButtons\.visible \? Gear\.entries : \[\]/);
const flow = menu.slice(menu.indexOf("id: gearButtons"),menu.indexOf("id: layoutsPane"));
const columns = flow.match(/property int columnCount: (.+)/)[1];
const button = flow.match(/property real buttonWidth: (.+)/)[1];
for (const width of [214,344,504,760,1040]) {
    const size = {width,spacing:5};
    size.columnCount = vm.runInNewContext(columns,size);
    const buttonWidth = vm.runInNewContext(button,size);
    const usedCols = Math.min(catalog.entries.length,size.columnCount);
    assert.ok(usedCols*buttonWidth+(usedCols-1)*size.spacing <= width);
    assert.ok(buttonWidth >= 90);
}
const request = flow.match(/mixer.gearRequested\(modelData\.type,\s*Qt.rect\(([^)]+)\)\);/)[0];
const intents = [];
for (const type of newKinds)
    vm.runInNewContext(request,{modelData:{type},r:{x:10,y:20,width:30,height:40},
        mixer:{viewportWidth:520,width:420,gearRequested:(...args)=>intents.push(args)},
        Qt:{rect:(...rect)=>rect}});
assert.deepEqual(intents.map((i)=>i[0]),newKinds);
assert.deepEqual(intents[0][1],[110,20,30,40]);
for (const type of ["antenna","composite","rca-unsupported","data"])
    assert.equal(spawn(type,screen,null),false,type);
while (studio.units.length < 12) assert.ok(spawn("analog",screen,null));
assert.equal(spawn("hdmi",screen,null),false);
assert.equal(new Set(studio.units.map(x=>x.position.x+","+x.position.y)).size,12);
assert.ok(spawn("usb-c",{name:"second",width:360,height:340},null),"separate output retains capacity");
studio.layoutRosterBusy=true;
assert.equal(spawn("hdmi",screen,null),false,"do not mutate an in-flight restore");
const drive = read("MediaDeckUsbCStorageLead.qml");
const start = drive.indexOf("    function canFit(");
const end = drive.indexOf("    firstPlugArt:");
const fittingState={firstId:"drive:body",secondId:"drive:plug",storageNoseExtended:true};
const canFit = vm.runInNewContext("(" + drive.slice(start,drive.indexOf("\n",start)).trim()
    + ")",fittingState);
assert.equal(canFit("drive:body"),true,"extended USB-C drive nose fits");
assert.equal(canFit("drive:plug"),true);
assert.equal(canFit("foreign:plug"),false);
fittingState.storageNoseExtended=false;
assert.equal(canFit("drive:body"),false,"retracted nose cannot fit");
assert.equal(canFit("drive:plug"),true);
assert.match(drive,/!storage\.driveSeated/);
assert.match(read("MediaDeckUsbCStorageArt.qml"),/width: 27 \* \.64; height: 62 \* \.183/);
assert.match(drive,/extraSeatedOverlap: head === firstId \? 10 : \.55/);
assert.doesNotMatch(drive,/publishDataPair|Process\s*\{|dataRole/);
assert.match(workspace,/unit\.type === "usb-c-storage"\)\s*ApolloSongPortableUsbStorage\s*\{/);
const policy = vm.createContext({});
vm.runInContext(read("MediaDeckTypedCordPolicy.js").replace(/^\.pragma library\n/, ""), policy);
const jack = (key,kind,x) => ({key,kind,visible:true,seat:{x,y:44}});
const rows = [jack("a","ethernet",20),jack("b","ethernet",80),jack("usb","usb-c",40),
    jack("hdmi","hdmi",50),jack("rca","rca:video",60),jack("trs","analog",70)];
const claims = {};
for (const key of ["usb","hdmi","rca","trs"]) assert.equal(policy.admitted(rows,claims,key,"ethernet","left"),null);
assert.equal(policy.nearest(rows,claims,{x:20,y:44},"ethernet","left").key,"a");
claims.a="left"; claims.b="right";
assert.equal(policy.admitted(rows,claims,"a","ethernet","right"),null);
assert.equal(policy.admitted(rows,claims,"b","ethernet","right").key,"b");
assert.equal(policy.unseat(claims,"left").a,undefined);
assert.equal(policy.unseat(claims,"left").b,"right");
console.log("PASS real Gear spawn, separate output budget, no implicit seats and unchanged preset admission.");

const serial=read("MediaDeckUsbSerialLead.qml");
assert.equal(catalog.get("usb-c-rs232").length,2);
assert.equal(catalog.get("usb-c-rs232").connector,"usb-c-rs232");
assert.match(workspace,/unit\.type === "usb-c-rs232"\)\s*MediaDeckUsbSerialLead[\s\S]*?visualRegistry:!modelData\.desktopRow && workspace\.onDeckOutput/);
assert.match(serial,/firstHeadWidth:27[\s\S]*headWidth:Serial.headWidth/);
assert.match(serial,/visualRegistry:null[\s\S]*policyRows:Serial.visualRows/);
const geom=vm.createContext({});
vm.runInNewContext(read("MediaDeckSerialGeometry.js").replace(/^\.pragma library\n/,""),geom);
assert.equal(geom.headWidth,44);
assert.equal(geom.headLength,54);
assert.equal(geom.socketHeight,13);
assert.ok(geom.perspective<.6);
const valid={key:"fixture:serial",kind:geom.connectorKind,serialGeometry:geom.signature,visible:true,
    portScale:.8,visualOnly:true,sessionOnly:true,role:"",seat:{x:50,y:50},angle:180};
const falseRows=["usb-c","hdmi","ethernet","rs232-de9-male"].map((kind,i)=>({...valid,key:"other"+i,kind}));
assert.equal(geom.visualRows([valid,...falseRows],.8).length,1);
for(const row of [ {...valid,visualOnly:false},{...valid,sessionOnly:false},{...valid,portScale:1},
    {...valid,role:"out"},{...valid,serialGeometry:"other"} ])assert.equal(geom.visualRows([row],.8).length,0);
for(const kind of ["usb-c","hdmi","ethernet","rs232-de9-male"])assert.equal(policy.admitted([valid],{},valid.key,kind,"head"),null);
const source=serial.slice(serial.indexOf("portPolicy: (")+12,serial.indexOf("    firstPlugArt:"));
const cable={firstId:"a",secondId:"b",policyRows:[],visualRegistry:null,connectorKind:geom.connectorKind,
    kindFor:head=>head==="a"?"usb-c":head==="b"?geom.connectorKind:"",
    ownsVisual:()=>false,eligible:(row,head)=>!!row&&row.kind===cable.kindFor(head),contact:row=>row};
const passive=vm.runInNewContext(source,{cable,TypedPolicy:policy});
for(const h of ["a","b"]){
    assert.equal(passive.owns("projector:serial",h),false);
    assert.equal(passive.nearest({x:20,y:30},h,26),null);
    assert.equal(passive.commit("projector:serial",h),"");
}
const usbVisual={...valid,key:"fixture:usb",kind:"usb-c",serialGeometry:undefined};
assert.equal(geom.usbVisualRows([usbVisual,valid,{...usbVisual,visualOnly:false},{...usbVisual,sessionOnly:false},{...usbVisual,role:"out"}]).length,1);
assert.match(serial,/portableVisualClaims/);
assert.match(read("MediaDeckUsbCSocket.qml"),/visualRow\([\s\S]*visualOnly:true,sessionOnly:true/);
assert.doesNotMatch(serial,/Process\s*\{|publishDataPair|publishEthernetPair|digitalCordRegistry/);
const socket=read("MediaDeckSerialSocket.qml");
assert.match(socket,/model:9[\s\S]*serialFemaleHole/);
assert.match(socket,/model:2[\s\S]*serialFemaleScrewReceiver/);
assert.match(socket,/visualOnly:true,sessionOnly:true/);
const art=read("MediaDeckSerialPlugArt.qml");
assert.match(art,/serialUsbCMetalPlug/);
assert.doesNotMatch(art,/serialDE9LowerMoldedLip/);
assert.match(art,/model:2[\s\S]*serialDE9MetalCorner[\s\S]*corner.mx/);
assert.match(art,/serialDE9MountingFlange[\s\S]*serialDE9ScrewMount[\s\S]*serialDE9Face/);
assert.match(art,/model:9[\s\S]*serialDE9Pin/);
assert.match(art,/model: art.serialEnd \? 2 : 0[\s\S]*serialDE9Thumbscrew/);
console.log("PASS USB-C-to-DE9 asymmetric visual and exact no-authority policy");
