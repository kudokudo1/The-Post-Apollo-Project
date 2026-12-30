const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
const src=fs.readFileSync("widgets/SoulRasterEraserPolicy.js","utf8").replace(/^\.pragma library\s*/,""),ctx=vm.createContext({});vm.runInContext(src,ctx);const P=x=>vm.runInContext(x,ctx),J=x=>JSON.parse(JSON.stringify(x));
assert.deepEqual(J(P("runs([[10.5,10.5]],1,0,0,20,20)")),[{x:10,y:10,w:1}]);
assert.deepEqual(J(P("runs([[2.5,4.5],[8.5,4.5]],1,0,0,12,12)")),[{x:2,y:4,w:7}]);
assert.deepEqual(J(P("runs([[2.5,4.5],[8.5,4.5],[2.5,4.5]],1,0,0,12,12)")),[{x:2,y:4,w:7}]);
let whole=J(P("runs([[20.5,50.5],[680.5,50.5]],7,0,0,700,100)"));let l=J(P("runs([[20.5,50.5],[680.5,50.5]],7,0,0,512,100)")),r=J(P("runs([[20.5,50.5],[680.5,50.5]],7,512,0,700,100)"));assert.equal(l.reduce((n,q)=>n+q.w,0)+r.reduce((n,q)=>n+q.w,0),whole.reduce((n,q)=>n+q.w,0));assert(whole.find(q=>q.y===50).x<20);assert(whole.find(q=>q.y===50).x+whole.find(q=>q.y===50).w>680);
assert(!P("admit([[0,0],[0,1000000],[0,0],[0,1000000]],200)"));
console.log("SOUL_RASTER_ERASER_POLICY_PASS");
