.pragma library

// Deterministic optical approximation of concentrated moving light.
// Shared curved Voronoi boundaries are actual continuous strokes. No
// physical refraction, volume, ray tracing or raised cell geometry.
function clamp(n,a,b){return Math.max(a,Math.min(b,n));}
function hash(n,seed){const x=Math.sin(n*12.9898+seed*79.332+78.233)*43758.5453;return x-Math.floor(x);}
function clip(poly,s,t) {
    const nx=t.x-s.x,ny=t.y-s.y,mx=(s.x+t.x)/2,my=(s.y+t.y)/2;
    const side=p=>(p[0]-mx)*nx+(p[1]-my)*ny;
    const out=[];
    for(let i=0;i<poly.length;i++){
        const a=poly[i],b=poly[(i+1)%poly.length],u=side(a),v=side(b);
        if(u<=0)out.push(a);
        if((u<=0)!==(v<=0)){
            const k=u/(u-v);out.push([a[0]+(b[0]-a[0])*k,a[1]+(b[1]-a[1])*k]);
        }
    }
    return out;
}
function makeField(width,height,layer,motion) {
    if(!Number.isFinite(width)||!Number.isFinite(height)||width<=0||height<=0||!layer||layer.density<=0)return [];
    const d=layer.density/1000,scale=layer.scale/100,variation=layer.mottle/1000,bend=layer.bend/1000,
        cell=clamp((66-40*d)*scale,18,100);
    let cols=clamp(Math.ceil(width/cell),3,18),rows=clamp(Math.ceil(height/cell),3,18);
    if(cols*rows>180){const factor=Math.sqrt(180/(cols*rows));cols=Math.max(3,Math.floor(cols*factor));rows=Math.max(3,Math.floor(rows*factor));}
    const sx=width/cols,sy=height/rows,seed=layer.seed,phase=motion?motion.phase*Math.PI*2:0,
        amp=motion?motion.amplitude/100:0,flow=motion?motion.flow/100:0,angle=layer.angle*Math.PI/180;
    const sites=[],byIndex=new Map();
    for(let j=-1;j<=rows;j++)for(let i=-1;i<=cols;i++){
        const k=i*113+j*279;
        const ox=(hash(k,seed)-.5)*(.66+.24*variation),oy=(hash(k+29,seed)-.5)*(.66+.24*variation);
        const theta=phase*.47+hash(k+73,seed)*Math.PI*2,
            drift=.16*amp*Math.sin(phase*.31+i*.48+j*.32),dx=Math.cos(theta)*amp*.13+drift*Math.cos(angle)*flow,
            dy=Math.sin(theta)*amp*.13+drift*Math.sin(angle)*flow;
        const p={i:i,j:j,x:(i+.5+ox+dx)*sx,y:(j+.5+oy+dy)*sy};
        sites.push(p);byIndex.set(i+","+j,p);
    }
    const edges=[],seen=new Set(),key=p=>Math.round(p[0]*100)+","+Math.round(p[1]*100);
    function outside(a,b){
        return (a[0]<=.001&&b[0]<=.001)||(a[1]<=.001&&b[1]<=.001)
            ||(a[0]>=width-.001&&b[0]>=width-.001)||(a[1]>=height-.001&&b[1]>=height-.001);
    }
    function warp(p) {
        const x=p[0],y=p[1],u=x/sx,v=y/sy;
        const a=phase*.22*amp,warpAmount=.10+.18*bend+.05*variation;
        const dx=sx*warpAmount*(Math.sin(v*2.8+u*.64+a)+.38*Math.sin(u*3.7-v*1.4-a)),
            dy=sy*warpAmount*(Math.sin(u*2.5-v*.56-a)+.34*Math.sin(v*3.2+u*1.3+a));
        return [x+dx*Math.cos(angle)-dy*Math.sin(angle),y+dx*Math.sin(angle)+dy*Math.cos(angle)];
    }
    for(const p of sites){
        let poly=[[0,0],[width,0],[width,height],[0,height]];
        for(let j=p.j-2;j<=p.j+2&&poly.length;j++)for(let i=p.i-2;i<=p.i+2&&poly.length;i++){
            if(i===p.i&&j===p.j)continue;
            const q=byIndex.get(i+","+j);if(q)poly=clip(poly,p,q);
        }
        for(let i=0;i<poly.length;i++){
            const a=poly[i],b=poly[(i+1)%poly.length];
            if(outside(a,b)||Math.hypot(b[0]-a[0],b[1]-a[1])<.35)continue;
            const id=[key(a),key(b)].sort().join("|");
            if(seen.has(id))continue;seen.add(id);
            const points=[],n=clamp(Math.ceil(Math.hypot(b[0]-a[0],b[1]-a[1])/4),4,18);
            for(let k=0;k<=n;k++){
                const t=k/n;points.push(warp([a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t]));
            }
            const mid=points[Math.floor(n/2)],glint=.56+.44*(.5+.5*Math.sin(mid[0]/sx*.9+mid[1]/sy*1.37+phase*.51*amp));
            edges.push({points:points,glint:glint});
        }
    }
    return edges;
}
