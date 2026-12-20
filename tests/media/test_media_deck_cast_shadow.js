const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const { createHash } = require("node:crypto");

test("cast shadow preserves the original alpha raster at the rails, heels and chamfers", () => {
    const qml = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckW.qml"), "utf8");
    const marker = "            onPaint: {";
    const start = qml.indexOf(marker, qml.indexOf("id: castShadow")) + marker.length;
    const finish = qml.indexOf("\n            }", start);
    const paint = vm.runInNewContext(
        "(function ({width,height,frame,corner,cornerRise},getContext,Qt){" + qml.slice(start, finish) + "})",
        { Math, ink: {r:0,g:0,b:0}, castShadow: {featherReach:20} });
    for (const [width,height,frame,corner,cornerRise,expected] of [
        [548,1190,{x:18,y:9,width:520,height:1094},15,7,"80cc15a155c5fde48f886f491ea9a46423fef7321a550721cc7c9d5617edb05f"],
        [548,1000,{x:18,y:9,width:520,height:910},15,7,"b0a17b839eb397cb0540ecbf0783674ea89faf163817dd447dbd9d453946a44d"],
        [368,750,{x:8,y:4,width:360,height:729},12,12,"de339b57c291d370912cb486c1aed8a74fbf70e2ec24406a7b1be274e03bbaad"],
        [646,1234,{x:0,y:0,width:640,height:1100},15,2,"030e6f6cd99acc45511b09f248b4875baca14263653f095e0b47f1d11c7f3ba7"],
        [399,463,{x:12,y:13,width:375,height:414},9,22,"1c90a71ea4fce4ab30e1508f379829aa73cbeb625e73c1d5856014cdbd3f5c66"]
    ]) {
        const data = new Uint8Array(width * height);
        let alpha = 0;
        const ctx = {
            clearRect() { data.fill(0); },
            set fillStyle(value) { alpha = value; },
            fillRect(x,y,w,h) {
                for (let j=y;j<y+h;++j) data.fill(alpha,j*width+x,j*width+x+w);
            }
        };
        paint({width,height,frame,corner,cornerRise},() => ctx,{rgba: (_r,_g,_b,a) => Math.round(a*255)});
        assert.equal(createHash("sha256").update(data).digest("hex"),expected);
        for (let y=frame.y+frame.height+20;y<height;++y)
            assert.ok(data.subarray(y*width,(y+1)*width).every(value=>value===0),"padding beyond the feather is transparent");
    }
});
