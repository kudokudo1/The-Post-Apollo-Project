const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
function load(file,context={}) {
    const vmContext=vm.createContext(context);
    vm.runInContext(fs.readFileSync(path.join(root,file),"utf8").replace(/^\s*\.pragma library\s*/m,"").replace(/^\s*\.import[^\n]*\n/m,""),vmContext);
    return vmContext;
}
const R=load("widgets/CreationStationMaterialRelief.js"),C=load("components/SurfaceContourGeometry.js"),N=load("widgets/CreationStationNegativeRecipe.js",{Contour:C});
const shape={id:"base",logicalWidth:320,logicalHeight:220,centerX:0,centerY:0,ellipse:false,polygonSides:0,cornerRadius:0,chamferCut:0,
    starPoints:4,starInner:453,starCurved:true,negativeHoles:[],positiveLayers:[]};
const box={centerX:0,centerY:0,width:320,height:220};
const layer={pattern:"cells",density:600,strength:850,mottle:580,angle:15,opacity:1000,scale:110,bend:660,seed:9,tintHue:194,tintStrength:730};
const settings={...R.defaults,height:0,tilt:0};
function domains(s,form=true){return R.makeDomains([s],box,form,C.polygon,N.bounds,C.starOutline);}
function facetArea(scene,filter=()=>true){
    return scene.elements.filter(e=>e.kind==="facet"&&filter(e)).reduce((a,e)=>a+R.area(e.vertices.map(v=>[v.x,v.y])),0);
}
function overlap(a,b){
    const A=a.pieces||[a],B=b.pieces||[b];let result=0;
    for(const x of A)for(const y of B)if(R.overlaps(x.bounds,y.bounds))result+=R.area(R.intersect(x.poly,y.poly));
    return result;
}
test("shared curved and straight odd/even stars triangulate exact concave area, not convex hull",()=>{
    for(const n of [3,4,5,12,32]) for(const curved of [false,true]){
        const d=domains({...shape,starPoints:n,starCurved:curved})[0];
        assert.equal(d.outer.poly.length,n*(curved?16:2));
        assert.ok(d.outer.pieces.length>0&&R.preparedContains(d.outer,d.outer.center));
        assert.ok(Math.abs(overlap(d.outer,d.outer)-R.area(d.outer.poly))<1e-6);
        const scene=R.buildAssembly(layer,settings,[d]);
        assert.ok(scene, "actual bounded geometry: "+n+"/"+curved);
        assert.ok(Math.abs(facetArea(scene)-R.area(d.outer.poly))<1e-6, n+"/"+curved);
        for(const e of scene.elements.filter(e=>e.kind==="facet")){
            const center=[e.vertices.reduce((a,v)=>a+v.x,0)/3,e.vertices.reduce((a,v)=>a+v.y,0)/3];
            assert.ok(R.preparedContains(d.outer,center));
        }
    }
});
test("actual concave hole subtraction and independent Positive star conserve area and prevent through-cut strands",()=>{
    const hole={id:"negative-1",kind:"star",centerX:520,centerY:490,width:250,height:300,radius:0,cut:100,
        polygonSides:6,starPoints:5,starInner:420,starCurved:true};
    const positive={id:"positive-1",color:"#e12b41",opacity:1000,insetX:120,insetY:120,contour:"star",starPoints:5,starInner:480,starCurved:false};
    const d=domains({...shape,negativeHoles:[hole],positiveLayers:[positive]})[0];
    assert.equal(d.holes[0].poly.length,80);assert.equal(d.positive[0].poly.length,10);
    const scene=R.buildAssembly(layer,settings,[d]);
    assert.ok(scene);
    assert.ok(Math.abs(facetArea(scene)-(R.area(d.outer.poly)-overlap(d.outer,d.holes[0])))<1e-6);
    const red=scene.elements.filter(e=>e.kind==="facet"&&e.pigment==="#e12b41");
    assert.ok(red.length>0);
    for(const e of scene.elements.filter(e=>e.kind==="facet")){
        const center=[e.vertices.reduce((a,v)=>a+v.x,0)/3,e.vertices.reduce((a,v)=>a+v.y,0)/3];
        assert.ok(R.domainContains(d,center));
        if(e.pigment==="#e12b41")assert.ok(R.preparedContains(d.positive[0],center));
        else assert.ok(!R.preparedContains(d.positive[0],center));
    }
    const hair=R.buildAssembly({...layer,pattern:"fibers",density:750},{...settings,height:70},[d]);
    assert.ok(hair&&hair.strands.length>100);
    for(const [a,b] of hair.strands){
        for(const t of [.15,.5,.85]){
            const p=[R.mix(a.x,b.x,t),R.mix(a.y,b.y,t)];
            assert.ok(R.domainContains(d,p));
        }
    }
});
test("edge-crossing concave punches subtract union of actual strand/side intervals",()=>{
    const hole={id:"negative-1",kind:"star",centerX:900,centerY:500,width:500,height:700,radius:0,cut:100,starPoints:4,starInner:350,starCurved:false};
    const outer={...shape,starPoints:0,negativeHoles:[hole]};
    const d=domains(outer)[0];
    const scene=R.buildAssembly(layer,settings,[d]);assert.ok(scene);
    assert.ok(Math.abs(facetArea(scene)-(R.area(d.outer.poly)-overlap(d.outer,d.holes[0])))<1e-6);
    const a=[d.x,d.centerY],b=[d.x+d.width,d.centerY],intervals=R.segmentFragments(a,b,d);
    assert.ok(intervals.length>0&&intervals.some(v=>v[1]<.99));
    for(const t of intervals){
        const midpoint=(t[0]+t[1])/2;
        assert.ok(R.domainContains(d,[R.mix(a[0],b[0],midpoint),a[1]]));
    }
});

test("deep and shallow curved contours and a high-point concave aperture remain bounded",()=>{
    for(const n of [3,4,32])for(const inner of [100,950]){
        const d=domains({...shape,starPoints:n,starInner:inner})[0];
        assert.equal(d.outer.poly.length,n*16);
        assert.ok(Math.abs(d.outer.pieces.reduce((a,p)=>a+R.area(p.poly),0)-R.area(d.outer.poly))<1e-6);
    }
    const hole={id:"negative-1",kind:"star",centerX:500,centerY:500,width:500,height:500,radius:0,cut:100,
        starPoints:32,starInner:453,starCurved:true};
    const d=domains({...shape,starPoints:0,negativeHoles:[hole]})[0];
    const scene=R.buildAssembly(layer,settings,[d]);assert.ok(scene,"32-point real hole");
    assert.ok(Math.abs(facetArea(scene)-(R.area(d.outer.poly)-overlap(d.outer,d.holes[0])))<1e-6);
});

test("each hole rotates its actual XY contour about its own center, preserving extent and subtraction",()=>{
    const outer={...shape,starPoints:0};
    for(const kind of ["radius","chamfer","ellipse","polygon","star"]){
        const h={...N.newHole("negative-1"),kind,centerX:420,centerY:510,width:400,height:180,
            radius:150,cut:100,polygonSides:5,starPoints:5,starInner:350,starCurved:true};
        const d0=domains({...outer,negativeHoles:[h]})[0];
        const d1=domains({...outer,negativeHoles:[{...h,rotation:-37}]})[0];
        const a=d0.holes[0],b=d1.holes[0];
        const cx=d0.x+d0.width*h.centerX/1000,cy=d0.y+d0.height*h.centerY/1000;
        const angle=-37*Math.PI/180,co=Math.cos(angle),si=Math.sin(angle);
        assert.ok(Math.abs(R.area(a.poly)-R.area(b.poly))<1e-8,kind);
        assert.equal(a.poly.length,b.poly.length,kind);
        for(let i=0;i<a.poly.length;i++){
            const p=a.poly[i],q=b.poly[i],x=p[0]-cx,y=p[1]-cy;
            assert.ok(Math.hypot(cx+x*co-y*si-q[0],cy+x*si+y*co-q[1])<1e-8,kind);
        }
        assert.ok(R.preparedContains(b,[cx,cy]),kind);
        const pieces=R.preparedSubtract(d1.outer.poly,b);
        assert.ok(pieces&&Math.abs(pieces.reduce((sum,p)=>sum+R.area(p),0)-(R.area(d1.outer.poly)-R.area(b.poly)))<1e-7,kind);
    }
    const legacy=N.newHole("negative-2");delete legacy.rotation;
    assert.equal(N.normalize([legacy])[0].rotation,undefined);
    assert.equal(N.normalize([{...legacy,rotation:0}])[0].rotation,0);
    for(const rotation of [-181,181,1.5,"90",true])assert.equal(N.normalize([{...legacy,rotation}]),null);
});
