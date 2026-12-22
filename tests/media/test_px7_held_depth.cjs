const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const code = fs.readFileSync(path.join(__dirname,"../../components/Px7DomeTrackball.js"),"utf8");
const D = vm.runInNewContext(code+"\n({home,move,projection,glassPoint})");
const r = 120;
for (const [dx,dy] of [[1,0],[0,1],[.6,.8]]) {
    for (const n of [.01,.18,.5]) {
        const pose = D.move(D.home(),0,0,r*n*dx,r*n*dy,r);
        const disc=D.projection(pose,r,.13), cap=D.projection(pose,r), lens=D.projection(pose,r,.42);
        assert.ok(Math.hypot(disc.x,disc.y)<Math.hypot(cap.x,cap.y));
        assert.ok(Math.hypot(cap.x,cap.y)<Math.hypot(lens.x,lens.y));
        const p=D.glassPoint(pose,r,.55,.44);
        assert.ok(Math.hypot(p.x-(r*(lens.a*.55+lens.c*.44)+lens.x),
                             p.y-(r*(lens.b*.55+lens.d*.44)+lens.y))>.0001);
        const back=D.move(pose,r*n*dx,r*n*dy,0,0,r);
        assert.ok(Math.hypot(back.pitch,back.yaw)<1e-10);
    }
}
assert.equal(D.glassPoint(D.home(),r,.25,-.5).x,30);
assert.equal(D.glassPoint(D.home(),r,.25,-.5).y,-60);
console.log("PX-7 held depth: continuous reversible horizontal, vertical and diagonal movement");
