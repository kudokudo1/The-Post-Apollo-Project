.pragma library
.import "SoulSnapGeometry.js" as Snap
function isLayer(l){return l?.storageType==="perspective3d";}
function stage(){return {version:1,role:"stage",x:.5,y:.56,scale:.55,yaw:35,pitch:-22,roll:0,fov:55,distance:5,width:364,depth:273,divX:8,divZ:6};}
function box(stageId){return {version:1,role:"box",stageId:stageId,x:0,y:0,z:0,width:100,height:100,depth:100};}
function plane(stageId){return {version:1,role:"plane",stageId:stageId,x:0,y:0,z:0,width:180,depth:180,divX:6,divZ:6};}
function between(v,lo,hi){return Number.isFinite(v)&&v>=lo&&v<=hi;}
function integer(v,lo,hi){return Number.isInteger(v)&&between(v,lo,hi);}
function exact(v,keys){return !!v&&Object.keys(v).sort().join(",")===keys.split(",").sort().join(",");}
function validRotation(v){
    const present=["rotationX","rotationY","rotationZ"].filter(k=>k in v);
    return present.length===0||present.length===3&&present.every(k=>between(v[k],-180,180));
}
function rotationKeys(v,keys){
    return exact(v,keys)||exact(v,keys+",rotationX,rotationY,rotationZ")&&validRotation(v);
}
// Right-handed local XYZ basis: intrinsic representation is Rz * Ry * Rx.
// The stage remains fixed; each primitive rotates independently at its own origin.
function rotate(v,p){
    const rad=Math.PI/180,ax=(v.rotationX??0)*rad,ay=(v.rotationY??0)*rad,az=(v.rotationZ??0)*rad;
    const cx=Math.cos(ax),sx=Math.sin(ax),cy=Math.cos(ay),sy=Math.sin(ay),cz=Math.cos(az),sz=Math.sin(az);
    const x=p[0],y=p[1]*cx-p[2]*sx,z=p[1]*sx+p[2]*cx;
    const a=x*cy+z*sy,b=y,c=-x*sy+z*cy;
    return [a*cz-b*sz,a*sz+b*cz,c];
}
function basis(v){return [[1,0,0],[0,1,0],[0,0,1]].map(p=>rotate(v,p));}
function primitiveOrigin(v){return v.role==="stage"?[0,0,0]:[v.x/50,v.y/50,v.z/50];}
function worldPoint(v,p){const o=primitiveOrigin(v);return rotate(v,p).map((n,i)=>n+o[i]);}
const cameraKeys=["yaw","pitch","roll","fov","distance"];
function validCameraPose(v){
    if(!v||!cameraKeys.every(k=>k in v))return false;
    const hasPan="panRight" in v||"panUp" in v;
    return integer(v.yaw,-180,180)&&integer(v.pitch,-89,89)&&integer(v.roll,-180,180)&&integer(v.fov,20,120)&&integer(v.distance,2,24)&&(!hasPan||[v.panRight,v.panUp].every(n=>between(n,-16,16)));
}
function cameraPose(v){
    const p={};for(const k of cameraKeys)p[k]=v[k];
    if("panRight" in v){p.panRight=v.panRight;p.panUp=v.panUp;}
    return p;
}
function withCameraPose(v,p){
    const n=Object.assign({},v);delete n.panRight;delete n.panUp;return Object.assign(n,p);
}
function validViews(v){
    if(!exact(v,"version,nextId,views")||v.version!==1||!integer(v.nextId,1,1000000)||!Array.isArray(v.views)||v.views.length>8)return false;
    const seen=[];
    for(const row of v.views){
        if(!exact(row,"id,pose")||!integer(row.id,1,v.nextId-1)||seen.includes(row.id)||!validCameraPose(row.pose)||!exact(row.pose,cameraKeys.join(",")+("panRight" in row.pose||"panUp" in row.pose?",panRight,panUp":"")))return false;
        seen.push(row.id);
    }return true;
}
function cameraViewEdit(v,action,id){
    if(!valid(v)||v.role!=="stage")return null;
    const bank=v.cameraViews??{version:1,nextId:1,views:[]},next=JSON.parse(JSON.stringify(bank)),n=Object.assign({},v);
    if(action==="add"){
        if(next.views.length>=8||next.nextId>=1000000)return null;
        id=next.nextId++;next.views.push({id,pose:cameraPose(v)});
    }else{
        const i=next.views.findIndex(r=>r.id===id);if(i<0)return null;
        if(action==="update")next.views[i]={id,pose:cameraPose(v)};
        else if(action==="remove")next.views.splice(i,1);
        else if(action==="recall")return {id,value:withCameraPose(v,next.views[i].pose)};
        else return null;
    }n.cameraViews=next;return valid(n)?{id,value:n}:null;
}
function valid(v){
    if(!v||v.version!==1)return false;
    if(v.role==="stage"){
        const suffix=("panRight" in v||"panUp" in v?",panRight,panUp":"")+("cameraViews" in v?",cameraViews":"");
        return exact(v,"version,role,x,y,scale,yaw,pitch,roll,fov,distance,width,depth,divX,divZ"+suffix)&&validCameraPose(v)&&(!("cameraViews" in v)||validViews(v.cameraViews))&&between(v.x,-2,3)&&between(v.y,-2,3)&&between(v.scale,.05,2)&&between(v.width,1,1000)&&between(v.depth,1,1000)&&integer(v.divX,1,64)&&integer(v.divZ,1,64);
    }
    if(v.role==="plane")return rotationKeys(v,"version,role,stageId,x,y,z,width,depth,divX,divZ")&&/^layer-[1-9][0-9]{0,8}$/.test(v.stageId)&&[v.x,v.y,v.z].every(n=>between(n,-1000,1000))&&[v.width,v.depth].every(n=>between(n,1,1000))&&integer(v.divX,1,64)&&integer(v.divZ,1,64);
    return v.role==="box"&&rotationKeys(v,"version,role,stageId,x,y,z,width,height,depth")&&/^layer-[1-9][0-9]{0,8}$/.test(v.stageId)&&[v.x,v.y,v.z].every(n=>between(n,-1000,1000))&&[v.width,v.height,v.depth].every(n=>between(n,1,1000));
}
function validLayer(l){if(!isLayer(l))return !("perspective3d" in l);return valid(l.perspective3d)&&Array.isArray(l.content)&&l.content.length===0&&(l.blendMode??"normal")==="normal"&&!l.protectAlpha&&!l.referenceLayer&&!["clipBaseId","mask","layerStyle","linkGroupId","coverageTint","halftoneRecipe","adjustment"].some(k=>k in l);}
function stageFor(layers,l){if(!isLayer(l))return null;const v=l.perspective3d;if(v.role==="stage")return l;return layers.find(s=>isLayer(s)&&s.id===v.stageId&&s.perspective3d.role==="stage")??null;}
function validBoard(layers){return layers.every(l=>validLayer(l)&&(!isLayer(l)||l.perspective3d.role==="stage"||!!stageFor(layers,l)));}
function spec(v){return valid(v)&&v.role==="stage"?Object.assign({},v,{mode:10,xy:true,xz:true,yz:true,objectScale:v.scale}):null;}
function snapSpec(stageRecord,target){
    const s=spec(stageRecord);if(!s||!valid(target))return null;
    // Plane targets expose their actual two tangent directions; boxes three.
    return Object.assign({},s,{localAxes:target.role==="plane"?[basis(target)[0],basis(target)[2]]:basis(target)});
}
function geometry(v,stageRecord,w,h){
    const s=spec(stageRecord),c=s&&Snap.perspectiveCamera(s,w,h);if(!c||!valid(v))return null;
    const rect=[-w*10,-h*10,w*10,h*10],edges=[],ground=[];
    function edge(a,b,arr){const p=Snap.projectedSegment(c,a,b,rect);if(p)arr.push(p);}
    if(v.role==="stage"||v.role==="plane"){
        const x=v.width/100,z=v.depth/100;
        for(let i=0;i<=v.divX;i++){const q=-x+2*x*i/v.divX;edge(worldPoint(v,[q,0,-z]),worldPoint(v,[q,0,z]),ground);}
        for(let i=0;i<=v.divZ;i++){const q=-z+2*z*i/v.divZ;edge(worldPoint(v,[-x,0,q]),worldPoint(v,[x,0,q]),ground);}
    }else{
        const lo=[-v.width/100,0,-v.depth/100],hi=[v.width/100,v.height/50,v.depth/100];
        for(let a=0;a<3;a++){const other=[0,1,2].filter(x=>x!==a);for(const b of [0,1])for(const d of [0,1]){let p=lo.slice(),q=lo.slice();q[a]=hi[a];p[other[0]]=q[other[0]]=b?hi[other[0]]:lo[other[0]];p[other[1]]=q[other[1]]=d?hi[other[1]]:lo[other[1]];edge(worldPoint(v,p),worldPoint(v,q),edges);}}
    }
    const lines=edges.length?edges:ground;if(!lines.length)return null;const all=[].concat(...lines),xs=all.map(p=>p[0]),ys=all.map(p=>p[1]);
    const origin=primitiveOrigin(v),axisLength=Math.max(.3,Math.min(2,(v.width??100)/70)),axes=[];
    for(let i=0;i<3;i++){const local=[0,0,0];local[i]=axisLength;const seg=Snap.projectedSegment(c,origin,worldPoint(v,local),rect);if(seg)axes.push({label:["X","Y","Z"][i],segment:seg});}
    let contact=[];
    if(v.role==="box"){
        const x=v.width/100,z=v.depth/100;
        const base=[[-x,0,-z],[x,0,-z],[x,0,z],[-x,0,z]].map(p=>worldPoint(v,p));
        // Only a true planar contact face. A tilted/floating box does not
        // receive an invented ground footprint.
        if(base.every(p=>Math.abs(p[1])<1e-7)){
            let poly=base;
            for(const [axis,limit,side] of [[0,-stageRecord.width/100,1],[0,stageRecord.width/100,-1],[2,-stageRecord.depth/100,1],[2,stageRecord.depth/100,-1]]){
                const next=[];for(let i=0;i<poly.length;i++){
                    const a=poly[i],b=poly[(i+1)%poly.length],inA=side*(a[axis]-limit)>=0,inB=side*(b[axis]-limit)>=0;
                    if(inA)next.push(a);
                    if(inA!==inB){const t=(limit-a[axis])/(b[axis]-a[axis]);next.push(a.map((n,j)=>n+(b[j]-n)*t));}
                }poly=next;
            }
            const points=poly.map(p=>Snap.cameraPoint(c,p));if(points.length>=3&&points.every(p=>p[2]>c.near))contact=points.map(p=>Snap.imagePoint(c,p));
        }
    }
    return {edges:edges,ground:ground,axes:axes,contact:contact,horizon:v.role==="stage"?Snap.perspectiveHorizon(c,w,h):null,bounds:[Math.min(...xs),Math.min(...ys),Math.max(...xs),Math.max(...ys)]};
}
// Hit the actual projected wire or convex primitive silhouette, never the
// rectangular resize box. Stage is a grid reference: its empty cells do not
// swallow normal artwork selection.
function hitGeometry(g,point,tolerance,interior=false){
    if(!g||!Array.isArray(point)||!point.every(Number.isFinite)||!Number.isFinite(tolerance)||tolerance<0)return false;
    const segments=g.edges.concat(g.ground),sq=tolerance*tolerance;
    for(const [a,b] of segments){const dx=b[0]-a[0],dy=b[1]-a[1],len=dx*dx+dy*dy;if(len<1e-12)continue;const t=Math.max(0,Math.min(1,((point[0]-a[0])*dx+(point[1]-a[1])*dy)/len)),x=a[0]+dx*t,y=a[1]+dy*t;if((point[0]-x)**2+(point[1]-y)**2<=sq)return true;}
    if(!interior)return false;
    const points=segments.flat().sort((a,b)=>a[0]-b[0]||a[1]-b[1]);
    function cross(a,b,c){return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);}
    const hull=[];
    for(const p of points){while(hull.length>=2&&cross(hull[hull.length-2],hull[hull.length-1],p)<=0)hull.pop();hull.push(p);}
    const lower=hull.length;for(let i=points.length-2;i>=0;i--){const p=points[i];while(hull.length>lower&&cross(hull[hull.length-2],hull[hull.length-1],p)<=0)hull.pop();hull.push(p);}if(hull.length>1)hull.pop();
    return hull.length>=3&&hull.every((a,i)=>cross(a,hull[(i+1)%hull.length],point)>=-1e-8);
}
function localVertices(v){
    if(!valid(v)||v.role==="stage")return [];
    const x=v.width/100,z=v.depth/100,Y=v.role==="plane"?[0]:[0,v.height/50],out=[];
    for(const a of [-x,x])for(const b of Y)for(const c of [-z,z])out.push([a,b,c]);
    return out;
}
function lowestY(v){const points=localVertices(v);return points.length?Math.min(...points.map(p=>worldPoint(v,p)[1]))*50:null;}
function ground(v){
    const points=localVertices(v);if(!points.length)return null;
    const localMin=Math.min(...points.map(p=>rotate(v,p)[1]))*50;
    const n=Object.assign({},v,{y:Math.abs(localMin)<1e-8?0:-localMin});return valid(n)?n:null;
}
function drag(v,stageRecord,w,h,dx,dy,handle){
    if(!valid(v)||!valid(stageRecord)||![w,h,dx,dy].every(Number.isFinite)||w<=0||h<=0)return null;
    const n=Object.assign({},v),clamp=(x,lo,hi)=>Math.max(lo,Math.min(hi,x));
    if(handle==="move"){
        if(v.role==="stage"){n.x=clamp(v.x+dx/w,-2,3);n.y=clamp(v.y+dy/h,-2,3);}
        else {
            // Exact screen ray intersects the object's true horizontal ground
            // plane. Translating in that plane is independent of page zoom.
            const c=Snap.perspectiveCamera(spec(stageRecord),w,h),world=[v.x/50,v.y/50,v.z/50],p=Snap.imagePoint(c,Snap.cameraPoint(c,world));
            const eye=c.eye;
            function onPlane(u){const a=(u[0]-c.center[0])/c.focal,b=-(u[1]-c.center[1])/c.focal,d=c.forward.map((q,i)=>q+c.right[i]*a+c.up[i]*b);if(Math.abs(d[1])<1e-7)return null;const t=(world[1]-eye[1])/d[1];return t>c.near?eye.map((q,i)=>q+t*d[i]):null;}
            const at=onPlane([p[0]+dx,p[1]+dy]);if(!at)return null;n.x=clamp(at[0]*50,-1000,1000);n.z=clamp(at[2]*50,-1000,1000);
        }
    }else if(handle==="vertical"){
        // Project the object's actual world-up line. Resolve the pointer
        // movement onto that image line, then invert the perspective
        // projection to obtain a true Y coordinate (not page translation).
        if(v.role==="stage")return null;
        const c=Snap.perspectiveCamera(spec(stageRecord),w,h),world=primitiveOrigin(v),P=Snap.cameraPoint(c,world);
        if(P[2]<=c.near)return null;
        const pixel=Snap.imagePoint(c,P),derivative=[c.focal*c.right[1]+(c.center[0]-pixel[0])*c.forward[1],-c.focal*c.up[1]+(c.center[1]-pixel[1])*c.forward[1]],norm=Math.hypot(...derivative);
        if(norm<1e-8)return null;const D=derivative.map(n=>n/norm),along=dx*D[0]+dy*D[1],q=[pixel[0]+D[0]*along,pixel[1]+D[1]*along];
        const a=[c.right[1],c.up[1],c.forward[1]],uv=[(q[0]-c.center[0])/c.focal,-(q[1]-c.center[1])/c.focal],den=[uv[0]*a[2]-a[0],uv[1]*a[2]-a[1]],k=Math.abs(den[0])>Math.abs(den[1])?0:1;
        if(Math.abs(den[k])<1e-9)return null;const t=(P[k]-uv[k]*P[2])/den[k];if(P[2]+t*a[2]<=c.near)return null;
        n.y=clamp(v.y+t*50,-1000,1000);
    }else {
        const g=geometry(v,stageRecord,w,h);if(!g)return null;const b=g.bounds,sx=handle.includes("l")?-1:handle.includes("r")?1:0,sy=handle.includes("t")?-1:handle.includes("b")?1:0;
        if(!sx&&!sy)return null;const bw=Math.max(1,b[2]-b[0]),bh=Math.max(1,b[3]-b[1]),ratio=((sx?sx*dx/bw:0)+(sy?sy*dy/bh:0))/(Math.abs(sx)+Math.abs(sy));
        if(v.role==="stage")n.scale=clamp(v.scale*(1+ratio),.05,2);
        else for(const key of v.role==="plane"?["width","depth"]:["width","height","depth"])n[key]=clamp(v[key]*(1+ratio),1,1000);
    }
    return valid(n)?n:null;
}
