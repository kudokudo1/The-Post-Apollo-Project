const assert=require('node:assert/strict'),p=require('../../widgets/SoulShortcutPolicy.js')
const k=s=>s.charCodeAt(0)
for(const [s,id] of Object.entries({P:'1:1',E:'1:3',V:'2:2',G:'2:3',W:'2:1',M:'2:0'})){
 const b=p.binding(k(s),0);assert.equal(b.kind,'tools');assert.equal(p.nextTool(b,'',null).id,id);assert.equal(p.nextTool(b,s,id).id,id)
}
const u=p.binding(k('U'),0)
assert.equal(p.nextTool(u,'','3:4').id,'3:1')
assert.deepEqual(p.nextTool(u,'U','3:1'),{id:'3:4',label:'Ruler / Protractor',available:false})
assert.equal(p.nextTool(u,'U','3:4').id,'3:1')
assert.equal(p.nextTool(u,'P','1:1').id,'3:1')
const b=p.binding(k('B'),0);assert.equal(p.nextTool(b,'',null).id,'1:2');assert.equal(p.nextTool(b,'B','1:2').id,'1:5');assert.equal(p.nextTool(b,'B','1:5').id,'1:2');assert.equal(b.tools[1].available,false);assert.equal(p.binding(k('F'),0),null)
assert.equal(p.binding(k('G'),p.Control).action,'createFolderForSelectedLayer')
assert.equal(p.binding(k('T'),0).tools[0].available,false)
for(const s of ['J','K'])assert.equal(p.binding(k(s),0).kind,'pending')
assert.equal(p.binding(k('Z'),p.Control).action,'undoStroke')
for(const mask of [p.Control|p.Shift,p.Alt])assert.equal(p.binding(k('Z'),mask).action,'redoStroke')
assert.deepEqual(p.binding(k('R'),0),{key:'R',kind:'view',action:'rotateView',label:'Rotate view'})
assert.equal(p.binding(k('Q'),0,{'rotate-view':{key:k('Q'),modifiers:0}}).action,'rotateView')
assert.equal(p.binding(k('R'),0,{'rotate-view':{key:k('Q'),modifiers:0}}),null)
assert.equal(p.preview('rotate-view',k('B'),0,{}).ok,false)
for(const s of ['C','V','X','T','E'])assert.equal(p.binding(k(s),p.Control).kind,'pending')
for(const s of ['T','N','E'])assert.equal(p.binding(k(s),p.Control|p.Shift).kind,'pending')
assert.equal(p.binding(p.Delete,p.Shift).kind,'pending')
assert.equal(p.binding(k('E'),p.Shift|p.Alt).kind,'pending')
assert.equal(p.binding(k('U'),p.Shift),null)
assert.equal(p.binding(k('P'),0x10000000),null) // no global Super
assert.equal(p.binding(k('U'),p.Control),null)
const owner={},child={parent:owner};assert(p.within(child,owner));assert(!p.within({},owner))
console.log('SOUL_SHORTCUT_POLICY_PASS actual tool IDs, ordered User U cycle, pending commands and precise Linux modifiers')
const overrides={pencil:{key:k('Q'),modifiers:0}}
assert.equal(p.binding(k('P'),0,overrides),null)
assert.equal(p.binding(k('Q'),0,overrides).tools[0].id,'1:1')
const sharePlan=p.preview('brush',k('Q'),0,overrides)
assert(sharePlan.ok&&sharePlan.share);assert.deepEqual(sharePlan.peers,['Pencil'])
assert.deepEqual(p.binding(k('Q'),0,{...overrides,brush:{key:k('Q'),modifiers:0}}).tools.map(t=>t.id),['1:1','1:2'])
assert.deepEqual(p.binding(k('B'),0,{pencil:{key:k('B'),modifiers:0}}).tools.map(t=>t.id),['1:2','1:5','1:1']) // original B order stays first
assert.equal(p.preview('eraser',k('Z'),p.Control,overrides).ok,false)
assert.equal(p.preview('undo',k('B'),0,overrides).ok,false)
assert.equal(p.preview('pencil',0x01000030,0,overrides).ok,false) // F1
assert.equal(p.preview('pencil',48,p.Control,overrides).ok,false) // protected zoom
assert.equal(p.preview('pencil',k('Q'),0x10000000,overrides).ok,false) // Super
assert.equal(p.preview('pencil',k('Q'),p.Control|p.Alt,overrides).ok,false)
assert.equal(p.preview('help',k('H'),0,overrides).ok,false)
assert.equal(p.binding(k('Z'),p.Control,{undo:{key:k('H'),modifiers:p.Control}}),null)
assert.equal(p.binding(k('H'),p.Control,{undo:{key:k('H'),modifiers:p.Control}}).action,'undoStroke')
assert.equal(p.binding(k('B'),0,{undo:{key:k('B'),modifiers:0}}),null) // invalid foreign map cannot invoke ambiguous command
assert(p.rows({}).some(r=>r.locked&&r.chord==='F1'))
assert(p.rows({}).filter(r=>r.kind==='pending').every(r=>!r.available))
console.log('SOUL_SHORTCUT_EDIT_POLICY_PASS unique rows, original order, explicit shared cycle, protected keys, real rebind and no ambiguous command')
