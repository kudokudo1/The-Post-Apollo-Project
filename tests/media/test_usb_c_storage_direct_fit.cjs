const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');
const dir=path.resolve(__dirname,'../../widgets');
const read=name=>fs.readFileSync(path.join(dir,name),'utf8');
const drive=read('MediaDeckUsbCStorageLead.qml');
const scope={firstId:'stick:a',secondId:'stick:b',storageNoseExtended:true,connectorKind:'usb-c'};
const canFit=vm.runInNewContext('('+drive.match(/function canFit\([^\n]+/)[0]+')',scope);
const contact=vm.runInNewContext('('+drive.slice(drive.indexOf('function contact('),drive.indexOf('    paintOccluders:')).trim()+')',scope);
const policy=vm.createContext({});vm.runInContext(read('MediaDeckTypedCordPolicy.js').replace(/^\.pragma library\n/,''),policy);
const usb={key:'px6:usb-c',kind:'usb-c',visible:true,seat:{x:120,y:80},angle:180};
const hdmi={...usb,key:'optical:hdmi',kind:'hdmi'};
assert.equal(canFit(scope.firstId),true);assert.equal(canFit(scope.secondId),true);
assert.equal(canFit('other:a'),false);
assert.equal(contact(hdmi,scope.firstId),null);
const fitted=contact(policy.admitted([usb,hdmi],{},usb.key,scope.connectorKind,scope.firstId),scope.firstId);
assert.equal(fitted.insertionLip,usb.seat);assert.equal(fitted.extraSeatedOverlap,10);
assert.equal(contact(usb,scope.secondId).extraSeatedOverlap,.55);
assert.equal(policy.admitted([usb],{[usb.key]:'ordinary-usbc:a'},usb.key,scope.connectorKind,scope.firstId),null);
assert.equal(policy.admitted([usb],{[usb.key]:scope.firstId},usb.key,scope.connectorKind,scope.firstId),usb);
assert.equal(policy.admitted([usb],{[usb.key]:scope.firstId},usb.key,scope.connectorKind,scope.secondId),null);
scope.storageNoseExtended=false;
assert.equal(canFit(scope.firstId),false);assert.equal(canFit(scope.secondId),true);
assert.match(drive,/!storage\.driveSeated/);
assert.match(drive,/storage\.canFit\(head\)\s*\? storage\.registry\?\.commit/);
assert.match(read("MediaDeckUsbCStorageArt.qml"),/width: 27 \* \.64; height: 62 \* \.183/);
// Both exact heads share the same retirement entry, which itself guards
// socket/head identity and current claim before parking. No global release.
const retired=vm.runInNewContext('('+drive.match(/function onPortableVisualSocketRetired\([\s\S]*?\n        }/)[0]+')', {
  storage:{endpointA:{retirePortableSocket:(...args)=>retiredCalls.push(['a',...args])},endpointB:{retirePortableSocket:(...args)=>retiredCalls.push(['b',...args])}}
});
const retiredCalls=[]; retired('rear','stick:b',usb.seat,180);
assert.deepEqual(retiredCalls,[['a','rear','stick:b',usb.seat,180],['b','rear','stick:b',usb.seat,180]]);
assert.doesNotMatch(drive,/publishDataPair|Process\s*\{|dataRole/);
console.log('PASS direct extended drive and captive USB-C tip share existing typed claims; occupied/wrong-type/retracted targets refuse; no data authority');
