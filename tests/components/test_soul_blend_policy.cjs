const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const path=require('node:path');
const code=fs.readFileSync(path.join(__dirname,'../../widgets/SoulBlendPolicy.js'),'utf8').replace(/^\.pragma library\n/,'');
const p=vm.createContext({});vm.runInContext(code,p);
const modes=Array.from(p.modes,m=>m.id);
const result=(b,s,m,o=1)=>Array.from(p.blendPixel(b,s,m,o));
function near(a,b,n=1){assert.equal(a.length,b.length);a.forEach((x,i)=>assert.ok(Math.abs(x-b[i])<=n,`${a} differs ${b} at ${i}`));}
assert.equal(modes.length,17);
assert.equal(new Set(modes).size,17);
const gray=v=>[v,v,v,255];
const expected=[192,64,48,1,1,0,192,208,255,255,255,255,96,96,161,128,130];
// Independently calculated 64/192 pair and tolerances for integer color.
modes.forEach((m,i)=>near(result(gray(64),gray(192),m),gray(expected[i]),1));
for(const m of modes){
    assert.deepEqual(result([22,43,67,255],[200,30,100,0],m),[22,43,67,255]);
    assert.deepEqual(result([77,19,44,0],[200,30,100,128],m),[200,30,100,128]);
    assert.deepEqual(result([22,43,67,255],[200,30,100,255],m,0),[22,43,67,255]);
    const b=[75,123,181,137],s=[149,80,200,128];
    const out=result(b,s,m,.6);assert.equal(out[3],Math.round(255*(128/255*.6+137/255*(1-128/255*.6))));
    for(const n of out)assert.ok(Number.isInteger(n)&&n>=0&&n<=255);
    const tile=new Uint8ClampedArray([...b,...gray(64), 0,0,0,0]);
    const src=new Uint8ClampedArray([...s,...gray(192), 100,40,220,120]);const before=Array.from(src);
    assert.equal(p.compose(tile,src,m,.6),true);
    assert.deepEqual(Array.from(tile),[...result(b,s,m,.6),...result(gray(64),gray(192),m,.6),...result([0,0,0,0],[100,40,220,120],m,.6)]);
    assert.deepEqual(Array.from(src),before);
}
assert.ok(result(gray(128),gray(224),'glow-dodge',.25)[0]>result(gray(128),gray(224),'color-dodge',.25)[0]);
assert.ok(result(gray(220),gray(180),'add-glow',.25)[0]>result(gray(220),gray(180),'add',.25)[0]);
for(const m of ['glow-dodge','add-glow'])assert.deepEqual(result(gray(64),gray(192),m),result(gray(64),gray(192),m==='glow-dodge'?'color-dodge':'add'));
const dst=[1,2,3,255,4,5,6,100], old=dst.slice();
assert.equal(p.compose(dst,[0,0,0,0,1,2,3,999],'normal'),false);assert.deepEqual(dst,old);
assert.equal(p.compose(dst,dst,'normal'),false);assert.equal(p.compose(dst,dst.slice(),'unknown'),false);
assert.equal(p.compose(dst,dst.slice(),'normal',2),false);
assert.deepEqual(dst,old);
assert.equal(p.blendPixel([0,0,0,255],[0,0,0,255],'unknown'),null);
console.log('PASS: 17 layer blend formulas, source-over alpha, isolated source, opacity, glow variants, tile parity and refusal');
assert.equal(p.folderModes.length,18);assert.equal(p.folderModes[0].id,"pass-through");assert.equal(p.validMode("pass-through"),false);assert.equal(p.validFolderMode("pass-through"),true);
let backdrop=[255,0,0,128],through=[0,0,255,255];assert.equal(p.mixBackdrop(backdrop,through,.5),true);assert.deepEqual(backdrop,[85,0,170,192]);assert.deepEqual(through,[0,0,255,255]);
backdrop=[255,0,0,128];assert.equal(p.mixBackdrop(backdrop,[0,255,0,128],.5),true);near(backdrop,[128,128,0,128]);
backdrop=[255,0,0,128];assert.equal(p.mixBackdrop(backdrop,[0,255,0,128],1,[128,128,128,255]),true);near(backdrop,[127,128,0,128]);
const unchanged=[1,2,3,100];assert.equal(p.mixBackdrop(unchanged,[0,1,2,255],.5,[1,2,3,255]),false);assert.deepEqual(unchanged,[1,2,3,100]);
console.log('PASS: folder-only Pass Through and premultiplied whole-group opacity/mask interpolation');
