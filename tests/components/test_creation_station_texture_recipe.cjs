const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const policy=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"widgets/CreationStationTextureRecipe.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),policy);
const copy=x=>JSON.parse(JSON.stringify(x));
test("exact legacy grain snapshot becomes same versioned grain layer",()=>{
    const old={density:75,strength:110,mottle:40};
    const current=copy(policy.normalize(old));
    assert.deepEqual(current,{version:2,layers:[{id:"layer-1",pattern:"grain",density:75,strength:110,mottle:40,angle:0,opacity:1000,scale:100,bend:0,seed:0,tintHue:0,tintStrength:0}]});
    assert.deepEqual(copy(policy.normalize(current)),current);
});
test("typed bounded layers accept source and generator patterns and exact independent copies",()=>{
    assert.deepEqual(copy(policy.patterns),["grain","fibers","waves","cells","speckles","scratches","drips","wood","rubber","aluminum","leather","paper","plastic-purple","plastic-black","caustics","paint","leopard","zebra","tiger","cow","copper"]);
    const source={version:1,layers:[{id:"layer-2",pattern:"fibers",density:1000,strength:0,mottle:600,angle:359,opacity:0},
        {id:"layer-3",pattern:"cells",density:500,strength:900,mottle:0,angle:0,opacity:1000}]};
    const normalized=policy.normalize(source);
    assert.deepEqual(copy(normalized),{version:2,layers:source.layers.map(l=>({...l,scale:100,bend:0,seed:0,tintHue:0,tintStrength:0}))});
    normalized.layers[0].density=0;
    assert.equal(source.layers[0].density,1000);
    assert.equal(policy.directional("fibers"),true);
    assert.equal(policy.directional("grain"),false);
});
test("reject unknown optical claims, malformed inputs, out of range or duplicate layers",()=>{
    const layer={id:"layer-1",pattern:"waves",density:500,strength:500,mottle:500,angle:0,opacity:1000};
    for(const invalid of [null,{density:1,strength:2,mottle:3,extra:true},{version:2,layers:[layer]},
      {version:1,layers:[]},{version:1,layers:[layer,layer]},{version:1,layers:Array.from({length:5},(_,i)=>({...layer,id:"layer-"+(i+1)}))},
      {version:1,layers:[{...layer,pattern:"real-gloss"}]},{version:1,layers:[{...layer,angle:360}]},
      {version:1,layers:[{...layer,opacity:1001}]},{version:1,layers:[{...layer,mottle:NaN}]},
      {version:1,layers:[{...layer,density:"10"}]},{version:1,layers:[{...layer,id:"../bad"}]}])
        assert.equal(policy.normalize(invalid),null);
});

test("real presets produce independent bounded version 2 starting recipes",()=>{
    const original=policy.layer("layer-1","grain",75,110,40,0,1000);
    const ids=copy(policy.presets).map(p=>p.id);
    assert.deepEqual(ids,["plastic","fur","sand","metal","water","shallow-water","paint","leopard","zebra","tiger","cow","honeycomb","viscous-drip","wood","rubber","aluminum","leather","paper","apollo-purple-plastic","post-apollo-black-plastic","copper"]);
    const docs=ids.map(id=>copy(policy.preset(id,original)));
    assert.equal(new Set(docs.map(d=>JSON.stringify(d))).size,21);
    for(const d of docs)assert.deepEqual(copy(policy.normalize(d)),d);
    assert.deepEqual(docs[0],copy(policy.normalize({density:75,strength:110,mottle:40})));
    const altered={...docs[1].layers[0],scale:301};
    assert.equal(policy.normalize({version:2,layers:[altered]}),null);
    assert.equal(policy.preset("glass",original),null);
    assert.deepEqual(copy(policy.paintSheens).map(s=>s.label),["Flat","Matte","Eggshell","Satin","Semi-Gloss","Gloss"]);
    assert.ok(copy(policy.presets).every(p=>p.source&&["source","generator"].includes(p.kind)));
    assert.equal(copy(policy.presets).find(p=>p.id==="aluminum").kind,"source");
    assert.equal(copy(policy.presets).find(p=>p.id==="viscous-drip").kind,"generator");
    const edited=policy.preset("wood",original);edited.layers[0].density=0;
    assert.notEqual(policy.preset("wood",original).layers[0].density,0);
    assert.equal(policy.normalize({version:1,layers:[{id:"layer-1",pattern:"drips",density:100,strength:100,mottle:100,angle:0,opacity:1000}]}),null);
});

test("copper retains independent oxidation and procedural pixel style only on its typed layer",()=>{
    const c=policy.preset("copper",policy.layer("layer-1","grain",75,110,40,0,1000));
    c.layers[0].oxidation=537;c.layers[0].pixelArt=true;
    assert.deepEqual(copy(policy.normalize(c)),copy(c));
    for(const change of [{oxidation:1001},{pixelArt:1},{pattern:"wood"}])
        assert.equal(policy.normalize({version:2,layers:[{...c.layers[0],...change}]}),null);
    const {oxidation,...missing}=c.layers[0];
    assert.equal(policy.normalize({version:2,layers:[missing]}),null);
});
