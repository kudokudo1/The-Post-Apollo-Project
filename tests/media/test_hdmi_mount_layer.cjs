const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
const read=n=>fs.readFileSync(require("node:path").join(__dirname,"../../widgets",n),"utf8");
const deck=read("MediaDeckW.qml"), cord=read("MediaDeckApolloSongCord.qml");
const mounted=deck.match(/function digitalMountedPaintSeat\([^]+?\n    \}/)[0];
const mouth=deck.match(/function mountedDigitalMouth\([^]+?\n    \}/)[0];
const realMouth=vm.runInNewContext(read("MediaDeckCordGeometry.js").replace(/^\.pragma library/,"")+"\nmountedSocketFrame");
const port=deck.match(/function hdmiPort\([^]+?\n    \}/)[0];
const local={name:"dock socket’s actual parent"}, accessory={name:"detached exact accessory surface"};
const context={contextTrayMotion:{ready:true},Image:{Ready:1},Qt:{point:(x,y)=>({x,y})},screen:{width:1000,height:900},
   HdmiGeometry:{outerLip:(h,painted)=>(h-painted)/2+painted*10.25/11,mouthDepth:h=>h*3/11},
   nativeAccessory:s=>s.detached?{accessoryHost:accessory}:null,
   outputSocketPoint:(s,x,y)=>s.project(x,y,530,270),
   CordGeometry:{mountedSocketFrame:realMouth,mountedPoint:(s,host,x,y)=>s.project(x,y,host===accessory?83:50,30)}};
vm.createContext(context); vm.runInContext([mounted,mouth,port].join("\n"),context);
for (const detached of [false,true]) for(const angle of [0,180,-90]) {
   const a=angle*Math.PI/180;
   const s={parent:local,detached,z:2,visible:true,width:28,height:8,paintedHeight:8,status:1,contactCenter:{x:14,y:context.HdmiGeometry.outerLip(8,8)},
       project:(x,y,m,n)=>({x:m+x*Math.cos(a)-y*Math.sin(a),y:n+x*Math.sin(a)+y*Math.cos(a)})};
   const row=context.hdmiPort(s,angle===0?"tray:hdmi":"optical:hdmi",angle===0?"in":"out",{});
   assert.equal(row.nativeHeadSeat.host,detached?accessory:local);
   assert.ok(row.nativeHeadSeat.paintZ>s.z);
   assert.equal(row.angle,angle);
   assert.ok(row.seatedMouthDepth>0);
   assert.ok(Math.abs(row.seat.x-row.nativeHeadSeat.point.x-(detached?447:480))<1e-9);
   assert.ok(Math.abs(row.seat.y-row.nativeHeadSeat.point.y-240)<1e-9);
   s.visible=false;
   assert.equal(context.hdmiPort(s,row.key,row.role,{}).nativeHeadSeat,null);
}
assert.match(cord,/fallbackTier: lead.desktopParked \? "bottom" : lead.desktopWorkLayer && !a.hasClaim && !b.hasClaim \? "overlay" : "top"/);
assert.match(cord,/WlrLayershell.layer: looseLayerState.layer === "bottom" \? WlrLayer.Bottom/);
assert.match(cord,/nativeSeat: hasClaim && !pulled && paintHead/);
assert.match(cord,/id: mountedArt[\s\S]*?parent: plug.nativeSeat\?\.host[\s\S]*?z: plug.nativeSeat\?\.paintZ/);
assert.match(cord,/visible: !mountedArt.visible/);
assert.match(read("MediaDeckHdmiPlugArt.qml"),/hifi-hdmi-front-lip/);
console.log("PASS exact HDMI port rows, registered mount-local layers and top/bottom/side rotation; no change to global held cord");
