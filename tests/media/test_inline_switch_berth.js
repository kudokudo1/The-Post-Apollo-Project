const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path"), vm = require("node:vm");
const root=path.resolve(__dirname,"../../widgets");
const read=name=>fs.readFileSync(path.join(root,name),"utf8");
const C=vm.createContext({});
vm.runInContext(read("MediaDeckCordGeometry.js").replace(/^\.pragma library\n/,""),C);
function run(start,delta,tow,cover=null) {
    const a=start,b={x:a.x+delta.x,y:a.y+delta.y};
    const body=(end,tip)=>tip.y>0 ? {x:end.x-11,y:end.y-30,width:22,height:30}
         : tip.y<0 ? {x:end.x-11,y:end.y,width:22,height:30}
         : tip.x>0 ? {x:end.x-30,y:end.y-11,width:30,height:22}
         : {x:end.x,y:end.y-11,width:30,height:22};
    const bounds=[body(a,tow[0]),body(b,tow[1])];
    const route=C.drape(C.solve(a,tow[0],b,tow[1],0),54,300,220);
    const reserved=C.reserveInlineBerth(route,300,220,bounds,cover);
    assert.equal(reserved.a,a);
    assert.equal(reserved.b,b);
    assert.equal(reserved.c0,route.c0);
    assert.equal(reserved.c3,route.c3);
    const mount=C.inlineBerthMount(reserved,300,220,bounds,cover);
    assert.ok(mount,JSON.stringify({start,delta,tow}));
    const box=C.inlineBox(mount);
    assert.ok(box.width>=17 && box.height>=17 && Math.hypot(box.width,box.height)>=Math.hypot(40,17)-.001);
    assert.ok(box.x>=1 && box.y>=1 && box.x+box.width<=299 && box.y+box.height<=219);
    for (const q of [...bounds,...(cover?[cover]:[])])
        assert.ok(box.x>=q.x+q.width+2 || box.x+box.width<=q.x-2
            || box.y>=q.y+q.height+2 || box.y+box.height<=q.y-2);
}
const down={x:0,y:1}, up={x:0,y:-1}, left={x:-1,y:0}, right={x:1,y:0};
for (const n of [1,6,13,20,32,36,60,73]) {
    for (const tips of [[down,down],[up,up],[down,up],[right,left]]) {
        run({x:92,y:90},{x:n,y:0},tips);
        run({x:92,y:90},{x:0,y:n},tips);
    }
}
run({x:220,y:186},{x:12,y:0},[down,down]); // stationary mounted near output edge
run({x:110,y:120},{x:14,y:0},[down,down],{x:75,y:125,width:104,height:40});
const point={x:90,y:90}, frame={front:{x:90,y:62},axis:down,length:28,span:22};
const heads=[C.inlineHeadBox(frame),C.inlineHeadBox(frame)];
const same=C.coincidentInlineBerth({point,axis:down},{point,axis:down},300,220,heads,null);
assert.equal(same.a,point); assert.equal(same.b,point);
assert.ok(C.inlineBerthMount(same,300,220,heads,null));
const view=read("MediaDeckInlineMode.qml");
assert.match(view,/width: Cord.inlineWidth\s+height: Cord.inlineHeight/);
assert.doesNotMatch(view,/compressed|visualScale/);
assert.match(read("MediaDeckApolloSongCord.qml"),/Math.max\(channelExposed && directionExposed \? 2\*Cord.inlineBerthLength : Cord.inlineBerthLength,lay\)/);
console.log("PASS 66 full-size selector berths: tight free/committed geometry, outlet/seat unchanged, no head/object/output overlap");
