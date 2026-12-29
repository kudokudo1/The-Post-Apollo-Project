import QtQuick

// Deterministic bounded 2D pattern specimen, not optical simulation. Grain
// remains the existing PlasticGrain component in the shared recipe renderer.
Canvas {
    id: patternCanvas
    required property var parameters
    property real chamferCut: 0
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
        if(!parameters||parameters.density===0||parameters.strength===0||width<=0||height<=0)return;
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
        if(parameters.pattern==="fibers"||parameters.pattern==="scratches") {
            const scratch=parameters.pattern==="scratches";
            const count=Math.min(1400,Math.ceil(area*density/((scratch?310:95)*scale)));
            for(let i=0;i<count;i++) {
                const n=i*13+1,x=hash(n)*w,y=hash(n+3)*h;
                const a=angle+(hash(n+4)-.5)*variation*(scratch?.45:.7);
                const length=((scratch?25:5)+hash(n+6)*(scratch?100:28)*(0.35+variation*.65))*scale;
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
