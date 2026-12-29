const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../.."),field=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"widgets/CreationStationCausticField.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),field);
const layer={density:670,scale:100,mottle:720,bend:700,seed:53,angle:20};
const copy=x=>JSON.parse(JSON.stringify(x));
test("irregular shared optical network is deterministic, curved and bounded",()=>{
    const a=copy(field.makeField(320,220,layer,null));
    assert.ok(a.length>30&&a.length<500);
    assert.deepEqual(a,copy(field.makeField(320,220,layer,null)));
    assert.notDeepEqual(a,copy(field.makeField(320,220,{...layer,angle:90},null)));
    assert.ok(a.every(e=>e.glint>=.56&&e.glint<=1&&e.points.length>=5&&e.points.every(p=>p.every(Number.isFinite))));
    const endpoints=a.map(e=>[e.points[0].map(Math.round).join(","),e.points.at(-1).map(Math.round).join(",")].sort().join("|"));
    assert.ok(new Set(endpoints).size>=endpoints.length*.98);
    assert.ok(a.some(e=>{const p=e.points[0],q=e.points.at(-1),r=e.points[Math.floor(e.points.length/2)];
        return Math.abs((q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0]))>4;}));
    assert.deepEqual(copy(field.makeField(320,220,{...layer,density:0},null)),[]);
});
test("motion changes actual curved edges without changing static recipe",()=>{
    const a={phase:.1,amplitude:80,flow:65,speed:100};
    const b=copy(field.makeField(320,220,layer,a));
    assert.notDeepEqual(b,copy(field.makeField(320,220,layer,{...a,phase:.5})));
    assert.notDeepEqual(b,copy(field.makeField(320,220,layer,{...a,amplitude:25})));
    assert.notDeepEqual(b,copy(field.makeField(320,220,layer,{...a,flow:0})));
    assert.deepEqual(copy(field.makeField(320,220,layer,{...a,amplitude:0})),copy(field.makeField(320,220,layer,null)));
});
