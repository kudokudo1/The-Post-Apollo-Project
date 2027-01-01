// Presentation and bounded exact listing identity, never decoder/transfer authority.
function kind(name) {
    const m=String(name||"").toLowerCase().match(/\.(png|jpe?g)$/);
    return m ? (m[1]==="png"?"png":"jpeg") : "";
}
function receipt(row,folder) {
    if(row?._fileRecord!==true||row.kind!=="f"||row.isDir||row.isParent||!kind(row.name)
            ||typeof folder!=="string"||!folder.startsWith("/")||typeof row.name!=="string"||row.name.includes("/")
            ||row.path!==(folder==="/"?"/":folder+"/")+row.name
            ||!Array.isArray(row.identity)||row.identity.length!==2
            ||!row.identity.every(v=>/^[0-9]+$/.test(v))
            ||!Number.isSafeInteger(row.sizeBytes)||row.sizeBytes<0||!/^-?\d+(?:\.\d+)?$/.test(String(row.modifiedExact))
            ||!/^-?\d+(?:\.\d+)?$/.test(String(row.changeExact))
            ||String(row.permissions||"").length<10||/[xst]/.test(String(row.permissions||"")[3]+String(row.permissions||"")[6]+String(row.permissions||"")[9]))return null;
    function ns(raw){
        const p=String(raw).split("."),frac=(p[1]||"").replace(/0+$/,"");
        if(frac.length>9)return "";
        const digits=(p[0].replace(/^-/,"")+frac.padEnd(9,"0")).replace(/^0+(?=\d)/,"");
        return p[0].startsWith("-")&&digits!=="0"?"-"+digits:digits;
    }
    const m=ns(row.modifiedExact),c=ns(row.changeExact);if(!m||!c)return null;
    return {exact:[String(row.identity[0]),String(row.identity[1]),String(row.sizeBytes),m,c].join(":"),key:JSON.stringify([row.path,row.identity,row.sizeBytes,row.modifiedExact,row.changeExact]),
        path:row.path,folder,name:row.name,args:[row.path,folder,String(row.identity[0]),String(row.identity[1]),String(row.sizeBytes),String(row.modifiedExact),String(row.changeExact)]};
}
function valid(photo,name) {
    return !!photo&&photo.format===kind(name)&&Number.isInteger(photo.width)&&photo.width>0&&photo.width<=192
        &&Number.isInteger(photo.height)&&photo.height>0&&photo.height<=192
        &&typeof photo.png==="string"&&photo.png.length>=32&&photo.png.length<=262144
        &&photo.png.length%4===0&&/^iVBORw0KGgo[A-Za-z0-9+/]*={0,2}$/.test(photo.png);
}
// Original verified dimensions survive the bounded thumbnail. Longest
// raster edge is the user's physical scale ruler, not compressed file size.
function sourceSize(photo){
    const w=photo?.sourceWidth,h=photo?.sourceHeight;
    return Number.isInteger(w)&&Number.isInteger(h)&&w>0&&h>0&&w<=16000&&h<=16000&&w*h<=32000000?{width:w,height:h}:null;
}
function carrierDiameter(name,photo,fullDisc,port){
    if(!kind(name)||!Number.isFinite(fullDisc)||fullDisc<=0||!port?.visible
            ||![port.aperture,port.point?.x,port.point?.y,port.screen?.width].every(Number.isFinite))return 0;
    // This square travel envelope fits the existing mouth, side and top
    // output bounds. The laminate has its own inset, so the widest photo
    // remains a little narrower than the actual opening even in landscape.
    const max=Math.floor(Math.min(port.aperture,port.point.y-18,
        2*Math.min(port.point.x-4,port.screen.width-4-port.point.x)));
    if(max<32)return 0;
    const original=valid(photo,name)?sourceSize(photo):null;
    if(!original)return Math.floor(Math.min(max,fullDisc));
    // Keep small files physically useful. A 2K long edge reaches the slot
    // ceiling; below that interpolate from a floor of 85% CD / 68% slot.
    const floor=Math.min(max,Math.max(fullDisc*.85,max*.68));
    const t=Math.max(0,Math.min(1,(Math.max(original.width,original.height)-256)/(2048-256)));
    return Math.floor(floor+(max-floor)*t);
}
function validLook(photo,name,original){
    const a=sourceSize(photo),b=sourceSize(original);
    return !!photo&&photo.format===kind(name)&&!!a&&(!b||a.width===b.width&&a.height===b.height)
        &&Number.isInteger(photo.width)&&photo.width>0&&photo.width<=1200
        &&Number.isInteger(photo.height)&&photo.height>0&&photo.height<=1200
        &&typeof photo.png==="string"&&photo.png.length>=32&&photo.png.length<=1572864
        &&photo.png.length%4===0&&/^iVBORw0KGgo[A-Za-z0-9+/]*={0,2}$/.test(photo.png);
}
function contains(face,w,h,angle,p){
    const a=angle*Math.PI/180,c=Math.cos(a),s=Math.sin(a),dx=p.x-w/2,dy=p.y-h/2;
    const x=w/2+dx*c+dy*s,y=h/2-dx*s+dy*c;
    return x>=face.x&&x<=face.x+face.width&&y>=face.y&&y<=face.y+face.height+face.depth;
}
function geometry(w,h,format,photo) {
    // The substrate follows the photo's aspect, not the square carrier hull.
    // Extremely wide/tall images are letterboxed inside the bounded aperture.
    const source=sourceSize(photo)??photo;
    const aspect=source?.width>0&&source?.height>0?Math.max(.5,Math.min(2,source.width/source.height)):1;
    // Polaroid SX-70/600/i-Type: 88.47×107.52mm paper, 76.81×78.94mm
    // image window (official Polaroid dimensions). Top margin is inferred
    // equal to the side margin; the remaining bottom is therefore 22.75mm.
    const instant=format==="png",wide=landscape(photo);
    // Official portrait print; landscape is an explicit physical adaptation.
    // Keep the extended strip on the bottom, not rotated to a side. A
    // near-square landscape photo still gets a genuinely landscape print;
    // its complete image is fitted in the aperture without cropping.
    const aw=instant&&!wide?76.81:instant?Math.max(1.5,aspect):aspect;
    const ah=instant&&!wide?78.94:1;
    // JPEG carries the same 5.83mm / 88.47mm side-border proportion
    // around all four edges, but keeps its own actual image aspect.
    const m=instant&&!wide?(88.47-76.81)/2:aw*5.83/76.81;
    const bottom=instant?m*(22.75/5.83):m;
    const pad=Math.max(2,Math.min(6,Math.min(w,h)*.04));
    const depth=Math.max(.6,Math.min(2.8,Math.min(w,h)*.019));
    const k=Math.max(0,Math.min((w-2*pad)/(aw+2*m),(h-2*pad-depth)/(ah+m+bottom)));
    const fw=(aw+2*m)*k,fh=(ah+m+bottom)*k;
    return {x:(w-fw)/2,y:(h-fh-depth)/2,width:fw,height:fh,depth,
        apertureX:m*k,apertureY:m*k,apertureWidth:aw*k,apertureHeight:ah*k,bottomMargin:bottom*k,margin:m*k};
}

function landscape(photo){const source=sourceSize(photo)??photo;return !!source&&source.width>source.height;}
function rotatedBounds(face,w,h,angle) {
    const a=angle*Math.PI/180,c=Math.cos(a),s=Math.sin(a);
    const points=[];
    for(const x of [face.x,face.x+face.width])
        for(const y of [face.y,face.y+face.height+face.depth])
            points.push({x:w/2+(x-w/2)*c-(y-h/2)*s,y:h/2+(x-w/2)*s+(y-h/2)*c});
    const left=Math.min(...points.map(p=>p.x)),top=Math.min(...points.map(p=>p.y));
    return {x:left,y:top,width:Math.max(...points.map(p=>p.x))-left,
        height:Math.max(...points.map(p=>p.y))-top};
}


// Pixel-row coverage of a rotated rigid print, merged into runs of identical
// integer span for native desktop input. Not the square carrier envelope.
function rotatedBands(face,w,h,angle){
    const a=angle*Math.PI/180,c=Math.cos(a),s=Math.sin(a);
    const points=[[face.x,face.y],[face.x+face.width,face.y],[face.x+face.width,face.y+face.height+face.depth],[face.x,face.y+face.height+face.depth]].map(p=>({x:w/2+(p[0]-w/2)*c-(p[1]-h/2)*s,y:h/2+(p[0]-w/2)*s+(p[1]-h/2)*c}));
    const top=Math.floor(Math.min(...points.map(p=>p.y))),bottom=Math.ceil(Math.max(...points.map(p=>p.y))),result=[];
    for(let y=top;y<bottom;y++){
        const xs=[],yy=y+.5;
        for(let i=0;i<4;i++){const p=points[i],q=points[(i+1)%4];if((p.y<=yy&&q.y>yy)||(q.y<=yy&&p.y>yy))xs.push(p.x+(q.x-p.x)*(yy-p.y)/(q.y-p.y));}
        if(xs.length<2)continue;
        const x=Math.ceil(Math.min(...xs)),end=Math.floor(Math.max(...xs));if(end<=x)continue;
        const last=result[result.length-1];if(last&&last.x===x&&last.width===end-x&&last.y+last.height===y)last.height++;
        else result.push({x:x,y:y,width:end-x,height:1});
    }
    return result;
}
