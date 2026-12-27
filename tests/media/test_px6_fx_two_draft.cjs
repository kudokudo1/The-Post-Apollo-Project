const vm=require("node:vm"),fs=require("node:fs"),assert=require("node:assert/strict");
const path=require("node:path"),root=path.resolve(__dirname,"../..");
const js=fs.readFileSync(path.join(root,"widgets/MediaDeckPx6FxTwoDraft.js"),"utf8").replace(/^\.pragma library\s*/,"");
const c=vm.createContext({});vm.runInContext(js+"\nthis.api={read,edit,next,describe,resetFreeze};",c);
const a=c.api;
let state={};
assert.equal(a.describe(state,"filter","cutoff").cutoff,50);
assert.equal(a.describe(state,"filter","cutoff").resonance,0);
state=a.edit(state,"filter","cutoff",1000);assert.equal(a.read(state,"cutoff"),99);
state=a.edit(state,"filter","resonance",3);assert.equal(a.read(state,"resonance"),3);
assert.equal(a.read(state,"cutoff"),99);
state=a.edit(state,"filter","resonance",-1000);assert.equal(a.read(state,"resonance"),0);
for(const [mode,labels] of [["crusher",["SHAPE","BEND","CHIP","BIT"]],["distortion",["PUSH","DRIVE","BLOW","DESTROY"]]]){
  for(const label of labels){assert.equal(a.describe(state,mode,"").preset,label);state=a.edit(state,mode,"",1);}
}
state=a.edit(state,"tremolo","",10000);assert.equal(a.read(state,"tremolo"),99);
assert.equal(a.read(a.edit(state,"tremolo","",-10000),"tremolo"),0);
for(const [from,to] of [["filter","crusher"],["crusher","distortion"],["distortion","tremolo"],["tremolo","freeze"],["freeze","filter"]])assert.equal(a.next(from),to);
assert.strictEqual(a.edit(state,"compressor","",10),state);
assert.equal(a.read(state,"freeze"),0);
state=a.edit(state,"freeze","",-1000);assert.equal(a.read(state,"freeze"),-50);
state=a.edit(state,"freeze","",1000);assert.equal(a.read(state,"freeze"),50);
state=a.resetFreeze(state);assert.equal(a.read(state,"freeze"),0);
assert.equal(a.read(state,"cutoff"),99);
console.log("PX6 FX II draft bounds, five modes, separate CUT/RES, preset cycles, freeze reset PASS");
