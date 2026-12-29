const {test}=require("node:test"), assert=require("node:assert/strict");
const vm=require("node:vm"),fs=require("node:fs"),crypto=require("node:crypto"),path=require("node:path");
const root=path.resolve(__dirname,"../..");
const c={};vm.createContext(c);
vm.runInContext(fs.readFileSync(path.join(root,"services/hologram/WidgetLookPolicy.js"),"utf8").replace(/^\.pragma library\s*/,""),c);
const clone=x=>JSON.parse(JSON.stringify(x));
const canonical=x=>Array.isArray(x)?x.map(canonical):(x && typeof x==="object")?Object.fromEntries(Object.keys(x).sort().map(k=>[k,canonical(x[k])])):x;
test("built-in shared look points to exact same Hologram color seed",()=>{
    const doc=JSON.parse(fs.readFileSync(path.join(root,"services/hologram/OriginalPalette.json"),"utf8"));
    const o=c.original();const ref=o.sections.color;
    assert.deepEqual(clone(o),JSON.parse(fs.readFileSync(path.join(root,'services/hologram/OriginalWidgetLook.json'),'utf8')));
    assert.equal(ref.sha256,crypto.createHash("sha256").update(JSON.stringify(canonical(doc))).digest("hex"));
    assert.deepEqual(clone([ref.domain,ref.id,ref.version,ref.revision]),["colors",doc.id,doc.version,doc.revision]);
    assert.equal(c.exactOriginal(o),true);
    assert.equal(c.samePalette(doc),true);
    assert.equal(c.samePalette({...doc,palette:{...doc.palette,black:'#000000'}}),false);
    assert.equal(o.sections.textures.applied,false);
    assert.equal(o.coverage.canvas.positive,"NOT YET SUPPORTED");
    assert.equal(o.coverage.magick.fx.open.glow,"NOT YET SUPPORTED");
    o.sections.canvas.radius=99;
    assert.equal(c.exactOriginal(o),false);
    assert.equal(c.original().sections.canvas.radius,0);
});
test("derived color document is unsaved, not original digest or an admitted appearance",()=>{
    const o=c.original(),doc=JSON.parse(fs.readFileSync(path.join(root,"services/hologram/OriginalPalette.json"),"utf8"));
    doc.id="creation-station-draft";doc.palette.black="#141414";
    const d=c.derive(o,doc,{cornerRadius:12,chamferCut:0,logicalWidth:320,logicalHeight:180,appliedTexture:null},
        {size:18,bold:false,italic:true,colorRole:"cyan",glow:80,glowColorRole:"default"},o.sections.fonts.family);
    assert.equal(d.sections.color.kind,"unsaved-color-draft");
    assert.equal(d.sections.color.document.palette.black,"#141414");
    assert.equal(d.sections.canvas.radius,12);
    assert.equal(d.parent.color.sha256,o.sections.color.sha256);
    assert.equal(c.original().sections.canvas.radius,0);
    doc.palette.black="#000000";assert.equal(d.sections.color.document.palette.black,"#141414");
});
