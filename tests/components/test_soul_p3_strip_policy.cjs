const assert=require("node:assert/strict"),p=require("../../widgets/SoulPaneThreeControlStrip.js")
for(let w=18;w<=500;w++){
 const r=p.plan(w);
 assert(r.cell>=10&&r.cell<=18&&r.height>=24&&r.height<=44);
 assert(r.shapeWidth<=w+.1);
 if(r.inline){assert(r.height===24&&w-r.shapeWidth-2>=48&&r.cell>=14)}
 else assert(r.shapeWidth===w&&r.height===r.rowHeight+26)
 for(const n of [1,3,4])assert(Number.isFinite(p.footerHeight(w,170,n))&&p.footerHeight(w,170,n)>0);
}
assert.equal(p.plan(240).inline,true);assert.equal(p.plan(100).inline,false)
console.log("SOUL_P3_COMBINED_STRIP_POLICY_PASS 483 exact widths, bounded one/two row geometry, RGB/CMYK/Gray footer")
