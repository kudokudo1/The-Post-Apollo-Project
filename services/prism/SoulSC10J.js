.pragma library
// SC10J accepted motion; source-derived, no geometric changes.
const SoulMotion = (() => {
 const base = [[32,68],[18,68,7,57,8,44.5],[8.6,36,15,31,11,23],[17,25,21,30,17,35],[26,27,12.5,24,18,15],[21.5,9,26.5,7,30,6],[25,12,23,17,26,20],[29,23,39,8,30,-2],[25.5,-7,27,-9,29.5,-11],[32,-13,32.8,-15,30.5,-18.5],[35.5,-16.1,39,-14.2,37,-10.5],[35,-6.8,40.5,-1,45,5],[51.75,14,50,19,46,27],[40,35,43.5,38,47.5,37],[51.5,36,45,25,55,20],[50,32,55.6,35.8,57,44.5],[59.1,57.55,45.5,68,32,68]];
 const clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
 const smooth=x=>{x=clamp(x,0,1);return x*x*(3-2*x)};
 const mix=(a,b,u)=>a+(b-a)*u;
 // A smooth spatial flow, not a sequence of tongue poses. Each original
 // contour point sees the same field at the same position, so neighboring
 // walls move together while preserving their distinct shapes.
 const duration=2.6, tau=2*Math.PI;
 // One upward current; the neighboring hooks share the same crest envelope.
 const wavePhase=(t,y)=>t*tau-(68-y)*0.15;
 const phrase=t=>wavePhase(t,17)+0;
 const hookPulse=t=>.5+.5*Math.sin(phrase(t));
 const bell=(x,c,w)=>Math.exp(-Math.pow((x-c)/w,2));
 function field(x,y,t,amount,idle,bx,by){
   const up=smooth((47-y)/45), root=smooth((68-y)/30), phase=t*tau;
   const p=wavePhase(t,y);
   const left=bell(x,15,9), right=bell(x,52,11), middle=bell(x,24,8);
   const wave=(2.8+1.1*up)*Math.sin(p)+.32*Math.sin(2*p-.5);
   // Wrap the same rising wave around the bowl, fading toward the face.
   const side=smooth(Math.abs(x-32)/22), bowl=smooth((y-37)/22);
   const lower=bowl*(.25+.75*side);
   const arc=1.0*Math.sin((45-y)*.19)*up;
   // Opposing sickle hooks, strongest close to the respective tip.
   const hook=.55+.45*Math.sin(phrase(t));
   const lowHook=4.4*bell(x,11,6)*bell(y,23,8)*hook;
   const midHook=-7.4*bell(x,27,7.5)*bell(y,9,11)*hook;
   // Independent middle-tip contour: retains its character at moderate wave strength.
   const shapeStrength=smooth(amount/.65);
   const tipHook=-2.5*bell(x,29,4.4)*bell(y,6,4.8)*(.72+.28*Math.sin(phrase(t)));
   const crest=mix(.5+.5*Math.sin(p+.9),hookPulse(t),.68);
   const lift=(3.4*bell(x,11,7)*bell(y,23,10)+2.5*bell(x,55,7)*bell(y,20,10))*crest*root;
   const idleX=idle?root*(wave*(.55+.45*up)+arc)*(1-.62*bowl)+lowHook+lower*.65*Math.sin(p):0;
   const idleY=idle?-(1.2*up+.7*bell(y,21,11)*(left+right)/(1+left+right))*root+.38*root*Math.sin(p+.7)+lower*.32*Math.sin(p)-lift:0;
   return [x+amount*(idleX+(.18+7.5*up)*bx)+(idle?shapeStrength*(midHook+tipHook):0),y+amount*(idleY+2.0*up*by)];
 }
 function points(t,bx=0,by=0,amount=1,idle=true){
   t=Number.isFinite(t)?t:0;bx=clamp(Number.isFinite(bx)?bx:0,-1.65,1.65);by=clamp(Number.isFinite(by)?by:0,-1.65,1.65);amount=clamp(amount,0,1);
   const map=p=>field(p[0],p[1],t,amount,idle,bx,by), a=[map(base[0])];
   const shape=idle?smooth(amount/.45):0;
   const cubic=(p,b,c,d,v)=>{const u=1-v;return p.map((x,j)=>u*u*u*x+3*u*u*v*b[j]+3*u*v*v*c[j]+v*v*v*d[j]);};
   // The two near-tip control handles rotate together; their angular order is preserved.
   // Sample the existing upward crest at the middle tip. A single sinusoid avoids
   // the extra easing acceleration of smooth(sine), and a reduced excursion
   // keeps the hook from abruptly switching between its two extreme shapes.
   const tipPhase=phrase(t);
   const release=.14+.68*(.5-.5*Math.sin(tipPhase));
   const tip=[mix(13,23,release),mix(7,5,release)];
   // Tilt both terminal handles upward together near the outward arch.
   const turn=(release*140+28*smooth((.82-release)/.68))*Math.PI/180;
   const handle=(dx,dy,len)=>{const a=Math.atan2(dy,dx)+turn,r=mix(Math.hypot(dx,dy),len,release);return [tip[0]+r*Math.cos(a),tip[1]+r*Math.sin(a)];};
   const outer=[[18,15],[mix(23,20,release),mix(9,10,release)],handle(5,-3,4),tip];
   const inner=[tip,handle(1,-9,4),[mix(28,28,release),mix(1,8,release)],[26,20]];
   // Same displacement profile on both walls, including the lower inner wall.
   // Smoothly release into adjacent contours at the two root junctions.
   function middleMap(native,i,v){
     const [x,y]=native, own=map(native);
     const ref=[19,7], apex=map(ref), axis=[22,y], local=map(axis);
     const terminal=smooth((15-y)/8);
     const common=local.map((z,j)=>mix(z-axis[j],apex[j]-ref[j],terminal));
     const follow=smooth((27-y)/11);
     const root=i===4?smooth(v):i===7?smooth(1-v):1;
     const w=shape*follow*root*1;
     return own.map((z,j)=>mix(z,native[j]+common[j],w));
   }
   // Follow the middle arch's lateral excursion with both lower-left walls.
   function lowerLeftRaw(i,v,phase,px,py){
     const p=base[i-1].slice(-2),s=base[i],b=s.slice(0,2),c=s.slice(2,4),d=s.slice(4,6);
     const q=cubic(p,b,c,d,v),u=i===2?v:1-v;
     const envelope=smooth(u)*(.55+.45*u);
     const crest=.5+.5*Math.sin(phrase(phase)),w=amount*crest;
     const target=cubic(...(i===2?[p,b,[4,24],[10,21]]:[[10,21],[6.2,23.0],[11.5,29],d]),v);
     const local=smooth(amount/.65)*crest;
     const native=q.map((a,j)=>mix(a,target[j],local));
     const z=field(native[0],native[1],phase,amount,idle,px,py);
     const clearance=16*u*u*(1-u)*(1-u);
     return [z[0]+w*(-.65*envelope-1.6*clearance),z[1]-w*.65*envelope];
   }
   function neighborX(phase){
     const p=base[3].slice(-2),s=base[4],v=.5;
     const native=cubic(p,s.slice(0,2),s.slice(2,4),s.slice(4,6),v);
     const [x,y]=native,own=field(x,y,phase,amount,idle,0,0);
     const ref=[19,7],apex=field(...ref,phase,amount,idle,0,0),axis=[22,y],local=field(...axis,phase,amount,idle,0,0);
     const terminal=smooth((15-y)/8),common=mix(local[0]-axis[0],apex[0]-ref[0],terminal);
     const w=shape*smooth((27-y)/11)*smooth(v);
     return mix(own[0],x+common,w);
   }
   const midSwing=(neighborX(t)-neighborX(t+.5))*.5;
   const bodyCenter=(phase,u)=>(lowerLeftRaw(2,u,phase,0,0)[0]+lowerLeftRaw(3,1-u,phase,0,0)[0])*.5;
   const bodyU=.65;
   const ownSwing=(bodyCenter(t,bodyU)-bodyCenter(t+.5,bodyU))*.5;
   const sharedDodge=1*(midSwing-ownSwing);
   // Local width control: measure the paired lower walls at the lower arch.
   // Tuck only the outside wall, with a smooth zero-slope window at both ends.
   const lowerWidth=lowerLeftRaw(3,.75,t,0,0)[0]-lowerLeftRaw(2,.25,t,0,0)[0];
   const lowerTuck=amount*1.65*(.18+.82*smooth((lowerWidth-6.5)/3));
   // The right tongue tracks the adjacent tall arch's actual sideways wave.
   // Apply a common displacement to the paired walls, with a little extra outward room.
   function rightRaw(i,v,phase,px,py){
     const p=base[i-1].slice(-2),s=base[i],q=cubic(p,s.slice(0,2),s.slice(2,4),s.slice(4,6),v);
     const u=i===14?v:1-v, envelope=smooth(u)*(.55+.45*u), clearance=16*u*u*(1-u)*(1-u);
     const w=amount*hookPulse(phase), z=field(...q,phase,amount,idle,px,py);
     return [z[0]+w*(-.3*envelope+1.4*clearance),z[1]-.85*w*envelope];
   }
   function rightNeighbor(phase){
     const s=base[12],q=cubic(base[11].slice(-2),s.slice(0,2),s.slice(2,4),s.slice(4,6),.83);
     return field(...q,phase,amount,idle,0,0)[0];
   }
   const rightU=.62;
   const rightBody=phase=>(rightRaw(14,rightU,phase,0,0)[0]+rightRaw(15,1-rightU,phase,0,0)[0])*.5;
   const rightSwing=(rightNeighbor(t)-rightNeighbor(t+.5))*.5;
   const rightOwn=(rightBody(t)-rightBody(t+.5))*.5;
   const rightDodge=1*(rightSwing-rightOwn);
   // Keep the attack and crest; let the paired tip unwind more slowly on the falling half.
   function rightCurlPulse(t){
     const p=phrase(t)-Math.PI/2;
     const q=Math.atan2(Math.sin(p),Math.cos(p));
     const release=q;
     return .5+.5*Math.cos(release);
   }
   function rightFinal(i,v){
     const u=i===14?v:1-v, envelope=smooth(u)*(.55+.45*u),w=amount*hookPulse(t);
         const rz=rightRaw(i,v,t,bx,by);
         const body=smooth(u/rightU)*smooth((1-u)/(1-rightU));
         const crestLift=0.75*w*envelope;
         // Paired terminal sweep: start the bend lower on both walls, then deepen the left/up curl at the crest.
         const curl = Math.min(amount/.75,1)*(1-.20*smooth((amount-.75)/.25))*Math.pow(rightCurlPulse(t),2);
         const dx=curl*((16*Math.pow(u,3)+8*Math.pow(u,6))*(1-u)-2.2*Math.pow(u,8));
         const dy=-0.7*curl*Math.pow(u,8);
         return [rz[0]+rightDodge*body+0.6*w*envelope+(i===14?0.2*w*body:0)+dx,rz[1]-crestLift+dy];
   }
   for(let i=1;i<base.length;i++){
     const p=base[i-1].slice(-2),s=base[i],b=s.slice(0,2),c=s.slice(2,4),d=s.slice(4,6);
     const at=v=>{const q=cubic(p,b,c,d,v);if(i===5||i===6){const u=i===5?v:1-v;const z=cubic(...(i===5?outer:inner),v);const native=q.map((x,j)=>mix(x,z[j],shape));return middleMap(native,i,v);}if(i===4||i===7)return middleMap(q,i,v);
       // Shared late crest, paired contour displacement for both lower tips.
       if(idle&&(i===2||i===3||i===14||i===15)){
         const u=(i===2||i===14)?v:1-v;
         const envelope=smooth(u)*(.55+.45*u);
         const left=i===2||i===3;
         const crest=left?.5+.5*Math.sin(phrase(t)):hookPulse(t), w=amount*crest;
         const target=left?cubic(...(i===2?[p,b,[4, 24],[10,21]]:[[10,21],[6.2,23.0],[11.5,29],d]),v):q;
         const local=left?smooth(amount/.65)*crest:w;
         const z=map(q.map((a,j)=>mix(a,target[j],local)));
         const clearance=16*u*u*(1-u)*(1-u);
         if(left){
           const z=lowerLeftRaw(i,v,t,bx,by);
           const body=smooth(u/bodyU)*smooth((1-u)/(1-bodyU));
           const lowerWindow=u<.72?Math.sin(Math.PI*u/.72)**2:0;
           const upperWindow=u>.28&&u<.92?Math.sin(Math.PI*(u-.28)/.64)**2:0;
           const tuck=i===2?lowerTuck*(lowerWindow+.42*upperWindow):0;
           const outward=i===2?amount*(.65+.35*crest)*0.85*lowerWindow:0;
           return [z[0]+sharedDodge*body+tuck-outward,z[1]];
         }
         const rz=rightFinal(i,v);
         // Rotate the terminal region as a coordinated pair; preserve the lower arch.
         const pivotU=0.8, l=rightFinal(14,pivotU),r=rightFinal(15,1-pivotU);
         const pivot=l.map((z,j)=>(z+r[j])*.5);
         const h=Math.min(amount/.75,1)*(1-.20*smooth((amount-.75)/.25))*Math.pow(rightCurlPulse(t),1.6);
         const wTip=smooth((u-.48)/.42);
         const angle=-60*Math.PI/180*h*wTip*(1-.75*smooth(Math.max(0,bx)/1.65)*smooth((amount-.45)/.55)), co=Math.cos(angle),si=Math.sin(angle);
         const X=rz[0]-pivot[0],Y=rz[1]-pivot[1];
         return [pivot[0]+co*X-si*Y+4.5*h*wTip,pivot[1]+si*X+co*Y-2.5*h*wTip];
       }return map(q);};
     const tangent=v=>{const e=1e-5,l=Math.max(0,v-e),r=Math.min(1,v+e),q=at(l),z=at(r);return z.map((x,j)=>(x-q[j])/(r-l));};
     const n=8;for(let j=0;j<n;j++){const l=j/n,r=(j+1)/n,q=at(l),z=at(r),v=tangent(l),w=tangent(r),f=(r-l)/3;a.push([...q.map((x,k)=>x+f*v[k]),...z.map((x,k)=>x-f*w[k]),...z]);}
   }
   // Match the middle ribbon to its neighboring curve tangents.
   if(shape>0){
     const align=(i,side)=>{const p=a[i].slice(4,6), incoming=a[i].slice(2,4),outgoing=a[i+1].slice(0,2);const v=p.map((x,j)=>x-incoming[j]),w=outgoing.map((x,j)=>x-p[j]);const nv=Math.hypot(...v),nw=Math.hypot(...w);if(nv<1e-8||nw<1e-8)return;
       if(side==='out')a[i+1].splice(0,2,...p.map((x,j)=>x+v[j]/nv*nw*.65));
       else a[i].splice(2,2,...p.map((x,j)=>x-w[j]/nw*nv*.65));
     };align(32,'out');align(48,'in');

   }
   a[a.length-1].splice(4,2,...a[0]);return a;
 }
 function contour(t,bx=0,by=0,amount=1,idle=true){const a=points(t,bx,by,amount,idle);return 'M'+a[0].map(n=>n.toFixed(3)).join(' ')+' '+a.slice(1).map(s=>'C'+s.map(n=>n.toFixed(3)).join(' ')).join(' ')+' Z';}
 function step(state,dx,dy,dt,drag=false){
  dt=clamp(Number.isFinite(dt)?dt:0,.001,.05);dx=Number.isFinite(dx)?dx:0;dy=Number.isFinite(dy)?dy:0;
  const gain=drag?1.65:1, response=drag?400:650;
  const tx=gain*Math.tanh(dx/dt/response),ty=gain*Math.tanh(dy/dt/response);
  const k=1-Math.exp(-dt/(dx||dy?(drag?.022:.035):.095));
  return {x:clamp(state.x+(tx-state.x)*k,-1.65,1.65),y:clamp(state.y+(ty-state.y)*k,-1.65,1.65)};
 }
 return {contour,points,step,base,field,duration};
})();


// SC10H: anchored, paired-section arc-length deformation.
// Input is the preserved SC9BJ contour; this stage does not replace its idle/drag engine.
const SoulSpine=(()=>{
 const regions={left:[8,16,24],middle:[24,40,56],top:[56,72,96],right:[104,112,120]};
 const clamp=(x,a,b)=>Math.max(a,Math.min(b,x)),smooth=x=>{x=clamp(x,0,1);return x*x*(3-2*x)},add=(a,b)=>[a[0]+b[0],a[1]+b[1]],sub=(a,b)=>[a[0]-b[0],a[1]-b[1]],mul=(a,s)=>[a[0]*s,a[1]*s],lerp=(a,b,t)=>add(a,mul(sub(b,a),t)),norm=a=>Math.hypot(...a),rot=(p,t)=>[p[0]*Math.cos(t)-p[1]*Math.sin(t),p[0]*Math.sin(t)+p[1]*Math.cos(t)];
 function flat(a){const v=[];for(let i=0;i<a.length-1;i++)v.push(i?a[i].slice(4,6):a[0].slice(),a[i+1].slice(0,2),a[i+1].slice(2,4));return v;}
 function pack(v){const a=[v[0].slice()];for(let i=0;i<v.length/3;i++)a.push([...v[3*i+1],...v[3*i+2],...v[(3*i+3)%v.length]]);return a;}
 function cubic(v,i,t){const a=v[i*3],b=v[i*3+1],c=v[i*3+2],d=v[(i*3+3)%v.length],q=1-t;return [0,1].map(k=>q*q*q*a[k]+3*q*q*t*b[k]+3*q*t*t*c[k]+t*t*t*d[k]);}
 function wall(v,start,end,reverse){const n=end-start,K=8,steps=n*K,dist=[0],p=[];for(let j=0;j<=steps;j++){const k=reverse?n-j/K:j/K,i=Math.min(n-1,Math.floor(k));p.push(cubic(v,start+i,k-i));if(j)dist.push(dist[j-1]+norm(sub(p[j],p[j-1])));}const total=dist[steps]||1;
 return {at(u){let d=clamp(u,0,1)*total,lo=0,hi=steps;while(hi-lo>1){const m=(lo+hi)>>1;if(dist[m]<=d)lo=m;else hi=m;}return lerp(p[lo],p[hi],(d-dist[lo])/(dist[hi]-dist[lo]||1));},u(i,t){const j=clamp((reverse?end-i-t:i+t-start)*K,0,steps),k=Math.min(steps-1,Math.floor(j));return (dist[k]+(dist[k+1]-dist[k])*(j-k))/total;}};}
 function model(v,name){const [a,b,e]=regions[name],l=wall(v,a,b,false),r=wall(v,b,e,true);return {l,r,center:u=>mul(add(l.at(u),r.at(u)),.5)};}
 const N=64, tau=2*Math.PI;
 function rig(m,t,amount,ext,bend,width,name){const rate={left:.060,middle:.037,top:.038,right:.054}[name],phase=t*tau-7.65,old=[],next=[],angles=[],widths=[];let L=0,newL=0;
  for(let j=0;j<=N;j++)old.push(m.center(j/N));next.push(old[0].slice());angles.push(0);widths.push(1);
  // Integrate along the spine: stretch changes each local arc increment, not its absolute position.
  // Shared phase and root envelope feed all tongues continuously, with no discontinuous reset.
  const terminal=sub(old[N],old[N-1]);
  const heading=Math.atan2(terminal[0],-terminal[1]);
  const apex=.5+.5*Math.sin(phase);
  const active=(name==='middle'||name==='top')?smooth(amount/.5)*Math.min(1,ext)*smooth(apex):0;
  const correction=-heading*active*(name==='middle'?.88:.95);
  function controls(u){const root=smooth(u/.32),p=phase+(1-u)*1.15;return {strain:amount*ext*rate*root*(.62+.38*Math.sin(p)),angle:amount*bend*.065*root*Math.sin(p)+correction*smooth((u-.66)/.34),width:1+width*root*(1-u)*.13};}
  for(let j=1;j<=N;j++){const u=(j-.5)/N,c=controls(u),delta=sub(old[j],old[j-1]),d=rot(mul(delta,1+c.strain),c.angle);L+=norm(delta);newL+=norm(d);next.push(add(next[j-1],d));let a=controls(j/N);angles.push(a.angle);widths.push(a.width);}
  // Smooth displacement interpolation; exactly anchored at the root. Both walls share this mapping.
  const offsets=next.map((p,i)=>sub(p,old[i]));
  function interp(arr,u){const x=clamp(u,0,1)*N,i=Math.min(N-1,Math.floor(x)),f=x-i;return lerp(arr[i],arr[i+1],f);}
  function scalar(arr,u){const x=clamp(u,0,1)*N,i=Math.min(N-1,Math.floor(x));return arr[i]+(arr[i+1]-arr[i])*(x-i);}
  function warp(p,u){if(u<=0)return p;const c=m.center(u),d=interp(offsets,u),ang=scalar(angles,u),w=scalar(widths,u);return add(add(c,d),mul(rot(sub(p,c),ang),w));}
  return {warp,old,next,L,newL,controls};
 }
 function fairRight(v,amount){
  const o=v.map(p=>p.slice()),[start,mid,end]=regions.right;
  const blend=.32*smooth(amount/.25);
  // Fair both walls at the same time, with fixed root and tip anchors.
  for(const [a,b] of [[start,mid],[mid,end]]){
   const n=b-a, P=Array.from({length:n+1},(_,j)=>v[3*(a+j)].slice());
   const Q=P.map((p,j)=>j===0||j===n?p.slice():lerp(p,mul(add(P[j-1],P[j+1]),.5),blend*Math.sin(Math.PI*j/n)**.7));
   const d0=mul(sub(v[3*a+1],P[0]),3),dn=mul(sub(P[n],v[3*(b-1)+2]),3);
   // Match the adjacent untouched wall at each root; retain the pointed terminal tangents.
   function aligned(d,ref){const length=norm(ref);return length>1e-9?mul(ref,norm(d)/length):d;}
   const m0=a===start?aligned(d0,sub(P[0],v[3*(a-1)+2])):d0;
   const mn=b===end?aligned(dn,sub(v[3*b+1],P[n])):dn;
   const diag=Array(n-1).fill(4),rhs=[];
   for(let j=1;j<n;j++){let r=mul(sub(Q[j+1],Q[j-1]),3);if(j===1)r=sub(r,m0);if(j===n-1)r=sub(r,mn);rhs.push(r);}
   for(let j=1;j<n-1;j++){const f=1/diag[j-1];diag[j]-=f;rhs[j]=sub(rhs[j],mul(rhs[j-1],f));}
   const M=Array(n+1);M[0]=m0;M[n]=mn;
   for(let j=n-1;j>=1;j--)M[j]=mul(j===n-1?rhs[j-1]:sub(rhs[j-1],M[j+1]),1/diag[j-1]);
   for(let j=0;j<n;j++){const i=3*(a+j);o[i]=Q[j];o[i+1]=add(Q[j],mul(M[j],1/3));o[i+2]=sub(Q[j+1],mul(M[j+1],1/3));}
  }
  return o;
 }
 function deform(a,t,amount,ext=1,bend=0,width=0,detail=false,bx=0,by=0,follow=true,rightSmooth=true){if(!amount||(!ext&&!bend&&!width))return detail?{points:a,stats:{}}:a;const v=flat(a),out=v.map(p=>p.slice()),stats={},models={},rigs={};
 for(const name of Object.keys(regions)){models[name]=model(v,name);rigs[name]=rig(models[name],t,amount,ext,bend,width,name);}
 // Extract the actual lateral oscillation by comparing opposite phases. Both
 // upper walls receive one smooth displacement; the terminal tangent is retained.
 const coupling={middle:u=>0,left:u=>0};
 if(follow&&ext>0){
   const other=flat(SoulMotion.points(t+.5,bx,by,amount,true));
   const m2={},r2={};for(const name of ['left','middle','top']){m2[name]=model(other,name);r2[name]=rig(m2[name],t+.5,amount,ext,bend,width,name);}
   const gain=Math.min(1,ext)*(1-.82*smooth((amount-.75)/.25));
   const sample=(name,u,side)=>{const m=models[name],n=m2[name],a=rigs[name],b=r2[name];const p=a.warp(side?m[side].at(u):m.center(u),u),q=b.warp(side?n[side].at(u):n.center(u),u);return {y:(p[1]+q[1])*.5,x:(p[0]-q[0])*.5,u};};
   // Match adjacent arches by physical height, not by fractional tongue length.
   // The reference current is sampled over the full wall, not at a single joint.
   function profile(name,side,extra){const a=[];for(let i=0;i<=N;i++){const s=sample(name,i/N,side);s.x+=extra(i/N);a.push(s);}return a.sort((a,b)=>a.y-b.y);}
   function atHeight(a,y){if(y<=a[0].y)return a[0].x;if(y>=a[N].y)return a[N].x;let i=0;while(i<N-1&&y>a[i+1].y)i++;const f=clamp((y-a[i].y)/(a[i+1].y-a[i].y||1),0,1);return a[i].x+(a[i+1].x-a[i].x)*f;}
   function followProfile(name,leader,weight){const K=10,values=[];for(let j=0;j<=K;j++){const u=j/K,s=sample(name,Math.min(u,.87),name==='left'?'r':'l');values.push(weight*gain*smooth(u/.48)*(atHeight(leader,s.y)-s.x));}return u=>{const x=clamp(u,0,1)*K,k=Math.min(K-1,Math.floor(x)),f=x-k;const a=values[k],b=values[k+1],m=k===0?0:(values[k+1]-values[k-1])*.5,n=k===K-1?0:(values[k+2]-values[k])*.5;return (2*f*f*f-3*f*f+1)*a+(f*f*f-2*f*f+f)*m+(-2*f*f*f+3*f*f)*b+(f*f*f-f*f)*n;};}
   coupling.middle=followProfile('middle',profile('top','r',()=>0),0.65);
   coupling.left=followProfile('left',profile('middle','l',coupling.middle),0.85);
 }
 for(const name of Object.keys(regions)){const [start,mid,end]=regions[name],m=models[name],r=rigs[name];stats[name]={before:r.L,after:r.newL,root:r.old[0],newRoot:r.next[0],tip:r.old[N],newTip:r.next[N]};
  function at(i,s){const side=i<mid?m.l:m.r;const u=side.u(i,s),z=r.warp(cubic(v,i,s),u);return coupling[name]?add(z,[coupling[name](u),0]):z;}
  for(let i=start;i<end;i++){const q=at(i,0),z=at(i,1),eps=.002;out[3*i]=q;out[3*i+1]=i===start?v[3*i+1].slice():add(q,mul(sub(at(i,eps),q),1/(3*eps)));out[3*i+2]=i===end-1?v[3*i+2].slice():sub(z,mul(sub(z,at(i,1-eps)),1/(3*eps)));out[(3*i+3)%v.length]=z;}
 }const points=pack(rightSmooth?fairRight(out,amount):out);return detail?{points,stats}:points;}
 function limit(a,x){return 1-smooth((a-.75)/.25)*smooth((Math.abs(x)-.7)/.95);}
 function legacy(t,x=0,y=0,a=1,idle=true,ext=1,bend=0,width=0,follow=true,rightSmooth=true){const p=SoulMotion.points(t,x,y,a,idle),g=limit(a,x);return idle?deform(p,t,a,ext*g,bend*g,width*g,false,x,y,follow,rightSmooth):p;}
 // SC10H: a stationary reference ribbon, with a wave advected upward through it.
 // Preserve the live pointer displacement separately from idle choreography.
 let referenceKey='',reference=null;
 function meanReference(a,ext,bend,width,follow,rightSmooth){
   const key=JSON.stringify([a,ext,bend,width,follow,rightSmooth]);
   if(key===referenceKey)return reference;
   const K=16;let mean=null;
   for(let j=0;j<K;j++){const v=flat(legacy(j/K,0,0,a,true,ext,bend,width,follow,rightSmooth));if(!mean)mean=v.map(p=>[0,0]);for(let k=0;k<v.length;k++)mean[k]=add(mean[k],mul(v[k],1/K));}
   referenceKey=key;reference=mean;return mean;
 }
 function previous(t,x=0,y=0,a=1,idle=true,ext=1,bend=0,width=0,follow=true,rightSmooth=true,risingFlow=true){
   const p=legacy(t,x,y,a,idle,ext,bend,width,follow,rightSmooth);
   if(!risingFlow||!idle||!a||!ext)return p;
   const v=flat(p),neutral=(x===0&&y===0)?v:flat(legacy(t,0,0,a,true,ext,bend,width,follow,rightSmooth));
   const mean=meanReference(a,ext,bend,width,follow,rightSmooth),out=v.map(p=>p.slice());
   const strength=smooth(a/.30)*Math.min(1,ext)*(1-smooth((a-.75)/.25))*(1-.45*smooth((Math.abs(x)-.7)/.95));
   if(strength<1e-9)return p;
   for(const name of ['middle','right']){
     const [start,mid,end]=regions[name],m=model(mean,name),amp=name==='middle'?2.8:2.4;
     function at(i,s){
       const side=i<mid?m.l:m.r,u=side.u(i,s),q=cubic(mean,i,s),n=cubic(neutral,i,s),z=cubic(v,i,s);
       const env=smooth(u/.44),c=m.center(u);
       // Phase lag increases with height: the same crest reaches the lower arch first.
       const phase=t*tau-(68-c[1])*.19+.45;
       const wave=Math.sin(phase)+.16*Math.sin(2*phase-.7);
       const taper=1-.10*smooth((u-.48)/.52)*(.5-.5*Math.cos(phase-.5));
       const offset=mul(sub(q,c),taper-1);
       const target=add(add(q,offset),[a*amp*wave,-a*.34*(.5+.5*Math.sin(phase-.7))]);
       return add(z,mul(sub(target,n),.78*strength*env));
     }
     for(let i=start;i<end;i++){
       const q=at(i,0),z=at(i,1),eps=.001;
       out[3*i]=q;
       out[3*i+1]=i===start?v[3*i+1].slice():add(q,mul(sub(at(i,eps),q),1/(3*eps)));
       out[3*i+2]=i===end-1?v[3*i+2].slice():sub(z,mul(sub(z,at(i,1-eps)),1/(3*eps)));
       out[(3*i+3)%v.length]=z;
     }
   }
   return pack(rightSmooth?fairRight(out,a):out);
 }
 // The entire left chain is one advected contour. Equal reference heights
 // receive equal displacements, so facing edges cannot independently collide.
 let braidKey='',braidRef=null;
 function braidedReference(a,ext,bend,width,follow,rightSmooth,risingFlow){
   const key=JSON.stringify([a,ext,bend,width,follow,rightSmooth,risingFlow]);
   if(key===braidKey)return braidRef;
   const K=24;let mean=null;
   for(let j=0;j<K;j++){const v=flat(previous(j/K,0,0,a,true,ext,bend,width,follow,rightSmooth,risingFlow));if(!mean)mean=v.map(()=>[0,0]);for(let k=0;k<v.length;k++)mean[k]=add(mean[k],mul(v[k],1/K));}
   braidKey=key;braidRef=mean;return mean;
 }
 function points(t,x=0,y=0,a=1,idle=true,ext=1,bend=0,width=0,follow=true,rightSmooth=true,risingFlow=true,braid=true,tipSway=true){
   const p=previous(t,x,y,a,idle,ext,bend,width,follow,rightSmooth,risingFlow);
   if(!braid||!follow||!idle||!a||!ext)return p;
   const v=flat(p),ref=braidedReference(a,ext,bend,width,follow,rightSmooth,risingFlow),out=v.map(z=>z.slice());
   function at(i,s){
     const q=cubic(ref,i,s),z=cubic(v,i,s),h=q[1],phase=t*tau-(68-h)*.15;
     const env=smooth((46-h)/30),up=smooth((47-h)/45);
     // Shared spatial shear: upward phase progression, no individual hook resets.
     const dx=a*env*(3.8*Math.sin(phase)+.36*Math.sin(2*phase-.5));
     const dy=-a*.25*env*Math.sin(phase-.5);
     // Preserve a shared live pointer field, rather than independent tongue motion.
     // Cap-only phase lag: both walls inherit one spatial displacement.
     // The extra quadrature component delays the tip relative to the bend below it.
     const k=i+s;
     let counter=0;
     if(tipSway){
       for(const [lo,mid,hi,depth,amp] of [[30,40,49,12,1.65],[60,72,83,14,1.85]]){
         if(k<=lo||k>=hi)continue;
         const tipY=ref[3*mid][1];
         const cap=smooth(1-(h-tipY)/depth)*smooth((k-lo)/5)*smooth((hi-k)/5);
         counter+=a*amp*cap*Math.sin(phase-Math.PI/2);
       }
     }
     const target=[q[0]+dx+counter+a*(.18+7.5*up)*x,q[1]+dy+a*2*up*y];
     const edge=smooth((k-8)/5)*smooth((96-k)/10);
     return lerp(z,target,edge*Math.min(1,ext)*smooth(a/.18));
   }
   for(let i=8;i<96;i++){
     const q=at(i,0),z=at(i,1),eps=.001;
     out[3*i]=q;out[3*i+1]=i===8?v[3*i+1].slice():add(q,mul(sub(at(i,eps),q),1/(3*eps)));
     out[3*i+2]=i===95?v[3*i+2].slice():sub(z,mul(sub(z,at(i,1-eps)),1/(3*eps)));out[3*i+3]=z;
   }
   return pack(out);
 }
 function contour(...args){const p=points(...args);return 'M'+p[0].map(x=>x.toFixed(3)).join(' ')+' '+p.slice(1).map(s=>'C'+s.map(x=>x.toFixed(3)).join(' ')).join(' ')+' Z';}
 return {points,contour,deform,regions,limit};
})();


var artwork = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"88\" height=\"112\" viewBox=\"-12 -34 88 112\" id=\"soul\" aria-hidden=\"true\">\n\n<defs>\n<linearGradient id=\"flame\" x1=\"32\" y1=\"68\" x2=\"32\" y2=\"-18.5\" gradientUnits=\"userSpaceOnUse\"><stop offset=\"0\" stop-color=\"#f2d34e\" /><stop offset=\"0.13\" stop-color=\"#ffbf38\" /><stop offset=\"0.29\" stop-color=\"#ff982b\" /><stop offset=\"0.43\" stop-color=\"#ff762f\" /><stop offset=\"0.61\" stop-color=\"#f018a6\" /><stop offset=\"0.82\" stop-color=\"#d80b9d\" /><stop offset=\"1\" stop-color=\"#870064\" /></linearGradient>\n<radialGradient id=\"base\" cx=\"0\" cy=\"0\" r=\"1\" gradientUnits=\"userSpaceOnUse\" gradientTransform=\"translate(16 61) scale(17 17)\"><stop offset=\"0\" stop-color=\"#fffdf5\" stop-opacity=\"1\" /><stop offset=\"0.25\" stop-color=\"#fffdf5\" stop-opacity=\"0.98\" /><stop offset=\"0.58\" stop-color=\"#fff3a2\" stop-opacity=\"0.65\" /><stop offset=\"1\" stop-color=\"#fff3a2\" stop-opacity=\"0\" /></radialGradient>\n<linearGradient id=\"star\" x1=\"32\" y1=\"58\" x2=\"32\" y2=\"24\" gradientUnits=\"userSpaceOnUse\"><stop offset=\"0\" stop-color=\"#ffb043\" /><stop offset=\"0.5\" stop-color=\"#ff982b\" /><stop offset=\"1\" stop-color=\"#f78046\" /></linearGradient>\n<linearGradient id=\"lip\" x1=\"15\" y1=\"53.2\" x2=\"49\" y2=\"53.2\" gradientUnits=\"userSpaceOnUse\"><stop offset=\"0\" stop-color=\"#f2d34e\" /><stop offset=\"0.18\" stop-color=\"#ffb43e\" /><stop offset=\"0.5\" stop-color=\"#ff982b\" /><stop offset=\"0.82\" stop-color=\"#ffb43e\" /><stop offset=\"1\" stop-color=\"#f2d34e\" /></linearGradient>\n<radialGradient id=\"left\" cx=\"0\" cy=\"0\" r=\"1\" gradientUnits=\"userSpaceOnUse\" gradientTransform=\"translate(27 -5) scale(10 24)\"><stop offset=\"0\" stop-color=\"#fff4dc\" stop-opacity=\"0.54\" /><stop offset=\"0.3\" stop-color=\"#fff4dc\" stop-opacity=\"0.459\" /><stop offset=\"0.6\" stop-color=\"#fff4dc\" stop-opacity=\"0.23220000000000002\" /><stop offset=\"0.82\" stop-color=\"#fff4dc\" stop-opacity=\"0.0648\" /><stop offset=\"1\" stop-color=\"#fff4dc\" stop-opacity=\"0\" /></radialGradient>\n<radialGradient id=\"right\" cx=\"0\" cy=\"0\" r=\"1\" gradientUnits=\"userSpaceOnUse\" gradientTransform=\"translate(57 50) scale(11 16)\"><stop offset=\"0\" stop-color=\"#fff4dc\" stop-opacity=\"0.48\" /><stop offset=\"0.3\" stop-color=\"#fff4dc\" stop-opacity=\"0.408\" /><stop offset=\"0.6\" stop-color=\"#fff4dc\" stop-opacity=\"0.2064\" /><stop offset=\"0.82\" stop-color=\"#fff4dc\" stop-opacity=\"0.0576\" /><stop offset=\"1\" stop-color=\"#fff4dc\" stop-opacity=\"0\" /></radialGradient>\n<radialGradient id=\"warm\" cx=\"0\" cy=\"0\" r=\"1\" gradientUnits=\"userSpaceOnUse\" gradientTransform=\"translate(29 50) scale(25 29)\"><stop offset=\"0\" stop-color=\"#ff982b\" stop-opacity=\"0.105\" /><stop offset=\"0.52\" stop-color=\"#ff982b\" stop-opacity=\"0.05775\" /><stop offset=\"1\" stop-color=\"#ff982b\" stop-opacity=\"0\" /></radialGradient>\n<radialGradient id=\"magenta\" cx=\"0\" cy=\"0\" r=\"1\" gradientUnits=\"userSpaceOnUse\" gradientTransform=\"translate(34 -1) scale(20 29)\"><stop offset=\"0\" stop-color=\"#f018a6\" stop-opacity=\"0.07\" /><stop offset=\"0.52\" stop-color=\"#f018a6\" stop-opacity=\"0.0385\" /><stop offset=\"1\" stop-color=\"#f018a6\" stop-opacity=\"0\" /></radialGradient>\n<radialGradient id=\"soulLight\" cx=\"0\" cy=\"0\" r=\"1\" gradientUnits=\"userSpaceOnUse\" gradientTransform=\"translate(32 43) scale(30 29)\"><stop offset=\"0\" stop-color=\"#fff4dc\" stop-opacity=\"0.19\" /><stop offset=\"0.3\" stop-color=\"#ffb043\" stop-opacity=\"0.17\" /><stop offset=\"0.65\" stop-color=\"#ff982b\" stop-opacity=\"0.065\" /><stop offset=\"1\" stop-color=\"#ff982b\" stop-opacity=\"0\" /></radialGradient>\n<radialGradient id=\"grinLight\" cx=\"0\" cy=\"0\" r=\"1\" gradientUnits=\"userSpaceOnUse\" gradientTransform=\"translate(32 64) scale(25 11)\"><stop offset=\"0\" stop-color=\"#fff4dc\" stop-opacity=\"0.18\" /><stop offset=\"0.34\" stop-color=\"#f2d34e\" stop-opacity=\"0.13\" /><stop offset=\"0.75\" stop-color=\"#ffb43e\" stop-opacity=\"0.035\" /><stop offset=\"1\" stop-color=\"#ffb43e\" stop-opacity=\"0\" /></radialGradient>\n</defs>\n<g stroke-width=\"1.65\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n<path d=\"__CONTOUR__\" fill=\"url(#flame)\" fill-opacity=\".14\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"url(#warm)\" stroke=\"none\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"url(#magenta)\" stroke=\"none\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"url(#soulLight)\" stroke=\"none\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"url(#grinLight)\" stroke=\"none\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"url(#flame)\" fill-opacity=\".055\" stroke=\"url(#flame)\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"none\" stroke=\"url(#base)\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"none\" stroke=\"url(#left)\" class=\"flameContour\" />\n<path d=\"__CONTOUR__\" fill=\"none\" stroke=\"url(#right)\" class=\"flameContour\" />\n\n<g transform=\"translate(0 2)\" class=\"fixedFace\"><path d=\"M32 24 C34.5 35 37 38 49 41 C37 44 34.5 47 32 58 C29.5 47 27 44 15 41 C27 38 29.5 35 32 24 Z\" fill=\"#ff982b\" fill-opacity=\".18\" stroke=\"url(#star)\" /><path d=\"M32 33 C33 38 35 40 40 41 C35 42 33 44 32 49 C31 44 29 42 24 41 C29 40 31 38 32 33 Z\" fill=\"#fff4dc\" /></g>\n<path d=\"M15 53.2 C19.7 59.1 25.5 62.4 32 62.4 C38.5 62.4 44.3 59.1 49 53.2 C46.3 60.5 39.5 65.2 32 65.2 C24.5 65.2 17.7 60.5 15 53.2 Z\" fill=\"#fff4dc\" class=\"fixedFace\" />\n<path d=\"M49 53.2 C46.3 60.5 39.5 65.2 32 65.2 C24.5 65.2 17.7 60.5 15 53.2\" fill=\"none\" stroke=\"#f2d34e\" stroke-width=\".65\" class=\"fixedFace\" />\n<path d=\"M15 53.2 C19.7 59.1 25.5 62.4 32 62.4 C38.5 62.4 44.3 59.1 49 53.2\" fill=\"none\" stroke=\"url(#lip)\" stroke-width=\".65\" class=\"fixedFace\" />\n</g>\n</svg>";
function frame(phase) { return artwork.split('__CONTOUR__').join(SoulSpine.contour(phase,0,0,.75,true,1,0,0,true,true,true,true,true)); }
