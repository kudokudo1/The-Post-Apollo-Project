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
function outline(rgba,w,h,radius,antiAlias=true){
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
            const expanded=src*(antiAlias?Math.max(0,Math.min(1,radius+.5-d)):(d<=radius?1:0));
            // Only the surrounding ring: no extra fill behind the original
            // semi-transparent interior, and never reduce existing coverage.
            mask[i]=Math.max(0,Math.round(expanded-a));
        }
    }
    return mask;
}
function padding(size,scale){return Number.isFinite(size)&&size>0&&size<=MAX_RADIUS&&Number.isFinite(scale)&&scale>0&&scale<=16?Math.ceil(size*scale)+1:0;}
// A finite-support three-box blur with a separable sliding window. Its
// support is exactly ceil(radius), so tiled and full frames can agree.
function blurAlpha(rgba,w,h,radius){
    if(!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1||w*h>MAX_PIXELS||!rgba||rgba.length!==w*h*4||!Number.isFinite(radius)||radius<0||radius>MAX_RADIUS*16)return null;
    const n=w*h,r=Math.ceil(radius),first=Math.floor(r/3),second=Math.floor((r+1)/3),third=r-first-second;
    let a=new Uint16Array(n),b=new Uint16Array(n);
    // 8.8 fixed point: exact sliding sums avoid tile-origin-dependent float drift.
    for(let i=0;i<n;i++)a[i]=rgba[i*4+3]*256;
    for(const k of [first,second,third]){
        if(!k)continue;
        const denom=2*k+1;
        for(let y=0;y<h;y++){
            let total=0;for(let x=0;x<=Math.min(k,w-1);x++)total+=a[y*w+x];
            for(let x=0;x<w;x++){b[y*w+x]=Math.floor((total+k)/denom);if(x-k>=0)total-=a[y*w+x-k];if(x+k+1<w)total+=a[y*w+x+k+1];}
        }
        for(let x=0;x<w;x++){
            let total=0;for(let y=0;y<=Math.min(k,h-1);y++)total+=b[y*w+x];
            for(let y=0;y<h;y++){a[y*w+x]=Math.floor((total+k)/denom);if(y-k>=0)total-=b[(y-k)*w+x];if(y+k+1<h)total+=b[(y+k+1)*w+x];}
        }
    }
    return a;
}
function shadow(rgba,w,h,radius,dx,dy,outerOnly=false){
    if(!Number.isInteger(dx)||!Number.isInteger(dy)||Math.abs(dx)>MAX_RADIUS*16||Math.abs(dy)>MAX_RADIUS*16)return null;
    const blur=blurAlpha(rgba,w,h,radius);if(!blur)return null;
    const out=new Uint8Array(w*h);
    for(let y=0;y<h;y++)for(let x=0;x<w;x++){
        const sx=x-dx,sy=y-dy,i=y*w+x;
        if(sx<0||sx>=w||sy<0||sy>=h)continue;
        out[i]=Math.max(0,Math.min(255,Math.round(blur[sy*w+sx]/256-(outerOnly?rgba[i*4+3]:0))));
    }
    return out;
}
if(typeof module!=="undefined")module.exports={outline,padding,blurAlpha,shadow,MAX_PIXELS,MAX_RADIUS};
