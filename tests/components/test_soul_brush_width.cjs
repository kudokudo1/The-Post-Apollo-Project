const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
function load(name){const c={};vm.createContext(c);vm.runInContext(fs.readFileSync('widgets/'+name+'.js','utf8').replace(/^\.pragma library\s*/,'') ,c);return c}
const brush=load('SoulBrushDabPolicy'),eraser=load('SoulRasterEraserPolicy'),stamp=load('SoulStampBrushPolicy');
const point=[[600,600]],recipe={shape:'circle',spacing:25,density:1,scatter:0,rotation:0,jitter:0,followPath:false,inkAlpha:255,seed:1};
for(const width of [1,1.5,2.5,200,1000]){assert(brush.admit(point,width));assert(eraser.admit(point,width));assert.equal(stamp.count(point,width,recipe),1);}
for(const width of [.5,1.25,1001,Infinity,NaN]){assert(!brush.admit(point,width));assert(!eraser.admit(point,width));assert.equal(stamp.count(point,width,recipe),Infinity);}
const rows=eraser.runs(point,1000,0,0,1200,1200);assert(rows.some(r=>r.y===600&&r.x===100&&r.w===1000));assert(!rows.some(r=>r.y<100||r.y>=1100));
assert(!brush.admit([[0,0],[100000,0]],1000));
assert(!eraser.admit([[0,0],[0,1000000],[0,0]],1000));
let bounds=[Infinity,Infinity,-Infinity,-Infinity];assert(brush.render(point,1000,{hardness:4,density:100},1,0,0,1200,1200,(x,y,w,h)=>{bounds=[Math.min(bounds[0],x),Math.min(bounds[1],y),Math.max(bounds[2],x+w),Math.max(bounds[3],y+h)]}));assert.deepEqual(bounds,[100,100,1100,1100]);
console.log('SOUL_BRUSH_WIDTH_POLICY_PASS');
