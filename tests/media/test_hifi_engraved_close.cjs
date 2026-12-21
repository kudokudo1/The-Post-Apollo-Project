const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=p=>fs.readFileSync(path.join(__dirname,"../..",p),"utf8");
const chrome=read("components/WidgetChrome.qml"), deck=read("widgets/MediaDeckW.qml");
const legend=chrome.slice(chrome.indexOf('id: closeLegend'),chrome.indexOf('id: divider',chrome.indexOf('id: closeLegend')));
const expression=(property,code=legend)=>code.match(new RegExp(property+": ([^\\n]+(?:\\n\\s*&&[^\\n]+)*)"))[1];
const events=[];
const state={root:{closeTopOpenerArt:{},headerPlasticMaterial:{closeTopPowerInk:true},
    closePointerPressDispatched:()=>events.push("press")},
    closeLegend:{visible:true,interactiveLegend:true},close:{available:true,pressed:false,hovered:false,
    closeRequested:()=>events.push("close")},legendPointer:{pressed:false,containsMouse:false}};
const query=body=>vm.runInNewContext(body,state);
assert.equal(query(expression("interactiveLegend")),true);
assert.equal(query(expression("enabled")),true);
state.close.available=false;assert.equal(query(expression("enabled")),false);
state.close.available=true;
state.root.headerPlasticMaterial.closeTopPowerInk=false;
assert.equal(query(expression("interactiveLegend")),false);
state.root.headerPlasticMaterial.closeTopPowerInk=true;
state.legendPointer.pressed=true;
assert.equal(query(expression("powerPressed")),true);
state.legendPointer.pressed=false;state.legendPointer.containsMouse=true;
assert.equal(query(expression("powerHovered")),true);
query(expression("onPressed"));
assert.deepEqual(events,["press"]);
query(expression("onClicked"));
assert.deepEqual(events,["press","close"]);
assert.match(legend,/acceptedButtons: Qt.LeftButton/);
assert.match(chrome,/onCloseRequested: root.closeRequested\(\)/);
assert.match(deck,/readonly property bool pressed: tab.actionPressed/);
console.log("PASS Hi-Fi engraved X uses the existing close signal and shared hover/press feedback.");
