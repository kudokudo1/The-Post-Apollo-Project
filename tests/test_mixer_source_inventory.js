const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const c = vm.createContext({});
vm.runInContext(fs.readFileSync("widgets/ApolloMixerSourcesPolicy.js","utf8"), c);
const out={type:1,name:"alsa_output.headset",description:"Headphones"};
const input={type:2,name:"alsa_input.usb",description:"USB Mic"};
const monitor={type:2,name:"alsa_input.speaker.monitor",description:"Output loopback"};
const player={dbusName:"org.mpris.MediaPlayer2.music",identity:"Idle player"};
const stream={type:1,isStream:true,description:"Do not list as hardware"};
const alias={dbusName:"org.mpris.MediaPlayer2.playerctld",identity:"Mirror"};
const row=(n,p,d,di)=>JSON.parse(JSON.stringify(c.inventory(n,p,1,2,d,di)));
let rows=row([out,input,monitor,stream,null,{type:3}], [alias,player,player], out, input);
assert.deepEqual(rows.map(r=>[r.kind,r.label,r.detail]),[
    ["OUTPUT","Headphones","Default"], ["LOOPBACK","Output loopback","Available"],
    ["INPUT","USB Mic","Default"], ["PLAYER","Idle player","Registered · stream not assumed"]
]);
const replaced={...out};
rows=row([replaced,input],[],out,null);
assert.equal(rows[0].detail,"Available");
assert.equal(row([],[],out,input).length,0);
const pin=c.rows([{key:"desktop:brave-browser",label:"Brave",mode:"pin"}],[]);
assert.equal(pin.length,1); assert.equal(pin[0].liveCount,0); assert.equal(pin[0].mode,"pin");
console.log("Mixer source inventory PASS");
