const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const policy=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"widgets/CreationStationTextureRecipe.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),policy);
const copy=x=>JSON.parse(JSON.stringify(x));
test("exact legacy grain snapshot becomes same versioned grain layer",()=>{
    const old={density:75,strength:110,mottle:40};
    const current=copy(policy.normalize(old));
    assert.deepEqual(current,{version:1,layers:[{id:"layer-1",pattern:"grain",density:75,strength:110,mottle:40,angle:0,opacity:1000}]});
    assert.deepEqual(copy(policy.normalize(current)),current);
});
test("typed bounded layers accept six patterns and exact independent copies",()=>{
    assert.deepEqual(copy(policy.patterns),["grain","fibers","waves","cells","speckles","scratches"]);
    const source={version:1,layers:[{id:"layer-2",pattern:"fibers",density:1000,strength:0,mottle:600,angle:359,opacity:0},
        {id:"layer-3",pattern:"cells",density:500,strength:900,mottle:0,angle:0,opacity:1000}]};
    const normalized=policy.normalize(source);
    assert.deepEqual(copy(normalized),source);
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
