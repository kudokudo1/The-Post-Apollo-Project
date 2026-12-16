'use strict';
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const vm = require('node:vm');

const source = readFileSync(join(__dirname, '../../widgets/cpuplus/CpuPlusSwayOutputEditor.qml'), 'utf8');
const functions = source.slice(source.indexOf('    function keyFor'), source.indexOf('    function initializeDraft'));
const binding = (name, scope) => {
    const expression = source.match(new RegExp('^    readonly property \\w+ ' + name + ': ([\\s\\S]*?)(?=\\n    (?:readonly property|function))', 'm'))[1];
    return vm.runInNewContext(expression.trim(), scope);
};
const ctx = vm.createContext({});
vm.runInContext(functions, ctx);
const mode = (width, height, refresh = 60000) => ({width, height, refresh});
const left = {name:'DP-1', rect:{x:-1920,y:0,width:1920,height:1080}, scale:1, currentMode:mode(1920,1080)};
const right = {name:'DP-2', rect:{x:0,y:0,width:1920,height:1080}, scale:1, currentMode:mode(1920,1080)};
const far = {name:'DP-3', rect:{x:4000,y:0,width:1920,height:1080}, scale:1, currentMode:mode(1920,1080)};
const outputs = [left,right,far];
const plan = (pick) => ctx.buildProposal(outputs, left.name, pick);
assert.deepEqual(Array.from(plan(mode(1280,720)).gaps), ['DP-2']);
assert.equal(plan(mode(1280,720)).tiles[0].rect.x, -1920);
assert.deepEqual(Array.from(plan(mode(1920,1080,59940)).gaps), []);
assert.deepEqual(Array.from(ctx.buildProposal([right],left.name,mode(1280,720)).tiles), []);
assert.equal(ctx.proposedRect({...right,scale:1.5},mode(1920,1080)).width,1280);

const controller = {busy:false, previewActive:false, previewAvailable:false, previewMode(){}, keep(){}};
const scope = {outputs, controller, outputName: left.name, draftOutputName: left.name,
    selectedOutput:left, selectedMode:mode(1280,720), keyFor:ctx.keyFor, editing:true};
assert.equal(binding('canPreview', scope), false, 'read-only backend');
controller.previewAvailable = true;
assert.equal(binding('canPreview', scope), true, 'available and advertised changed mode');
assert.equal(binding('canPreview', {...scope,selectedMode:left.currentMode}), false, 'unchanged mode');
assert.equal(binding('canPreview', {...scope,selectedMode:null}), false, 'removed mode');
assert.equal(binding('canPreview', {...scope,selectedOutput:null}), false, 'disconnected output');
controller.previewActive = true;
assert.equal(binding('editing', scope), false, 'no new preview while pending');
const guard = {...scope, transactionOutput:left.name, canFinish:true, remainingSeconds:14};
assert.equal(binding('canKeep', guard), true);
assert.equal(binding('canKeep', {...guard, remainingSeconds:0}), false, 'no late Keep');
assert.equal(binding('canKeep', {...guard, outputs:[right]}), false, 'no Keep of missing output');
assert.equal(binding('canKeep', {...guard, canFinish:false}), false, 'no fake Keep');
console.log('SCREENS_MODE_UI_PASS');
