.pragma library
// Immutable editable whole-page paint recipe, reused by clipped shape paint.
// No world raster allocation. Patterns are anchored in authored coordinates.
function exact(v,keys){return !!v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).sort().join(",")===keys;}
function ink(v){return exact(v,"alpha,hex")&&typeof v.hex==="string"&&/^#[0-9a-fA-F]{6}$/.test(v.hex)&&Number.isInteger(v.alpha)&&v.alpha>=0&&v.alpha<=255;}
function valid(v){return exact(v,"angle,colorA,colorB,kind,pattern,size,version")&&v.version===1&&["solid","gradient","pattern"].includes(v.kind)&&ink(v.colorA)&&ink(v.colorB)&&Number.isInteger(v.angle)&&v.angle>=0&&v.angle<360&&["stripe","checker"].includes(v.pattern)&&Number.isInteger(v.size)&&v.size>=4&&v.size<=1024;}
function seed(kind,a,b){const q={version:1,kind:kind,colorA:a,colorB:b,angle:0,pattern:"checker",size:24};return valid(q)?q:null;}
function isLayer(l){return l?.storageType==="fill-layer";}
function validLayer(l){const marks=l?.content??[];return isLayer(l)?marks.length===1&&exact(marks[0],"kind,recipe")&&marks[0].kind==="fill-layer"&&valid(marks[0].recipe)&&!l.linkGroupId&&!l.protectAlpha:!marks.some(m=>m.kind==="fill-layer");}
function css(c){return "rgba("+parseInt(c.hex.slice(1,3),16)+","+parseInt(c.hex.slice(3,5),16)+","+parseInt(c.hex.slice(5,7),16)+","+(c.alpha/255)+")";}
function average(a,b){let aa=a.alpha,ab=b.alpha,sum=aa+ab;const rgb=[1,3,5].map(i=>sum?Math.round((parseInt(a.hex.slice(i,i+2),16)*aa+parseInt(b.hex.slice(i,i+2),16)*ab)/sum):0);return "rgba("+rgb.join(",")+","+(sum/510)+")";}
function paint(ctx,q,x,y,w,h,zoom,panX,panY,viewportWidth,viewportHeight,opacity=1,operation="source-over"){
    if(!valid(q)||![x,y,w,h,zoom,panX,panY,viewportWidth,viewportHeight].every(Number.isFinite)||w<=0||h<=0||zoom<=0)return false;
    const left=x*zoom-panX,top=y*zoom-panY,rw=w*zoom,rh=h*zoom;
    if(left>=viewportWidth||top>=viewportHeight||left+rw<=0||top+rh<=0)return true;
    ctx.save();ctx.globalCompositeOperation=operation;ctx.globalAlpha=Math.max(0,Math.min(1,opacity));
    if(q.kind==="solid"){ctx.fillStyle=css(q.colorA);ctx.fillRect(left,top,rw,rh);ctx.restore();return true;}
    const angle=q.angle*Math.PI/180,ca=Math.cos(angle),sa=Math.sin(angle);
    if(q.kind==="gradient"){
        const cx=left+rw/2,cy=top+rh/2,len=Math.abs(ca)*rw+Math.abs(sa)*rh;
        const g=ctx.createLinearGradient(cx-ca*len/2,cy-sa*len/2,cx+ca*len/2,cy+sa*len/2);
        g.addColorStop(0,css(q.colorA));g.addColorStop(1,css(q.colorB));ctx.fillStyle=g;ctx.fillRect(left,top,rw,rh);ctx.restore();return true;
    }
    const cell=q.size*zoom;
    const vx0=Math.max(0,left),vy0=Math.max(0,top),vx1=Math.min(viewportWidth,left+rw),vy1=Math.min(viewportHeight,top+rh);
    // Exact rotated pattern coordinates for the visible tile only.
    const points=[[vx0,vy0],[vx1,vy0],[vx0,vy1],[vx1,vy1]].map(p=>[(p[0]-left)*ca+(p[1]-top)*sa,-(p[0]-left)*sa+(p[1]-top)*ca]);
    const x0=Math.floor(Math.min(...points.map(p=>p[0]))/cell),x1=Math.ceil(Math.max(...points.map(p=>p[0]))/cell);
    const y0=Math.floor(Math.min(...points.map(p=>p[1]))/cell),y1=Math.ceil(Math.max(...points.map(p=>p[1]))/cell);
    // At subpixel zoom a uniform premultiplied average is the honest
    // antialiasing limit. Unit-scale export tiles stay exact.
    if(cell<2||(x1-x0)*(q.pattern==="checker"?y1-y0:1)>262144){
        ctx.fillStyle=average(q.colorA,q.colorB);ctx.fillRect(left,top,rw,rh);ctx.restore();return true;
    }
    ctx.beginPath();ctx.rect(left,top,rw,rh);ctx.clip();ctx.translate(left,top);ctx.rotate(angle);
    for(let parity=0;parity<2;parity++){
        ctx.beginPath();ctx.fillStyle=css(parity?q.colorB:q.colorA);
        for(let i=x0;i<x1;i++){
            if(q.pattern==="stripe"){if((i&1)===parity)ctx.rect(i*cell,y0*cell,cell,(y1-y0)*cell);continue;}
            for(let j=y0;j<y1;j++)if(((i+j)&1)===parity)ctx.rect(i*cell,j*cell,cell,cell);
        }
        ctx.fill();
    }
    ctx.restore();return true;
}
