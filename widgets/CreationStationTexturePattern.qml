import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Fields
import "CreationStationCausticField.js" as Caustics
import "CreationStationWearPolicy.js" as Wear

// Deterministic bounded 2D pattern specimen, not optical simulation. Grain
// remains the existing PlasticGrain component in the shared recipe renderer.
Canvas {
    id: patternCanvas
    required property var parameters
    property real chamferCut: 0
    property var causticMotion:null
    property var wearMask:null
    onWearMaskChanged:if(parameters?.pattern==="fibers")requestPaint()
    onCausticMotionChanged:if(parameters&&parameters.pattern==="caustics")requestPaint()
    property real roundedRadius: 0
    onParametersChanged:requestPaint()
    onChamferCutChanged:requestPaint()
    onRoundedRadiusChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onAvailableChanged:if(available)requestPaint()
    function hash(n) {
        const x=Math.sin((n+(parameters?parameters.seed:0)*113.91)*12.9898+78.233)*43758.5453;
        return x-Math.floor(x);
    }
    antialiasing:true
    onPaint: {
        const c=getContext("2d");
        c.reset();c.clearRect(0,0,width,height);
        if(!parameters||width<=0||height<=0||(parameters.pattern!=="paint"&&parameters.pattern!=="copper"&&!Fields.animalPrint(parameters.pattern)&&(parameters.density===0||parameters.strength===0)))return;
        const w=width,h=height;
        const density=parameters.density/1000,strength=parameters.strength/1000,variation=parameters.mottle/1000;
        const angle=parameters.angle*Math.PI/180;
        const scale=parameters.scale/100,bend=parameters.bend/1000;
        const tint=parameters.tintStrength/1000;
        const hue=parameters.tintHue/360;
        const cut=Math.min(chamferCut,w/2,h/2);
        if(cut>0) {
            c.beginPath();c.moveTo(cut,0);c.lineTo(w-cut,0);c.lineTo(w,cut);
            c.lineTo(w,h-cut);c.lineTo(w-cut,h);c.lineTo(cut,h);c.lineTo(0,h-cut);c.lineTo(0,cut);c.closePath();c.clip();
        } else if(roundedRadius>0) {
            const radius=Math.min(roundedRadius,w/2,h/2);
            c.beginPath();c.roundedRect(0,0,w,h,radius,radius);c.clip();
        }
        // Stable seed per feature. Variation changes its contrast/length,
        // density changes the count/spacing, strength controls actual ink.
        function ink(seed) {
            const rgb=hash(seed+19)>.48?"255,255,255":"0,0,0";
            const a=strength*(.12+.52*hash(seed+31)*variation+.18*(1-variation));
            if(tint===0)return "rgba("+rgb+","+a+")";
            // Tint marks only, not the specimen substrate. Preserve neutral
            // highlight/shadow polarity while letting the pigment hue vary.
            const light=rgb==="255,255,255";
            const pigment=Qt.hsla(hue,.84,light?.68:.22,1);
            const neutral=light?1:0;
            return Qt.rgba(neutral+(pigment.r-neutral)*tint,neutral+(pigment.g-neutral)*tint,
                neutral+(pigment.b-neutral)*tint,a);
        }
        const area=Math.min(w*h,1024*1024);
        if(parameters.pattern==="paint") {
            // A solid painted pigment, never an artificial grain. The
            // sheen is retained in the recipe for the local-light preview.
            if(parameters.paletteTint){
                const field=c.createLinearGradient(0,0,0,h);
                field.addColorStop(0,Qt.rgba(...Fields.palettePigment(parameters,0),1));
                field.addColorStop(1,Qt.rgba(...Fields.palettePigment(parameters,1),1));
                c.fillStyle=field;
            }else c.fillStyle=Qt.rgba(...Fields.paintColor(parameters),1);
            c.fillRect(0,0,w,h);
        } else if(parameters.pattern==="fibers"||parameters.pattern==="scratches") {
            const scratch=parameters.pattern==="scratches";
            const count=Math.min(1400,Math.ceil(area*density/((scratch?310:95)*scale)));
            for(let i=0;i<count;i++) {
                const n=i*13+1,x=hash(n)*w,y=hash(n+3)*h;
                const a=angle+(hash(n+4)-.5)*variation*(scratch?.45:.7);
                let length=((scratch?25:5)+hash(n+6)*(scratch?100:28)*(0.35+variation*.65))*scale;
                // The existing deterministic fiber generator omits actual
                // individual strands locally and shortens those remaining.
                // All un-worn materials and other pattern types stay exact.
                if(!scratch&&wearMask){
                    const local=Wear.sample(wearMask.grid,x/w,y/h)*wearMask.strength;
                    if(local>0&&hash(n+127)<local*.95)continue;
                    length*=1-local*.58;
                }
                c.strokeStyle=ink(n);c.lineWidth=scratch?.65:.75+hash(n+7)*variation;
                c.beginPath();c.moveTo(x,y);
                const dx=Math.cos(a)*length,dy=Math.sin(a)*length;
                if(bend===0)c.lineTo(x+dx,y+dy);
                else {
                    const b=(hash(n+9)-.5)*bend*.85;
                    c.quadraticCurveTo(x+dx*.48-dy*b,y+dy*.48+dx*b,x+dx-dy*b,y+dy+dx*b);
                }
                c.stroke();
            }
        } else if(parameters.pattern==="speckles") {
            const count=Math.min(1600,Math.ceil(area*density/(72*scale)));
            for(let i=0;i<count;i++) {
                const n=i*11+5,x=hash(n)*w,y=hash(n+2)*h,r=(.7+hash(n+4)*(1+variation*2.8))*scale;
                c.fillStyle=ink(n);c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.fill();
            }
        } else if(parameters.pattern==="waves") {
            const span=Math.min(1500,Math.hypot(w,h)),spacing=(36-density*29)*scale,amplitude=(2+variation*11+bend*28)*scale;
            c.save();c.translate(w/2,h/2);c.rotate(angle);
            const count=Math.min(200,Math.ceil(span/spacing)+1);
            for(let i=0;i<count;i++) {
                const y=-span/2+i*spacing;
                c.strokeStyle=ink(i*13+8);c.lineWidth=1+variation*.4;
                c.beginPath();
                for(let x=-span/2;x<=span/2+6;x+=6) {
                    const yy=y+amplitude*Math.sin(x/(12*scale+spacing*.4)+i*.28);
                    if(x===-span/2)c.moveTo(x,yy);else c.lineTo(x,yy);
                }
                c.stroke();
            }
            c.restore();
        } else if(parameters.pattern==="caustics") {
            // Blue optical field + shared thin bright curved network.
            // Actual light pattern, not elevated honeycomb or volume mesh.
            const blue=Qt.hsla(hue,.83,.43,1);
            const water=Qt.rgba(.02+(blue.r-.02)*tint,.42+(blue.g-.42)*tint,.68+(blue.b-.68)*tint,strength);
            const field=c.createLinearGradient(0,0,w*.82,h);
            field.addColorStop(0,Qt.rgba(water.r*.55,water.g*.76,water.b*.91,strength));
            field.addColorStop(.48,water);
            field.addColorStop(1,Qt.rgba(Math.min(1,water.r+.025),Math.min(1,water.g*1.12),Math.min(1,water.b*1.08),strength));
            c.fillStyle=field;c.fillRect(0,0,w,h);
            const edges=Caustics.makeField(w,h,parameters,causticMotion);
            // Faint second light field and localized broad illumination
            // give the network depth without inventing raised cells.
            const phase=causticMotion?causticMotion.phase*causticMotion.amplitude/100:0;
            for(let i=0;i<7;i++){
                const x=(hash(i*33+41)+.06*Math.sin(phase*.45+i))*w,y=(hash(i*41+19)+.04*Math.cos(phase*.61+i))*h;
                const r=Math.min(w,h)*(.18+.28*hash(i*15+8));
                const soft=c.createRadialGradient(x,y,0,x,y,r);
                soft.addColorStop(0,Qt.rgba(.5,.91,1,.11*strength));soft.addColorStop(1,Qt.rgba(.5,.91,1,0));
                c.fillStyle=soft;c.fillRect(0,0,w,h);
            }
            c.lineCap="round";c.lineJoin="round";
            function strokeWidth(edge,width,alpha) {
                c.beginPath();c.moveTo(edge.points[0][0],edge.points[0][1]);
                for(let i=1;i<edge.points.length;i++)c.lineTo(edge.points[i][0],edge.points[i][1]);
                c.strokeStyle=Qt.rgba(.77,.97,1,alpha*strength*edge.glint);
                c.lineWidth=width;c.stroke();
            }
            const faint=Caustics.makeField(w,h,Object.assign({},parameters,{seed:(parameters.seed+71)%10000,scale:Math.min(300,Math.round(parameters.scale*1.28))}),
                causticMotion?Object.assign({},causticMotion,{phase:phase*.73}):null);
            for(const e of faint)strokeWidth(e,.75,.15);
            for(const e of edges)strokeWidth(e,3.4,.13);
            for(const e of edges)strokeWidth(e,1.35,.46);
            for(const e of edges){
                // A varying-width bright core follows the shared curved
                // boundary; soft portions and local hotspots resemble
                // optical concentration rather than even mesh lines.
                for(let i=1;i<e.points.length;i++){
                    const a=e.points[i-1],b=e.points[i],pulse=.5+.5*Math.sin((a[0]+b[0])*.09+(a[1]+b[1])*.071+phase*1.4);
                    c.beginPath();c.moveTo(a[0],a[1]);c.lineTo(b[0],b[1]);
                    c.lineWidth=.46+Math.pow(pulse,3)*1.05;
                    c.strokeStyle=Qt.rgba(.93,1,1,strength*e.glint*(.58+.42*pulse));c.stroke();
                }
            }
        } else if(parameters.pattern==="aluminum") {
            // Existing PX-6 paint-only HifiBrushedCapTexture recipe:
            // canonical dark alloy, four idle sheen stops and two-pixel
            // brush marks. The draft adds bounded direction, spacing,
            // contrast, seed and tint without touching the real cap owner.
            const base=Colors.hifiBrushedKeyBase(Colors.black);
            const metal=tint>0?Qt.tint(base,Qt.hsla(hue,.60,.40,tint*.6)):base;
            function shine(a,t){
                const pigment=parameters.paletteTint?Qt.rgba(...Fields.palettePigment(parameters,t),1):metal;
                return Qt.tint(pigment,Qt.rgba(.66,.59,.72,a));
            }
            const sheen=c.createLinearGradient(0,0,w*.30,h);
            sheen.addColorStop(0,shine(.13,0));sheen.addColorStop(.15,shine(.07,.15));
            sheen.addColorStop(.82,shine(.03,.82));sheen.addColorStop(1,shine(.09,1));
            c.fillStyle=sheen;c.fillRect(0,0,w,h);
            const step=Math.max(1,2*scale/Math.max(.1,density));
            function brushLines(start,end,left,right) {
                for(let y=start,i=0;y<end&&i<2000;y+=step,i++){
                    const grain=((Math.round(y)*17+parameters.seed*19)%43+43)%43/650;
                    c.fillStyle=Qt.rgba(.94,.92,1,grain*strength);
                    const loss=variation*hash(i+11)*(right-left)*.40;
                    c.fillRect(left+loss*.35,y,Math.max(1,right-left-loss),Math.max(.65,scale));
                }
            }
            if(angle===0)brushLines(2,h-1,1,w-1);
            else {
                const span=Math.min(1500,Math.hypot(w,h));
                c.save();c.translate(w/2,h/2);c.rotate(angle);
                brushLines(-span/2,span/2,-span/2,span/2);c.restore();
            }
        } else if(parameters.pattern==="copper"&&parameters.pixelArt) {
            // Explicit square pixel tiles, sampled from the same seeded
            // pigment field used by the 3D inspector; no copied sprites.
            const step=Fields.copperPixelStep(parameters),units=2.8/Math.max(w,h);
            const halfX=w*units/2,halfY=h*units/2;
            for(let v=Math.floor(-halfY/step)*step;v<halfY;v+=step)
                for(let u=Math.floor(-halfX/step)*step;u<halfX;u+=step){
                    c.fillStyle=Qt.rgba(...Fields.copperColorAt(parameters,u+step/2,v+step/2),1);
                    const x=Math.round((u+halfX)/units),y=Math.round((v+halfY)/units);
                    const x2=Math.round((u+step+halfX)/units),y2=Math.round((v+step+halfY)/units);
                    c.fillRect(x,y,x2-x,y2-y);
                }
        } else if(Fields.colorField(parameters.pattern)) {
            // Exact same pigment field in flat and geometric inspection.
            // Long fibres, paper creases, rosettes/patches/stripes differ
            // in actual color and are not derived from painted bump maps.
            const cols=Math.max(24,Math.min(208,Math.ceil(w/1.35)));
            const rows=Math.max(16,Math.min(250,Math.ceil(h/1.55)));
            const uSpan=parameters.pattern==="copper"?2.8*w/Math.max(w,h):2.8;
            const vSpan=parameters.pattern==="copper"?2.8*h/Math.max(w,h):1.8;
            for(let j=0;j<rows;j++){
                const y=h*j/rows,v=(j/(rows-1)-.5)*vSpan,gradient=c.createLinearGradient(0,y,w,y);
                for(let i=0;i<=cols;i++){
                    const color=Fields.fieldColorAt(parameters,(i/cols-.5)*uSpan,v);
                    gradient.addColorStop(i/cols,Qt.rgba(...color,1));
                }
                c.fillStyle=gradient;c.fillRect(0,y,w,Math.ceil(h/rows)+.1);
            }
        } else if(["drips","rubber","leather"].includes(parameters.pattern)) {
            // Same continuous material heightfield as the true 3D inspector.
            // Native strip gradients visualize scalar tone without a raster
            // upload, plateaus or per-pixel JS painting.
            const cols=Math.max(16,Math.min(112,Math.ceil(w/3)));
            const rows=Math.max(12,Math.min(84,Math.ceil(h/3)));
            const base=Fields.baseColor(parameters);
            function tone(u,v) {
                const f=Fields.profile(parameters,u,v);
                const shade=.52+1.06*f;
                const glow=parameters.pattern==="drips"?.07*Math.pow(f,3):0;
                return Qt.rgba(...base.map(k=>Math.max(0,Math.min(1,k*shade+glow))),strength);
            }
            for(let j=0;j<rows;j++){
                const y=h*j/rows,gradient=c.createLinearGradient(0,y,w,y);
                const v=(j/(rows-1)-.5)*1.8;
                for(let i=0;i<=cols;i++)gradient.addColorStop(i/cols,tone((i/cols-.5)*2.8,v));
                c.fillStyle=gradient;c.fillRect(0,y,w,Math.ceil(h/rows)+.1);
            }
            if(parameters.pattern==="rubber"){
                const count=Math.min(1700,Math.ceil(area*density/(85*scale)));
                for(let i=0;i<count;i++){
                    const k=i*11+19;
                    c.fillStyle=Qt.rgba(.03,.03,.04,strength*(.12+.25*hash(k+1)));
                    c.beginPath();c.arc(hash(k)*w,hash(k+2)*h,.45+hash(k+3)*scale*.85,0,Math.PI*2);c.fill();
                }
            }
        } else if(parameters.pattern==="cells") {
            const radius=(29-density*22)*scale,stepX=Math.sqrt(3)*radius,stepY=1.5*radius;
            let count=0;
            for(let row=-1;row*stepY<h+radius && count<1800;row++) {
                for(let col=-1;col*stepX<w+radius && count<1800;col++,count++) {
                    const cx=col*stepX+(row%2?stepX/2:0),cy=row*stepY;
                    c.beginPath();
                    for(let side=0;side<6;side++) {
                        const a=(side*60-30)*Math.PI/180;
                        const x=cx+Math.cos(a)*radius,y=cy+Math.sin(a)*radius;
                        if(side===0)c.moveTo(x,y);else c.lineTo(x,y);
                    }
                    c.closePath();c.strokeStyle=ink(count+97);c.lineWidth=.8+variation*.5;c.stroke();
                }
            }
        }
    }
}
