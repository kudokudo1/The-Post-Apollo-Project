const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const policy=vm.runInNewContext(fs.readFileSync('widgets/MediaDeckScopedWifiIndicator.js','utf8').replace(/^\.pragma library/, '')+'\n({state})');
for(const ready of [false,true])for(const connected of [false,true])assert.equal(policy.state(false,ready,connected,.95),'offline');
assert.equal(policy.state(true,false,true,.95),'pending');assert.equal(policy.state(true,true,false,.95),'pending');
for(const [value,want] of [[.01,'weak'],[.24,'weak'],[.25,'low'],[.49,'low'],[.5,'medium'],[.74,'medium'],[.75,'strong'],[.99,'strong'],[null,'weak']])assert.equal(policy.state(true,true,true,value),want);
const art=fs.readFileSync("components/NetworkSatelliteIcon.qml","utf8");assert.match(art,/pending"\?Colors.yellow/);assert.match(art,/waiting: visible && stateName==="pending"/);
const dock=fs.readFileSync('modules/Network.qml','utf8'),tray=fs.readFileSync('widgets/MediaDeckW.qml','utf8');assert.match(dock,/NetworkSatelliteIcon\s*\{/);assert.match(tray,/NetworkSatelliteIcon\s*\{\s*objectName: "mediaDeckPx3WirelessSatelliteStatus"/);assert.match(tray,/"WIRED ACCESS":"WIRED WAIT"/);assert.match(tray,/HI-FI ONLY/);assert.match(tray,/objectName: \"mediaDeckPx3NetworkStatusHud\"[\s\S]*?parent: contextTrayGlass.contentItem/);assert.match(tray,/safeSource: requestedVisible \? px3SatelliteInk : null/);
console.log('PASS shared original satellite glyph states and scoped offline/pending/observed signal policy; separate wired readback');
