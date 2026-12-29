const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const read=p=>fs.readFileSync(path.join(root,p),"utf8");
const icons=vm.createContext({});
vm.runInContext(read("widgets/CreationStationPickerIcons.js").replace(/^\s*\.pragma library\s*/,""),icons);
test("exact Weather central solar core, no rays, at shared 16px scale",()=>{
    const original=read("BUILD/assets/weather/w1-candidates/sun-uv-moderate.svg");
    const core=original.match(/<path d="([^"]+)" fill="#ffb746"\/>/)[1];
    assert.equal(icons.solarCorePath,core);
    assert.ok(read("assets/icons/hifi-weather-sun.svg").includes('d="'+core+'"'));
    const svg=icons.svg("star","#102030");
    assert.equal((svg.match(/<path /g)||[]).length,1);
    assert.ok(svg.includes('d="'+core+'"'));
    assert.ok(svg.includes('transform="'+icons.solarGlyphTransform+'"'));
    assert.ok(svg.includes('fill="#102030"'));
    assert.ok(!svg.includes("stroke"));
    const dark=icons.svg("star","#102030");
    assert.ok(dark.includes('d="'+core+'"')&&dark.includes('transform="'+icons.solarGlyphTransform+'"'));
    assert.ok(read("assets/creation/picker/star.svg").includes('d="'+core+'"'));
    assert.ok(read("assets/creation/picker/star.svg").includes('transform="'+icons.solarGlyphTransform+'"'));
});
test("Format Canvas uses the exact same four quadratic curves",()=>{
    const calls=[], ctx={save:()=>calls.push(["save"]),restore:()=>calls.push(["restore"]),
        translate:(...a)=>calls.push(["translate",...a]),scale:(...a)=>calls.push(["scale",...a]),
        beginPath:()=>calls.push(["begin"]),moveTo:(...a)=>calls.push(["M",...a]),
        quadraticCurveTo:(...a)=>calls.push(["Q",...a]),closePath:()=>calls.push(["Z"]),fill:()=>calls.push(["fill"])};
    icons.fillSolarStar(ctx,8,8,6,"#AABBCC");
    assert.deepEqual(calls.filter(a=>["M","Q","Z"].includes(a[0])),[
        ["M",0,-28],["Q",3,-4,28,0],["Q",3,4,0,28],["Q",-3,4,-28,0],["Q",-3,-4,0,-28],["Z"]
    ]);
    assert.deepEqual(calls[2],["scale",6/28,6/28]);
    assert.equal(ctx.fillStyle,"#AABBCC");
    assert.match(read("widgets/CreationStationCanvasFormatDecoration.qml"),/PickerIcons\.fillSolarStar\(c,x,y,r,rule.color\)/);
});
