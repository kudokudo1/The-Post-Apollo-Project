const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const read=f=>fs.readFileSync(p.join(__dirname,"../..",f),"utf8");
const deck=read("widgets/MediaDeckW.qml");
const part=(a,b)=>deck.slice(deck.indexOf(a),deck.indexOf(b,deck.indexOf(a)));
const realMouth=vm.runInNewContext(read("widgets/MediaDeckCordGeometry.js").replace(/^\.pragma library/,"")+"\nmountedSocketFrame");
const output={name:"lab",width:1280,height:800};
const local={name:"docked chassis"}, accessory={name:"detached accessory band"};
const c={screen:output,deck:{closedCordLauncherFace:"launcher",internalCordLauncherOwner:"owner"},
    Qt:{point:(x,y)=>({x,y})},nativeAccessory:s=>s.detached?{accessoryHost:accessory}:null,
    outputSocketPoint:(s,x,y)=>s.project(x,y,s.x,s.y),
    CordGeometry:{mountedSocketFrame:realMouth,mountedPoint:(s,host,x,y)=>s.project(x,y,host===accessory?83:50,30)}};
vm.runInNewContext(part("    function mountedDigitalMouth(", "    property var externalUsbCPorts:")
    +part("    function ethernetPort(","    MediaDeckTypedCordRegistry {")
    +part("    function trayEthernetPosition(","    MediaDeckEthernetSocket {")
    +part("    function digitalMountedPaintSeat(","    function hdmiPort("),c);
const policy=vm.runInNewContext(read("widgets/MediaDeckTypedCordPolicy.js").replace(/^\.pragma library/,"")
    +"\n({nearest,admitted})");
const scale=.8, eth=scale*28;
function productionTrayWidth(width) {
    const cap=Math.min(42,Math.max(36,Math.floor((width-121)/2)));
    const left=Math.round((width-(2*cap+4))/2);
    const original=Math.max(0,Math.min(76,left-16,width-(left+2*cap+10)-21));
    const rcaRight=11+(original+22*scale)/2+5+22*scale+2*28;
    const usbWidth=Math.max(15,33*scale), hdmiWidth=Math.max(18,usbWidth*1.15);
    const usbLeft=width-13-hdmiWidth-10-usbWidth;
    return {rcaRight,usbLeft};
}
for(const w of [260,289,330]) {
    const {rcaRight,usbLeft}=productionTrayWidth(w);
    const x=c.trayEthernetPosition(rcaRight,usbLeft,eth);
    assert.ok(x>=rcaRight+4);
    assert.ok(x+eth<=usbLeft-4);
}
const compact=productionTrayWidth(191);
assert.equal(c.trayEthernetPosition(compact.rcaRight,compact.usbLeft,eth),-1);
const socket={visible:true,x:180,y:400,z:2,width:eth,parent:local,contactCenter:{x:eth/2,y:7.7*scale},
    project:(x,y,m,n)=>({x:m+x,y:n+y})};
const tray=c.ethernetPort(socket,"tray:ethernet",null,true);
const optical=c.ethernetPort({...socket,x:280,y:50,detached:true,project:(x,y,m,n)=>({x:m-x,y:n-y})},"optical:ethernet",{},true);
const external=c.externalEthernetRows([
    {id:"cpu-plus:ethernet",connector:"ethernet",screen:{name:"lab"},point:{x:600,y:125},visible:true,angle:90},
    {id:"other:ethernet",connector:"ethernet",screen:{name:"elsewhere"},point:{x:600,y:125},visible:true,angle:90},
    {id:"ignored:usb-c",connector:"usb-c",screen:output,point:{x:601,y:130},visible:true,angle:90},
]);
assert.equal(external.length,1);
assert.equal(optical.launcherFace,null);
assert.equal(tray.angle,0);
assert.equal(optical.angle,180);
assert.equal(tray.launcherFace,"launcher");
const rows=[tray,optical,external[0]];
for (const row of rows) {
    assert.equal(policy.nearest(rows,{},row.seat,"ethernet","lead:1"),row);
    assert.equal(policy.admitted(rows,{[row.key]:"occupied"},row.key,"ethernet","lead:1"),null);
    assert.equal(policy.admitted(rows,{},row.key,"usb-c","lead:1"),null);
    assert.ok(!("dataEpoch" in row) && !("dataRole" in row) && !("role" in row));
}
assert.equal(c.ethernetPort({...socket,x:1300},"optical:ethernet",{},true).visible,false);
assert.match(deck,/ethernetPort\(trayEthernet,"tray:ethernet",deck.contextNativeOwner,contextTrayMotion.ready\)/);
assert.match(deck,/id: opticalEthernet[\s\S]*?rotation: 180/);
console.log("PASS standard Tray gap and compact no-collision; three real typed rows accept Ethernet only and grant no network authority");
const opticalLayout=vm.runInNewContext(read("widgets/MediaDeckOpticalPortLayout.js").replace(/^\.pragma library/,"")+"\n({fit,hdmiLeft,hdmiOverhead})");
for (const opticalWidth of [260,289]) {
    const mounted=opticalLayout.fit(opticalWidth,340,65,opticalLayout.hdmiOverhead,420,46,34);
    assert.ok(mounted,"standard optical chassis admits its actual top lip");
    const left=opticalWidth-13-eth, hdmiWidth=Math.max(18,33*scale*1.15);
    assert.ok(left>=opticalLayout.hdmiLeft+hdmiWidth+5);
    assert.ok(mounted.top-9.2*scale+.15>=0);
    assert.ok(left+eth<=opticalWidth-13);
}
assert.match(deck,/id: opticalSignalMount\s+parent: deck.opticalNativeHardware \?\? deck.contentItem[\s\S]*?visible: opticalMotion.ready && \(opticalReveal.visible \|\| deck.opticalDetached\)/);
assert.match(deck,/id: opticalEthernet[\s\S]*?visible: opticalSignalMount.visible && x >= opticalHdmiOut.x \+ opticalHdmiOut.width \+ 5\s*&& \(!!deck.opticalNativeHardware \|\| opticalSignalMount.y \+ y \+ deck.dragScreenTop >= 0\)/);
console.log("PASS optical standard top-right clearance against HDMI and minimum overhead; native mount ignores dock coordinates");

const bank=read("widgets/MediaDeckTypedCordRegistry.qml");
const b={ethernetCables:{},ethernetReceiptSerial:0,activeHead:"",claims:{},rows,
    seated(key,kind,head){return this.claims[key]===head ? policy.admitted(rows,this.claims,key,kind,head) : null;}};
b.seated=b.seated.bind(b);
const start=bank.indexOf("    function publishEthernetPair("), finish=bank.indexOf("    // Physical HDMI signal proof");
const witness=bank.slice(start,finish).replace("readonly property var committedEthernetPairs: {","function observed() {")
    .replace("readonly property bool hifiHostEthernetLinked: committedEthernetPairs.some(pair => {","function hostLinked() { return observed().some(pair => {")
    .replace(/\n    \}\)\s*$/,"\n    }) }");
vm.createContext(b);
vm.runInContext(witness,b);
const a={socket:"tray:ethernet",head:"A"}, z={socket:"optical:ethernet",head:"B"};
const owner={};
b.publishEthernetPair("lead",owner,a,z);
assert.equal(b.observed().length,0);
b.claims={[a.socket]:a.head,[z.socket]:z.head};
assert.equal(b.observed().length,1);
assert.equal(b.observed()[0].generation,1);
assert.equal(b.observed()[0].first.head,a.head);
b.publishEthernetPair("lead",owner,a,z);
assert.equal(b.observed()[0].generation,1);
b.publishEthernetPair("lead",{},null,null);
assert.equal(b.observed().length,1);
b.activeHead="A";
assert.equal(b.observed().length,0);
b.activeHead="";
b.publishEthernetPair("lead",owner,null,null);
assert.equal(b.observed().length,0);
b.publishEthernetPair("lead",owner,a,z);
assert.equal(b.observed()[0].generation,2);
delete b.claims[z.socket];
assert.equal(b.observed().length,0);
// A closed exact loop of deck sockets is not an internet source.
b.claims={[a.socket]:a.head,[z.socket]:z.head};
assert.equal(b.hostLinked(),false);
b.publishEthernetPair("lead",owner,null,null);
const host={socket:"cpu-plus:ethernet",head:"H"};
for(const port of [a,z]) {
    b.claims={[port.socket]:port.head,[host.socket]:host.head};
    b.publishEthernetPair("lead",owner,port,host);
    assert.equal(b.hostLinked(),true);
    b.activeHead=host.head;
    assert.equal(b.hostLinked(),false);
    b.activeHead="";
    delete b.claims[port.socket];
    assert.equal(b.hostLinked(),false);
    b.publishEthernetPair("lead",owner,null,null);
    b.claims={[port.socket]:port.head,[host.socket]:host.head};
    b.publishEthernetPair("lead", owner,host,port);
    assert.equal(b.hostLinked(),true);
    b.publishEthernetPair("lead",owner,null,null);
}
const observedHost=deck.match(/readonly property bool hifiHostUplinkObserved: ([\s\S]+?)\n    readonly property bool hifiWiredLinked:/)[1];
const devices={values:[]};
const hasUplink=()=>vm.runInNewContext(observedHost,{Networking:{devices},DeviceType:{Ethernet:1,Wifi:2}});
assert.equal(hasUplink(),false);
devices.values=[{type:1,connected:false}]; assert.equal(hasUplink(),false);
devices.values=[{type:1,connected:true}]; assert.equal(hasUplink(),true);
devices.values=[{type:2,networks:{values:[{connected:true}]}}]; assert.equal(hasUplink(),true);
devices.values=[{type:99,connected:true}]; assert.equal(hasUplink(),false);
const intent=deck.match(/readonly property bool hifiInternetIntent: (.*)/)[1];
for (const antenna of [false,true]) for (const wired of [false,true])
    assert.equal(vm.runInNewContext(intent,{contextWifiAntenna:{internetIntentEnabled:antenna},hifiWiredIntent:wired}),antenna||wired);
assert.match(deck,/readonly property bool hifiWiredIntent: hifiWiredLinked && hifiHostUplinkObserved/);
console.log("PASS exact host pair + observed host uplink grants scoped lease; either independent path retains permission");
const lead=read("widgets/MediaDeckEthernetLead.qml");
const adapter={Qt:c.Qt,connectorKind:"ethernet",scaleFactor:scale};
vm.runInNewContext(lead.match(/function contact\([^]+?\n    \}/)[0],adapter);
for (const [row,host,dx,dy,axis] of [
    [tray,local,130,370,-1],[optical,accessory,197,20,1]
]) {
    assert.equal(row.nativeHeadSeat.host,host);
    assert.ok(row.nativeHeadSeat.paintZ>socket.z);
    const fitted=adapter.contact(row);
    assert.equal(fitted.insertionLip,row.seat);
    assert.ok(Math.abs(fitted.seat.y-row.seat.y-axis*12*scale)<1e-9);
    assert.ok(Math.abs(fitted.seat.x-fitted.nativeHeadSeat.point.x-dx)<1e-9);
    assert.ok(Math.abs(fitted.seat.y-fitted.nativeHeadSeat.point.y-dy)<1e-9);
}
assert.equal(c.ethernetPort({...socket,visible:false},"tray:ethernet",null,true).nativeHeadSeat,null);
assert.equal(adapter.contact(external[0]).nativeHeadSeat,null);
const svg=read("assets/icons/apollosong-rj45-socket.svg");
assert.match(svg,/viewBox="0 0 28 9\.2"/);
const socketArt=read("widgets/MediaDeckEthernetSocket.qml");
assert.match(socketArt,/artworkHeight: 9\.2/);
assert.match(socketArt,/artworkSeatY: 7\.7/);
assert.ok(9.2 < 8.1*1.20,"Ethernet housing should be shallower than the adjacent HDMI family");
assert.match(socketArt,/socketPaintHeight \* artworkSeatY \/ artworkHeight/);
console.log("PASS centered RJ45 and mount-local plug plane for docked PX-3 and detached PX-9");
assert.match(lead,/endpointA\?\.hasClaim && endpointB\?\.hasClaim\s*&& !endpointA\.pulled && !endpointB\.pulled/);
assert.match(lead,/onDestruction: previousEthernetBank\?\.publishEthernetPair\(cordId,ethernet,null,null\)/);
console.log("PASS exact Ethernet pair readback, scoped host-only authority, and new physical generation after unplug/reseat");
