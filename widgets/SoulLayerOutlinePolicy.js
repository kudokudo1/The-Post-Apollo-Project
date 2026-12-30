// Exact bounded Euclidean nearest-alpha field. Padded tile callers must
// include ceil(radius)+1 neighboring paint pixels, then crop the result.
var MAX_PIXELS=4194304
var MAX_RADIUS=32
function transformLine(values,n,out,nearest,sites,cut){
    let k=-1;
    for(let q=0;q<n;q++){
        if(!Number.isFinite(values[q]))continue;
        let s=-Infinity;
        while(k>=0){
            const p=sites[k];
            s=((values[q]+q*q)-(values[p]+p*p))/(2*(q-p));
            if(s>cut[k])break;
            k--;
        }
        sites[++k]=q;cut[k]=k===0?-Infinity:s;cut[k+1]=Infinity;
    }
    if(k<0){for(let q=0;q<n;q++){out[q]=Infinity;nearest[q]=-1;}return;}
    let j=0;
    for(let q=0;q<n;q++){
        while(j<k&&cut[j+1]<q)j++;
        const p=sites[j];out[q]=(q-p)*(q-p)+values[p];nearest[q]=p;
    }
}
function outline(rgba,w,h,radius){
    if(!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1||w*h>MAX_PIXELS||!rgba||rgba.length!==w*h*4||!Number.isFinite(radius)||radius<=0||radius>MAX_RADIUS*16)return null;
    const n=w*h,horiz=new Float32Array(n),nearestX=new Int32Array(n),mask=new Uint8Array(n),m=Math.max(w,h);
    const values=new Float64Array(m),dist=new Float64Array(m),nearest=new Int32Array(m),sites=new Int32Array(m),cut=new Float64Array(m+1);
    for(let y=0;y<h;y++){
        for(let x=0;x<w;x++)values[x]=rgba[(y*w+x)*4+3]?0:Infinity;
        transformLine(values,w,dist,nearest,sites,cut);
        for(let x=0;x<w;x++){horiz[y*w+x]=dist[x];nearestX[y*w+x]=nearest[x];}
    }
    for(let x=0;x<w;x++){
        for(let y=0;y<h;y++)values[y]=horiz[y*w+x];
        transformLine(values,h,dist,nearest,sites,cut);
        for(let y=0;y<h;y++){
            const by=nearest[y];if(by<0)continue;
            const bx=nearestX[by*w+x];if(bx<0)continue;
            const d=Math.sqrt(dist[y]);if(d>=radius+.5)continue;
            const i=y*w+x,a=rgba[i*4+3],src=rgba[(by*w+bx)*4+3];
            const expanded=src*Math.max(0,Math.min(1,radius+.5-d));
            // Only the surrounding ring: no extra fill behind the original
            // semi-transparent interior, and never reduce existing coverage.
            mask[i]=Math.max(0,Math.round(expanded-a));
        }
    }
    return mask;
}
function padding(size,scale){return Number.isFinite(size)&&size>0&&size<=MAX_RADIUS&&Number.isFinite(scale)&&scale>0&&scale<=16?Math.ceil(size*scale)+1:0;}
if(typeof module!=="undefined")module.exports={outline,padding,MAX_PIXELS,MAX_RADIUS};
