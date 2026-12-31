const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const test = require("node:test");
const root = path.join(__dirname, "../..");
const qml = fs.readFileSync(path.join(root, "modules/Network.qml"), "utf8");
const js = fs.readFileSync(path.join(root, "modules/NetworkReadPolicy.js"), "utf8");
const policy = vm.createContext({});
vm.runInContext(js.replace(/^\.pragma library\s*/m, ""), policy);
test("native signal is converted from a fraction, without false precision", () => {
    assert.equal(policy.signalPercent(0.756), 76);
    assert.equal(policy.signalPercent(0), 0);
    assert.equal(policy.signalPercent(1), 100);
    assert.equal(policy.signalPercent(null), -1);
    assert.equal(policy.signalPercent(NaN), -1);
    for (const invalid of [-1,1.01,Infinity,"0.5",{}])
        assert.equal(policy.signalPercent(invalid),-1);
    assert.equal(policy.speedLabel("0",true),"-- Mb/s");
    assert.equal(policy.speedLabel("433",false),"-- Mb/s");
    assert.equal(policy.speedLabel("2500",true),"2500 Mb/s");
});
test("Wi-Fi measurement remains receive link bitrate, not transmit or throughput", () => {
    assert.equal(policy.wifiRxMbps("tx bitrate: 866.7 MBit/s\nrx bitrate: 433.3 MBit/s"), "433");
    assert.equal(policy.wifiRxMbps("tx bitrate: 866.7 MBit/s"), "0");
    assert.equal(policy.wifiRxMbps("Not connected."), "0");
    assert.equal(policy.wifiRxMbps("rx bitrate: 1.2.3 MBit/s"), "0");
});
test("Ethernet speeds and interface names are validated", () => {
    assert.equal(policy.ethernetMbps("Speed: 2500Mb/s"), "2500");
    assert.equal(policy.ethernetMbps("Speed: 2.5Gb/s"), "2500");
    assert.equal(policy.ethernetMbps("Speed: Unknown!"), "0");
    for (const name of ["wlp2s0", "enp3s0", "enp3s0.20"]) assert.equal(policy.validInterface(name), true);
    for (const name of ["", "-x", "eth0;id", "a b", "abcdefghijklmnop"]) assert.equal(policy.validInterface(name), false);
    assert.equal(policy.ethernetStatus("wlp2s0:wifi:connected:Home\nenp3s0:ethernet:connected:Wired").name, "enp3s0");
    assert.equal(policy.ethernetStatus("enp3s0:ethernet:disconnected:").connected, false);
    const second=policy.ethernetStatus("enp3s0:ethernet:disconnected:\nenp4s0:ethernet:connected:Wired");
    assert.equal(second.name,"enp4s0");
    assert.equal(second.connected,true);
    assert.equal(policy.ethernetStatus("wlp3s0:wifi:connected:ethernet:connected").connected,false);
});
test("connected interface selection is shared and does not mistake an idle first adapter for no link", () => {
    const idle={type:1,name:"idle",connected:false};
    const active={type:1,name:"active",networks:{values:[{connected:true}]}};
    const wired={type:2,name:"wired",connected:true};
    assert.equal(policy.preferredDevice([idle,active,wired],1),active);
    assert.equal(policy.preferredDevice([idle,active,wired],2),wired);
    assert.equal(policy.preferredDevice([idle,wired],1),idle);
    assert.equal(policy.preferredDevice([],1),null);
    assert.equal(policy.preferredDevice(null,1),null);
});
test("acquisition budget and existing consumers", () => {
    assert.ok(qml.includes("Networking.wifiEnabled === true"));
    assert.ok(qml.includes("root.active.signalStrength"));
    assert.ok(qml.includes("interval: 2000"));
    assert.doesNotMatch(qml, /interval:\s*500\b/);
    assert.ok(!qml.includes('"bash"'));
    assert.ok(!qml.includes("wifiEnabledProcess"));
    assert.ok(!qml.includes("wifiSignalProcess"));
    assert.equal((qml.match(/\.request\(\[/g) || []).length, 2);
    for (const token of ["if (pending || (worker && worker.running))", "!exitSeen || !outputSeen",
        "epoch !== root.wifiEpoch", "DeviceType.Wired", "ethernetDevice?.hasLink", "ethernetDevice?.linkSpeed",
        "networkLinkProducer.observeDeviceResult(payload)",
        "networkInternetHealthProducer.observeDeviceResult(payload)",
        'Quickshell.shellPath("scripts/network/connection_editor_launch.py")',
        "networkDock.settleConnectionEditor()",
        "POST_APOLLO_NETWORK_POLL_PAUSED", "observedWifiLinkMbps"])
        assert.ok(qml.includes(token), token);
});

test("network probe expires once, fences retired worker, and retries only after stop",()=>{
    const a=qml.indexOf("        function retireStoppedWorker()");
    const z=qml.indexOf("        Timer {",a);
    assert.ok(a>=0&&z>a);
    const run=new Function(`let worker=null,pending=false,expired=false,exitSeen=false,outputSeen=false,exitOk=false,outputText="",requestEpoch=0;
    let observations=[],workers=[];
    const workerFactory={createObject(){const w={running:false,destroyed:false,exec(){this.running=true},destroy(){this.destroyed=true}};workers.push(w);return w}};
    const probe={};
    function observation(...args){observations.push(args)}
    `+qml.slice(a,z)+`
    return {request,expire,recordExit,recordOutput,observations,workers,worker:()=>worker};`)();
    assert.equal(run.request(["iw"],7),true);
    const old=run.worker();
    assert.equal(run.request(["iw"],8),false);
    run.expire();
    run.expire();
    assert.deepEqual(run.observations,[[false,"",7]]);
    // A still-running worker must block replacement.
    old.running=true;
    assert.equal(run.request(["iw"],8),false);
    old.running=false;
    assert.equal(run.request(["iw"],8),true);
    assert.equal(old.destroyed,true);
    const next=run.worker();
    run.recordExit(old,0,0);
    run.recordOutput(old,"stale");
    assert.equal(run.observations.length,1);
    run.recordOutput(next,"fresh");
    assert.equal(run.observations.length,1);
    next.running=false;
    run.recordExit(next,0,0);
    assert.deepEqual(run.observations,[[false,"",7],[true,"fresh",8]]);
    assert.equal(run.request(["iw"],9),true);
    assert.equal(run.worker(),next);
    // Missing executable / no completion: stopped worker can be retired.
    next.running=false;
    run.expire();
    assert.equal(run.request(["iw"],10),true);
    assert.equal(next.destroyed,true);
});
test("watchdog runs only during pending acquisition; no new poll cadence",()=>{
    assert.match(qml,/interval: 5000\s*repeat: false\s*running: probe.pending\s*onTriggered: probe.expire\(\)/);
    assert.match(qml,/if \(worker && worker.running\) worker.running = false/);
    assert.match(qml,/source !== worker \|\| !pending \|\| expired/);
    assert.equal((qml.match(/interval: 2000/g)||[]).length,1);
});


test("nearby Wi-Fi labels remain plain external data",()=>{
    assert.equal(policy.safeObservedName("literal <b>name</b>\u202e"),"literal <b>name</b>\ufffd");
    assert.equal(policy.safeObservedName("  SSID  "),"  SSID  ");
    assert.equal(policy.safeObservedName(""),"UNNAMED DEVICE");
    assert.equal(policy.safeObservedName("x".repeat(1000)).length,256);
});
test("unified launcher preserves one observer and exact current Wi-Fi action owner",()=>{
    const shell=fs.readFileSync(path.join(root,"shell.qml"),"utf8");
    assert.equal((shell.match(/\bNetwork\s*\{/g)||[]).length,1);
    assert.equal((shell.match(/\bNetworkW\s*\{/g)||[]).length,1);
    assert.doesNotMatch(shell,/\bBluetooth\s*\{\s*\}/);
    assert.match(qml,/function requestWifiNetwork\(network\)\{return wifiOwner.request\(network\)\}/);
    const source=fs.readFileSync(path.join(root,"modules/NetworkWifiActions.qml"),"utf8");
    const a=source.indexOf("    function validTarget("),z=source.indexOf("    function finish(",a);
    const enums={Open:0,Owe:1,WpaPsk:2,Wpa2Psk:3,Sae:4,Wpa2Eap:5,Unknown:6};
    const owner=new Function("NM",`let contextActive=true,radioEnabled=true,radioPending=false,pendingTarget=null,requireProfileAdmission=false;
      const isCachedLive=()=>false;
      const device={},other={};let networks=[];
      ${source.slice(source.indexOf("    function securityKey("),source.indexOf("    function validAdmissionTarget("))}
      ${source.slice(a,z)}
      return {canRequest,device,other,setRows(v){networks=v},setContext(v){contextActive=v},
        setEnabled(v){radioEnabled=v},setAdmission(v){requireProfileAdmission=v},setPending(v){pendingTarget=v},setRadioPending(v){radioPending=v}};`)({WifiSecurityType:enums});
    const saved={device:owner.device,known:true,connected:false,stateChanging:false,connect(){},disconnect(){}};
    const open={...saved,known:false,security:enums.Open};
    const psk={...saved,known:false,security:enums.Wpa2Psk,connectWithPsk(){}};
    const advanced={...saved,known:false,security:enums.Wpa2Eap};
    const wrongDevice={...saved,device:owner.other};
    const noNativePsk={...psk,connectWithPsk:null};
    owner.setRows([saved,open,psk,advanced,wrongDevice,noNativePsk]);
    assert.equal(owner.canRequest(saved),true);assert.equal(owner.canRequest(open),true);assert.equal(owner.canRequest(psk),true);
    for(const n of [advanced,wrongDevice,noNativePsk,{...saved}])assert.equal(owner.canRequest(n),false);
    owner.setAdmission(true);assert.equal(owner.canRequest(advanced),true);owner.setAdmission(false);
    saved.stateChanging=true;assert.equal(owner.canRequest(saved),false);saved.stateChanging=false;
    owner.setContext(false);assert.equal(owner.canRequest(saved),false);owner.setContext(true);
    owner.setEnabled(false);assert.equal(owner.canRequest(saved),false);owner.setEnabled(true);
    owner.setPending(saved);assert.equal(owner.canRequest(saved),false);assert.equal(owner.canRequest(open),true);owner.setPending(null);
    owner.setRadioPending(true);assert.equal(owner.canRequest(saved),false);
    assert.match(source,/network\.connectWithPsk\(value\)/);
    assert.equal((source.match(/\bProcess\s*\{/g)||[]).length,1);
    assert.match(source,/command:\["\/usr\/bin\/python3","-B",Quickshell\.shellPath\("scripts\/network\/wifi_profiles\.py"\)\]/);
    assert.doesNotMatch(source,/execDetached|console\.|FileView\s*\{/);
});

test("native carrier and per-adapter Bluetooth identity are retained",()=>{
  const idle={connected:false,hasLink:false},carrier={connected:false,hasLink:true},active={connected:true,hasLink:true};
  assert.equal(policy.preferredWiredDevice([idle,carrier]),carrier);
  assert.equal(policy.preferredWiredDevice([carrier,active]),active);
  assert.equal(policy.wiredStatus(idle),"CABLE UNPLUGGED");
  assert.equal(policy.wiredStatus(carrier),"CABLE DETECTED // NOT CONNECTED");
  const a={devices:{values:[{name:"same"}]}},b={devices:{values:[{name:"same"}]}};
  const rows=policy.bluetoothDevices([a,b]);assert.equal(rows.length,2);
  assert.equal(policy.bluetoothAdapterFor([a,b],rows[1]),b);
  assert.equal(policy.bluetoothAdapterFor([a],rows[1]),null);
});

test("profile review matches exact typed UUID/adapter identity; plain information never includes secrets",()=>{
 const a={id:"one",path:"/one",version:"1",owner:":1.2",type:"wifi",ssid:"same",name:"one",active:false},b={...a,id:"two",path:"/two",name:"two"},bt={id:"bt",type:"bluetooth",link:{deviceAddress:"AA:BB:CC:DD:EE:FF"}};
 const rows=[a,b,bt];assert.equal(policy.profileContextMatches(rows,"wifi",{ids:["two"]})[0],b);
 assert.equal(policy.profileContextMatches(rows,"wifi",{ids:["missing"],title:"same"}).length,0);
 assert.equal(policy.profileContextMatches(rows,"bluetooth",{address:"aa:bb:cc:dd:ee:ff"})[0],bt);
 assert.equal(policy.profileContextMatches(rows,"wifi",{address:"AA:BB:CC:DD:EE:FF"}).length,0);
 assert.equal(policy.exactProfileReceipt(b,{...b}),true);
 assert.equal(policy.exactProfileReceipt(b,{...b,version:"2"}),false);
 assert.equal(policy.exactProfileReceipt(b,{...b,path:"/one"}),false);
 assert.equal(policy.exactProfileReceipt(b,{...b,owner:":1.3"}),false);
 const n={name:"nearby",signalStrength:.42,known:true,connected:true,password:"not-in-details",device:{name:"fixture0"}};
 const detail=JSON.stringify(policy.observationInfo("wifi",n,n,null,n,300));assert.ok(detail.includes("42%"));assert.ok(detail.includes("300 Mb/s"));assert.ok(!detail.includes("not-in-details"));
});

test("one rounded signal-tier policy for each measured AP and dock",()=>{
 assert.equal(policy.signalTier(null),"unknown");assert.equal(policy.signalTier(-1),"unknown");
 assert.equal(policy.signalTier(0),"weak");assert.equal(policy.signalTier(.244),"weak");assert.equal(policy.signalTier(.249),"low");
 assert.equal(policy.signalTier(.495),"medium");assert.equal(policy.signalTier(.745),"strong");assert.equal(policy.signalTier(1),"strong");
});
