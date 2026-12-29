const vm=require("node:vm"),fs=require("node:fs"),assert=require("node:assert/strict");
const path=require("node:path"),root=path.resolve(__dirname,"../..");
const js=fs.readFileSync(path.join(root,"widgets/MediaDeckPx6TrackDraft.js"),"utf8").replace(/^\.pragma library\s*/,"");
const c=vm.createContext({});vm.runInContext(js+"\nthis.api={pages,channels,romano,read,edit,describe,nextPage};",c);
const a=c.api;
let draft={};
for(const [index,ch] of a.channels.entries()){
  for(const page of a.pages.filter(x=>x!=="eq")){
    const d=a.describe(draft,ch,page);
    assert.equal(d.track,a.romano[index]);
    assert.equal(d.value,page==="pan"?50:0);
  }
}
assert.equal(a.nextPage("filter"),"eq");assert.equal(a.nextPage("pan"),"filter");
assert.strictEqual(a.edit(draft,"bogus","gain",1),draft);
assert.strictEqual(a.edit(draft,"recorder","eq",1),draft);
assert.strictEqual(a.edit(draft,"recorder","gain",1.5),draft);
draft=a.edit(draft,"recorder","filter",1);assert.equal(a.describe(draft,"recorder","filter").pretty,"20 Hz");
draft=a.edit(draft,"radio","filter",-1);assert.equal(a.describe(draft,"radio","filter").pretty,"20000 Hz");
draft=a.edit(draft,"recorder","compressor",1000);assert.equal(a.read(draft,"recorder","compressor"),100);
draft=a.edit(draft,"recorder","gain",1000);assert.equal(a.read(draft,"recorder","gain"),18);
draft=a.edit(draft,"radio","pan",-1000);assert.equal(a.read(draft,"radio","pan"),0);
assert.equal(a.read(draft,"library","pan"),50);assert.equal(a.read(draft,"radio","gain"),0);
assert.equal(a.read(draft,"recorder","pan"),50);
const menu=fs.readFileSync(path.join(root,"widgets/MediaDeckPx6Menu.qml"),"utf8");
assert.ok(menu.includes('if (trackMode !== "eq")'));
assert.ok(menu.includes("Track.edit(trackPresets,trackChannel,trackMode,turns)"));
const slots=fs.readFileSync(path.join(root,"widgets/MediaDeckPx6Channels.qml"),"utf8");
assert.ok(slots.includes('context==="track") bank.trackInspectRequested(strip.modelData);'));
assert.ok(slots.includes('fxSending ? "send"'));
assert.ok(slots.includes('navigating ? "track"'));
assert.ok(slots.includes('Object.freeze({action:"mute",target:target,muted:strip.muted})'));
assert.ok(slots.includes("else toggleRequested(context.target, context.muted);"));
console.log("PX6 track dry controller: six channels x four draft settings, five-page cycle, bounds/identity/mute separation PASS");
