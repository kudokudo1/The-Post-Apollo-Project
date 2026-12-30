.pragma library
// Logical-space screen tone. Stored alpha remains an 8-bit coverage field;
// the displayed dot raster is always a derived view of that field.
function defaults(){return {version:1,spacing:8,size:100,angle:45,shape:"circle",originX:0,originY:0};}
function normalize(v){
 const keys=["version","spacing","size","angle","shape","originX","originY"];
 if(!v||Object.keys(v).length!==keys.length||!keys.every(k=>Object.prototype.hasOwnProperty.call(v,k))||v.version!==1||
 !Number.isInteger(v.spacing)||v.spacing<3||v.spacing>64||!Number.isInteger(v.size)||v.size<25||v.size>200||
 !Number.isInteger(v.angle)||v.angle<0||v.angle>179||!["circle","square","diamond"].includes(v.shape)||
 !Number.isInteger(v.originX)||Math.abs(v.originX)>1000000||!Number.isInteger(v.originY)||Math.abs(v.originY)>1000000)return null;
 return {version:1,spacing:v.spacing,size:v.size,angle:v.angle,shape:v.shape,originX:v.originX,originY:v.originY};
}
function shifted(v,dx,dy){if(!normalize(v))return null;return normalize(Object.assign({},v,{originX:v.originX+dx,originY:v.originY+dy}));}
function prepared(v){
 const recipe=normalize(v);if(!recipe)return null;
 const t=recipe.angle*Math.PI/180,cut=new Float64Array(256);
 for(let i=1;i<=255;i++){const a=i/255;let r;
   if(recipe.shape==="square")r=Math.sqrt(a)/2;
   else if(recipe.shape==="diamond")r=a<=.5?Math.sqrt(a/2):1-Math.sqrt((1-a)/2);
   else r=a<=Math.PI/4?Math.sqrt(a/Math.PI):.5+(Math.SQRT1_2-.5)*(a-Math.PI/4)/(1-Math.PI/4);
   cut[i]=r*recipe.size/100;
 }
 return {recipe:recipe,c:Math.cos(t),s:Math.sin(t),cut:cut};
}
function logicalPixel(a,x,y,plan){
 if(a<=0)return 0;
 const q=plan.recipe,dx=x-q.originX,dy=y-q.originY;
 const u=(dx*plan.c+dy*plan.s)/q.spacing,v=(-dx*plan.s+dy*plan.c)/q.spacing;
 const rx=Math.abs(u-Math.floor(u)-.5),ry=Math.abs(v-Math.floor(v)-.5),r=plan.cut[a];
 if(q.shape==="square")return Math.max(rx,ry)<=r?255:0;
 if(q.shape==="diamond")return rx+ry<=r?255:0;
 return rx*rx+ry*ry<=r*r?255:0;
}
function projectedPixel(a,x,y,scale,plan){
 if(!a)return 0;
 if(scale>=1)return logicalPixel(a,Math.floor(x)+.5,Math.floor(y)+.5,plan);
 // At very small overview scales integrate the unresolved cell coverage
 // instead of creating a camera-dependent moire pattern. Export is exact 1:1.
 if(scale*plan.recipe.spacing<.75)return Math.max(0,Math.min(255,Math.round(a*plan.recipe.size*plan.recipe.size/10000)));
 const d=.25/scale;
 let sum=0;for(const sy of [-d,d])for(const sx of [-d,d])sum+=logicalPixel(a,Math.floor(x+sx)+.5,Math.floor(y+sy)+.5,plan);
 return Math.round(sum/4);
}
function paint(ctx,width,height,scale,panX,panY,tint,recipe){
 const plan=prepared(recipe),w=Math.floor(width),h=Math.floor(height);
 if(!plan||!Number.isFinite(scale)||scale<=0||w<1||h<1||w*h>4194304||!/^#[0-9a-fA-F]{6}$/.test(tint))return false;
 const data=ctx.getImageData(0,0,w,h).data;
 ctx.save();ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;ctx.clearRect(0,0,w,h);
 const colors=[],r=parseInt(tint.slice(1,3),16),g=parseInt(tint.slice(3,5),16),b=parseInt(tint.slice(5,7),16),inv=1/scale;
 for(let a=0;a<=255;a++)colors[a]="rgba("+r+","+g+","+b+","+(a/255)+")";
 for(let y=0;y<h;y++){const ly=(y+.5+panY)*inv;let begin=0,previous=0;
  for(let x=0;x<=w;x++){const alpha=x<w?projectedPixel(data[(y*w+x)*4+3],(x+.5+panX)*inv,ly,scale,plan):0;
   if(alpha!==previous){if(previous){ctx.fillStyle=colors[previous];ctx.fillRect(begin,y,x-begin,1);}begin=x;previous=alpha;}
  }
 }
 ctx.restore();return true;
}
