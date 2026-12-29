const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const icons=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"widgets/CreationStationPickerIcons.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),icons);
const math=vm.createContext({PickerIcons:icons});
vm.runInContext(fs.readFileSync(path.join(root,"widgets/CreationStationColorMath.js"),"utf8").replace(/^\s*\.pragma library\s*/,"").replace(/^\.import[^\n]*\n/,""),math);
const seed=JSON.parse(fs.readFileSync(path.join(root,"services/hologram/OriginalPalette.json"),"utf8"));
function close(a,b){assert.ok(Math.abs(a-b)<1e-8,[a,b]);}
test("canonical Hologram v2 colors round-trip exactly through opaque RGB/HSV",()=>{
  for(const color of Object.values(seed.palette)){
    const hsv=math.fromHex(color,0);
    assert.equal(math.hex(hsv.h,hsv.s,hsv.v),color);
  }
  assert.equal(math.hex(0,1,1),"#FF0000");
  assert.equal(math.hex(1/3,1,1),"#00FF00");
  assert.equal(math.hex(2/3,1,1),"#0000FF");
  assert.equal(math.hex(1,1,1),"#FF0000");
  assert.equal(math.fromHex("#808080",.73).h,.73);
  assert.equal(math.hex(.9,0,1),"#FFFFFF");
  assert.equal(math.hex(.3,.9,0),"#000000");
  assert.equal(math.fromHex("#12345678",0),null);
  assert.equal(math.hex(NaN,1,1),null);
});
test("square, circular disk, triangular field and four-pointed star invert one common HSV coordinate system",()=>{
  for(const shape of math.shapes){
    for(let a=0;a<=20;a++) for(let b=0;b<=20;b++){
      const s=a/20,v=b/20,p=math.pointFor(shape,s,v);
      const back=math.svAt(shape,p.x,p.y,false,s);
      assert.ok(back,[shape,s,v,p]);
      close(back.s,s);close(back.v,v);
      assert.equal(math.hex(.71,back.s,back.v),math.hex(.71,s,v));
    }
    assert.equal(math.svAt(shape,5,5,false,.4),null);
    const outside=math.svAt(shape,5,5,true,.4);
    assert.ok(outside.s>=0&&outside.s<=1&&outside.v>=0&&outside.v<=1);
  }
});
test("hue ring orientation, wrap, triangle barycentric color and actual black apex",()=>{
  for(let i=0;i<360;i++){
    const t=i/360,p=math.huePoint(t),h=math.hueAt(p.x,p.y);
    close(t,h);
  }
  const tri=math.pointFor("triangle",1,1),white=math.pointFor("triangle",0,1),black=math.pointFor("triangle",.42,0);
  close(tri.x,Math.sqrt(3)/2);close(white.x,-Math.sqrt(3)/2);close(tri.y,-.5);
  close(black.x,0);close(black.y,1);
  assert.equal(math.hex(.6,1,1),"#0066FF");
  assert.equal(math.hex(.6,.5,.5),"#405980");
  assert.equal(math.svAt("triangle",0,1,false,.42).s,.42);
});

test("curved Weather solar core is the actual radial field and scanline boundary",()=>{
  assert.equal(icons.solarCorePath,"M0 -28 Q3 -4 28 0 Q3 4 0 28 Q-3 4 -28 0 Q-3 -4 0 -28Z");
  for(let i=0;i<=100;i++){
    const t=i/100,u=1-t;
    const x=(2*u*t*3+t*t*28)/28,y=(u*u*28+2*u*t*4)/28;
    close(math.starHalfWidth(y),x);
    close(math.starRadius(x,y),Math.hypot(x,y));
    for(const [signX,signY] of [[1,1],[-1,1],[1,-1],[-1,-1]]){
      const bx=x*signX,by=y*signY;
      const sv=math.svAt("star",bx,by,false,.5);
      assert.ok(sv,[i,bx,by]);
      const p=math.pointFor("star",sv.s,sv.v);close(p.x,bx);close(p.y,by);
      assert.equal(math.svAt("star",bx*1.01,by*1.01,false,.5),null);
      const drag=math.svAt("star",bx*3,by*3,true,.5);
      const edge=math.pointFor("star",drag.s,drag.v);close(edge.x,bx);close(edge.y,by);
    }
  }
  assert.equal(math.svAt("star",.32,.32,false,.5),null);
  const drag=math.svAt("star",.6,.6,true,.5);
  const edge=math.pointFor("star",drag.s,drag.v);
  assert.ok(edge.x<.32&&edge.x>.30);close(edge.x,edge.y);
});
