const assert=require("node:assert/strict"),O=require("../../widgets/SoulLayerOutlinePolicy.js");
function rgba(w,h,source){const a=new Uint8Array(w*h*4);for(let y=0;y<h;y++)for(let x=0;x<w;x++)a[(y*w+x)*4+3]=source(x,y);return a;}
const empty=rgba(12,12,()=>0);assert.equal(O.outline(empty,12,12,4).some(Boolean),false);
const image=rgba(32,32,(x,y)=>x>=10&&x<=20&&y>=10&&y<=20?127:0),m=O.outline(image,32,32,4);
assert.equal(m[15*32+15],0);assert.equal(m[15*32+9],127);assert.equal(m[15*32+6],64);assert.equal(m[15*32+5],0);
assert.equal(m[8*32+8],127);assert.equal(m[6*32+6],0);
const w=1030,h=30,r=9,p=O.padding(r,1),source=(x,y)=>(x>=505&&x<=515&&y>=10&&y<=20||x>=1020&&x<=1025&&y>=5&&y<=17)?255:0;
const whole=O.outline(rgba(w,h,source),w,h,r);
for(let origin=0;origin<w;origin+=512){
 const tw=Math.min(512,w-origin),padded=rgba(tw+2*p,h+2*p,(x,y)=>source(x+origin-p,y-p));
 const tile=O.outline(padded,tw+2*p,h+2*p,r);
 for(let y=0;y<h;y++)for(let x=0;x<tw;x++)assert.equal(tile[(y+p)*(tw+2*p)+x+p],whole[y*w+origin+x],[origin,x,y]);
}
assert.equal(O.outline(new Uint8Array(4),5000,5000,1),null);
console.log("SOUL_OUTLINE_POLICY_PASS exact Euclidean ring, alpha coverage, empty/limit and 512-pixel padded tile identity");
