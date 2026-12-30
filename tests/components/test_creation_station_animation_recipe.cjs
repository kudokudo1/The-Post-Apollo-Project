const fs=require("fs"),path=require("path"),vm=require("vm"),test=require("node:test"),assert=require("node:assert/strict");
const q={};vm.createContext(q);
vm.runInContext(fs.readFileSync(path.resolve(__dirname,"../../widgets/CreationStationAnimationRecipe.js"),"utf8").replace(/^\.pragma library\s*/,""),q);
const plain=v=>JSON.parse(JSON.stringify(v));
test("actual bounded interpolation per destination easing and independent tracks",()=>{
    const v=q.initial();assert.ok(q.valid(v));
    assert.equal(q.sample(v,0).opacity,0);assert.equal(q.sample(v,1000).opacity,1000);
    assert.equal(q.sample(v,500).opacity,875);assert.equal(q.sample(v,500).scale,975);
    let n=q.change(v,"rotation","add",500);n=q.change(n,"rotation","value",500,180);
    assert.equal(q.sample(n,250).rotation,90);assert.equal(q.sample(n,500).rotation,180);
    n=q.change(n,"rotation","easing",500,"hold");
    assert.equal(q.sample(n,499).rotation,0);assert.equal(q.sample(n,500).rotation,180);
    assert.deepEqual(plain(n.tracks.opacity),plain(v.tracks.opacity));
    assert.equal(q.sample(v,500).rotation,0);
});
test("keyframe order, move, remove, duration and refusal are exact",()=>{
    let d=q.initial();d=q.change(d,"x","add",700);d=q.change(d,"x","value",700,900);
    d=q.change(d,"x","time",700,250);assert.deepEqual(plain(d.tracks.x.map(k=>k.time)),[0,250,1000]);
    assert.equal(q.change(d,"x","time",250,1000),null);
    assert.equal(q.change(d,"x","remove",0),null);
    assert.equal(q.change(d,"x","add",250),null);
    assert.equal(q.change(d,"x","value",250,1001),null);
    assert.equal(q.change(d,"x","easing",0,"hold"),null);
    d=q.change(d,"x","remove",250);assert.equal(d.tracks.x.length,2);
    assert.equal(q.duration(d,99),null);assert.equal(q.duration(d,5001),null);
    assert.equal(q.duration(d,2300).durationMs,2300);
    for(let t=10;t<=100;t+=10)d=q.change(d,"x","add",t);
    assert.equal(d.tracks.x.length,12);assert.equal(q.change(d,"x","add",110),null);
});
test("strict data-only recipe validation, no executable or unknown keys",()=>{
    const d=q.initial();assert.equal(q.valid({...d,path:"script.qml"}),false);
    const n=plain(d);n.tracks.opacity[0]=null;assert.equal(q.valid(n),false);
    const a=plain(d);a.tracks.x[1].easing="exec";assert.equal(q.valid(a),false);
    const b=plain(d);b.tracks.y[1].time=0;assert.equal(q.valid(b),false);
    assert.equal(q.sample(d,NaN),null);
});

test("factory geometry exact local transform and honest unsupported source",()=>{
 for(const id of ["sway-default","sway-inherit","sway-crt"]){
  for(const event of ["open","close","move","resize"]){
   const f=q.factory(id,event);
   if(id==="sway-crt"&&["open","close"].includes(event)){assert.equal(f,null);continue;}
   assert.ok(q.originValid(f.origin)&&q.valid(f.recipe));assert.equal(f.recipe.durationMs,250);
   const m=q.sample(f.recipe,500);
   if(event==="open"){assert.equal(m.scale,975);assert.equal(m.opacity,875);}
   if(event==="close"){assert.equal(m.scale,825);assert.equal(m.opacity,125);}
   if(event==="move")assert.equal(m.x,750);
   if(event==="resize"){assert.equal(m.scale,975);assert.equal(m.opacity,1000);}
  }
 }
 assert.equal(q.factory("weather-motion","open"),null);assert.equal(q.sourceInfo("weather-motion","open").scrubbable,false);
});
