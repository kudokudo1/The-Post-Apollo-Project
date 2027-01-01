const assert=require('node:assert/strict')
const p=require('../../widgets/SoulCanvasNewPreferencePolicy.js')
const validate=guide=>guide.mode==='checker'||(['fixed','live'].includes(guide.mode)&&!guide.observer)
const d=p.defaults()
assert.deepEqual(p.decode(p.encode(d,validate),validate),d)
const rich={...d,width:2480,height:3508,dpi:300,unit:'cm',colorExpression:'CMYK',project:5,paperPreset:1,paperEnabled:true,paperColor:'#ABCDEF',guideOpacity:77,guide:{mode:'fixed',lat:40,lon:-77,utc:'2026-12-30T00:00:00'}}
const result=p.decode(p.encode(rich,validate),validate)
assert.deepEqual(result,{...rich,paperColor:'#abcdef'})
for(const bad of [
 {...rich,width:2481}, {...rich,height:0}, {...rich,dpi:2401}, {...rich,paperColor:'red'},
 {...rich,guideOpacity:101}, {...rich,unit:'mm'}, {...rich,project:7}, {...rich,filename:'Private'},
 {...rich,guide:{...rich.guide,utc:'2026-02-31T00:00:00'}}, {...rich,guide:{...rich.guide,private:'no'}},
 {...rich,guide:{mode:'fixed',observer:'cpu',lat:40,lon:-77,utc:'2026-12-30T00:00:00'}}
])assert.equal(p.normalize(bad,validate),null)
assert.equal(p.decode('{broken',validate),null)
assert.equal(p.decode(' '.repeat(p.MAX_TEXT+1),validate),null)
assert.equal(p.normalize(rich,()=>false),null)
for(const guide of [{mode:'live',observer:'cpu'},{mode:'fixed',observer:'cpu',utc:'2026-12-30T00:00:00'}]){
 const v={...rich,guide}
 assert.deepEqual(p.decode(p.encode(v,validate),validate),{...v,paperColor:'#abcdef'})
}
console.log("SOUL_NEW_CANVAS_DEFAULTS_POLICY_PASS exact bounded last-used settings, typed guide, CPU source only, malformed and unknown refusal")

const exactSizes=[[800,600],[1024,768],[1280,800],[1280,1024],[1600,1024],[1600,1200],[1920,1080],[1920,1200],[3840,2160],null,[370,320],[320,370],[640,540]]
for(let i=0;i<exactSizes.length;i++){
 const id=i+5,preset=p.presets[id]
 assert.equal(preset.id,id)
 for(const dpi of [96,300,600]){
  const [width,height]=exactSizes[i]??[Math.round(100/25.4*dpi),Math.round(148/25.4*dpi)]
  assert.deepEqual(p.presetDimensions(id,dpi),{width,height})
  const v={...d,width,height,dpi,paperPreset:id}
  assert.deepEqual(p.decode(p.encode(v,validate),validate),v)
  assert.equal(p.normalize({...v,width:width+1},validate),null)
 }
}
assert.equal(p.presetDimensions(14,1),null)
assert.equal(p.presetDimensions(18,96),null)
console.log("SOUL_NEW_CANVAS_PRESETS_POLICY_PASS append-only stable IDs, physical postcard, immutable pixel dimensions, exact receipts")

const old={...d};delete old.paperHistory
assert.deepEqual(p.normalize(old,validate),d)
const colors=["#123456","#000000","#ffffff","#112233","#abcdef","#112244","#111111"]
assert.deepEqual(p.decode(p.encode({...d,paperHistory:colors},validate),validate).paperHistory,colors)
for(const bad of [[...colors,"#222222"],["#ABCDEF","#abcdef"],["red"],null]){
 assert.equal(p.normalize({...d,paperHistory:bad},validate),null)
}
console.log("SOUL_PAPER_HISTORY_POLICY_PASS legacy compatibility, exact bounded distinct seven colors")

const animation={...d,animationSettings:{enabled:true,count:64}}
assert.deepEqual(p.decode(p.encode(animation,validate),validate),animation)
const legacyAnimation={...d};delete legacyAnimation.animationSettings;delete legacyAnimation.paperHistory
assert.deepEqual(p.normalize(legacyAnimation,validate),d)
for(const bad of [{enabled:true,count:0},{enabled:true,count:65},{enabled:true,count:2.5},{enabled:"true",count:24},{enabled:true,count:24,extra:0}])
 assert.equal(p.normalize({...d,animationSettings:bad},validate),null)
assert.equal(p.normalize({...animation,colorExpression:"CMYK"},validate),null)
console.log("SOUL_ANIMATION_NEW_DEFAULTS_PASS strict optional legacy migration, 1–64 cels, CMYK refusal")
