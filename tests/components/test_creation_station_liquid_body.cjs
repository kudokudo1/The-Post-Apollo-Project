const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../.."),R=vm.createContext({});
const source=(file)=>fs.readFileSync(path.join(root,"widgets",file),"utf8").replace(/^\s*\.pragma library\s*/,"").replace(/^\s*\.import[^\n]*\n/m,"");
vm.runInContext(source("CreationStationMaterialRelief.js"),R);
const body=vm.createContext({R});vm.runInContext(source("CreationStationLiquidBody.js"),body);
const layer={pattern:"waves",density:760,strength:850,mottle:580,angle:15,opacity:1000,scale:110,bend:660,seed:9,tintHue:194,tintStrength:730};
const copy=x=>JSON.parse(JSON.stringify(x));
test("real closed deforming liquid mesh, separate droplets and stable geometry bounds",()=>{
    const motion={...R.waterDefaults,phase:.1};
    const a=body.build(layer,R.defaults,motion),b=body.build(layer,R.defaults,{...motion,phase:.5});
    assert.equal(a.liquidBody,true);assert.equal(a.meshes.length,7);assert.equal(a.droplets.length,6);
    assert.ok(a.elements.length>800&&a.elements.length<3000);
    for(const m of a.meshes)for(const row of m.rows){
        const p=row[0],q=row.at(-1);assert.ok(Math.hypot(p.x-q.x,p.y-q.y,p.z-q.z)<1e-8);
    }
    assert.ok(a.meshes[0].rows.flat().some(p=>p.z>.8)&&a.meshes[0].rows.flat().some(p=>p.z<-.8));
    assert.ok(a.droplets.every(d=>Math.hypot(d.center.x,d.center.y,d.center.z)>1.0&&d.radius>0));
    assert.deepEqual(copy(a.bounds),copy(b.bounds));
    assert.notDeepEqual(copy(a.meshes),copy(b.meshes));
    assert.notDeepEqual(copy(a.droplets),copy(b.droplets));
    assert.ok(a.elements.every(e=>e.vertices.every(p=>Number.isFinite(p.z))&&e.smoothNormals.every(n=>Math.abs(Math.hypot(n.x,n.y,n.z)-1)<1e-7)));
    assert.equal(body.build({...layer,pattern:"caustics"},R.defaults,motion),null);
});
test("signed body deformation, light and phase act on different actual properties",()=>{
    const m={...R.waterDefaults,phase:.4};
    const neutral=body.build(layer,{...R.defaults,height:0},m);
    const positive=body.build(layer,{...R.defaults,height:85},m),negative=body.build(layer,{...R.defaults,height:-85},m);
    const radius=p=>Math.hypot(p.x,p.y,p.z);
    assert.ok(neutral.meshes[0].rows.flat().every(p=>Math.abs(radius(p)-.88)<1e-8));
    assert.notDeepEqual(copy(positive.meshes[0]),copy(negative.meshes[0]));
    const relit=body.build(layer,{...R.defaults,height:85,lightAngle:170},m);
    assert.deepEqual(copy(positive.meshes),copy(relit.meshes));
    assert.notDeepEqual(copy(positive.elements.map(e=>e.color)),copy(relit.elements.map(e=>e.color)));
    assert.equal(body.build(layer,R.defaults,{...m,amplitude:101}),null);
});
