// Coordinate prototype only. The production chassis and connector custody
// are not modified. All lengths are logical pixels at worst-case scale .8.
const assert=require("node:assert/strict"), fs=require("node:fs");
const scale=.8, margin=10, sidePitch=26, redOffset=.72*24;
function frame(w,h,gap) {
    const throat=[margin,w-margin];
    const usbWidth=33*scale, usbCenter=throat[0]-2-usbWidth/2;
    const lineCenter=w+3, head=30*scale, half=head/2;
    const lower=[0,1].map(i=>[h-redOffset-i*sidePitch-half,h-redOffset-i*sidePitch+half]);
    const opener=[h/2-21,h/2+21];
    const whiteCenter=opener[0]-half-2;
    const white=[whiteCenter-half,whiteCenter+half];
    const spare=[white[0]-sidePitch,white[1]-sidePitch];
    const sides=lower.concat([white,spare]);
    const hdmiWidth=usbWidth*1.15, hdmiDepth=8.1*scale*1.2;
    const hdmi=[15,15+hdmiWidth]; // original top USB-C horizontal datum
    const topCableReserve=46; // prototype keepout, not an available native dock claim
    const usb=[usbCenter-usbWidth/2,usbCenter+usbWidth/2];
    const line=[lineCenter-half,lineCenter+half];
    return {w,h,gap,throat,usb,line,sides,opener,hdmi,hdmiDepth,topCableReserve,
        passes:usb[0]>=-gap+2 && usb[1]<=throat[0]-2 && line[0]>=throat[1]+1
            && lower.every(([a,b],i)=>a>=opener[1]+2 && b<=h-2 && (!i || b<=lower[i-1][0]-2))
            && spare[0]>=10 && spare[1]<=white[0]-2 && white[1]<=opener[0]-2
            && hdmi[1]<=w-10 && hdmiDepth<topCableReserve};
}
const cases=[frame(148,168,24),frame(289,260,24)];
assert.ok(cases.every(x=>x.passes));
assert.ok(!frame(148,144,6).passes && !frame(148,210,6).passes);
assert.ok(!frame(148,164,24).passes); // pitch plus 2px cable separation
assert.equal(cases[0].throat[1]-cases[0].throat[0],128);
const rect=(x,y,w,h,fill,other='')=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${fill}" ${other}/>`;
const label=(x,y,t)=>`<text x="${x}" y="${y}" fill="#eee" font-family="sans-serif" font-size="11">${t}</text>`;
let out='<svg xmlns="http://www.w3.org/2000/svg" width="680" height="416" viewBox="0 0 680 416">';
out+=rect(0,0,680,416,'#17111c')+label(25,22,'PX-9 FIXED PORT CASE STUDY • mechanical envelopes, not a mounted device');
for (const [i,c] of cases.entries()) {
    const dx=i?303:51,dy=87;
    out+=label(dx,46,`${c.w} × ${c.h} case • fixed ${c.gap}px dock gap`);
    out+=rect(dx,dy,c.w,c.h,'#38313e','rx="9" stroke="#a291a8"');
    out+=rect(dx-c.gap,dy,c.gap,c.h,'#26202c','stroke="#5a4e60" stroke-dasharray="3 3"');
    out+=rect(dx+c.throat[0],dy+c.h-9,c.throat[1]-c.throat[0],42,'#303446','stroke="#72c9d7" stroke-dasharray="4 4"');
    out+=label(dx+c.throat[0]+4,dy+c.h+27,'Full media sweep');
    out+=rect(dx+c.usb[0],dy+c.h-5,c.usb[1]-c.usb[0],21,'#768498','stroke="#c0d7df"');
    out+=label(dx+c.usb[0]-5,dy+c.h+48,'USB-C');
    out+=rect(dx+c.line[0],dy+c.h-5,c.line[1]-c.line[0],21,'#76677c','stroke="#c5a4ca"');
    out+=label(dx+c.line[0]-5,dy+c.h+48,'Line Out');
    out+=rect(dx+c.hdmi[0],dy-c.topCableReserve,c.hdmi[1]-c.hdmi[0],c.topCableReserve,'none','stroke="#ab9dce" stroke-dasharray="3 3"');
    out+=rect(dx+c.hdmi[0],dy-c.hdmiDepth,c.hdmi[1]-c.hdmi[0],c.hdmiDepth,'#514b68','stroke="#ab9dce"');
    out+=label(dx+c.hdmi[1]+5,dy-7,'HDMI + cable reserve');
    out+=rect(dx+c.w-1,dy+c.opener[0],24,c.opener[1]-c.opener[0],'#615468','rx="2" stroke="#bfadc6"');
    out+=label(dx+c.w+29,dy+c.opener[0]+22,'Opener');
    for (const [j,[a,b]] of c.sides.entries()) {
        out+=rect(dx+c.w-1,dy+a,36,b-a,['#973f43','#a08335','#908996','#75647f'][j],'rx="2"');
        if(j===3) out+=label(dx+c.w+40,dy+a+14,'Speaker Out • physical only');
    }
}
out+='</svg>\n';
if(process.argv.includes("--write"))fs.writeFileSync(__dirname+"/fixture.svg",out);
else assert.equal(fs.readFileSync(__dirname+"/fixture.svg","utf8"),out);
console.log("PASS full throat with fixed USB-C, Line Out, RCA and HDMI; excludes original Compact mask");
