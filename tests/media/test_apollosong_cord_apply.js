const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const test = require("node:test");
const assert = require("node:assert/strict");
const c = {};
vm.runInNewContext(fs.readFileSync(path.join(__dirname,"../../widgets/ApolloSongCordInventory.js"),"utf8")
    .replace(/^\.pragma library\n/,""),c);
const screen = {name:"HDMI-A-1",width:1200,height:800};
const p = (head,x) => ({head,x,y:120,angle:90,status:"ready"});
const record = (id, kind, x, origin="spawned") => ({
    id, origin, kind, mode:kind==="analog-mode"?"mono":null, output:"output:HDMI-A-1",
    ends:[p(id+":a",x),p(id+":b",x+70)]
});
function member(rec) {
    return {cordId:rec.id, sourceScreen:screen, layoutCatalogued:true, layoutCanRestore:rec.origin==="spawned",
        rec, commits:0, rollbacks:0, moving:false, layoutRecord() { return this.rec; },
        layoutMotionActive() { return this.moving; }, layoutSockets() { return []; },
        makeVisualRestore(mode, ends) {
            const before=this.rec;
            return {commit:()=> {
                this.commits++;
                this.rec={...before,mode,ends:ends.map(e=>e.target)};
                return !this.fail;
            },rollback:()=>{ this.rollbacks++; this.rec=before; }};
        }};
}
const preview = (...cords) => ({visualOnly:true,cords});
test("checks every owner first; mixed visual apply leaves protected stock exact", () => {
    const a=member(record("apollosong-gear-6","analog-mode",100));
    const b=member(record("apollosong-gear-7","usb-c",200));
    const stock=member(record("stock-library-deck-out","analog",420,"stock"));
    [a,b,stock].forEach(c.register);
    try {
        const desired = preview(record(a.cordId,"analog-mode",115),record(b.cordId,"usb-c",230),stock.rec);
        b.moving=true;
        assert.throws(()=>c.prepareApply(desired,[screen]),/active cable drag/);
        b.moving=false;
        const altered = {...stock.rec,ends:[p(stock.rec.ends[0].head,600),stock.rec.ends[1]]};
        assert.throws(()=>c.prepareApply(preview(...desired.cords.slice(0,2),altered),[screen]),/protected/);
        assert.throws(()=>c.prepareApply(preview(stock.rec),[screen]),/adds or removes/);
        assert.equal(a.commits+b.commits+stock.commits,0);
        assert.equal(c.commitApply(c.prepareApply(desired,[screen])),2);
        assert.equal(a.rec.ends[0].x,115);
        assert.equal(b.rec.ends[0].x,230);
        assert.equal(stock.commits,0);
        assert.equal(c.commitApply(c.prepareApply(desired,[screen])),0);
    } finally { [a,b,stock].forEach(c.unregister); }
});
test("rollback restores previous poses even when second operation mutates then fails", () => {
    const a=member(record("apollosong-gear-8","analog",100));
    const b=member(record("apollosong-gear-9","usb-c",200));
    [a,b].forEach(c.register);
    try {
        b.fail=true;
        const plan=c.prepareApply(preview(record(a.cordId,"analog",170),record(b.cordId,"usb-c",290)),[screen]);
        assert.throws(()=>c.commitApply(plan),/no layout was applied/);
        assert.equal(a.rec.ends[0].x,100);
        assert.equal(b.rec.ends[0].x,200);
        assert.equal(a.rollbacks+b.rollbacks,2);
    } finally { [a,b].forEach(c.unregister); }
});

test("Factory and named rosters may add or remove only exact unconnected spawned heads", () => {
    const stock=member(record("stock-library-deck-out","analog",420,"stock"));
    const loose=member(record("apollosong-gear-12","analog-mode",170));
    const absent=record("apollosong-gear-13","usb-c",310);
    [stock,loose].forEach(c.register);
    try {
        const factory=c.planRoster(preview(stock.rec),[screen]);
        assert.deepEqual([...factory.remove],[loose.cordId]);
        assert.equal(factory.add.length,0);
        const named=c.planRoster(preview(stock.rec,absent),[screen]);
        assert.deepEqual([...named.remove],[loose.cordId]);
        assert.equal(named.add[0].id,absent.id);
        const wired={...absent,ends:[{head:absent.ends[0].head,socket:"input",status:"ready"},absent.ends[1]]};
        assert.throws(()=>c.planRoster(preview(stock.rec,wired),[screen]),/separately/);
        const append=c.planRoster(preview(stock.rec,loose.rec,wired),[screen]);
        assert.equal(append.attached,true);
        assert.equal(append.add[0].id,wired.id);
        const hidden={...wired,ends:[{...wired.ends[0],status:"covered-socket"},wired.ends[1]]};
        assert.throws(()=>c.planRoster(preview(stock.rec,loose.rec,hidden),[screen]),/unavailable/);
        loose.rec={...loose.rec,ends:[{head:loose.rec.ends[0].head,socket:"input",status:"ready"},loose.rec.ends[1]]};
        assert.throws(()=>c.planRoster(preview(stock.rec),[screen]),/Unplug the extra/);
        assert.equal(stock.commits+loose.commits,0);
    } finally { [stock,loose].forEach(c.unregister); }
});
