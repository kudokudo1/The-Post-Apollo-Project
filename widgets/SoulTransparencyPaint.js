.pragma library
// Shared viewport-only transparency guide paint. No document pixels or source requests.
// Intensity is spatial coverage, not Canvas opacity. Stable original marks
// grow/reveal at their original coordinates, then converge into neutral gray.
var fullGray=104;
// An absent guide density is a perceptible patterned guide, not solid gray.
var defaultCoverage=40;
function coverage(value){return Number.isFinite(value)?Math.max(0,Math.min(100,value)):defaultCoverage;}
// Artistic scale: physical diameter primary (logarithmic compression), then
// current observer distance moderates each body's apparent glyph footprint.
// Mean apparent angular reference values are deliberately approximate.
function bodySize(p,zoom,span){
    const diam={sun:1392000,moon:3475,mercury:4879,venus:12104,mars:6792,jupiter:142984,saturn:120536,uranus:51118,neptune:49528};
    const mean={sun:1920,moon:1865,mercury:7,venus:22,mars:10,jupiter:38,saturn:17,uranus:3.7,neptune:2.3};
    if(!diam[p[2]])return 0;
    const distanceFactor=p[4]===null?1:Math.max(.78,Math.min(1.18,Math.pow(p[4]/mean[p[2]],.16)));
    const physical=9+14*Math.log(diam[p[2]]/3475)/Math.log(1392000/3475);
    return Math.max(7,Math.min(span*.22,27,physical*distanceFactor*Math.max(.70,Math.min(1.4,zoom))));
}
function paint(ctx,width,height,zoom,seed,astroGuide,astroStars,offsetX,offsetY,bw,bh,minTile,amount,legend=false,astroBodies=[],issReceipt=null){
    const u=legend?0:coverage(amount)/100;
    if(width<=0||height<=0||zoom<=0)return;
    ctx.clearRect(0,0,width,height);
    if(u===1){ctx.fillStyle="#686868";ctx.fillRect(0,0,width,height);return;}
    const t=Math.max(0,Math.min(1,(u-.58)/.42)),gray=t*t*(3-2*t);
    const density=legend?1:.18+.82*Math.min(1,u/.72),growth=legend?1:.65+1.15*u;
    function shade(r,g,b,a){
        const mix=v=>Math.round(v+(fullGray-v)*gray);
        return "rgba("+mix(r)+","+mix(g)+","+mix(b)+","+(a+(1-a)*gray)+")";
    }
    const stride=Math.max(1,Math.pow(2,Math.ceil(Math.log2(minTile/(22*zoom))))),tile=22*stride*zoom;
function hash(x,y,salt){
    let v=Math.imul(x+137,374761393)^Math.imul(y+331,668265263)^Math.imul(salt+17,1274126177)^Math.imul(seed,1597334677);
    v=Math.imul(v^(v>>>13),1274126177);
    return ((v^(v>>>16))>>>0)/4294967296;
}
function star(ctx,x,y,r,points,inner){
    ctx.beginPath();
    for(let i=0;i<points*2;i++){
        const a=-Math.PI/2+i*Math.PI/points,rr=i%2===0?r:r*inner;
        const px=x+Math.cos(a)*rr,py=y+Math.sin(a)*rr;
        if(i===0)ctx.moveTo(px,py);else ctx.lineTo(px,py);
    }
    ctx.closePath();ctx.fill();
}
function curvedStar(ctx,x,y,r,variant){
    ctx.beginPath();
    for(let i=0;i<4;i++){
        const a=-Math.PI/2+i*Math.PI/2,b=a+Math.PI/2;
        const ox=x+Math.cos(a)*r,oy=y+Math.sin(a)*r;
        const nx=x+Math.cos(b)*r,ny=y+Math.sin(b)*r;
        const mid=a+Math.PI/4+(variant ? .15 : 0),depth=r*(variant ? .11 : .24);
        if(i===0)ctx.moveTo(ox,oy);
        ctx.quadraticCurveTo(x+Math.cos(mid)*depth,y+Math.sin(mid)*depth,nx,ny);
    }
    ctx.closePath();ctx.fill();
}
function pixelRing(ctx,x,y,r,compass){
    const u=Math.max(1,Math.round(r/2.5)),px=Math.round(x/u)*u,py=Math.round(y/u)*u;
    const rows=compass?["00100","00100","11011","00100","00100"]:["01110","10001","10001","10001","01110"];
    for(let row=0;row<5;row++)for(let col=0;col<5;col++)
        if(rows[row][col]==="1")ctx.fillRect(px+(col-2)*u,py+(row-2)*u,u,u);
}


ctx.fillStyle=shade(20,16,31,.36);ctx.fillRect(0,0,width,height);
if(astroGuide?.mode==="checker"){
    const cell=Math.max(minTile===14?8:4,Math.min(64,16*stride*zoom));
    // Pattern anchored in logical artboard coordinates, never content pixels.
    const ix0=Math.floor(offsetX/cell),iy0=Math.floor(offsetY/cell);
    for(let iy=iy0;iy*cell-offsetY<height;iy++)for(let ix=ix0;ix*cell-offsetX<width;ix++){
        if(hash(ix,iy,51)>density)continue;
        const size=legend?cell:cell*(.24+.76*Math.min(1,u/.76)),gap=(cell-size)/2;
        const light=(ix+iy)%2===0?200:104;
        ctx.fillStyle=shade(light,light,light,.55);
        ctx.fillRect(ix*cell-offsetX+gap,iy*cell-offsetY+gap,size,size);
    }
    return;
}
if(astroGuide){
    // Terminal cells are a sampled stereographic/azimuthal display receipt, not raw RA/Dec. Map its square field without stretching.
    const span=Math.min(bw,bh),ox=(bw-span)/2-offsetX,oy=(bh-span)/2-offsetY;
    for(const p of astroStars){
        const x=ox+p[0]*span,y=oy+p[1]*span;
        // The receipt supplies every coordinate and magnitude. Coverage only
        // selects a stable subset of these positions and increases mark area.
        if(hash(Math.round(p[0]*1000000),Math.round(p[1]*1000000),52)>density)continue;
        if(span<200&&p[2]<2&&u<.50)continue;
        const r=Math.max(.8,Math.min(14,(1.1+p[2]*.75)*Math.max(.65,Math.min(2.2,zoom))))*growth;
        if(x<-r-2||y<-r-2||x>width+r+2||y>height+r+2)continue;
        ctx.fillStyle=shade(222,211,245,.27+p[2]*.09);
        if(p[2]>=3)curvedStar(ctx,x,y,r,p[2]===5);else if(p[2]===2)star(ctx,x,y,r,4,.26);else{ctx.beginPath();ctx.arc(x,y,r*.55,0,Math.PI*2);ctx.fill();}
    }
    // Body symbols are received from the same local chart as stars. They
    // remain distinct from magnitude/star density, with no invented labels.
    if(span>=36){
        ctx.save();ctx.textAlign="center";ctx.textBaseline="middle";
        for(const p of astroBodies){
            const x=ox+p[0]*span,y=oy+p[1]*span,size=bodySize(p,zoom,span)*(.88+.12*growth);
            if(size<=0||x<-size||y<-size||x>width+size||y>height+size)continue;
            ctx.font=Math.round(size)+"px sans-serif";
            ctx.fillStyle=p[2]==="sun"?shade(250,215,146,.88):shade(225,214,245,.88);
            ctx.fillText(p[3],x,y);
        }
        ctx.restore();
        // Separate satellite instrument marker, not a star, planet or art mark.
        if(issReceipt?.kind==="iss"&&issReceipt.norad===25544&&Array.isArray(issReceipt.point)){
            const x=ox+issReceipt.point[0]*span,y=oy+issReceipt.point[1]*span,size=Math.max(7,Math.min(22,span*.09,14*Math.max(.8,Math.min(1.5,zoom))));
            if(x>=-size&&y>=-size&&x<=width+size&&y<=height+size){
                ctx.save();ctx.lineWidth=Math.max(1,size*.06);ctx.strokeStyle=shade(228,250,255,.95);ctx.fillStyle=shade(81,176,238,.94);
                ctx.fillRect(x-size*.48,y-size*.20,size*.32,size*.40);ctx.strokeRect(x-size*.48,y-size*.20,size*.32,size*.40);
                ctx.fillRect(x+size*.16,y-size*.20,size*.32,size*.40);ctx.strokeRect(x+size*.16,y-size*.20,size*.32,size*.40);
                ctx.beginPath();ctx.moveTo(x-size*.32,y-size*.20);ctx.lineTo(x-size*.32,y+size*.20);ctx.moveTo(x+size*.32,y-size*.20);ctx.lineTo(x+size*.32,y+size*.20);ctx.moveTo(x-size*.48,y);ctx.lineTo(x+size*.48,y);ctx.stroke();
                ctx.fillStyle=shade(245,250,255,.98);ctx.fillRect(x-size*.10,y-size*.25,size*.20,size*.50);
                if(span>=160){ctx.textAlign="center";ctx.textBaseline="top";ctx.font=Math.max(8,Math.round(size*.48))+"px sans-serif";ctx.fillText("ISS",x,y+size*.36);}
                ctx.restore();
            }
        }
    }
    return;
}
if(tile<=0)return;
const margin=40,x0=Math.floor((offsetX-margin)/tile),y0=Math.floor((offsetY-margin)/tile);
for(let iy=y0;iy*tile-offsetY<height+margin;iy++){
    for(let ix=x0;ix*tile-offsetX<width+margin;ix++){
        const gx=ix*stride,gy=iy*stride;
        if(gx<0||gy<0||hash(gx,gy,53)>density)continue;
        // At each LOD, distribute empty cells rather than permitting clusters.
        const blockX=Math.floor(ix/3),blockY=Math.floor(iy/3);
        if(ix%3===Math.floor(hash(blockX,blockY,31)*3)&&iy%3===Math.floor(hash(blockX,blockY,32)*3))continue;
        const x=(gx+.18+.64*hash(gx,gy,2))*22*zoom-offsetX;
        const y=(gy+.18+.64*hash(gx,gy,3))*22*zoom-offsetY;
        const choice=hash(gx,gy,5),size=hash(gx,gy,4);
        const regionX=Math.floor(ix/7),regionY=Math.floor(iy/7);
        const rare=ix%7===2+Math.floor(hash(regionX,regionY,21)*3)&&iy%7===2+Math.floor(hash(regionX,regionY,22)*3);
        const kind=rare?8:choice<.34?0:choice<.47?1:choice<.56?2:choice<.65?3:choice<.74?4:choice<.82?5:choice<.90?6:7;
        const tiers=kind===0?[1.4,2.4,3.7,5.2,7.2,10.5]:kind===1?[2.7,4.4]:kind===8?[9.5,13.5,17.5]:[1.3,2.1,3.0];
        const r=Math.max(1.0,Math.min(18,tiers[Math.min(tiers.length-1,Math.floor(Math.pow(size,kind===0?1.55:1)*tiers.length))]*Math.max(.65,Math.min(2.2,zoom))))*growth;
        ctx.fillStyle=shade(222,211,245,.28+.35*hash(gx,gy,6));
        ctx.strokeStyle=ctx.fillStyle;ctx.lineWidth=Math.max(.7,r*.18);
        if(kind===0){if(hash(gx,gy,7)<.28)curvedStar(ctx,x,y,r,hash(gx,gy,8)<.5);else star(ctx,x,y,r,4,.26);}
        else if(kind===8)curvedStar(ctx,x,y,r,hash(gx,gy,8)<.5);
        else if(kind===6||kind===7)pixelRing(ctx,x,y,r,kind===7);
        else if(kind===1)star(ctx,x,y,r,5,.44);
        else if(kind===2||kind===3){
            ctx.beginPath();ctx.moveTo(x-r,y);ctx.lineTo(x+r,y);ctx.moveTo(x,y-r);ctx.lineTo(x,y+r);ctx.stroke();
            if(kind===2){ctx.beginPath();ctx.rect(x-r*.43,y-r*.43,r*.86,r*.86);ctx.stroke();}
        }else{
            ctx.beginPath();ctx.arc(x,y,r*.62,0,Math.PI*2);
            if(kind===4)ctx.fill();else {ctx.stroke();star(ctx,x+r*.62,y-r*.62,r*.48,4,.25);}
        }
    }
}
}

// A fader is a compact legend, not a second artboard. Keep its actual active
// pattern recognizable at the transparent end and continuously blend to the
// same opaque neutral gray. Horizontal: left to right; vertical: bottom to top.
function paintTrack(ctx,width,height,zoom,seed,mode,stars,offsetX,offsetY,bw,bh,minTile,vertical=false,bodies=[]){
    if(width<=0||height<=0)return;
    ctx.save();
    paint(ctx,width,height,zoom,seed,mode,stars,offsetX,offsetY,bw,bh,minTile,0,true,bodies);
    const gradient=vertical?ctx.createLinearGradient(0,height,0,0):ctx.createLinearGradient(0,0,width,0);
    gradient.addColorStop(0,"rgba(104,104,104,0)");
    gradient.addColorStop(.35,"rgba(104,104,104,.15)");
    gradient.addColorStop(.72,"rgba(104,104,104,.66)");
    gradient.addColorStop(1,"#686868");
    ctx.fillStyle=gradient;ctx.fillRect(0,0,width,height);
    // Exact solid endpoint even with sampling at pixel centers.
    ctx.fillStyle="#686868";
    if(vertical)ctx.fillRect(0,0,width,1);else ctx.fillRect(Math.max(0,width-1),0,1,height);
    ctx.restore();
}
