const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict"),path=require("node:path");
const root=path.resolve(__dirname,"../.."),read=f=>fs.readFileSync(path.join(root,f),"utf8");
const Geometry=vm.runInNewContext(read("components/PhysicalPhotoPrintPolicy.js").replace(".pragma library","")+"\n({rotatedBands})");
const Rotation=vm.runInNewContext(read("widgets/MediaDeckRigidCarrierRotation.js").replace(".pragma library","").replace(/^\.import.*$/gm,"")+"\n({next,extent,bands,contains})",{Geometry});
let angle=0;
for(let i=1;i<=24;i++){const next=Rotation.next(angle,120);angle=next.quarterTurns*90+next.offset;assert.equal(angle,(i*15)%360);assert.equal(next.quarterTurns,i%6===0?angle/90:0);}
assert.equal(Rotation.next(0,-120).offset,345);
const w=225.5,h=132.5,b=Rotation.extent(w,h,45);
assert.ok(b.width>w&&b.height>h);assert.equal(Rotation.contains(w,h,1,45,true,{x:2,y:2}),false);
assert.equal(Rotation.contains(w,h,1,45,true,{x:b.width/2,y:b.height/2}),true);
const mask=Rotation.bands(w,h,1,45,true);assert.ok(mask.length>25&&mask.some(x=>x.subtract));
const a=Math.PI/4,x=56-w/2,y=124-h/2,p={x:b.width/2+x*Math.cos(a)-y*Math.sin(a),y:b.height/2+x*Math.sin(a)+y*Math.cos(a)};
assert.equal(Rotation.contains(w,h,1,45,true,p),false);assert.equal(Rotation.contains(w,h,1,45,false,p),true);
const q=read("widgets/MediaDeckLooseCassette.qml");assert.match(q,/sideways:!freeAngle&&quarterTurns%2===1/);assert.match(q,/rotation: window.looseAngle/);assert.match(q,/intersection:modelData.subtract\?Intersection.Subtract:Intersection.Combine/);
console.log("CASSETTE_RIGID_ROTATION_PASS 15 degree progression, exact indexed seats, rotated mask edge and cutouts");
// Test the actual optical seat admission (the older broad PX9 fixture has an
// inherited obsolete rail-gap assertion, unrelated to this rotation lane).
const deck=read("widgets/MediaDeckW.qml"),source=deck.match(/function cassetteBayTarget\(which, object\) \{([\s\S]*?)\n        if \(px7LooseTape.turned\)/)[1];
const screen={},tape={id:"fixture",folder:"/synthetic",width:w,height:h},loose={token:tape,quarterTurns:0,parkedOutput:screen};
const seat=vm.runInNewContext("(function(which,object){"+source+"})",{opticalCartridgeMouth:()=>({x:144.5,y:260}),px7LooseTape:loose,screen,opticalCartridgeCdHover:false,PhysicalCassette:{valid:item=>item===tape},opticalCanStageCartridge:x=>x<=195,opticalCassetteMagazine:[],opticalCassetteLimit:4,Qt:{rect:(x,y,width,height)=>({x,y,width,height})}});
for(let a of [15,45,75,105,165,255]){const n=Rotation.next(a,0.001);loose.quarterTurns=n.quarterTurns;assert.equal(seat("OPTICAL",tape),null);}
for(let a of [90,270]){const n=Rotation.next(a,0.001);loose.quarterTurns=n.quarterTurns;const target=seat("OPTICAL",tape);assert.equal(target.turn,a/90);assert.equal(target.rect.width,h);assert.equal(target.rect.height,w);}
console.log("CASSETTE_INDEXED_SEAT_PASS skew denied, exact 90/270 admitted");
