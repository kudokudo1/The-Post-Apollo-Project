const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const read=p=>fs.readFileSync(path.join(__dirname,"../..",p),"utf8");
const policy=vm.createContext({});
vm.runInContext(read("services/hologram/PalettePolicy.js").replace(/^\s*\.pragma library\s*/,""),policy);
const seed=JSON.parse(read("services/hologram/OriginalPalette.json"));
const plain=v=>JSON.parse(JSON.stringify(v));
test("canonical seed exactly matches existing Colors singleton, not a redesign",()=>{
    const colors=Object.fromEntries([...read("components/Colors.qml").matchAll(/readonly property color (\w+): "(#[0-9A-F]{6})"/g)].map(m=>[m[1],m[2]]));
    assert.equal(Object.keys(colors).length,13);
    assert.equal(colors.rose,"#C94375");
    assert.equal(seed.version,2);
    assert.deepEqual(seed.palette,colors);
    assert.deepEqual(plain(policy.normalize(seed)),{ok:true,document:seed});
});
test("one red edit produces independent revision with other values unchanged",()=>{
    const original=JSON.stringify(seed);
    const result=plain(policy.editColor(seed,0,"red","#ff2040"));
    assert.equal(result.ok,true);
    assert.equal(result.changed,true);
    assert.deepEqual(result.document,{...seed,revision:1,palette:{...seed.palette,red:"#FF2040"}});
    assert.equal(JSON.stringify(seed),original);
    assert.equal(policy.editColor(result.document,0,"red","#FF0000").reason,"STALE_REVISION");
    const noop=plain(policy.editColor(result.document,1,"red","#ff2040"));
    assert.equal(noop.changed,false);
    assert.deepEqual(noop.document,result.document);
    assert.deepEqual(plain(policy.normalize(JSON.parse(JSON.stringify(result.document)))).document,result.document);
});
test("reject malformed, unsupported, executable and incomplete palette data",()=>{
    const invalid=[
        null,[],{}, {...seed,version:3}, {...seed,version:"1"},
        {...seed,id:"../outside"}, {...seed,id:"test\n"}, {...seed,id:""},
        {...seed,id:"a".repeat(65)}, {...seed,revision:-1}, {...seed,revision:0.5},
        {...seed,revision:Number.MAX_SAFE_INTEGER+1}, {...seed,revision:"0"},
        {...seed,command:"arbitrary"}, {...seed,palette:null}, {...seed,palette:[]},
        {...seed,palette:{...seed.palette,exec:"something"}},
        {...seed,palette:Object.fromEntries(Object.entries(seed.palette).filter(([k])=>k!=="red"))},
        ...["#123","#12345678","#123456\n","red","url(x)","#ABCDEF;exec",123,null].map(red=>({...seed,palette:{...seed.palette,red}}))
    ];
    for(const doc of invalid) assert.equal(policy.normalize(doc).ok,false);
    for(const [name,value] of [["unknown","#123456"],["__proto__","#123456"],["red","#123456\n"],["red","red"],["red",null]]) {
        assert.equal(policy.editColor(seed,0,name,value).reason,"INVALID_EDIT");
    }
    assert.equal(policy.editColor({...seed,revision:Number.MAX_SAFE_INTEGER},Number.MAX_SAFE_INTEGER,"red","#123456").reason,"REVISION_EXHAUSTED");
});
test("normalized data never aliases input palette; no side-effect path",()=>{
    const a=policy.normalize(seed),b=policy.normalize(seed);
    a.document.palette.red="#000000";
    assert.equal(b.document.palette.red,seed.palette.red);
    assert.equal(seed.palette.red,"#D16041");
    const q=read("services/hologram/PalettePolicy.js");
    assert.doesNotMatch(q,/\b(?:Process|FileView|IpcHandler|eval|require|fetch)\s*\(/);
});

test("Rose extends v2 without modifying or rejecting legacy v1 palettes",()=>{
    const legacy=JSON.parse(read("services/hologram/OriginalPaletteV1.json"));
    assert.equal(legacy.version,1);
    const {rose,...unchanged}=seed.palette;
    assert.deepEqual(legacy.palette,unchanged);
    assert.deepEqual(plain(policy.normalize(legacy)),{ok:true,document:legacy});
    assert.equal(policy.editColor(legacy,0,"rose","#112233").reason,"INVALID_EDIT");
    assert.equal(policy.editColor(legacy,0,"red","#112233").document.version,1);
    assert.equal(policy.normalize({...seed,palette:unchanged}).reason,"INVALID_PALETTE_KEYS");
    assert.equal(policy.normalize({...legacy,palette:seed.palette}).reason,"INVALID_PALETTE_KEYS");
    const edited=plain(policy.editColor(seed,0,"rose","#AABBCC"));
    assert.equal(edited.ok,true);assert.equal(edited.document.palette.rose,"#AABBCC");
    assert.equal(edited.document.palette.magenta,"#C74EC7");
});
