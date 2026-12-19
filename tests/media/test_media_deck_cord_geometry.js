const fs = require("node:fs");
const test = require("node:test");
const assert = require("node:assert/strict");
const vm = require("node:vm");
const path = require("node:path");
const context = {};
vm.runInNewContext(fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckCordGeometry.js"), "utf8")
    .replace(/^\.pragma library\n/, ""), context);

const { solve, bounds, svg } = context;
const p = (x, y) => ({ x, y });
const minus = (a, b) => p(a.x-b.x, a.y-b.y);
const norm = d => Math.hypot(d.x, d.y);
const normalize = d => p(d.x/norm(d),d.y/norm(d));
const near = (a,b,epsilon=1e-8) => assert.ok(norm(minus(a,b)) < epsilon, JSON.stringify([a,b]));
const segments = g => [g.a,g.c0,g.c1,g.mid,g.c2,g.c3,g.b];

test("exact rotated exits and a continuous center tangent at short and long distances", () => {
    for (const distance of [0.1, 2, 15, 100, 1200]) {
        for (let sector = 0; sector < 32; ++sector) {
            const rad = sector * Math.PI / 16;
            const a = p(-10,110), b = p(distance * .65 - 10, 110 + distance * .9);
            const u = p(Math.cos(rad),Math.sin(rad));
            const v = p(Math.cos(1.4+rad),Math.sin(1.4+rad));
            const g = solve(a,u,b,v);
            near(g.a,a); near(g.b,b);
            near(normalize(minus(g.c0,a)),u);
            near(normalize(minus(g.c3,b)),v);
            near(minus(g.mid,g.c1),minus(g.c2,g.mid));
            assert.ok(norm(minus(g.c0,a)) <= 57.0001);
            assert.ok(norm(minus(g.c3,b)) <= 57.0001);
            const clip = bounds(g,8);
            for (const mark of segments(g)) {
                assert.ok(mark.x - clip.x >= 7.99 && clip.x + clip.width - mark.x >= 7.99);
                assert.ok(mark.y - clip.y >= 7.99 && clip.y + clip.height - mark.y >= 7.99);
            }
        }
    }
});

test("solves the same screen route across layers, in reverse, or when translated", () => {
    const a = p(20,80), b = p(690,170), u = p(0,-1), v = p(1,.3);
    const origin = p(500.25,-10.5);
    const translate = q => p(q.x+origin.x,q.y+origin.y);
    const first = solve(a,u,b,v);
    const reverse = solve(b,v,a,u);
    const moved = solve(translate(a),u,translate(b),v);
    segments(first).forEach((q,i) => {
        near(q,segments(reverse)[6-i]);
        near(q,minus(segments(moved)[i],origin));
    });
    assert.match(svg(moved,origin.x,origin.y),/^M 20 80 C .* C .* 690 170$/);
});

test("small frame-to-frame contact motion has bounded geometry, without a minimum slack snap", () => {
    for (const distance of [1, 5, 14, 25, 165, 1045]) {
        const a=p(30,30), b=p(30+distance,30);
        const first=solve(a,p(0,-1),b,p(0,-1));
        const moved=solve(a,p(.002,-1),p(b.x+.16,b.y+.24),p(-.002,-1));
        segments(first).forEach((q,i) => near(q,segments(moved)[i],.65));
    }
    const straight=solve(p(30,30),p(0,1),p(30,88),p(0,-1));
    assert.ok(segments(straight).every(q=>q.x===30));
    assert.equal(solve(p(8,8),p(0,1),p(8,8),p(0,-1)),null);
    assert.equal(svg(null),"");
});
