const assert=require("node:assert/strict"), fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const root=path.join(__dirname,"../..");
function get(p){return fs.readFileSync(path.join(root,p),"utf8");}
const rail=vm.runInNewContext(get("widgets/MediaDeckConnectedRail.js").replace(/^\.pragma library/,"")+"\n({outwardLimit,pairBedWidth,pairCenter})");
const ratio=886/840, min=360;
for(const [width,center,open,closed] of [[1000,500,438,480],[820,410,381,420]]) {
    const fits=w=>w*ratio+8<=Math.min(center-4,width-4-center);
    // Representative compact receiver changes leave the same viewport;
    // the old fixed preferred closed width reports NO ROOM.
    assert.equal(fits(closed),false);
    for(const preferred of [open,closed,open]) {
        const w=rail.pairBedWidth(preferred,min,center,width,16,4,ratio,true);
        assert.ok(w>=min && fits(w));
    }
}
assert.ok(rail.pairBedWidth(440,min,300,600,16,4,ratio,true) < min);
assert.equal(rail.pairBedWidth(440,min,500,1000,16,4,ratio,false),440);
assert.equal(rail.outwardLimit(120,0,390,1000,4,-1,112),0);
assert.equal(rail.outwardLimit(120,112,390,1000,4,-1,112),112);
assert.equal(rail.outwardLimit(580,100,390,1000,4,1,112),26);
const qml=get("widgets/MediaDeckW.qml");
assert.match(qml,/keyboardEjectClearTop:[\s\S]*recorderCassetteExitBottom[\s\S]*px7MiniDisc/);
assert.doesNotMatch(qml,/px[12]NeedsRoom|keepLowerInstrumentFit|text: "NO ROOM"/);
for(const output of [600,820,1280,1920]) {
    for(const desiredCenter of [80,output/2,output-80]) {
        for(const preferred of [140,360,420,640]) {
            const width=rail.pairBedWidth(preferred,min,desiredCenter,output,16,4,ratio,true);
            const paint=width*ratio;
            const center=rail.pairCenter(desiredCenter,output,16,4,paint);
            assert.ok(center-8-paint>=4-1e-9 && center+8+paint<=output-4+1e-9);
            assert.ok(width>0 && width<=preferred);
        }
    }
}
const toggle=qml.match(/function toggleLowerInstrument\(which\) \{[\s\S]*?\n    \}/)[0];
for(const order of [["px1","px2"],["px2","px1"]]) {
    const state=vm.createContext({menuOpen:true,keyboardPreviewOpen:false,px2Open:false});
    vm.runInContext(toggle,state);
    for(const name of order) vm.runInContext('toggleLowerInstrument('+JSON.stringify(name)+')',state);
    assert.ok(state.keyboardPreviewOpen && state.px2Open);
    vm.runInContext('toggleLowerInstrument('+JSON.stringify(order[0])+')',state);
    assert.equal(state.keyboardPreviewOpen,order[0]!=="px1");
    assert.equal(state.px2Open,order[0]!=="px2");
}
assert.match(qml,/contextTrayOpenerAlignedX: contextTrayOpenerWall - contextTrayOpenerExposed/);
assert.match(qml,/id: contextTrayOpener[\s\S]*width: deck.contextTrayOpenerExposed \+ 4[\s\S]*z: deck.contextNativeOwner \? -.1 : contextTray.z - .1/);
assert.match(qml,/containmentMask: Item \{ width: deck.contextTrayOpenerExposed; height: contextTrayOpener.height \}/);
assert.doesNotMatch(qml,/Fixed underlay bridges/);
assert.match(qml,/keyboardLeftOnOutput - px1OutwardPaintRoom/);
assert.match(qml,/id: px1RailGrip[\s\S]*heldNote/);
// The preferred pair is sized against the actual fully-open chassis, not
// the moving receiver reservation; the receiver changes the seat, not scale.
assert.match(qml,/keyboardClosedTop: baseChassisHeight/);
assert.match(qml,/keyboardFullyOpenTop: fullyOpenReceiverChassisHeight/);
assert.match(qml,/keyboardInstrumentWidth: ConnectedRail\.pairBedWidth\([\s\S]*?keyboardUsableBottom - keyboardFullyOpenTop[\s\S]*?instrumentGap,instrumentOutputPadding/);
assert.match(qml,/preferredInstrumentCenter: \(keyboardPlanLeft \+ keyboardPlanRight\) \/ 2/);
assert.match(qml,/id: px2RailGrip[\s\S]*?activationDistance: 2/);
assert.match(qml,/"Linked" : "Solo"/);
assert.match(qml,/contextTrayDisplayRelationship: contextTrayDisplayPosition === 1 \? "SOLO" : "LINKED"/);
console.log("PASS receiver-open/closed fit, both opening orders, narrow/offset pair geometry, PX-3 under-lip opener and retained cassette sweep");
