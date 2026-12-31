const fs=require("fs"),vm=require("vm"),assert=require("assert/strict");
const c={};vm.createContext(c);
vm.runInContext(fs.readFileSync(require("path").join(__dirname,"../../services/input/TabletCalibrationPolicy.js"),"utf8").replace(".pragma library",""),c);
const t=c.targets(),s=t.map(p=>({x:p.x*.8+.1,y:p.y*.9+.03})),r=c.affine(s,t);
assert(r&&r.residual<1e-8);
for(let i=0;i<4;i++){const p=c.project(r.matrix,s[i]);assert(Math.hypot(p.x-t[i].x,p.y-t[i].y)<1e-8);}
assert(!c.affine(t.map(p=>({x:.2,y:p.y})),t));
s[3].x+=.2;assert(!c.affine(s,t));
assert(c.compose(r.matrix,[1,0,0,0,1,0]));
const base=[.9,0,.03,0,.8,.02],x={x:.4,y:.7},p=c.project(c.compose(r.matrix,base),x),q=c.project(r.matrix,c.project(base,x));
assert(Math.hypot(p.x-q.x,p.y-q.y)<1e-8);
console.log("TABLET_CALIBRATION_AFFINE_PASS");
