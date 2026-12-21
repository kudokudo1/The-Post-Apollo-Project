// Read-only endpoint sharing: CPU++ can describe both roles, while a route
// picker only displays exact, still-present playback outputs it may use.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const source = path.resolve(__dirname, "../../services/media/AudioEndpointInventory.js");
const inventory = vm.createContext({});
vm.runInContext(fs.readFileSync(source, "utf8"), inventory);
const json = value => JSON.parse(JSON.stringify(value));

const sink = {type:5, isStream:false, ready:true, nickname:"CPU++ Speakers", properties:{"object.serial":900}};
const other = {...sink, nickname:"", description:"CPU++ Headphones", properties:{"object.serial":"901"}};
const mic = {...sink, type:6};
const stream = {...sink, isStream:true};
const pending = {...sink, ready:false};
const graph = {ready:true,nodes:{values:[sink,other,mic,stream,pending]}};

assert.deepEqual(json(inventory.endpoints(graph,5,6)).map(n=>n.type),[5,5,6,5]);
assert.deepEqual(json(inventory.endpoints(graph,5)).map(n=>n.type),[5,5,5]);
assert.deepEqual(json(inventory.endpoints({ready:false},5)),[]);
assert.equal(inventory.label({name:"Same name as Sound panel"}),"Same name as Sound panel");
const admitted = [{serial:"900",name:"Not the display name"},{serial:"901"},{serial:"902"}];
assert.deepEqual(json(inventory.admittedOutputs([sink,other,pending],admitted)),[
    {serial:"900",name:"CPU++ Speakers"},{serial:"901",name:"CPU++ Headphones"}]);
assert.deepEqual(json(inventory.admittedOutputs([sink,{...sink}],admitted)),[]);
assert.deepEqual(json(inventory.admittedOutputs([sink],[...admitted,admitted[0]])),[]);
assert.deepEqual(json(inventory.admittedOutputs([other],admitted)).map(x=>x.serial),["901"]);
assert.deepEqual(json(inventory.admittedOutputs([pending],admitted)),[]);
assert.equal(inventory.exactSerial("18446744073709551616"),"");
console.log("AUDIO_ENDPOINT_INVENTORY_CONTRACT_PASS");
