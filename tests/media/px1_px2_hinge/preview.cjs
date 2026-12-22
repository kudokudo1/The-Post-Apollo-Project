const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const {geometry,wing}=require("./geometry.cjs");
function fixture(chassis,keybed) {
    const base=wing(keybed,1,1), h=base.height, w=base.width;
    const viewWidth=2*Math.ceil(Math.hypot(w,h)+geometry.gap/2+16);
    function body(dir) {
        const id=dir===-1?"PX-1":"PX-2", x=dir===-1?-w:0;
        const capX=dir===-1?0:-geometry.tabDepth;
        const bed=Array.from({length:18},(_,i)=>`<rect x="${(x+12+i*(w-24)/18).toFixed(2)}" y="${h*.57}" width="${(w-24)/18-1}" height="${h*.31}" rx="1" fill="#cfc9d1"/>`).join("");
        return `<g transform="translate(${dir*geometry.gap/2},0)"><g class="wing" data-tucked="${dir===-1?90:-90}" transform="rotate(${dir===-1?90:-90} 0 0)">
            <rect x="${x}" y="0" width="${w}" height="${h}" rx="8" fill="#3f3548" stroke="#a48daf"/>
            <rect x="${x+15}" y="${h*.19}" width="${w*.26}" height="${h*.23}" rx="3" fill="#1e1424"/>
            ${bed}<text x="${x+w*.6}" y="${h*.39}">${id}</text>
            <g class="tab" role="button" tabindex="0" aria-label="Swing ${id} out" aria-expanded="false" data-label="${id}">
                <rect x="${capX}" y="${geometry.tabInset}" width="${geometry.tabDepth}" height="${geometry.tabLength}" rx="2"/>
                <path d="M${capX+5},${geometry.tabInset+14}v${geometry.tabLength-28}" stroke="#e2bee9"/>
            </g>
        </g></g>`;
    }
    return `<section><h2>${chassis}px Hi-Fi case</h2><svg viewBox="${-viewWidth/2} ${-w-12} ${viewWidth} ${w+h+27}" aria-label="Mirrored ${chassis}px lower-instrument hinge study">
       ${body(-1)}${body(1)}
       <rect x="${-chassis/2}" y="${-w-5}" width="${chassis}" height="${w+5}" rx="9" fill="#1d1822" stroke="#805b8b"/>
       <path d="M${-chassis/2+6},-1h${chassis-12}" stroke="#a67ab3"/>
       <rect x="${-chassis*.41}" y="-132" width="${chassis*.82}" height="78" rx="8" fill="#110d17" stroke="#4e686a"/>
       <text text-anchor="middle" x="0" y="-84">HI-FI • chassis masks the stowed wings</text>
       <path d="M-19,-12v12 M19,-12v12" stroke="#809f9e" stroke-width="4"/>
    </svg></section>`;
}
const html=`<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>PX-1 / PX-2 mirrored hinge geometry</title>
<style>
body { background:#17111b; color:#e7ddef; font: 15px system-ui,sans-serif; max-width:1120px; margin:32px auto; padding:0 18px; }
h1{font-size:26px}h2{font-size:16px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(290px,1fr));gap:24px}
section{background:#241a2b;padding:14px;border-radius:8px} svg{display:block;width:100%;overflow:visible}
svg text{fill:#d6dce5;font:14px system-ui,sans-serif;pointer-events:none}
.tab{cursor:pointer;outline:none}.tab rect{fill:#796282;stroke:#ac85ae}.tab:hover rect,.tab:focus-visible rect{fill:#a24b78}
</style>
<body><h1>PX-1 &amp; PX-2: mirrored lower hinges</h1>
<p>Click either hanging tab to swing that whole module out. Click its inner tab again to tuck it. The other wing stays where it is.</p>
<p>Geometry study only: no desktop mounting, keyboard/audio actions, cords, or media exits are simulated.</p>
<div class="grid">${fixture(360,400)}${fixture(520,520)}</div>
<script>
const instant=globalThis.matchMedia?.("(prefers-reduced-motion: reduce)")?.matches;
for(const cap of document.querySelectorAll(".tab")) {
  const wing=cap.closest(".wing"), tuck=Number(wing.dataset.tucked);
  let open=false, angle=tuck, frame=0;
  function paint(value) {angle=value;wing.setAttribute("transform","rotate("+value+" 0 0)");}
  const toggle=() => {
    open=!open;
    if(frame) cancelAnimationFrame(frame);
    const start=angle,target=open?0:tuck;
    if (instant) paint(target);
    else {
      const t0=performance.now();
      function tick(now) {
        const t=Math.max(0,Math.min(1,(now-t0)/420));
        const eased=t*t*(3-2*t);
        paint(start+(target-start)*eased);
        frame=t<1?requestAnimationFrame(tick):0;
      }
      frame=requestAnimationFrame(tick);
    }
    cap.setAttribute("aria-expanded",String(open));
    cap.setAttribute("aria-label",(open?"Tuck ":"Swing ")+cap.dataset.label+(open?"":" out"));
  };
  cap.addEventListener("click",toggle);
  cap.addEventListener("keydown",e=>{if(e.key==="Enter"||e.key===" "){e.preventDefault(); if(!e.repeat)toggle();}});
}
</script></body></html>
`;
const file=path.join(__dirname,"fixture.html");
if(process.argv.includes("--write"))fs.writeFileSync(file,html);
else {
    assert.equal(fs.readFileSync(file,"utf8"),html);
    // Exercise exact fixture controls and their local independent state.
    const vm=require("node:vm"), devices=[];
    for(const id of ["PX-1","PX-2","PX-1","PX-2"]){
        const attrs={}, listeners={}, wingAttrs={};
        const wing={dataset:{tucked:id==="PX-1"?"90":"-90"},setAttribute:(k,v)=>wingAttrs[k]=v};
        devices.push({dataset:{label:id}, setAttribute:(k,v)=>attrs[k]=v,
            closest:()=>wing, addEventListener:(n,f)=>listeners[n]=f, attrs, listeners, wingAttrs});
    }
    vm.runInNewContext(html.match(/<script>\n([\s\S]*?)<\/script>/)[1],
        {matchMedia:()=>({matches:true}),document:{querySelectorAll:()=>devices}});
    devices[0].listeners.click();
    assert.equal(devices[0].attrs["aria-expanded"],"true");
    assert.equal(devices[0].wingAttrs.transform,"rotate(0 0 0)");
    assert.ok(devices.slice(1).every(c=>!c.attrs["aria-expanded"]));
    devices[0].listeners.keydown({key:"Enter",preventDefault(){}});
    assert.equal(devices[0].attrs["aria-expanded"],"false");
    assert.equal(devices[0].wingAttrs.transform,"rotate(90 0 0)");
    console.log("PASS preview is exact/reproducible and each tab toggles only its own wing");
}
