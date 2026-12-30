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
