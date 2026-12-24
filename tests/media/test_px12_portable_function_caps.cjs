const assert=require("node:assert/strict");
const vm=require("node:vm");
const fs=require("node:fs"),path=require("node:path");
const read=n=>fs.readFileSync(path.join(__dirname,"../../widgets",n),"utf8");
const source=read("MediaDeckUtilityCaps.js").replace(/^\.pragma library/,"");
const m=vm.runInNewContext(source+"\n({factoryInventory,inventoryValid,exchangeInstrumentCap,cancelInstrumentCap,installedCap,socketDefinition,canFitHeld,octaveAfter,noteLabel,definition,instrumentCount});");
const factory=m.factoryInventory();
assert.equal(m.instrumentCount,60);
assert.equal(m.inventoryValid(factory),true);
assert.equal(new Set([...factory.orders.px1,...factory.orders.px2]).size,120);
const lift=(s,i,n)=>m.exchangeInstrumentCap(s,i,n);
let state=lift(factory,"px1",27), held=state.held;
assert.equal(held.id,"px1:27");assert.equal(state.orders.px1[27],null);assert.equal(m.inventoryValid(state),true);
assert.equal(m.canFitHeld(state,"px2",32),true);
state=lift(state,"px2",32);
assert.equal(state.held,null);assert.equal(m.inventoryValid(state),true);
assert.equal(m.installedCap(state,"px2",32).label,"OCT+");
assert.equal(m.octaveAfter(m.installedCap(state,"px2",32),0),1);
assert.equal(m.installedCap(state,"px1",27).action,"note");
assert.equal(m.installedCap(state,"px1",27).noteIndex,0);
assert.equal(m.installedCap(state,"px1",27).id,"px2:32");
// Long naturals require their actual two-row seat; accidental sockets
// and dial shafts each have separate physically measured classes.
state=lift(state,"px1",32);
assert.equal(m.exchangeInstrumentCap(state,"px2",33),state);
assert.equal(m.exchangeInstrumentCap(state,"px1",7),state);
state=lift(state,"px1",33);
assert.equal(m.installedCap(state,"px1",33).span,2);assert.equal(m.inventoryValid(state),true);
state=lift(state,"px1",46); state=lift(state,"px2",47);
assert.equal(m.installedCap(state,"px2",47).id,"px1:46");
state=lift(state,"px1",56);
assert.equal(m.exchangeInstrumentCap(state,"px2",7),state);
state=lift(state,"px2",57);
assert.equal(m.installedCap(state,"px2",57).id,"px1:56");
assert.equal(m.installedCap(state,"px2",57).action,"unrouted");
state=lift(state,"px2",18);
const restored=m.cancelInstrumentCap(state);
assert.equal(restored.held,null);assert.equal(m.inventoryValid(restored),true);
// Every allowed pair across both instruments conserves all exact cap IDs.
for(const a of ["px1","px2"]) for(const b of ["px1","px2"])
    for(let i=0;i<60;i++) for(let j=0;j<60;j++) {
        const one=lift(factory,a,i);assert.ok(m.inventoryValid(one));
        const fitted=lift(one,b,j);
        if(m.socketDefinition(a,i).fit!==m.socketDefinition(b,j).fit) assert.equal(fitted,one);
        else {
            assert.equal(fitted.held,null);assert.equal(fitted.orders[b][j],factory.orders[a][i]);
            assert.equal(m.inventoryValid(fitted),true);
        }
    }
const reset=m.factoryInventory();assert.deepEqual(JSON.stringify(reset),JSON.stringify(factory));
assert.equal(state.held.id,"px2:18");assert.equal(m.inventoryValid(state),true);
const chrome=read("MediaDeckKeyboardPreview.qml"),deck=read("MediaDeckW.qml");
assert.match(chrome,/capCustody.exchange\(instrumentId,index\)/);
assert.match(chrome,/previewOctave=UtilityCaps.octaveAfter\(cap,previewOctave\)/);
assert.match(chrome,/heldNote=capLabel\(cap\)/);
assert.match(chrome,/visible: !key.installedCap/);
assert.match(chrome,/visible: !aux.cap/);
assert.match(read("MediaDeckKeyboardDial.qml"),/visible: !dial.capInstalled/);
assert.equal((deck.match(/MediaDeckInstrumentCapCustody \{/g)||[]).length,1);
assert.equal((deck.match(/capCustody: keyboardCaps/g)||[]).length,2);
assert.match(deck,/mouse.button === Qt.MiddleButton\) keyboardCaps.reset\(\)/);
console.log("PX12_PORTABLE_FUNCTION_CAPS_PASS exact 120 identities, all compatible cross pairs, reset, note/utility actions and unrouted dials");
