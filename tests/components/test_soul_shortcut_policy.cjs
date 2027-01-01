const assert=require('node:assert/strict'),p=require('../../widgets/SoulShortcutPolicy.js')
const k=s=>s.charCodeAt(0)
for(const [s,id] of Object.entries({E:'1:3',V:'2:2',G:'2:3',W:'2:1',M:'2:0'})){
 const b=p.binding(k(s),0);assert.equal(b.kind,'tools');assert.equal(p.nextTool(b,'',null).id,id);assert.equal(p.nextTool(b,s,id).id,id)
}
const u=p.binding(k('U'),0)
assert.equal(p.nextTool(u,'','3:4').id,'3:1')
assert.deepEqual(p.nextTool(u,'U','3:1'),{id:'3:4',label:'Ruler / Protractor',available:true})
assert.equal(p.nextTool(u,'U','3:4').id,'3:1')
assert.equal(p.nextTool(u,'P','1:1').id,'3:1')
const b=p.binding(k('B'),0);assert.equal(p.nextTool(b,'',null).id,'1:2');assert.equal(p.nextTool(b,'B','1:2').id,'1:5');assert.equal(p.nextTool(b,'B','1:5').id,'1:2');assert.equal(b.tools[1].available,true);assert.equal(p.binding(k('F'),0),null)
assert.equal(p.binding(k('G'),p.Control).action,'createFolderForSelectedLayer')
assert.equal(p.binding(k('D'),p.Control).action,'clearRegion')
assert.equal(p.binding(k('D'),p.Control,{"deselect-region":{key:k('H'),modifiers:p.Control}}),null)
assert.equal(p.binding(k('H'),p.Control,{"deselect-region":{key:k('H'),modifiers:p.Control}}).action,'clearRegion')
assert.equal(p.binding(k('T'),0).tools[0].available,true)
assert.equal(p.binding(k('J'),0).action,'meshTransformSelection')
assert.equal(p.binding(k('K'),0).action,'moveSelection')
assert.equal(p.binding(k('Z'),p.Control).action,'undoStroke')
for(const mask of [p.Control|p.Shift,p.Alt])assert.equal(p.binding(k('Z'),mask).action,'redoStroke')
assert.deepEqual(p.binding(k('R'),0),{key:'R',kind:'view',action:'rotateView',label:'Rotate view'})
assert.equal(p.binding(k('Q'),0,{'rotate-view':{key:k('Q'),modifiers:0}}).action,'rotateView')
assert.equal(p.binding(k('R'),0,{'rotate-view':{key:k('Q'),modifiers:0}}),null)
assert.equal(p.preview('rotate-view',k('B'),0,{}).ok,false)
assert.equal(p.binding(k('T'),p.Control).action,'scaleRotateSelection')
assert.equal(p.binding(k('E'),p.Control).action,'mergeBelow')
for(const [s,action] of Object.entries({C:'copySelection',V:'pasteSelection',X:'cutSelection'}))assert.equal(p.binding(k(s),p.Control).action,action)
assert.equal(p.binding(k('T'),p.Control|p.Shift).action,'freeTransformSelection')
assert.equal(p.binding(k('N'),p.Control|p.Shift).action,'addRasterLayer')
assert.equal(p.binding(k('E'),p.Control|p.Shift).action,'mergeVisible')
assert.equal(p.binding(p.Delete,p.Shift).action,'deleteOutsideSelection')
assert.equal(p.binding(k('E'),p.Shift|p.Alt).action,'mergeSelected')
assert.equal(p.binding(k('U'),p.Shift),null)
assert.equal(p.binding(k('P'),0x10000000),null) // no global Super
assert.equal(p.binding(k('U'),p.Control),null)
const owner={},child={parent:owner};assert(p.within(child,owner));assert(!p.within({},owner))
console.log('SOUL_SHORTCUT_POLICY_PASS actual tool IDs, ordered User U cycle, real transforms/selection and precise Linux modifiers')
const overrides={pencil:{key:k('Q'),modifiers:0}}
assert.deepEqual(p.binding(k('P'),0,overrides).tools.map(t=>t.id),['1:0'])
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

assert.deepEqual(p.binding(k('X'),0),{key:'X',kind:'ink',action:'swapSlots',label:'Switch foreground / sub color'})
assert.equal(p.binding(k('C'),0).action,'toggleTransparency')
assert.equal(p.binding(k('C'),p.Control).action,'copySelection')
assert.equal(p.binding(k('X'),p.Control).action,'cutSelection')
assert.equal(p.preview('swap-ink',k('B'),0,{}).ok,false)
assert.equal(p.preview('pencil',k('X'),0,{}).ok,false)
assert.equal(p.binding(k('X'),0,{'swap-ink':{key:k('Q'),modifiers:0}}),null)
assert.equal(p.binding(k('Q'),0,{'swap-ink':{key:k('Q'),modifiers:0}}).action,'swapSlots')
console.log('SOUL_INK_SHORTCUT_POLICY_PASS plain X/C independent of Ctrl+X/C, safe rebinding and collision refusal')

assert.deepEqual(p.binding(k(']'),p.Alt),{key:'Alt+]',kind:'layer',action:'selectLayerAbove',label:'Select Layer Above'})
assert.deepEqual(p.binding(k('['),p.Alt),{key:'Alt+[',kind:'layer',action:'selectLayerBelow',label:'Select Layer Below'})
assert.equal(p.binding(k(']'),0).action,'largerBrushPreset')
assert.equal(p.preview('select-layer-above',k('['),p.Alt,{}).ok,false)
assert.equal(p.binding(k('Q'),0,{'select-layer-above':{key:k('Q'),modifiers:0}}).action,'selectLayerAbove')
console.log('SOUL_LAYER_NAV_SHORTCUT_POLICY_PASS precise Alt bracket bindings and configurable distinct actions')

assert.equal(p.binding(k('Q'),0,{copy:{key:k('Q'),modifiers:0}}).action,'copySelection')
assert.equal(p.binding(k('C'),p.Control,{copy:{key:k('Q'),modifiers:0}}),null)

assert(p.allowsRepeat(p.binding(k('Z'),p.Control)))
assert(p.allowsRepeat(p.binding(k('H'),p.Control,{undo:{key:k('H'),modifiers:p.Control}})))
assert(p.allowsRepeat(p.binding(k('Z'),p.Control|p.Shift)))
assert(p.allowsRepeat(p.binding(k('Z'),p.Alt)))
assert(p.allowsRepeat(p.binding(k('O'),p.Control,{'redo-primary':{key:k('O'),modifiers:p.Control}})))
assert(!p.allowsRepeat(p.binding(k('B'),0))&&!p.allowsRepeat(p.binding(k('U'),0)))
assert(!p.allowsRepeat(p.binding(k('X'),0))&&!p.allowsRepeat(p.binding(k('X'),p.Control))&&!p.allowsRepeat(null))
console.log('SOUL_UNDO_REPEAT_POLICY_PASS actual Undo/Redo actions including remaps, all others remain single press')

assert.equal(p.binding(k('I'),0).action,'temporaryEyedropper')
assert.equal(p.binding(k('Q'),0,{eyedropper:{key:k('Q'),modifiers:0}}).action,'temporaryEyedropper')
assert.equal(p.binding(k('I'),0,{eyedropper:{key:k('Q'),modifiers:0}}),null)
assert(!p.allowsRepeat(p.binding(k('I'),0)))

assert.equal(p.binding(k('H'),0).tools[0].id,'3:6')
assert.equal(p.binding(k('W'),0).tools[0].id,'2:1')
assert.equal(p.binding(k('Q'),0,{hand:{key:k('Q'),modifiers:0}}).tools[0].id,'3:6')

assert(!p.protectedEditorFocus({selectorProfile:"value"}))
assert(p.protectedEditorFocus({parent:{selectorProfile:"value",dragging:true}}))
assert(p.protectedEditorFocus({parent:{cursorPosition:0,select(){}}}))
assert(p.protectedEditorFocus({menuKeyboardInputOwned:true}))

const penCycle=p.binding(k('P'),0);
assert.equal(p.nextTool(penCycle,'',null).id,'1:1')
assert.equal(p.nextTool(penCycle,'P','1:1').id,'1:0')
assert.equal(p.nextTool(penCycle,'P','1:0').id,'1:1')
const textCycle=p.binding(k('T'),0)
assert.equal(p.nextTool(textCycle,'',null).id,'3:2')
assert.equal(p.nextTool(textCycle,'T','3:2').id,'3:3')
assert.equal(p.binding(k('D'),0).tools[0].id,'3:0')
for(const [key,action] of Object.entries({'[':'smallerBrushPreset',']':'largerBrushPreset',',':'previousSubtool','.':'nextSubtool'}))assert.equal(p.binding(k(key),0).action,action)
assert.equal(p.binding(k(','),p.Control),null)
// Canonical camera aliases share one editable row and one collision policy.
for(const [key,mods] of [[43,p.Control],[61,p.Control],[43,p.Control|p.Shift],[61,p.Control|p.Shift]])assert.equal(p.binding(key,mods).action,'zoomIn')
for(const [key,mods] of [[64,p.Control],[64,p.Control|p.Shift],[50,p.Control|p.Shift]])assert.equal(p.binding(key,mods).action,'reset')
assert.equal(p.binding(48,p.Control).action,'fitScreen')
assert.equal(p.binding(48,p.Control|p.Alt).action,'zoom')
assert.equal(p.preview('pencil',50,p.Control|p.Shift,{}).ok,false)
assert.equal(p.binding(61,p.Control,{'zoom-in':{key:k('Q'),modifiers:p.Control}}),null)
assert.equal(p.binding(k('Q'),p.Control,{'zoom-in':{key:k('Q'),modifiers:p.Control}}).action,'zoomIn')
console.log('SOUL_VIEW_HOTKEY_POLICY_PASS canonical physical aliases, meaningful camera actions, rebind removes previous aliases')

assert.equal(p.binding(k('G'),p.Control|p.Alt).action,'toggleLayerClip')
assert.equal(p.binding(k('Q'),0,{'clip-layer':{key:k('Q'),modifiers:0}}).action,'toggleLayerClip')
assert.equal(p.binding(k('G'),p.Control|p.Alt,{'clip-layer':{key:k('Q'),modifiers:0}}),null)

const modes=p.snapModes();assert.deepEqual(modes.map(v=>v.mode),[1,2,6,4,5,3,7,9,8,10,11]);
for(const mode of modes.filter(v=>v.key)){assert.equal(p.binding(mode.key,p.Shift,{}).action,String(mode.mode));assert.equal(p.binding(mode.key,p.Shift,{}).kind,"snap");assert.equal(p.rows({}).find(v=>v.id===mode.shortcut).chord,"Shift+"+String.fromCharCode(mode.key));}
assert.equal(p.binding(33,p.Shift,{}).action,"1");assert.equal(p.binding(64,p.Shift,{}).action,"2");assert.equal(p.binding(41,p.Shift,{}).action,"10");assert.equal(p.preview("pencil",49,p.Shift,{}).ok,false);assert.equal(p.preview("snap-mode-1",90,p.Control,{}).ok,false);
const changed={"snap-mode-6":{key:65,modifiers:p.Shift}};assert.equal(p.binding(65,p.Shift,changed).action,"6");assert.equal(p.binding(51,p.Shift,changed),null);

assert.equal(p.rows({}).find(v=>v.id==="decoration").label,"Magick FX");assert.equal(p.rows({}).find(v=>v.id==="wand").label,"Magick Wand");assert.equal(p.binding(87,0,{}).tools[0].id,"2:1");

for(const [key,mods] of [[63,p.Control],[63,p.Control|p.Shift],[47,p.Control|p.Shift]])assert.deepEqual(p.binding(key,mods),{key:'Ctrl+?',kind:'menu',action:'openHotkeys',label:'Open Hotkeys'});
assert.equal(p.binding(47,p.Control),null);assert.equal(p.binding(63,0),null);
assert.equal(p.preview('eraser',63,p.Control,{}).ok,false);
assert.equal(p.preview('open-hotkeys',k('O'),p.Control,{}).ok,true);
assert.equal(p.binding(63,p.Control,{'open-hotkeys':{key:k('O'),modifiers:p.Control}}),null);
assert.equal(p.binding(k('O'),p.Control,{'open-hotkeys':{key:k('O'),modifiers:p.Control}}).action,'openHotkeys');
console.log('SOUL_OPEN_HOTKEYS_POLICY_PASS');

// Exact Ctrl-only arrow actions. Ordinary arrows retain prior navigation.
for(const [key,action,hint] of [[p.Left,"rotateLeft","Ctrl+Left"],[p.Right,"rotateRight","Ctrl+Right"],[p.Up,"flipVertical","Ctrl+Up"],[p.Down,"flipHorizontal","Ctrl+Down"]]){
    assert.equal(p.binding(key,0),null);assert.equal(p.safeChord(key,0),false);
    const entry=p.binding(key,p.Control);assert.equal(entry.key,hint);assert.equal(p.cameraCommandFor(entry),action);assert(!p.allowsRepeat(entry));
}
assert.equal(p.preview("pencil",p.Left,p.Control,{}).ok,false);
console.log("SOUL_DIRECTIONAL_VIEW_SHORTCUTS_PASS");

assert.equal(p.binding(k('J'),p.Control).action,'duplicateRow');
assert.equal(p.preview('redo-primary',k('J'),p.Control,{}).ok,false);
assert.equal(p.preview('open-hotkeys',k('J'),p.Control,{}).ok,false);
assert(!p.allowsRepeat(p.binding(k('J'),p.Control)));
