.pragma library
.import "CreationStationMaterialRelief.js" as R

// A closed, deforming geometric liquid specimen, not a height-map slab.
// Analytic radial surface, actual 3D droplet meshes, local lighting and
// rim coloration. No claim of fluid-volume simulation or refraction.
function build(layer,settings,motion) {
    const s=R.normalize(settings);
    if(!s||!R.validLayer(layer)||layer.pattern!=="waves")return null;
    const m=motion?R.normalizeWater(motion):Object.assign({},R.waterDefaults,{phase:0});
    if(!m)return null;
    const phase=m.phase*Math.PI*2,amp=m.amplitude/100,flow=m.flow/100,
        deformation=R.clamp(s.height/100*amp*(layer.strength/1000)*1.4,-1,1),density=layer.density/1000,light=R.direction(s.lightAngle,s.lightElevation),
        view=R.direction(90,90-s.tilt),gloss=s.gloss/100,
        tint=R.pigment(layer.tintHue,.70,.83),mixTint=layer.tintStrength/1000*.40;
    const blue=[.055,.40,.67].map((c,i)=>R.mix(c,tint[i],mixTint)),
        cyan=[.15,.80,.93],navy=[.025,.15,.36],elements=[],droplets=[],meshes=[];
    function pos(theta,phi){
        const st=Math.sin(theta),ct=Math.cos(theta),u=phi-phase*.46-layer.angle*Math.PI/180;
        const lobe=(.12+.19*density)*Math.exp(-Math.pow((theta-.95)/.43,2))*Math.max(0,Math.cos(u))**4;
        const r=.88+deformation*(.15*R.mix(Math.sin(2*phi-phase*.57),Math.sin(3*phi-phase*.57),density)*st*st+
            .095*Math.sin(theta*4+phi*2+phase*.48)*st+
            .075*Math.sin(5*phi-theta*2-phase*.28)*st*st+lobe);
        const drift=deformation*.075*Math.sin(phase*.37+theta*2)*st;
        return R.vector(r*st*Math.cos(phi)+drift,r*st*Math.sin(phi),r*ct*(1+.08*deformation));
    }
    function outward(pos,theta,phi){
        const epsilon=.002,t=R.clamp(theta,epsilon,Math.PI-epsilon);
        const p=R.sub(pos(t+epsilon,phi),pos(t-epsilon,phi)),
            q=R.sub(pos(t,phi+epsilon),pos(t,phi-epsilon));
        return R.unit(R.cross(p,q));
    }
    function bodyColor(n,p,theta,phi,drop){
        const wave=Math.sin(theta*5.1/(layer.scale/100)+phi*2+phase*.37*flow+.68*(layer.bend/1000)*Math.sin(phi*3-phase*.28)),
            band=R.smooth(R.clamp((wave+.38)/1.17,0,1));
        const ridge=Math.pow(Math.max(0,Math.sin(3*phi-phase*.57)*Math.sin(theta)),8)*Math.abs(deformation)*.70;
        let pigment=blue.map((c,i)=>R.mix(R.mix(R.mix(navy[i],c,.46),cyan[i],drop?.45:band*.90),[.78,.97,1][i],drop?0:ridge));
        const diffuse=Math.max(0,R.dot(n,light)),rim=Math.pow(1-Math.max(0,R.dot(n,view)),2.3),
            H=R.unit(R.vector(light.x+view.x,light.y+view.y,light.z+view.z)),
            spec=Math.pow(Math.max(0,R.dot(n,H)),R.mix(12,90,gloss))*gloss*1.45;
        return pigment.map((c,i)=>R.clamp(c*(.48+.62*diffuse)+rim*[.21,.62,.70][i]+spec,0,1));
    }
    function mesh(point,nTheta,nPhi,part,center){
        const rows=[];
        for(let j=0;j<=nTheta;j++){
            const row=[];
            for(let i=0;i<=nPhi;i++){
                const theta=j*Math.PI/nTheta,phi=i*Math.PI*2/nPhi,
                    p=point(theta,phi),n=center?R.unit(R.sub(p,center)):outward(point,theta,phi);
                row.push({p:p,n:n,ink:bodyColor(n,p,theta,phi,part!=="body")});
            }
            rows.push(row);
        }
        function face(a,b,c){
            const p=[a.p,b.p,c.p],normal=R.normal(p[0],p[1],p[2]);
            if(Math.hypot(normal.x,normal.y,normal.z)<.01||R.dot(normal,view)<-.04)return;
            const pts=p.map(v=>R.project(v,s.tilt)),ink=[a.ink,b.ink,c.ink];
            elements.push({kind:"facet",bodyPart:part,points:pts,vertices:p,normal:normal,
                smoothNormals:[a.n,b.n,c.n],depth:(pts[0].depth+pts[1].depth+pts[2].depth)/3,
                vertexColors:ink.map(R.colorString),color:R.colorString([0,1,2].map(i=>(ink[0][i]+ink[1][i]+ink[2][i])/3))});
        }
        for(let j=0;j<nTheta;j++)for(let i=0;i<nPhi;i++){
            const a=rows[j][i],b=rows[j+1][i],c=rows[j+1][i+1],d=rows[j][i+1];
            face(a,b,c);face(a,c,d);
        }
        meshes.push({part:part,rows:rows.map(row=>row.map(v=>v.p))});
    }
    mesh(pos,24,40,"body",null);
    // Small closed geometric droplets trace distinct curved paths. Their
    // positions evolve independently and cannot be confused with 2D dots.
    for(let k=0;k<6;k++){
        const basePhi=k*2.399+R.hash(k+31,layer.seed)*.45,
            az=basePhi+phase*.12*(.3+.7*flow),el=.38*Math.sin(basePhi*1.8+phase*.19),
            radius=1.10+.12*amp*Math.sin(phase*.31+basePhi),
            c=R.vector(radius*Math.cos(az)*Math.cos(el),radius*Math.sin(az)*Math.cos(el),radius*Math.sin(el)),
            r=.047+.042*R.hash(k+61,layer.seed);
        droplets.push({center:c,radius:r});
        // Rounded tapered droplets align their long axis to the curved
        // flow path. The actual point derivatives give their normals.
        const ex=R.vector(Math.cos(az),Math.sin(az),0),ey=R.vector(0,0,-1),
            ez=R.vector(-Math.sin(az),Math.cos(az),0);
        mesh((theta,phi)=>{
            const ct=Math.cos(theta),st=Math.sin(theta)*(1-.22*ct),x=r*st*Math.cos(phi),y=r*st*Math.sin(phi),z=r*ct*1.35;
            return R.vector(c.x+ex.x*x+ey.x*y+ez.x*z,c.y+ex.y*x+ey.y*y+ez.y*z,c.z+ex.z*x+ey.z*y+ez.z*z);
        },7,12,"droplet-"+k,null);
    }
    elements.sort((a,b)=>a.depth-b.depth);
    const bounds={minX:Infinity,minY:Infinity,maxX:-Infinity,maxY:-Infinity};
    R.movingBounds(bounds,-1.39,-1.39,1.39,1.39,-1.39,1.39,s.tilt);
    return {elements:elements,liquidBody:true,meshes:meshes,droplets:droplets,strands:[],bounds:bounds,waterPhase:m.phase};
}
