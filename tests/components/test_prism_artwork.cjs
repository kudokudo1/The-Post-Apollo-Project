// Run: node --test tests/components/test_prism_artwork.cjs
const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const scope=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"components/PrismArtwork.js"),"utf8"),scope);
const palette=["DCF3FA","ED981A","F2BE4E","9ECE6A","55CFCA","5B5FD4","A879ED","C74EC7","1B0623"]
    .map(s=>[0,2,4].map(i=>parseInt(s.slice(i,i+2),16)/255));
function render(size,strength=1,border=1,faceHeight=size,glowOnly=false) {
    const face=Math.min(size,faceHeight),pad=Math.ceil(face*.09);
    const W=size+2*pad,H=faceHeight+2*pad,scale=Math.min(2,256/Math.max(W,H));
    const w=Math.min(256,Math.ceil(W*scale)),h=Math.min(256,Math.ceil(H*scale));
    let data;
    scope.paint({createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),
        clearRect(){},putImageData(im){data=im.data;}},w,h,size,faceHeight,pad,border,palette,strength,glowOnly);
    const sample=(fx,fy)=>{
        const col=Math.floor((fx+W/2)/W*w),row=Math.floor((fy+H/2)/H*h);
        assert.ok(col>=0&&col<w&&row>=0&&row<h);
        const i=(row*w+col)*4; return Array.from(data.slice(i,i+4));
    };
    const unit=face/(244/2.4);
    return {w,h,data,sample,icon:(x,y)=>sample((x-103/2.4)*unit,(y-40)*unit)};
}
test("approved angles, constant widths, symmetric entry gap and spectrum anchors",()=>{
    const g=scope.prismGeometry();
    assert.deepEqual(Array.from(g.angles),[25,-20,-2.5,35]);
    assert.equal(g.coreWidth,2.5);
    assert.equal(g.startX,2);assert.equal(g.endX,87);
    assert.equal(g.entryGap,1.33);assert.equal(g.compactGap,2.13);
    assert.equal(g.nodeRadius,5.8);
    assert.equal(g.spectrumIndices[0],0);
    assert.equal(g.spectrumIndices[4],3);assert.equal(g.spectrumIndices[5],3);
    assert.equal(g.spectrumIndices.at(-1),6);
});
test("bounded raster, white rear and saturated cyan outgoing node at seven sizes",()=>{
    for(const size of [24,32,44,64,96,128,256]) {
        const r=render(size);
        assert.ok(r.w<=256&&r.h<=256);
        assert.equal(r.data.length,r.w*r.h*4);
        const back=r.icon(39,40),front=r.icon(45,40);
        assert.ok(back[0]>=back[1]*.75&&back[2]>200,"white rear "+size);
        assert.ok(front[0]<front[1]&&front[0]<front[2],"colored front "+size);
        assert.ok(back[3]>240&&front[3]>240,"opaque node "+size);
    }
});
test("exterior glow and interior artwork are separated by the native white border",()=>{
    const r=render(96),half=48;
    const bl=r.sample(-half-1,half+1),tr=r.sample(half+1,-half-1);
    const tl=r.sample(-half-1,-half-1),br=r.sample(half+1,half+1);
    assert.ok(bl[0]>bl[1]&&bl[1]>bl[2]);
    assert.ok(tr[0]>tr[1]&&tr[2]>tr[1]);
    for(const c of [tl,br]) assert.ok(c[1]>c[0]&&c[2]>c[0]&&c[3]>0);
    assert.equal(r.sample(half-.5,0)[3],0,"native border stays clear");
    assert.equal(render(96,0).sample(half+1,0)[3],0,"glow-off exterior");
});
test("rectangular allocation is centered and keeps the raster bounded",()=>{
    const r=render(220,1,2,44);
    assert.ok(r.w<=256&&r.h<=256);
    const back=r.icon(39,40),front=r.icon(45,40);
    assert.ok(back[2]>200&&front[1]>front[0]);
});
test("component uses canonical colors and existing action behavior without sampled sources",()=>{
    const qml=fs.readFileSync(path.join(root,"components/PrismButton.qml"),"utf8");
    const qmldir=fs.readFileSync(path.join(root,"components/qmldir"),"utf8");
    assert.match(qml,/ActionButton\s*\{/);
    for(const c of ["white","orange","yellow","green","cyan","blue","purple","magenta","black"])
        assert.match(qml,new RegExp("Colors\\."+c+"\\b"));
    assert.match(qml,/keyboardActivationSignal: "leftClicked"/);
    assert.match(qml,/contentGlowSource: null/);
    assert.match(qml,/rasterLimit: 256/);
    assert.doesNotMatch(qml,/\b(?:Timer|Process|ShaderEffectSource)\s*\{/);
    assert.match(qmldir,/^PrismButton 1\.0 PrismButton\.qml$/m);
});

test("cached glow-only layer preserves opaque prism cores below it",()=>{
    const base=render(50),halo=render(50,1,1,50,true);
    assert.equal(base.icon(42,40)[3],255);
    assert.ok(halo.icon(42,40)[3]<base.icon(42,40)[3],"glow-only must not redraw nucleus");
    assert.ok(halo.sample(-26,26)[3]>0,"original spectral exterior exists on glow layer");
});
test("Prism always uses one native pixel border underneath state-reactive cached glow",()=>{
    const qml=fs.readFileSync(path.join(root,"components/PrismButton.qml"),"utf8");
    for(const state of ["idle","hover","pressed","selected","keyboardSelected"])
        assert.ok(qml.includes(state+"BorderWidth: 1"),state+" one pixel");
    assert.ok(!qml.includes("border.width: root.activeBorderWidth"),"no top overlay border");
    assert.ok(qml.includes('objectName: "prismGlowArtwork"'));
    assert.ok(qml.includes("opacity: root.glowEmphasisOpacity"));
    assert.ok(qml.includes("root.prismPalette,root.spectralGlowStrength,true"));
    assert.ok(!qml.includes("onGlowEmphasisOpacityChanged"),"opacity should not rerasterize");
});

test("actual open state follows yellow/magenta module grammar while closed retains Prism",()=>{
    const qml=fs.readFileSync(path.join(root,"components/PrismButton.qml"),"utf8");
    assert.match(qml,/idleFillColor: Colors\.black/);
    assert.match(qml,/idleBorderColor: Colors\.white/);
    assert.match(qml,/selectedFillColor: Colors\.yellow/);
    assert.match(qml,/selectedBorderColor: Colors\.magenta/);
    assert.match(qml,/selectedForegroundColor: Colors\.magenta/);
    assert.match(qml,/selectedSoftGlowColor: Colors\.magenta/);
    assert.match(qml,/selectedWideGlowColor: Colors\.magenta/);
    assert.match(qml,/pressedFillColor: selected \? Colors\.yellow : Colors\.black/);
    assert.match(qml,/opacity: root\.selected \? 0 : 1/);
    assert.match(qml,/active: root\.selected \|\| root\.openArtworkPrepared/);
    assert.match(qml,/onLoaded: root\.openArtworkPrepared = true/);
    assert.match(qml,/root\.openPalette,root\.spectralGlowStrength/);
    assert.match(qml,/opacity: root\.selected \? 1 : 0/);
    const dock=fs.readFileSync(path.join(root,"modules/PrismDock.qml"),"utf8");
    assert.match(dock,/selected: prismDock\.menuOpen/);
    assert.match(dock,/prismBorderColor: prismButton\.idleBorderColor/);
});


test("Canvas submission preserves the analytic pixels without synchronous surface reads",()=>{
    const source=fs.readFileSync(path.join(root,"components/PrismArtwork.js"),"utf8");
    assert.doesNotMatch(source,/\bgetImageData\s*\(/);
    for(const size of [26,34,50]) for(const selected of [false,true]) for(const glowOnly of [false,true]){
        const pad=Math.ceil(size*.09), w=(size+2*pad)*2, h=w;
        const colors=selected?palette.map((p,i)=>i===8?palette[2]:palette[7]):palette;
        let expected;
        const createImageData=(w,h)=>({data:new Uint8ClampedArray(w*h*4)});
        scope.paint({createImageData,clearRect(){},putImageData(im){expected=im.data;}},
            w,h,size,size,pad,1,colors,1,glowOnly);
        const actual=new Uint8ClampedArray(w*h*4);
        let writes=0;
        const ctx={createImageData,clearRect(){actual.fill(0);},
            putImageData(){assert.fail("native fill path must not depend on putImageData");},
            getImageData(){assert.fail("render surface readback during paint");},
            fillStyle:"",
            fillRect(x,y,width,height){
                assert.ok(Number.isInteger(x)&&Number.isInteger(y)&&Number.isInteger(width));
                assert.ok(x>=0&&y>=0&&width>0&&height===1&&x+width<=w&&y<h);
                const m=this.fillStyle.match(/^rgba\((\d+),(\d+),(\d+),([0-9.]+)\)$/);
                assert.ok(m);
                const pixel=[+m[1],+m[2],+m[3],Math.round(+m[4]*255)];
                for(let col=x;col<x+width;col++) actual.set(pixel,(y*w+col)*4);
                writes++;
            }};
        scope.paint(ctx,w,h,size,size,pad,1,colors,1,glowOnly);
        assert.ok(writes>0&&writes<=w*h);
        for(let i=0;i<expected.length;i+=4){
            const want=expected[i+3]<2?[0,0,0,0]:Array.from(expected.slice(i,i+4));
            assert.deepEqual(Array.from(actual.slice(i,i+4)),want);
        }
    }
});
