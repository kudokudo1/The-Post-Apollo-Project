'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const code=fs.readFileSync(path.join(__dirname,'../../services/system/MeasurementContract.js'),'utf8');
const m=new Function(code+'return {version,metrics,qualities,freshnessStates,corePercent,hostPercent,bytesFromKiB,displayFraction,resolveDisplayCeiling};')();
test('catalog declares unit, scope, source and meaning for every metric',()=>{
  assert.equal(m.version,1); assert.ok(Object.keys(m.metrics).length>=25);
  for(const [id,metric] of Object.entries(m.metrics))
    for(const key of ['unit','scope','source','meaning']) assert.ok(metric[key],id+' '+key);
});
test('multicore usage remains uncapped; normalization is separate',()=>{
  assert.equal(m.corePercent(240,100,1000),240);
  assert.equal(m.hostPercent(240,8),30);
  assert.equal(m.corePercent(0,100,1000),0);
  for(const invalid of [null,NaN,Infinity,-1]) assert.equal(m.corePercent(invalid,100,1000),null);
  assert.equal(m.corePercent(240,100,0),null);
  assert.equal(m.hostPercent(240,0),null);
});
test('canonical bytes and display ceiling never change observation',()=>{
  assert.equal(m.bytesFromKiB(1024),1048576);
  assert.equal(m.bytesFromKiB(null),null);
  assert.deepEqual(m.displayFraction(240,100),{fraction:1,overflow:true,value:240});
  assert.deepEqual(m.displayFraction(240,400),{fraction:0.6,overflow:false,value:240});
  assert.equal(m.displayFraction(null,100),null);
});

test('display ceiling supports fixed and stable nice automatic ranges without clamping data',()=>{
  const values=[25,85,240,NaN,null,-1,310];
  assert.equal(m.resolveDisplayCeiling(values,100),100);
  assert.equal(m.resolveDisplayCeiling(values,400),400);
  assert.equal(m.resolveDisplayCeiling(values,'auto'),500);
  assert.equal(m.resolveDisplayCeiling([
    {value:25,startUs:10,endUs:20},{value:240,startUs:45,endUs:55},
    {value:310,startUs:70,endUs:80,quality:'derived'}
  ],'auto'),500);
  assert.equal(m.resolveDisplayCeiling([0,0], 'auto', 10),10);
  assert.equal(m.resolveDisplayCeiling([1.1,1.8], 'auto'),2);
  assert.equal(m.resolveDisplayCeiling([2.1,4.9], 'auto'),5);
  assert.equal(m.resolveDisplayCeiling([5.1,9.9], 'auto'),10);
  assert.equal(m.resolveDisplayCeiling([null,NaN,-1], 'auto'),null);
  assert.equal(m.resolveDisplayCeiling(values,0),null);
  assert.deepEqual(m.displayFraction(310,m.resolveDisplayCeiling(values,100)),
    {fraction:1,overflow:true,value:310});
});
