const test=require('node:test'),assert=require('node:assert/strict');
const p=require('../../widgets/CreationStationTypographyPolicy.js');
const draft={version:1,id:'typography-draft',revision:0,kind:p.kind,
  font:{kind:'installed',family:'GohuFont 11 Nerd Font Mono',pixelSize:23,bold:true,italic:false},
  ink:{plain:'#FC1122',styled:'#FC1122'},halo:{mode:'solid',color:'#1122FF',strengthPercent:147}};
test('exact standalone font and colors remain immutable round-trip',()=>{
  assert.deepEqual(p.normalize(draft),draft);const saved={...draft,id:'named',revision:2};
  assert.deepEqual(p.normalize(saved,true),saved);
  assert.equal(p.fingerprint(draft),p.fingerprint(saved));
});
test('file sources and unsupported values refused',()=>{
  for(const doc of [{...draft,font:{...draft.font,kind:'imported'}},{...draft,font:{...draft.font,pixelSize:49}},
    {...draft,ink:{plain:'#123456',styled:'red'}},{...draft,halo:{...draft.halo,mode:'spectral'}},
    {...draft,extra:true}]) assert.equal(p.normalize(doc),null);
});
