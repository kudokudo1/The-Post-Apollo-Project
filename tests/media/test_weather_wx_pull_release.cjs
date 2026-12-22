const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const src=fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckSystemMonitorLead.qml"),"utf8");
const pair=src.match(/readonly property bool exactWxPair: ([\s\S]*?)\n    onExactWxPairChanged:/)[1];
const changed=src.match(/onExactWxPairChanged: (.*)/)[1];
const released=src.match(/onCableHeadReleased: ([\s\S]*?)\n        \}/)[1]+"\n        }";
const context={weatherLink:true, sourceHome:true,destinationHome:true,
    cord:{endpointA:{pulled:false},endpointB:{pulled:false}}};
let revoked=0,attached=0;
const owner={attachVerifiedWeatherWx:()=>attached++,detachVerifiedWeatherWx:()=>revoked++};
const adapter={sourceHead:"px6-wx",sourceSocket:"px6:wx-in",destinationHead:"wx-out",destinationSocket:"weather:radio-out",
    sourceRow:{visible:true},destinationRow:{visible:true},mixerWindow:owner};
Object.assign(context,{adapter,mixerWindow:owner,endpointA:{fitted:true},endpointB:{fitted:true}});
vm.createContext(context);
function update(){
    adapter.exactWxPair=context.exactWxPair=vm.runInContext(pair,context);
    vm.runInContext(changed,context);
}
const drop=vm.runInContext("("+released+")",context);
update();
assert.equal(attached,0); // a factory visual or widget opening grants nothing
for (const end of [context.cord.endpointA,context.cord.endpointB]) {
    end.pulled=true;
    update(); // keys/claims still installed during pointer capture
    assert.equal(adapter.exactWxPair,false);
    assert.equal(revoked>0,true);
    drop("px6-wx","px6:wx-in",false);
    assert.equal(attached,0);
    end.pulled=false;
    update();
}
adapter.destinationRow.visible=false;
drop("wx-out","weather:radio-out",false);
assert.equal(attached,0);
adapter.destinationRow.visible=true;
drop("wx-out","weather:radio-out",true);
drop("wx-out","receiver:in-1",false);
assert.equal(attached,0);
drop("wx-out","weather:radio-out",false);
assert.equal(attached,1);
console.log("PASS WX physical pull immediately revokes; only exact exposed non-launcher re-seat arms");
