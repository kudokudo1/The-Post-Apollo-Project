const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync(path.resolve(__dirname,'../../widgets/SoulMenuInk.js'),'utf8').replace(/^\.pragma library\s*/,''),ctx);
const p={white:'#dcf3fa',cyan:'#55cfca',yellow:'#f2be4e',orange:'#ed981a',green:'#9ece6a',omnitrix:'#00f782',red:'#d16041',blue:'#5b5fd4',magenta:'#c74ec7'};
function chars(result){return Array.from(result.pieces).flatMap(r=>Array.from(r.value).map(c=>({c,face:r.face,glow:r.glow})));}
function render(s,options={}){return ctx.layout(s,options.display??s,options.base??p.cyan,options.context??null,p,options.modelInk??false,options.literals??[],options.literal??false,options.unit??false,options.colorWord??false,options.shortcutOperator??false);}
test('notation and numeric units keep contextual same-ink halo',()=>{
 const raw='SIZE // +12.5px; 42% / 3 cm';const c=chars(render(raw));assert.equal(c.map(x=>x.c).join(''),raw);
 for(const mark of '/+.;%')assert.ok(c.filter(x=>x.c===mark).every(x=>x.face===p.white&&x.glow===p.cyan));
 for(const unit of ['px','cm']){const i=raw.indexOf(unit);assert.ok(c.slice(i,i+unit.length).every(x=>x.face===p.white&&x.glow===p.cyan));}
 assert.ok(c.filter(x=>/\d/.test(x.c)).every(x=>x.face===p.cyan&&x.glow===p.cyan));
});
test('actual RGB, CMYK and optionally the COLOR word separate face/halo per letter',()=>{
 const raw='RGB // CMYK';const c=chars(render(raw,{modelInk:true}));
 assert.deepEqual(c.slice(0,3).map(x=>x.face),[p.red,p.green,p.blue]);assert.deepEqual(c.slice(-4).map(x=>x.face),[p.cyan,p.magenta,p.yellow,p.white]);assert.ok([...c.slice(0,3),...c.slice(-4)].every(x=>x.face===x.glow));
 const label='Paper Colors';const l=chars(render(label,{base:p.white,colorWord:true}));assert.deepEqual(l.slice(6,11).map(x=>x.face),[p.red,p.yellow,p.green,p.cyan,p.magenta]);assert.equal(l[11].face,p.white);
});
test('preserve literal names and exact text; escape only face markup; generated ellipsis is notation',()=>{
 const raw='a+b/<note> // 14px';const r=render(raw,{literals:['a+b/<note>']});const c=chars(r);assert.ok(c.slice(0,10).every(x=>x.face===p.cyan));assert.ok(r.face.includes('&lt;note&gt;'));assert.equal(c.map(x=>x.c).join(''),raw);
 const e=chars(render(raw,{display:'a+b…',literal:true,base:p.magenta}));assert.equal(e[e.length-1].face,p.white);assert.equal(e[e.length-1].glow,p.magenta);
});

test('only actual Zoom terminal keys use orange; modifier separator stays white',()=>{
 const plus=chars(render('Ctrl++',{base:p.orange,shortcutOperator:true}));
 assert.equal(plus[4].c,'+');assert.equal(plus[4].face,p.white);assert.equal(plus[5].face,p.orange);assert.equal(plus[5].glow,p.orange);
 const minus=chars(render('Ctrl+-',{base:p.orange,shortcutOperator:true}));
 assert.equal(minus[4].face,p.white);assert.equal(minus[5].c,'−');assert.equal(minus[5].face,p.orange);assert.equal(minus[5].glow,p.orange);
 assert.equal(chars(render('Ctrl++',{base:p.orange}))[5].face,p.white);
});
