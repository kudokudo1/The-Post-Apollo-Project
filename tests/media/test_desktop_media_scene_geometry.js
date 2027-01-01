const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");
const Photo=vm.runInNewContext(fs.readFileSync(path.join(__dirname,"../../components/PhysicalPhotoPrintPolicy.js"),"utf8")+"\n({valid,kind,geometry,rotatedBands,rotatedBounds});");
const g=vm.createContext({Photo});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckDesktopMediaGeometry.js"),"utf8").replace(/^.pragma library/m,"").replace(/^\.import .*$/m,""),g);
const pose = Object.freeze({output:"private-output",screenWidth:960,screenHeight:640,x:33.5,y:47.25});
const disk = Object.freeze({id:"disc-1",state:"ready",receipt:Object.freeze({kind:"take",uri:"file:///fake.wav",identity:"fixture-wave"}),pose,size:130});
const tape = Object.freeze({id:"cass-1",state:"ready",receipt:Object.freeze({kind:"cassette",folder:"/fixture-album",identity:"fixture-dir"}),pose,size:.6});
const optical=Object.freeze({...disk,id:"written-1",receipt:{...disk.receipt,kind:"optical-written"},size:195});
const view = (r) => g.ready(r,"private-output",960,640);
assert.equal(view(disk).row,disk);
assert.equal(view(tape).w,225.5*.6);
assert.equal(view(optical).w,195);assert.equal(view(optical).tape,false);
assert.equal(view({...optical,state:"source-unavailable"}),null);
assert.equal(g.ready(disk,"different output",960,640),null);
assert.equal(g.ready(disk,"private-output",1920,1280),null);
assert.equal(view({...disk,state:"source-unavailable"}),null);
assert.equal(view({...disk,pose:{...pose,x:959}}),null);
assert.equal(g.items([disk,tape,disk],"private-output",960,640).length,2);
for(const row of [disk,tape,optical]) {
    const item=view(row);
    const w=item.w*g.parkedScale, h=item.h*g.parkedScale;
    const bands=g.bodyRects(item);
    assert.equal(g.contains(bands,0,0),false);
    assert.equal(g.contains(bands,w*.23,h*.44),true);
    assert.equal(g.contains(bands,w*(item.tape?.17:.5),h*(item.tape?.8:.5)),false);
    assert.ok(g.maskRects(item).every(b=>b.x>=pose.x && b.y>=Math.floor(pose.y) && b.width>0 && b.height>0));
    for (const pick of [{x:.11,y:.27},{x:.55,y:.8},{x:.84,y:.49}]) {
        for (const s of [g.parkedScale,.77,1]) {
            const p={x:456.5,y:301.25};
            const r=g.dragRect(item,p,pick,s);
            assert.ok(Math.abs(r.x+pick.x*r.width-p.x)<1e-9);
            assert.ok(Math.abs(r.y+pick.y*r.height-p.y)<1e-9);
        }
    }
}
console.log("DESKTOP_MEDIA_SCENE_GEOMETRY_PASS");
