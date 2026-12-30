const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const relief=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"widgets/CreationStationMaterialRelief.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),relief);
const layer={id:"layer-1",pattern:"cells",density:690,strength:1000,mottle:420,angle:0,opacity:1000,scale:120,bend:0,seed:5,tintHue:37,tintStrength:850};
const settings={height:36,tilt:38,lightAngle:315,lightElevation:48,gloss:22};
const copy=x=>JSON.parse(JSON.stringify(x));
test("real XYZ mesh relief has zero height at zero and varying physical normals",()=>{
    const flat=relief.buildScene(layer,{...settings,height:0}),raised=relief.buildScene(layer,{...settings,height:90});
    assert.equal(flat.points.length,33);
    assert.equal(flat.points[0].length,49);
    assert.ok(flat.points.flat().every(p=>p.z===0));
    assert.ok(Math.max(...raised.points.flat().map(p=>p.z))>.55);
    const a=raised.elements.filter(e=>e.kind==="facet");
    assert.ok(a.some(e=>Math.abs(e.normal.x)>.1||Math.abs(e.normal.y)>.1));
    assert.ok(a.every(e=>Math.abs(Math.hypot(e.normal.x,e.normal.y,e.normal.z)-1)<1e-9));
    assert.ok(raised.elements.every((el,i)=>!i||el.depth>=raised.elements[i-1].depth));
});
test("actual camera projection and analytic lighting change different aspects",()=>{
    const a=relief.buildScene(layer,settings),b=relief.buildScene(layer,{...settings,tilt:65});
    assert.deepEqual(copy(a.points),copy(b.points));
    assert.notDeepEqual(copy(relief.project(a.points[4][6],38)),copy(relief.project(a.points[4][6],65)));
    const c=relief.buildScene(layer,{...settings,lightAngle:100});
    assert.deepEqual(copy(a.points),copy(c.points));
    assert.deepEqual(copy(a.elements.map(e=>e.points)),copy(c.elements.map(e=>e.points)));
    assert.notDeepEqual(copy(a.elements.map(e=>e.color)),copy(c.elements.map(e=>e.color)));
    const flatGloss=relief.buildScene(layer,{...settings,gloss:0}),shiny=relief.buildScene(layer,{...settings,gloss:100});
    assert.deepEqual(copy(flatGloss.points),copy(shiny.points));
    assert.notDeepEqual(copy(flatGloss.elements.map(e=>e.color)),copy(shiny.elements.map(e=>e.color)));
});
test("short fiber relief and raised 3D strands respond to actual height and seed",()=>{
    const fibers={...layer,pattern:"fibers",density:1000,angle:65,scale:170,bend:700};
    const short=relief.buildScene(fibers,{...settings,height:2}),long=relief.buildScene(fibers,{...settings,height:95});
    assert.equal(long.strands.length,700);
    assert.ok(long.strands.every(s=>s.length===5));
    const tipZ=s=>Math.max(...s.strands.map(strand=>strand.at(-1).z-strand[0].z));
    assert.ok(tipZ(long)>tipZ(short)*30);
    assert.notDeepEqual(copy(long.strands),copy(relief.buildScene({...fibers,seed:13},{...settings,height:95}).strands));
    assert.equal(relief.buildScene(fibers,{...settings,height:101}),null);
    assert.equal(relief.buildScene(layer,{...settings,transmission:100}),null);
    assert.equal(relief.buildScene({...layer,scale:0},settings),null);
    assert.equal(relief.buildScene({...layer,seed:Infinity},settings),null);
});

function moduleAt(file) {
    const context=vm.createContext({});
    vm.runInContext(fs.readFileSync(path.join(root,file),"utf8").replace(/^\s*\.pragma library\s*/,""),context);
    return context;
}
test("3D Shape and Form clip actual XY mesh and strand geometry with authored boundaries",()=>{
    const contour=moduleAt("components/SurfaceContourGeometry.js");
    // NegativeRecipe has a leading comment before its QML pragma.
    const negative=vm.createContext({Contour:contour});
    vm.runInContext(fs.readFileSync(path.join(root,"widgets/CreationStationNegativeRecipe.js"),"utf8").replace(/^\s*\.pragma library\s*/m,"").replace(/^\s*\.import [^\n]*\n/m,""),negative);
    const shape={id:"base",logicalWidth:320,logicalHeight:180,centerX:0,centerY:0,ellipse:true,polygonSides:0,cornerRadius:0,chamferCut:0,
        positiveLayers:[{id:"positive-1",color:"#e12b41",opacity:1000,insetX:100,insetY:100}],
        negativeHoles:[{id:"negative-1",kind:"ellipse",centerX:500,centerY:500,width:300,height:300,radius:0,cut:100}]};
    const second={id:"shape-1",logicalWidth:130,logicalHeight:150,centerX:250,centerY:0,ellipse:false,polygonSides:5,cornerRadius:0,chamferCut:0,
        negativeHoles:[],positiveLayers:[]};
    const single=relief.makeDomains([shape],{centerX:0,centerY:0,width:320,height:180},false,contour.polygon,negative.bounds);
    assert.equal(single.length,1);assert.equal(single[0].holes.length,0);assert.equal(single[0].positive.length,0);
    const box={centerX:0,centerY:0,width:320,height:180};
    assert.equal(relief.makeDomains([{...shape,starPoints:4}],box,false,contour.polygon,negative.bounds),null);
    const h={...shape.negativeHoles[0],starPoints:4,starInner:453,starCurved:true};
    assert.equal(relief.makeDomains([{...shape,negativeHoles:[{...h,kind:"star"}]}],box,true,contour.polygon,negative.bounds),null);
    const hex=relief.makeDomains([{...shape,negativeHoles:[{...h,kind:"polygon",polygonSides:6}]}],box,true,contour.polygon,negative.bounds);
    assert.equal(hex[0].holes[0].poly.length,6);
    const circle=relief.makeDomains([{...shape,negativeHoles:[h]}],box,true,contour.polygon,negative.bounds);
    assert.equal(circle[0].holes.length,1);
    const full=relief.makeDomains([shape,second],{centerX:77.5,centerY:0,width:475,height:180},true,contour.polygon,negative.bounds);
    assert.equal(full.length,2);assert.equal(full[0].holes.length,1);assert.equal(full[1].outer.poly.length,5);
    const result=relief.buildAssembly(layer,{...settings,height:75},full);
    const facets=result.elements.filter(e=>e.kind==="facet");
    assert.ok(facets.length>400);
    assert.ok(facets.some(e=>e.shapeId==="base"&&e.pigment==="#e12b41"));
    assert.ok(facets.some(e=>e.shapeId==="shape-1"));
    assert.ok(facets.some(e=>e.vertices.some(v=>v.z>.05)));
    for(const f of facets){
        const d=full.find(d=>d.id===f.shapeId);
        assert.ok(f.vertices.every(v=>relief.contains(d.outer.poly,[v.x,v.y])));
        const center=[f.vertices.reduce((a,v)=>a+v.x,0)/3,f.vertices.reduce((a,v)=>a+v.y,0)/3];
        assert.ok(!d.holes.some(h=>relief.contains(h.poly,center)));
    }
    const recessed=relief.buildAssembly(layer,{...settings,height:-75},full);
    assert.ok(recessed.elements.filter(e=>e.kind==="facet").some(e=>e.vertices.some(v=>v.z<-.1)));
    assert.ok(recessed.elements.every(e=>e.vertices.every(v=>v.z<=0)));
    const motion={...relief.waterDefaults,phase:.1},wave={...layer,pattern:"waves"};
    const waveA=relief.buildAssembly(wave,settings,full,motion),waveB=relief.buildAssembly(wave,settings,full,{...motion,phase:.6});
    assert.deepEqual(copy(waveA.bounds),copy(waveB.bounds));
    assert.notDeepEqual(copy(waveA.elements),copy(waveB.elements));
    assert.ok(waveA.elements.filter(e=>e.kind==="facet").every(e=>e.vertices.every(v=>relief.contains(full.find(d=>d.id===e.shapeId).outer.poly,[v.x,v.y]))));
    const grooves=relief.buildAssembly({...layer,pattern:"fibers",density:650},{...settings,height:-90},full);
    assert.equal(grooves.strands.length,0);
    assert.ok(grooves.elements.some(e=>e.vertices.some(v=>v.z<-.1)));
    const f=relief.buildAssembly({...layer,pattern:"fibers",density:650},{...settings,height:90},full);
    assert.ok(f.strands.length>100);
    for(const e of f.elements.filter(e=>e.kind==="strand")){
        const d=full.find(v=>v.id===e.shapeId);
        const a=e.vertices[0],b=e.vertices[1];
        assert.ok(relief.domainContains(d,[(a.x+b.x)/2,(a.y+b.y)/2]));
    }
});

test("liquid and material fields are continuous actual height with smooth shared vertex normals",()=>{
    const recipe=moduleAt("widgets/CreationStationTextureRecipe.js");
    const original=recipe.layer("layer-1","grain",75,110,40,0,1000);
    const ids=["viscous-drip","water","wood","rubber","aluminum","leather","paper","apollo-purple-plastic","post-apollo-black-plastic"];
    const scenes=ids.map(id=>relief.buildScene(recipe.preset(id,original).layers[0],{...settings,height:75}));
    assert.ok(scenes.every(s=>s.points.flat().every(p=>Number.isFinite(p.z))));
    const generation=scenes.slice(0,7).map(s=>JSON.stringify(copy(s.points)));
    assert.equal(new Set(generation).size,7);
    for(const s of scenes){
        const smooth=s.elements.filter(e=>e.smoothNormals);
        assert.ok(smooth.length>2000&&smooth.every(e=>e.smoothNormals.every(v=>Math.abs(Math.hypot(v.x,v.y,v.z)-1)<1e-9)));
        assert.ok(smooth.some(e=>new Set(e.vertexColors).size>1));
        const shared=new Map();
        for(const e of smooth)for(let i=0;i<3;i++){
            const p=e.vertices[i],key=p.x+","+p.y;
            const prev=shared.get(key);
            if(prev)assert.deepEqual(copy(e.smoothNormals[i]),prev);
            else shared.set(key,copy(e.smoothNormals[i]));
        }
    }
    const drip=recipe.preset("viscous-drip",original).layers[0],water=recipe.preset("water",original).layers[0];
    for(const p of [drip,water]){
        for(let x=-1;x<=1;x+=.09){
            const a=relief.profile(p,x,.17),b=relief.profile(p,x+.0001,.17);
            assert.ok(Math.abs(a-b)<.02);
        }
    }
    const paper=recipe.preset("paper",original).layers[0];
    const shallow=relief.buildScene(paper,{...settings,height:0}),crumpled=relief.buildScene(paper,{...settings,height:95});
    assert.ok(shallow.points.flat().every(p=>p.z===0));
    assert.ok(Math.max(...crumpled.points.flat().map(p=>p.z))>.35);
    assert.notDeepEqual(copy(relief.buildScene({...paper,scale:65},{...settings,height:95}).points),copy(crumpled.points));
});

test("signed height mirrors real relief and normals, zero is flat, negative fibers are grooves",()=>{
    const raised=relief.buildScene(layer,{...settings,height:70});
    const sunk=relief.buildScene(layer,{...settings,height:-70});
    const flat=relief.buildScene(layer,{...settings,height:0});
    assert.ok(Math.min(...sunk.points.flat().map(p=>p.z))<-.3);
    for(let j=0;j<raised.points.length;j++)for(let i=0;i<raised.points[j].length;i++){
        assert.equal(sunk.points[j][i].z,-raised.points[j][i].z);
        assert.equal(flat.points[j][i].z,0);
    }
    const normals=new Map();
    for(const el of raised.elements.filter(e=>e.smoothNormals))
        el.vertices.forEach((v,i)=>normals.set(v.x+","+v.y,el.smoothNormals[i]));
    for(const el of sunk.elements.filter(e=>e.smoothNormals))el.vertices.forEach((v,i)=>{
        const n=normals.get(v.x+","+v.y),m=el.smoothNormals[i];
        assert.ok(Math.abs(n.x+m.x)<1e-8&&Math.abs(n.y+m.y)<1e-8&&Math.abs(n.z-m.z)<1e-8);
    });
    assert.ok(sunk.elements.every(e=>e.vertices.every(v=>v.z<=0)));
    const fibers={...layer,pattern:"fibers",density:850,angle:48,bend:600};
    const grooves=relief.buildScene(fibers,{...settings,height:-85});
    assert.equal(grooves.strands.length,0);
    assert.ok(Math.min(...grooves.points.flat().map(p=>p.z))<-.35);
    assert.ok(Math.max(...grooves.points.flat().map(p=>p.z))>-.01);
    assert.equal(relief.buildScene(fibers,{...settings,height:0}).strands.length,0);
    assert.ok(relief.buildScene(fibers,{...settings,height:85}).strands.length>100);
    assert.equal(relief.buildScene(layer,{...settings,height:-101}),null);
    const noDensity=relief.buildScene({...layer,density:0},{...settings,height:-100});
    assert.ok(noDensity.points.flat().every(v=>v.z===0));
    assert.ok(noDensity.elements.every(e=>e.vertices.every(v=>v.z>=-.065)));
});

test("moving water evolves actual surface and normals with stable framing and bounded controls",()=>{
    const water={...layer,pattern:"waves",density:620,angle:35,bend:440},motion={...relief.waterDefaults,phase:.1};
    const a=relief.buildScene(water,settings,motion),b=relief.buildScene(water,settings,{...motion,phase:.43});
    assert.equal(a.waterPhase,.1);
    assert.equal(b.waterPhase,.43);
    assert.deepEqual(copy(a.bounds),copy(b.bounds));
    assert.notDeepEqual(copy(a.points),copy(b.points));
    assert.notDeepEqual(copy(a.elements.filter(e=>e.smoothNormals).map(e=>e.smoothNormals)),copy(b.elements.filter(e=>e.smoothNormals).map(e=>e.smoothNormals)));
    assert.ok(a.points.flat().every(v=>v.z>=0)&&b.points.flat().every(v=>v.z>=0));
    const neg=relief.buildScene(water,{...settings,height:-36},motion);
    assert.ok(neg.points.flat().every(v=>v.z<=0)&&neg.points.flat().some(v=>v.z<-.1));
    assert.ok(relief.buildScene(water,settings,{...motion,amplitude:0}).points.flat().every(v=>v.z===0));
    assert.notDeepEqual(copy(relief.buildScene(water,settings,{...motion,flow:0}).points),copy(a.points));
    assert.equal(relief.buildScene(water,settings,{...motion,amplitude:101}),null);
    assert.equal(relief.buildScene(water,settings).waterPhase,null);
});

test("paint HSV pigment and actual local sheen remain perfectly flat at any relief height",()=>{
    const paint={...layer,pattern:"paint",tintHue:215,tintStrength:650,strength:700,mottle:0};
    const flat=relief.buildScene(paint,{...settings,height:-100,tilt:0}),
        shiny=relief.buildScene({...paint,mottle:1000},{...settings,height:100,tilt:0});
    assert.ok(flat.points.flat().every(p=>p.z===0)&&shiny.points.flat().every(p=>p.z===0));
    assert.deepEqual(copy(flat.points),copy(shiny.points));
    assert.notDeepEqual(copy(flat.elements.map(e=>e.color)),copy(shiny.elements.map(e=>e.color)));
    assert.notDeepEqual(copy(relief.paintColor(paint)),copy(relief.paintColor({...paint,tintHue:35})));
    assert.deepEqual(copy(relief.paintColor({...paint,strength:0})),[0,0,0]);
    const S={...settings,lightAngle:0,lightElevation:45,tilt:0},V=relief.vector(0,0,1),base=[.2,.25,.3];
    const p=[relief.vector(.9,0,0),relief.vector(.9,.6,0),relief.vector(.9,1.0,0)];
    const red=x=>x.colors.map(c=>parseInt(c.slice(1,3),16));
    const f=red(relief.paintInk(p,S,V,base,0)),m=red(relief.paintInk(p,S,V,base,.095)),g=red(relief.paintInk(p,S,V,base,1));
    assert.ok(g[0]>m[0]&&m[0]>=f[0]);
    assert.ok((g[1]-f[1])/(g[0]-f[0])<(m[1]-f[1])/Math.max(1,m[0]-f[0]));
    assert.notDeepEqual(copy(shiny.elements.map(e=>e.color)),copy(relief.buildScene({...paint,mottle:1000},{...settings,height:100,tilt:0,lightAngle:80}).elements.map(e=>e.color)));
});

test("animal prints are distinct editable flat pigment fields, not fur geometry",()=>{
    const grid=[];for(let y=-.8;y<=.8;y+=.08)for(let x=-1.3;x<=1.3;x+=.08)grid.push([x,y]);
    const hashes=[];
    for(const pattern of ["leopard","zebra","tiger","cow"]){
        const p={...layer,pattern,density:780,strength:1000,scale:110,bend:600,seed:23,tintHue:32,tintStrength:0};
        const color=q=>grid.map(([x,y])=>relief.animalColorAt(q,x,y));
        const image=color(p);hashes.push(JSON.stringify(image));
        assert.ok(image.some(c=>Math.max(...c)<.18)&&image.some(c=>Math.max(...c)>.65));
        assert.notDeepEqual(copy(image),copy(color({...p,seed:41})));
        assert.notDeepEqual(copy(image),copy(color({...p,scale:80})));
        assert.notDeepEqual(copy(image),copy(color({...p,tintHue:205,tintStrength:900})));
        const scene=relief.buildScene(p,{...settings,height:100});
        assert.ok(scene.points.flat().every(v=>v.z===0)&&scene.strands.length===0);
        assert.ok(new Set(scene.elements.filter(e=>e.vertexColors).map(e=>e.color)).size>25);
    }
    assert.equal(new Set(hashes).size,4);
});
test("wood has actual differentiated fibres/rings; paper has angular matte folds",()=>{
    const wood={...layer,pattern:"wood",seed:31,bend:500,scale:125,tintHue:31,tintStrength:720};
    const W=relief.woodFields(wood,.4,.1);assert.ok(W.band!==W.latewood&&Number.isFinite(W.fiber));
    const samples=[];for(let x=-1.2;x<1.2;x+=.08)for(let y=-.8;y<.8;y+=.08)samples.push(relief.woodColorAt(wood,x,y));
    assert.ok(Math.max(...samples.map(c=>c[0]))-Math.min(...samples.map(c=>c[0]))>.15);
    assert.notDeepEqual(copy(relief.woodColorAt(wood,.25,.13)),copy(relief.woodColorAt({...wood,seed:77},.25,.13)));
    const paper={...layer,pattern:"paper",seed:58,bend:650,scale:145,tintHue:39,tintStrength:120};
    const A=relief.buildScene(paper,{...settings,height:75,gloss:0}),B=relief.buildScene(paper,{...settings,height:75,gloss:100});
    assert.deepEqual(copy(A.elements.map(e=>e.color)),copy(B.elements.map(e=>e.color)));
    assert.ok(A.points.flat().some(v=>v.z>.2));
    assert.notDeepEqual(copy(relief.paperFields(paper,.2,.1)),copy(relief.paperFields({...paper,scale:55},.2,.1)));
});
test("copper patina progresses from warm metal to green, with deterministic separate grain and pixel style",()=>{
    const p={...layer,pattern:"copper",oxidation:0,pixelArt:false,tintStrength:0};
    const samples=[];for(let x=-1.2;x<1.2;x+=.08)for(let y=-.8;y<.8;y+=.08)samples.push([x,y]);
    const field=params=>samples.map(([x,y])=>relief.copperColorAt(params,x,y));
    const balance=colors=>colors.reduce((a,c)=>a+c[0]-c[1],0)/colors.length;
    const fresh=field(p),mixed=field({...p,oxidation:510}),green=field({...p,oxidation:1000});
    assert.ok(balance(fresh)>.25&&balance(green)<-.2&&balance(fresh)>balance(mixed)&&balance(mixed)>balance(green));
    assert.ok(mixed.some(c=>c[0]>c[1]+.08)&&mixed.some(c=>c[1]>c[0]+.08));
    for(const edit of [{seed:13},{scale:75},{density:200},{mottle:10},{tintStrength:800},{pixelArt:true}])
        assert.notDeepEqual(copy(mixed),copy(field({...p,oxidation:510,...edit})));
    const pix={...p,pixelArt:true},step=relief.copperPixelStep(pix);
    assert.deepEqual(copy(relief.copperColorAt(pix,step*.1,step*.1)),copy(relief.copperColorAt(pix,step*.9,step*.8)));
    const a=relief.buildScene(p,{...settings,height:100}),b=relief.buildScene({...p,oxidation:1000},{...settings,height:100});
    assert.ok(a.points.flat().every(v=>v.z===0)&&b.points.flat().every(v=>v.z===0));
    assert.notDeepEqual(copy(a.elements.map(e=>e.color)),copy(b.elements.map(e=>e.color)));
    const dull=relief.buildScene(p,{...settings,gloss:0}),shine=relief.buildScene(p,{...settings,gloss:100});
    assert.notDeepEqual(copy(dull.elements.map(e=>e.color)),copy(shine.elements.map(e=>e.color)));
});
