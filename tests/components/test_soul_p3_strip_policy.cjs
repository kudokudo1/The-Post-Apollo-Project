const assert=require("node:assert/strict"),p=require("../../widgets/SoulPaneThreeControlStrip.js")
for(let w=18;w<=500;w++){
 const r=p.plan(w);
 assert(r.cell>=10&&r.height===24&&r.rowHeight===24);
 assert(r.shapeWidth===w);
 if(w>=46)assert(Math.abs(4*r.cell+6-w)<.1);
 else assert(4*r.cell+6>=w);
 for(const n of [1,3,4])assert(Number.isFinite(p.footerHeight(w,170,n))&&p.footerHeight(w,170,n)>0);
}
assert.equal(p.plan(240).cell,58.5);assert.equal(p.plan(100).cell,23.5);
console.log("SOUL_P3_COMBINED_STRIP_POLICY_PASS 483 widths, one fixed mode-specific band, full-width shape cells / Hue")
